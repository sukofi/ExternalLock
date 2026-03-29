import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/session_service.dart';
import '../services/lock_service.dart';
import '../models/session.dart';

class LockedScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const LockedScreen({super.key, required this.sessionId});

  @override
  ConsumerState<LockedScreen> createState() => _LockedScreenState();
}

class _LockedScreenState extends ConsumerState<LockedScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _glowAnim;
  Timer? _expiryCheckTimer;
  bool _celebrationShown = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _glowAnim = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    _activateLock();

    // 30秒ごとに期限チェック
    _expiryCheckTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkExpiry();
    });
  }

  Future<void> _activateLock() async {
    final session = await ref
        .read(sessionServiceProvider)
        .getSession(widget.sessionId);
    if (session == null) return;

    try {
      await ref.read(lockServiceProvider).enableLock(
            durationMinutes: session.durationMinutes,
          );
    } catch (e) {
      debugPrint('ロック有効化エラー: $e');
    }
  }

  Future<void> _checkExpiry() async {
    final session = await ref
        .read(sessionServiceProvider)
        .getSession(widget.sessionId);

    if (session == null) return;

    if (session.isExpired && mounted) {
      _onSessionCompleted();
    }
  }

  Future<void> _onSessionCompleted() async {
    if (_celebrationShown) return;
    _celebrationShown = true;
    _expiryCheckTimer?.cancel();

    // アプリブロックを解除
    try {
      await ref.read(lockServiceProvider).disableLock();
    } catch (_) {}

    if (mounted) {
      _showUnlockedCelebration(context);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _expiryCheckTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync =
        ref.watch(activeSessionProvider(widget.sessionId));

    return sessionAsync.when(
      loading: () => const Scaffold(
        backgroundColor: Color(0xFF0D0D1A),
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        backgroundColor: const Color(0xFF0D0D1A),
        body: Center(
            child: Text('エラー: $e',
                style: const TextStyle(color: Colors.white))),
      ),
      data: (session) {
        if (session == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            context.go('/home');
          });
          return const SizedBox();
        }

        // セッションが完了したら（Firestoreストリームからの通知）
        if (session.status == SessionStatus.completed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _onSessionCompleted();
          });
        }

        return Scaffold(
          backgroundColor: const Color(0xFF0A0A14),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                  const SizedBox(height: 20),

                  // ロックアイコン（アニメーション）
                  AnimatedBuilder(
                    animation: _glowAnim,
                    builder: (context, child) {
                      return Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF3949AB)
                                  .withOpacity(_glowAnim.value * 0.6),
                              blurRadius: 30,
                              spreadRadius: 10,
                            ),
                          ],
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF1A237E)
                                    .withOpacity(0.8 + _glowAnim.value * 0.2),
                                const Color(0xFF3949AB)
                                    .withOpacity(0.6 + _glowAnim.value * 0.2),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF5C6BC0)
                                  .withOpacity(_glowAnim.value),
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.lock,
                            size: 56,
                            color: Colors.white,
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 28),
                  const Text(
                    'ロック中',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'デジタルデトックス実行中です',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 15,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // 残り時間
                  _CountdownWidget(expiresAt: session.expiresAt),

                  const SizedBox(height: 28),

                  // セッション情報
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: Colors.white.withOpacity(0.5),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '解除予定: ${_formatDateTime(session.expiresAt)}',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.6),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        if (session.message != null &&
                            session.message!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            '"${session.message}"',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.5),
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // キーホルダーからの応援メッセージ
                  if (session.keyholderMessage != null &&
                      session.keyholderMessage!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Colors.green.withOpacity(0.2)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.favorite,
                                  color: Colors.green.withOpacity(0.7),
                                  size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'キーホルダーからのメッセージ',
                                style: TextStyle(
                                  color: Colors.green.withOpacity(0.7),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '"${session.keyholderMessage}"',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                              height: 1.5,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // モチベーションメッセージ（キーホルダーメッセージがない場合のみ）
                  if (session.keyholderMessage == null ||
                      session.keyholderMessage!.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF1A237E).withOpacity(0.2),
                            const Color(0xFF3949AB).withOpacity(0.1),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '💪 あなたは今、デジタルデトックス中です。\n集中できている自分を誇りに思いましょう！',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 14,
                          height: 1.6,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),

                  const SizedBox(height: 20),

                  // 解除ボタン
                  OutlinedButton.icon(
                    onPressed: () =>
                        context.go('/unlock/${widget.sessionId}'),
                    icon: const Icon(Icons.key_outlined),
                    label: const Text('パスコードで解除する'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                          color: Colors.white.withOpacity(0.3)),
                      minimumSize: const Size(double.infinity, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                ],
            ),
          ),
        );
      },
    );
  }

  void _showUnlockedCelebration(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text(
          'ロック解除！',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.celebration, color: Colors.amber, size: 48),
            const SizedBox(height: 12),
            Text(
              'デジタルデトックス完了です！お疲れ様でした。',
              style:
                  TextStyle(color: Colors.white.withOpacity(0.7)),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.go('/home');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3949AB),
            ),
            child: const Text('ホームへ',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

class _CountdownWidget extends StatefulWidget {
  final DateTime expiresAt;

  const _CountdownWidget({required this.expiresAt});

  @override
  State<_CountdownWidget> createState() => _CountdownWidgetState();
}

class _CountdownWidgetState extends State<_CountdownWidget> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(_updateRemaining);
    });
  }

  void _updateRemaining() {
    final now = DateTime.now();
    if (now.isAfter(widget.expiresAt)) {
      _remaining = Duration.zero;
    } else {
      _remaining = widget.expiresAt.difference(now);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hours = _remaining.inHours;
    final minutes = _remaining.inMinutes % 60;
    final seconds = _remaining.inSeconds % 60;

    return Column(
      children: [
        Text(
          '残り時間',
          style: TextStyle(
              color: Colors.white.withOpacity(0.5), fontSize: 13),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildTimeUnit(hours.toString().padLeft(2, '0'), '時間'),
            _buildSeparator(),
            _buildTimeUnit(minutes.toString().padLeft(2, '0'), '分'),
            _buildSeparator(),
            _buildTimeUnit(seconds.toString().padLeft(2, '0'), '秒'),
          ],
        ),
      ],
    );
  }

  Widget _buildTimeUnit(String value, String label) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF1A237E).withOpacity(0.4),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: const Color(0xFF3949AB).withOpacity(0.4)),
          ),
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.bold,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
              color: Colors.white.withOpacity(0.4), fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildSeparator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, left: 6, right: 6),
      child: Text(
        ':',
        style: TextStyle(
          color: Colors.white.withOpacity(0.5),
          fontSize: 30,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
