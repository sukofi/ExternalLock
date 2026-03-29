import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';
import '../models/session.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Session? _activeSession;
  List<Session> _recentSessions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    final sessionService = ref.read(sessionServiceProvider);

    final results = await Future.wait([
      sessionService.getActiveSession(user.uid),
      sessionService.getSessionHistory(user.uid),
    ]);

    if (mounted) {
      setState(() {
        _activeSession = results[0] as Session?;
        _recentSessions = results[1] as List<Session>;
        _isLoading = false;
      });
    }
  }

  Future<void> _signOut() async {
    await ref.read(authServiceProvider).signOut();
    if (mounted) context.go('/login');
  }

  String _formatDuration(int minutes) {
    if (minutes < 60) return '$minutes分';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    if (remaining == 0) return '$hours時間';
    return '$hours時間$remaining分';
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).valueOrNull;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'ExternalLock',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _signOut,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ユーザー挨拶
                    Row(
                      children: [
                        if (user?.photoURL != null)
                          CircleAvatar(
                            backgroundImage: NetworkImage(user!.photoURL!),
                            radius: 22,
                          )
                        else
                          CircleAvatar(
                            backgroundColor: const Color(0xFF3949AB),
                            radius: 22,
                            child: Text(
                              user?.email?.substring(0, 1).toUpperCase() ??
                                  'U',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'こんにちは',
                              style: TextStyle(
                                  color: Colors.white60, fontSize: 12),
                            ),
                            Text(
                              user?.displayName ??
                                  user?.email?.split('@').first ??
                                  'ユーザー',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // アクティブセッション
                    if (_activeSession != null) ...[
                      _buildActiveSessionCard(),
                      const SizedBox(height: 24),
                    ],

                    // 新規セッション開始ボタン
                    if (_activeSession == null) ...[
                      _buildStartLockCard(),
                      const SizedBox(height: 24),
                    ],

                    // 過去のセッション
                    if (_recentSessions.isNotEmpty) ...[
                      const Text(
                        '過去のセッション',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._recentSessions.map((session) =>
                          _buildSessionHistoryItem(session)),
                    ],

                    const SizedBox(height: 40),

                    // 使い方説明
                    _buildHowItWorksCard(),
                  ],
                ),
              ),
            ),
      floatingActionButton: _activeSession == null
          ? FloatingActionButton.extended(
              onPressed: () => context.go('/setup'),
              backgroundColor: const Color(0xFF3949AB),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.lock),
              label: const Text('ロックを開始'),
            )
          : null,
    );
  }

  Widget _buildActiveSessionCard() {
    final session = _activeSession!;
    final statusText = session.status == SessionStatus.pending
        ? 'キーホルダー待ち'
        : 'ロック中';
    final statusColor = session.status == SessionStatus.pending
        ? Colors.orange
        : Colors.red;

    return GestureDetector(
      onTap: () {
        if (session.status == SessionStatus.pending) {
          context.go('/waiting/${session.id}');
        } else {
          context.go('/locked/${session.id}');
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              statusColor.withOpacity(0.2),
              statusColor.withOpacity(0.05),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: statusColor.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'アクティブなセッション',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.7), fontSize: 13),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withOpacity(0.5)),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  session.lockType == LockType.schedule
                      ? Icons.calendar_today_outlined
                      : session.lockType == LockType.appLimit
                          ? Icons.apps_outlined
                          : Icons.timer_outlined,
                  color: statusColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  session.lockSummaryLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (session.message != null && session.message!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '"${session.message}"',
                style: TextStyle(
                    color: Colors.white.withOpacity(0.6),
                    fontSize: 13,
                    fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'タップして詳細を確認',
              style: TextStyle(
                  color: statusColor.withOpacity(0.8), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartLockCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A237E), Color(0xFF283593)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A237E).withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(Icons.lock_open_outlined, size: 48, color: Colors.white),
          const SizedBox(height: 12),
          const Text(
            '今日はロックしますか？',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '信頼できる人にロック解除を任せて\n集中できる時間を作りましょう',
            style:
                TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => context.go('/setup'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1A237E),
              minimumSize: const Size(200, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'ロックを設定する',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionHistoryItem(Session session) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.check_circle_outline,
                color: Colors.green, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDuration(session.durationMinutes),
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600),
                ),
                Text(
                  _formatDate(session.createdAt),
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.5), fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '完了',
              style: TextStyle(
                  color: Colors.green,
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHowItWorksCard() {
    final steps = [
      ('1', Icons.settings_outlined, 'ロック時間を設定', 'デトックスしたい時間を決める'),
      ('2', Icons.share_outlined, 'リンクをシェア',
          '信頼できる人（キーホルダー）にリンクを送る'),
      ('3', Icons.lock_outlined, 'ロック開始',
          'キーホルダーがコードを設定するとロック開始'),
      ('4', Icons.key_outlined, '解除を依頼', 'キーホルダーにコードを聞いてロック解除'),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '使い方',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ...steps.map((step) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3949AB).withOpacity(0.3),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          step.$1,
                          style: const TextStyle(
                            color: Color(0xFF7986CB),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.$3,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            step.$4,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.5),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }
}
