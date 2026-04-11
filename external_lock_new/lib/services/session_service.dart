import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../models/session.dart';
import 'auth_service.dart';

final sessionServiceProvider =
    Provider<SessionService>((ref) => SessionService());

final activeSessionProvider =
    StreamProvider.family<Session?, String>((ref, sessionId) {
  return ref.watch(sessionServiceProvider).watchSession(sessionId);
});

class SessionService {
  final _firestore = FirebaseFirestore.instance;
  final _uuid = const Uuid();
  static const _functionsBase =
      'https://asia-northeast1-external-lock-sukofi.cloudfunctions.net';

  // デモ用インメモリストア（kUseFirebase = false 時のみ使用）
  static final Map<String, Session> _demoSessions = {};
  static final Map<String, String> _demoKeys = {};
  static final Map<String, StreamController<Session?>> _demoControllers = {};

  Future<Session> createSession({
    required String userId,
    required int durationMinutes,
    String? message,
    LockType lockType = LockType.duration,
    int? scheduleStartHour,
    int? scheduleStartMinute,
    int? scheduleEndHour,
    int? scheduleEndMinute,
    List<AppLimitSetting>? appLimits,
  }) async {
    final sessionId = _uuid.v4();
    final shareToken = _uuid.v4().replaceAll('-', '');
    final now = DateTime.now();

    int effectiveDuration = durationMinutes;
    if (lockType == LockType.schedule &&
        scheduleStartHour != null &&
        scheduleEndHour != null) {
      final startMin = scheduleStartHour * 60 + (scheduleStartMinute ?? 0);
      final endMin = scheduleEndHour * 60 + (scheduleEndMinute ?? 0);
      effectiveDuration = endMin > startMin
          ? endMin - startMin
          : (24 * 60) - startMin + endMin;
    }

    // アプリ制限は翌日0時まで
    DateTime effectiveExpiresAt;
    if (lockType == LockType.appLimit) {
      final tomorrow = DateTime(now.year, now.month, now.day + 1, 0, 0, 0);
      effectiveExpiresAt = tomorrow;
      effectiveDuration = tomorrow.difference(now).inMinutes;
    } else {
      effectiveExpiresAt = now.add(Duration(minutes: effectiveDuration));
    }

    final session = Session(
      id: sessionId,
      userId: userId,
      status: SessionStatus.pending,
      lockType: lockType,
      durationMinutes: effectiveDuration,
      createdAt: now,
      expiresAt: effectiveExpiresAt,
      scheduleStartHour: scheduleStartHour,
      scheduleStartMinute: scheduleStartMinute,
      scheduleEndHour: scheduleEndHour,
      scheduleEndMinute: scheduleEndMinute,
      appLimits: appLimits,
      message: message,
      shareToken: shareToken,
    );

    if (kUseFirebase) {
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection('sessions').doc(sessionId),
        _sessionToMap(session),
      );
      batch.update(
        _firestore.collection('users').doc(userId),
        {'activeSessionId': sessionId},
      );
      await batch.commit();
    } else {
      _demoSessions[sessionId] = session;
      _demoNotify(sessionId, session);
    }

    return session;
  }

  Stream<Session?> watchSession(String sessionId) {
    if (kUseFirebase) {
      return _firestore
          .collection('sessions')
          .doc(sessionId)
          .snapshots()
          .map((doc) => doc.exists ? _sessionFromMap(doc.id, doc.data()!) : null);
    }
    _demoControllers[sessionId] ??= StreamController<Session?>.broadcast();
    return _demoControllers[sessionId]!.stream;
  }

  Future<Session?> getActiveSession(String userId) async {
    if (kUseFirebase) {
      final query = await _firestore
          .collection('sessions')
          .where('userId', isEqualTo: userId)
          .where('status', whereIn: ['pending', 'active'])
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();
      if (query.docs.isEmpty) return null;
      return _sessionFromMap(query.docs.first.id, query.docs.first.data());
    }
    return _demoSessions.values
        .where((s) =>
            s.userId == userId &&
            (s.status == SessionStatus.pending || s.status == SessionStatus.active))
        .firstOrNull;
  }

  Future<Session?> getSession(String sessionId) async {
    if (kUseFirebase) {
      final doc = await _firestore.collection('sessions').doc(sessionId).get();
      if (!doc.exists) return null;
      return _sessionFromMap(doc.id, doc.data()!);
    }
    return _demoSessions[sessionId];
  }

  Future<List<Session>> getSessionHistory(String userId, {int limit = 20}) async {
    if (kUseFirebase) {
      final query = await _firestore
          .collection('sessions')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: 'completed')
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return query.docs
          .map((doc) => _sessionFromMap(doc.id, doc.data()))
          .toList();
    }
    return _demoSessions.values
        .where((s) => s.userId == userId && s.status == SessionStatus.completed)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// パスコード検証 → Cloud Functions 経由
  Future<bool> verifyPasscode(String sessionId, String passcode) async {
    if (kUseFirebase) {
      final response = await http.post(
        Uri.parse('$_functionsBase/verifyPasscode'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'sessionId': sessionId, 'passcode': passcode}),
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) {
        throw Exception(data['error'] ?? '検証エラー');
      }
      return data['success'] as bool;
    }
    final stored = _demoKeys[sessionId];
    if (stored == null) return false;
    return stored == _hashPasscode(passcode);
  }

  /// デモ用: キーホルダーがパスコードをセット
  Future<void> setPasscode(String sessionId, String passcode) async {
    _demoKeys[sessionId] = _hashPasscode(passcode);
    final session = _demoSessions[sessionId];
    if (session != null) {
      final updated = session.copyWith(status: SessionStatus.active);
      _demoSessions[sessionId] = updated;
      _demoNotify(sessionId, updated);
    }
  }

  Future<void> completeSession(String sessionId, String userId) async {
    if (kUseFirebase) {
      // verifyPasscode が Cloud Functions 側で自動的に complete する
      return;
    }
    final session = _demoSessions[sessionId];
    if (session == null) return;
    final updated = session.copyWith(status: SessionStatus.completed);
    _demoSessions[sessionId] = updated;
    _demoNotify(sessionId, updated);
  }

  Future<void> cancelSession(String sessionId, String userId) async {
    if (kUseFirebase) {
      final batch = _firestore.batch();
      batch.update(
        _firestore.collection('sessions').doc(sessionId),
        {'status': 'cancelled'},
      );
      batch.update(
        _firestore.collection('users').doc(userId),
        {'activeSessionId': null},
      );
      await batch.commit();
      return;
    }
    _demoSessions.remove(sessionId);
    _demoNotify(sessionId, null);
  }

  String buildShareUrl({required String shareToken, required String baseUrl}) {
    return '$baseUrl?token=$shareToken';
  }

  // ============================================================
  // Firestore マッピング
  // ============================================================
  Map<String, dynamic> _sessionToMap(Session s) => {
        'userId': s.userId,
        'status': s.status.name,
        'lockType': s.lockType.name,
        'durationMinutes': s.durationMinutes,
        'createdAt': Timestamp.fromDate(s.createdAt),
        'expiresAt': Timestamp.fromDate(s.expiresAt),
        'scheduleStartHour': s.scheduleStartHour,
        'scheduleStartMinute': s.scheduleStartMinute,
        'scheduleEndHour': s.scheduleEndHour,
        'scheduleEndMinute': s.scheduleEndMinute,
        'appLimits': s.appLimits?.map((a) => a.toMap()).toList(),
        'message': s.message,
        'shareToken': s.shareToken,
      };

  Session _sessionFromMap(String id, Map<String, dynamic> d) {
    LockType lockType = LockType.duration;
    if (d['lockType'] == 'schedule') lockType = LockType.schedule;
    if (d['lockType'] == 'appLimit') lockType = LockType.appLimit;

    List<AppLimitSetting>? appLimits;
    if (d['appLimits'] != null) {
      appLimits = (d['appLimits'] as List)
          .map((a) => AppLimitSetting.fromMap(a as Map<String, dynamic>))
          .toList();
    }

    return Session(
      id: id,
      userId: d['userId'] as String,
      status: SessionStatus.values.firstWhere(
        (s) => s.name == d['status'],
        orElse: () => SessionStatus.pending,
      ),
      lockType: lockType,
      durationMinutes: d['durationMinutes'] as int,
      createdAt: (d['createdAt'] as Timestamp).toDate(),
      expiresAt: (d['expiresAt'] as Timestamp).toDate(),
      scheduleStartHour: d['scheduleStartHour'] as int?,
      scheduleStartMinute: d['scheduleStartMinute'] as int?,
      scheduleEndHour: d['scheduleEndHour'] as int?,
      scheduleEndMinute: d['scheduleEndMinute'] as int?,
      appLimits: appLimits,
      message: d['message'] as String?,
      keyholderMessage: d['keyholderMessage'] as String?,
      shareToken: d['shareToken'] as String,
    );
  }

  String _hashPasscode(String passcode) {
    return sha256.convert(utf8.encode(passcode)).toString();
  }

  void _demoNotify(String sessionId, Session? session) {
    _demoControllers[sessionId]?.add(session);
  }
}
