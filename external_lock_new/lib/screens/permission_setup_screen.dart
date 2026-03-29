import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/lock_service.dart';

class PermissionSetupScreen extends ConsumerStatefulWidget {
  const PermissionSetupScreen({super.key});

  @override
  ConsumerState<PermissionSetupScreen> createState() =>
      _PermissionSetupScreenState();
}

class _PermissionSetupScreenState extends ConsumerState<PermissionSetupScreen> {
  bool _hasOverlay = false;
  bool _hasAccessibility = false;
  bool _hasDeviceAdmin = false;
  bool _isChecking = false;

  bool get _isIOS => !kIsWeb && Platform.isIOS;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    if (kIsWeb) {
      setState(() {
        _hasOverlay = true;
        _hasAccessibility = true;
      });
      return;
    }
    setState(() => _isChecking = true);
    try {
      final status =
          await ref.read(lockServiceProvider).checkAndRequestPermissions();
      final granted = status == PermissionStatus.granted;
      bool deviceAdmin = false;
      try {
        final raw = await LockService.channel
            .invokeMethod<Map<dynamic, dynamic>>('checkPermissions');
        deviceAdmin = raw?['hasDeviceAdminPermission'] as bool? ?? false;
      } catch (_) {}
      setState(() {
        _hasOverlay = granted;
        _hasAccessibility = granted;
        _hasDeviceAdmin = deviceAdmin;
        _isChecking = false;
      });
    } catch (_) {
      setState(() => _isChecking = false);
    }
  }

  Future<void> _refreshPermissions() async {
    if (kIsWeb) return;
    setState(() => _isChecking = true);
    await Future.delayed(const Duration(milliseconds: 800));
    try {
      final status =
          await ref.read(lockServiceProvider).checkAndRequestPermissions();
      final granted = status == PermissionStatus.granted;
      bool deviceAdmin = false;
      try {
        final raw = await LockService.channel
            .invokeMethod<Map<dynamic, dynamic>>('checkPermissions');
        deviceAdmin = raw?['hasDeviceAdminPermission'] as bool? ?? false;
      } catch (_) {}
      setState(() {
        _hasOverlay = granted;
        _hasAccessibility = granted;
        _hasDeviceAdmin = deviceAdmin;
        _isChecking = false;
      });
    } catch (_) {
      setState(() => _isChecking = false);
    }
  }

  // オーバーレイ+アクセシビリティが必須、デバイス管理者はオプション
  bool get _allGranted => _hasOverlay && _hasAccessibility;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              // ヘッダー
              Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3949AB), Color(0xFF1A237E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child:
                      const Icon(Icons.security, size: 42, color: Colors.white),
                ),
              ),
              const SizedBox(height: 24),
              const Center(
                child: Text(
                  '権限の設定',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  'ロック機能を使うために\n以下の権限が必要です',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 14,
                      height: 1.6),
                ),
              ),
              const SizedBox(height: 36),

              if (_isIOS) ...[
                // iOS: スクリーンタイム権限（1枚のカード）
                _PermissionCard(
                  icon: Icons.hourglass_top_outlined,
                  title: 'スクリーンタイム（FamilyControls）',
                  description: 'アプリをブロックするためにAppleの\nスクリーンタイム機能の許可が必要です',
                  isGranted: _hasOverlay,
                  isChecking: _isChecking,
                  onTap: () async {
                    await ref
                        .read(lockServiceProvider)
                        .requestFamilyControlsAuthorization();
                    await _refreshPermissions();
                  },
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.withOpacity(0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          color: Colors.blue, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '「設定する」をタップするとスクリーンタイムの許可ダイアログが表示されます。「続ける」→「自分用」を選んでください。',
                          style: TextStyle(
                              color: Colors.blue.withOpacity(0.85),
                              fontSize: 13,
                              height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Android: オーバーレイ + アクセシビリティ
                _PermissionCard(
                  icon: Icons.layers_outlined,
                  title: '他のアプリの上に表示',
                  description: 'ロック中に他のアプリを開いたとき\nブロック画面を表示するために必要です',
                  isGranted: _hasOverlay,
                  isChecking: _isChecking,
                  onTap: () async {
                    await ref
                        .read(lockServiceProvider)
                        .requestOverlayPermission();
                    await _refreshPermissions();
                  },
                ),
                const SizedBox(height: 16),
                _PermissionCard(
                  icon: Icons.accessibility_new_outlined,
                  title: 'ユーザー補助（アクセシビリティ）',
                  description:
                      'フォアグラウンドのアプリを検知して\nロック中のアプリ起動をブロックします',
                  isGranted: _hasAccessibility,
                  isChecking: _isChecking,
                  onTap: () async {
                    await ref
                        .read(lockServiceProvider)
                        .openAccessibilitySettings();
                    await _refreshPermissions();
                  },
                ),
                const SizedBox(height: 16),

                // 権限カード③: デバイス管理者（画面ロック）
                _PermissionCard(
                  icon: Icons.screen_lock_portrait_outlined,
                  title: '画面のロック（デバイス管理者）',
                  description: 'ロック開始時に画面を即座にロックします\n（推奨・なくてもアプリブロックは動作します）',
                  isGranted: _hasDeviceAdmin,
                  isChecking: _isChecking,
                  onTap: () async {
                    await ref.read(lockServiceProvider).requestDeviceAdmin();
                    await _refreshPermissions();
                  },
                ),

                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.withOpacity(0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          color: Colors.orange, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'アクセシビリティ設定では「ExternalLock モニター」を探してオンにしてください。',
                          style: TextStyle(
                              color: Colors.orange.withOpacity(0.85),
                              fontSize: 13,
                              height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // 確認ボタン
              OutlinedButton.icon(
                onPressed: _isChecking ? null : _refreshPermissions,
                icon: _isChecking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white54))
                    : const Icon(Icons.refresh),
                label: const Text('権限を再確認'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white54,
                  side: BorderSide(color: Colors.white.withOpacity(0.2)),
                  minimumSize: const Size(double.infinity, 46),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),

              const SizedBox(height: 12),

              // 次へボタン
              ElevatedButton(
                onPressed: _allGranted ? () => context.go('/home') : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3949AB),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  disabledBackgroundColor:
                      const Color(0xFF3949AB).withOpacity(0.3),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('設定完了 → ホームへ',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),

              // スキップ
              TextButton(
                onPressed: () => context.go('/home'),
                child: Text('スキップ',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.3), fontSize: 13)),
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool isGranted;
  final bool isChecking;
  final VoidCallback onTap;

  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.isGranted,
    required this.isChecking,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isGranted
            ? Colors.green.withOpacity(0.08)
            : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isGranted
              ? Colors.green.withOpacity(0.3)
              : Colors.white.withOpacity(0.1),
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isGranted
                ? Colors.green.withOpacity(0.15)
                : Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon,
              color: isGranted ? Colors.green : Colors.white60, size: 22),
        ),
        title: Text(title,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 14)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(description,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 12,
                  height: 1.5)),
        ),
        trailing: isGranted
            ? const Icon(Icons.check_circle, color: Colors.green, size: 28)
            : ElevatedButton(
                onPressed: isChecking ? null : onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3949AB),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('設定する', style: TextStyle(fontSize: 12)),
              ),
      ),
    );
  }
}
