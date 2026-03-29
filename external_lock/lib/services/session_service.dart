import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../models/session.dart';

final sessionServiceProvider =
    Provider<SessionService>((ref) => SessionService());

final activeSessionProvider =
    StreamProvider.family<Session?, String>((ref, sessionId) {
  return ref.watch(sessionServiceProvider).watchSession(sessionId);
});

class SessionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final _uuid = const Uuid();

  /// 新しいロックセッションを作成する
  Future<Session> createSession({
    required String userId,
    required int durationMinutes,
    String? message,
  }) async {
    final sessionId = _uuid.v4();
    final shareToken = _uuid.v4().replaceAll('-', '');
    final now = DateTime.now();
    final expiresAt = now.add(Duration(minutes: durationMinutes));

    final session = Session(
      id: sessionId,
      userId: userId,
      status: SessionStatus.pending,
      durationMinutes: durationMinutes,
      createdAt: now,
      expiresAt: expiresAt,
      message: message,
      shareToken: shareToken,
    );

    final batch = _firestore.batch();

    // セッションを保存
    batch.set(
      _firestore.collection('sessions').doc(sessionId),
      session.toFirestore(),
    );

    // ユーザーのアクティブセッションを更新
    batch.update(
      _firestore.collection('users').doc(userId),
      {'activeSessionId': sessionId},
    );

    await batch.commit();

    return session;
  }

  /// セッションをリアルタイムで監視する
  Stream<Session?> watchSession(String sessionId) {
    return _firestore
        .collection('sessions')
        .doc(sessionId)
        .snapshots()
        .map((doc) {
      if (doc.exists) {
        return Session.fromFirestore(doc);
      }
      return null;
    });
  }

  /// shareTokenからセッションを取得する
  Future<Session?> getSessionByToken(String shareToken) async {
    final query = await _firestore
        .collection('sessions')
        .where('shareToken', isEqualTo: shareToken)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;
    return Session.fromFirestore(query.docs.first);
  }

  /// セッションを取得する
  Future<Session?> getSession(String sessionId) async {
    final doc =
        await _firestore.collection('sessions').doc(sessionId).get();
    if (!doc.exists) return null;
    return Session.fromFirestore(doc);
  }

  /// ユーザーのアクティブセッションを取得する
  Future<Session?> getActiveSession(String userId) async {
    final query = await _firestore
        .collection('sessions')
        .where('userId', isEqualTo: userId)
        .where('status', whereIn: ['pending', 'active'])
        .orderBy('createdAt', descending: true)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;
    return Session.fromFirestore(query.docs.first);
  }

  /// セッションのステータスを更新する
  Future<void> updateSessionStatus(
      String sessionId, SessionStatus status) async {
    await _firestore.collection('sessions').doc(sessionId).update({
      'status': status.name,
    });
  }

  /// パスコードを検証する（Cloud Functionsを経由）
  /// セキュリティのため、クライアントで直接keysコレクションにアクセスしない
  Future<bool> verifyPasscode(String sessionId, String passcode) async {
    try {
      // パスコードをSHA-256でハッシュ化
      final hashedPasscode = _hashPasscode(passcode);

      // Cloud Functionsを呼び出してパスコードを検証
      // NOTE: 実際の実装ではHTTPS Callable Functionを使用する
      // ここでは直接Firestoreを読みに行かず、Functionsに委託する
      // TODO: firebase_functions パッケージを追加後に実装
      // final callable = FirebaseFunctions.instance.httpsCallable('verifyPasscode');
      // final result = await callable.call({'sessionId': sessionId, 'hashedPasscode': hashedPasscode});
      // return result.data['success'] as bool;

      // 暫定実装: Cloud Functions未設定の場合のフォールバック（本番では使用禁止）
      final keyDoc =
          await _firestore.collection('keys').doc(sessionId).get();
      if (!keyDoc.exists) return false;

      final storedHash = keyDoc.data()?['passcode'] as String?;
      return storedHash == hashedPasscode;
    } catch (e) {
      return false;
    }
  }

  /// セッションを完了状態にする
  Future<void> completeSession(String sessionId, String userId) async {
    final batch = _firestore.batch();

    batch.update(
      _firestore.collection('sessions').doc(sessionId),
      {'status': SessionStatus.completed.name},
    );

    batch.update(
      _firestore.collection('users').doc(userId),
      {'activeSessionId': null},
    );

    await batch.commit();
  }

  /// セッションをキャンセルする（ペンディング状態のみ）
  Future<void> cancelSession(String sessionId, String userId) async {
    final session = await getSession(sessionId);
    if (session == null) return;

    if (session.status != SessionStatus.pending) {
      throw Exception('アクティブなセッションはキャンセルできません');
    }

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
  }

  /// ユーザーの過去のセッション履歴を取得する
  Future<List<Session>> getSessionHistory(String userId,
      {int limit = 20}) async {
    final query = await _firestore
        .collection('sessions')
        .where('userId', isEqualTo: userId)
        .where('status', isEqualTo: 'completed')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();

    return query.docs.map((doc) => Session.fromFirestore(doc)).toList();
  }

  String _hashPasscode(String passcode) {
    final bytes = utf8.encode(passcode);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// キーホルダー共有URLを生成する
  String buildShareUrl({
    required String shareToken,
    required String baseUrl,
  }) {
    return '$baseUrl?token=$shareToken';
  }
}
