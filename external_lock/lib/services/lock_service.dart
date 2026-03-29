import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final lockServiceProvider = Provider<LockService>((ref) => LockService());

/// プラットフォーム固有のロック機能を提供するサービス
/// iOS: Screen Time API (DeviceActivityCenter + ManagedSettings)
/// Android: AccessibilityService + SystemAlert overlay
class LockService {
  static const MethodChannel _channel =
      MethodChannel('com.externallock.app/lock');

  bool _isLocked = false;
  bool get isLocked => _isLocked;

  /// ロックを有効にする
  /// iOS: Screen Time APIでアプリ使用を制限
  /// Android: LockAccessibilityServiceを開始し、オーバーレイを有効化
  Future<bool> enableLock({required int durationMinutes}) async {
    try {
      final result = await _channel.invokeMethod<bool>('enableLock', {
        'durationMinutes': durationMinutes,
      });
      _isLocked = result ?? false;
      return _isLocked;
    } on PlatformException catch (e) {
      throw Exception('ロックの有効化に失敗しました: ${e.message}');
    }
  }

  /// ロックを解除する
  Future<bool> disableLock() async {
    try {
      final result = await _channel.invokeMethod<bool>('disableLock');
      _isLocked = !(result ?? true);
      return result ?? false;
    } on PlatformException catch (e) {
      throw Exception('ロックの解除に失敗しました: ${e.message}');
    }
  }

  /// 必要な権限を確認・リクエストする
  /// iOS: Family Controls の承認
  /// Android: SYSTEM_ALERT_WINDOW, BIND_ACCESSIBILITY_SERVICE
  Future<PermissionStatus> checkAndRequestPermissions() async {
    try {
      final result = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('checkPermissions');
      if (result == null) return PermissionStatus.denied;

      final hasOverlay = result['hasOverlayPermission'] as bool? ?? false;
      final hasAccessibility =
          result['hasAccessibilityPermission'] as bool? ?? false;
      final hasFamilyControls =
          result['hasFamilyControlsPermission'] as bool? ?? false;

      if (hasOverlay && hasAccessibility) {
        return PermissionStatus.granted;
      } else if (hasFamilyControls) {
        return PermissionStatus.granted;
      } else {
        return PermissionStatus.denied;
      }
    } on PlatformException catch (_) {
      return PermissionStatus.denied;
    }
  }

  /// オーバーレイ権限のリクエスト (Android)
  Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } on PlatformException catch (e) {
      throw Exception('権限リクエストに失敗しました: ${e.message}');
    }
  }

  /// アクセシビリティサービス設定を開く (Android)
  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      throw Exception('設定画面を開けませんでした: ${e.message}');
    }
  }

  /// Family Controls承認リクエスト (iOS)
  Future<bool> requestFamilyControlsAuthorization() async {
    try {
      final result = await _channel
          .invokeMethod<bool>('requestFamilyControlsAuthorization');
      return result ?? false;
    } on PlatformException catch (e) {
      throw Exception('Family Controls承認に失敗しました: ${e.message}');
    }
  }

  /// ロック状態を確認する
  Future<bool> getLockStatus() async {
    try {
      final result = await _channel.invokeMethod<bool>('getLockStatus');
      _isLocked = result ?? false;
      return _isLocked;
    } on PlatformException catch (_) {
      return false;
    }
  }
}

enum PermissionStatus {
  granted,
  denied,
  permanentlyDenied,
}
