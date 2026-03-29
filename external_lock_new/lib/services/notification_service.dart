import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

class NotificationService {
  final _messaging = FirebaseMessaging.instance;
  final _firestore = FirebaseFirestore.instance;

  Future<void> initialize() async {
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    await _saveFcmToken();
    _messaging.onTokenRefresh.listen(_updateFcmToken);

    FirebaseMessaging.onMessage.listen((message) {
      // フォアグラウンド時は必要に応じてUI通知を追加
    });
  }

  Future<void> _saveFcmToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String? token;
    if (kIsWeb) {
      try {
        token = await _messaging.getToken(
          vapidKey: 'BCd0ycKec_Q5wW05P6r1SAZ4WM-QyVOLJa7zbF1UMk0eS2-kFNbj9vcpeGDtS8clYSYna-pqdovRilGrKY_-g3g',
        );
      } catch (_) {
        return;
      }
    } else {
      token = await _messaging.getToken();
    }

    if (token != null) await _updateFcmToken(token);
  }

  Future<void> _updateFcmToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await _firestore.collection('users').doc(user.uid).update({
      'fcmToken': token,
    });
  }
}
