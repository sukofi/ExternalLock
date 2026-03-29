import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

/// バックグラウンドメッセージハンドラ（トップレベル関数である必要あり）
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('バックグラウンドメッセージを受信: ${message.messageId}');
}

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// 通知サービスを初期化する
  Future<void> initialize() async {
    // バックグラウンドハンドラを設定
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // フォアグラウンドメッセージのハンドリング
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // 通知タップ時のハンドリング
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // アプリ起動時の通知確認
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

  /// プッシュ通知の権限をリクエストする
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  /// FCMトークンを取得してFirestoreに保存する
  Future<void> saveToken(String userId) async {
    try {
      final token = await _messaging.getToken();
      if (token == null) return;

      await _firestore.collection('users').doc(userId).update({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      });

      // トークンリフレッシュを監視
      _messaging.onTokenRefresh.listen((newToken) async {
        await _firestore.collection('users').doc(userId).update({
          'fcmToken': newToken,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      debugPrint('FCMトークンの保存に失敗: $e');
    }
  }

  /// フォアグラウンドメッセージの処理
  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('フォアグラウンドメッセージ: ${message.notification?.title}');
    // TODO: アプリ内通知UIを表示する
  }

  /// 通知タップ時の処理
  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('通知がタップされました: ${message.data}');
    final type = message.data['type'] as String?;

    switch (type) {
      case 'session_activated':
        // ロック画面に遷移
        final sessionId = message.data['sessionId'] as String?;
        debugPrint('セッションがアクティブになりました: $sessionId');
        break;
      case 'session_unlocked':
        // ホーム画面に遷移
        debugPrint('セッションが解除されました');
        break;
    }
  }

  /// セッションアクティブ化通知を送信する（Cloud Functions経由）
  /// 実際の送信はCloud Functionsで行うため、ここではトリガーのみ
  Future<void> notifySessionActivated(String sessionId) async {
    await _firestore.collection('notifications').add({
      'type': 'session_activated',
      'sessionId': sessionId,
      'createdAt': FieldValue.serverTimestamp(),
      'processed': false,
    });
  }
}
