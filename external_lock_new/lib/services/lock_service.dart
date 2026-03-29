import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final lockServiceProvider = Provider<LockService>((ref) => LockService());

/// プラットフォーム固有のロック機能
/// Web: no-op（実際のロックはiOS/Androidのみ）
/// iOS: Screen Time API
/// Android: AccessibilityService + SystemAlert overlay
class LockService {
  static const MethodChannel channel =
      MethodChannel('com.externallock.app/lock');

  bool _isLocked = false;
  bool get isLocked => _isLocked;

  Future<bool> enableLock({required int durationMinutes}) async {
    if (kIsWeb) { _isLocked = true; return true; }
    try {
      final result = await channel.invokeMethod<bool>('enableLock', {
        'durationMinutes': durationMinutes,
      });
      _isLocked = result ?? false;
      return _isLocked;
    } on PlatformException catch (e) {
      throw Exception('ロックの有効化に失敗しました: ${e.message}');
    }
  }

  Future<bool> disableLock() async {
    if (kIsWeb) { _isLocked = false; return true; }
    try {
      final result = await channel.invokeMethod<bool>('disableLock');
      _isLocked = !(result ?? true);
      return result ?? false;
    } on PlatformException catch (e) {
      throw Exception('ロックの解除に失敗しました: ${e.message}');
    }
  }

  Future<PermissionStatus> checkAndRequestPermissions() async {
    if (kIsWeb) return PermissionStatus.granted;
    try {
      final result = await channel
          .invokeMethod<Map<dynamic, dynamic>>('checkPermissions');
      if (result == null) return PermissionStatus.denied;
      final hasOverlay = result['hasOverlayPermission'] as bool? ?? false;
      final hasAccessibility =
          result['hasAccessibilityPermission'] as bool? ?? false;
      final hasFamilyControls =
          result['hasFamilyControlsPermission'] as bool? ?? false;
      // デバイス管理者はオプション（未設定でも動作する）
      if (hasOverlay && hasAccessibility) return PermissionStatus.granted;
      if (hasFamilyControls) return PermissionStatus.granted;
      return PermissionStatus.denied;
    } on PlatformException catch (_) {
      return PermissionStatus.denied;
    }
  }

  Future<void> requestDeviceAdmin() async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod('requestDeviceAdmin');
    } on PlatformException catch (_) {}
  }

  Future<void> requestOverlayPermission() async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod('requestOverlayPermission');
    } on PlatformException catch (e) {
      throw Exception('権限リクエストに失敗しました: ${e.message}');
    }
  }

  Future<void> openAccessibilitySettings() async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      throw Exception('設定画面を開けませんでした: ${e.message}');
    }
  }

  Future<bool> requestFamilyControlsAuthorization() async {
    if (kIsWeb) return true;
    try {
      final result = await channel
          .invokeMethod<bool>('requestFamilyControlsAuthorization');
      return result ?? false;
    } on PlatformException catch (e) {
      throw Exception('Family Controls承認に失敗しました: ${e.message}');
    }
  }

  Future<bool> getLockStatus() async {
    if (kIsWeb) return _isLocked;
    try {
      final result = await channel.invokeMethod<bool>('getLockStatus');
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
