import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/session_service.dart';
import '../services/auth_service.dart';
import '../models/session.dart';

class WaitingScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const WaitingScreen({super.key, required this.sessionId});

  @override
  ConsumerState<WaitingScreen> createState() => _WaitingScreenState();
}

class _WaitingScreenState extends ConsumerState<WaitingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  static const String _baseKeyholderUrl = 'https://external-lock-sukofi.web.app';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _cancelSession() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text('セッションをキャンセル',
            style: TextStyle(color: Colors.white)),
        content: Text(
          'このロックセッションをキャンセルしますか？',
          style: TextStyle(color: Colors.white.withOpacity(0.7)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('いいえ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('キャンセルする'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await ref
            .read(sessionServiceProvider)
            .cancelSession(widget.sessionId, user.uid);
        if (mounted) context.go('/home');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('キャンセルに失敗しました: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(activeSessionProvider(widget.sessionId));

    return sessionAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Color(0xFF0D0D1A),
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: const Color(0xFF0D0D1A),
        body: Center(
          child: Text('エラー: $e', style: const TextStyle(color: Colors.white)),
        ),
      ),
      data: (session) {
        if (session == null) {
          return Scaffold(
            backgroundColor: const Color(0xFF0D0D1A),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('セッションが見つかりません',
                      style: TextStyle(color: Colors.white)),
                  TextButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('ホームへ'),
                  ),
                ],
              ),
            ),
          );
        }

        // アクティブになったら自動遷移
        if (session.status == SessionStatus.active) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) context.go('/locked/${widget.sessionId}');
          });
        }

        // キャンセル・完了済みはホームへ
        if (session.status == SessionStatus.completed ||
            session.status == SessionStatus.completed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) context.go('/home');
          });
        }

        final shareUrl = '$_baseKeyholderUrl?token=${session.shareToken}';

        return Scaffold(
          backgroundColor: const Color(0xFF0D0D1A),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
              onPressed: () => context.go('/home'),
            ),
            title: const Text(
              'キーホルダー待ち',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 20),

                // パルスアニメーション
                ScaleTransition(
                  scale: _pulseAnim,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.orange.withOpacity(0.3),
                          Colors.orange.withOpacity(0.1),
                        ],
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.orange.withOpacity(0.4), width: 2),
                    ),
                    child: const Icon(Icons.hourglass_top_rounded,
                        size: 48, color: Colors.orange),
                  ),
                ),

                const SizedBox(height: 24),
                const Text(
                  'キーホルダーを待っています...',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  'キーホルダーがリンクにアクセスしてパスコードを設定するとロックが開始されます',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 14,
                      height: 1.6),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 32),

                // セッション情報カード
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Column(
                    children: [
                      _buildInfoRow(Icons.timer_outlined, 'ロック時間',
                          _formatDuration(session.durationMinutes)),
                      const Divider(color: Colors.white12, height: 20),
                      _buildInfoRow(Icons.calendar_today_outlined, '予定終了',
                          _formatDateTime(session.expiresAt)),
                      if (session.message != null &&
                          session.message!.isNotEmpty) ...[
                        const Divider(color: Colors.white12, height: 20),
                        _buildInfoRow(Icons.message_outlined, 'メモ',
                            session.message!),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // リンク表示
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          shareUrl,
                          style: const TextStyle(
                              color: Color(0xFF7986CB), fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_outlined,
                            color: Colors.white54, size: 18),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: shareUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('リンクをコピーしました'),
                              duration: Duration(seconds: 2),
                              backgroundColor: Color(0xFF3949AB),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                TextButton(
                  onPressed: _cancelSession,
                  style: TextButton.styleFrom(
                      foregroundColor: Colors.red.withOpacity(0.7)),
                  child: const Text('セッションをキャンセルする'),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF7986CB)),
        const SizedBox(width: 10),
        Text(label,
            style: TextStyle(
                color: Colors.white.withOpacity(0.5), fontSize: 13)),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) return '$minutes分';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    if (remaining == 0) return '$hours時間';
    return '$hours時間$remaining分';
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
