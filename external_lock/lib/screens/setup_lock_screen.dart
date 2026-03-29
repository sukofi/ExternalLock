import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';

class SetupLockScreen extends ConsumerStatefulWidget {
  const SetupLockScreen({super.key});

  @override
  ConsumerState<SetupLockScreen> createState() => _SetupLockScreenState();
}

class _SetupLockScreenState extends ConsumerState<SetupLockScreen> {
  int _selectedDurationMinutes = 60;
  final _messageController = TextEditingController();
  bool _isCreating = false;

  final List<Map<String, dynamic>> _durationOptions = [
    {'label': '30分', 'minutes': 30},
    {'label': '1時間', 'minutes': 60},
    {'label': '2時間', 'minutes': 120},
    {'label': '3時間', 'minutes': 180},
    {'label': '4時間', 'minutes': 240},
    {'label': '6時間', 'minutes': 360},
    {'label': '8時間', 'minutes': 480},
    {'label': '12時間', 'minutes': 720},
    {'label': '24時間', 'minutes': 1440},
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _createSession() async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    setState(() => _isCreating = true);

    try {
      final sessionService = ref.read(sessionServiceProvider);
      final session = await sessionService.createSession(
        userId: user.uid,
        durationMinutes: _selectedDurationMinutes,
        message: _messageController.text.trim().isEmpty
            ? null
            : _messageController.text.trim(),
      );

      if (mounted) {
        context.go('/share/${session.id}', extra: {
          'shareToken': session.shareToken,
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('セッションの作成に失敗しました: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
          'ロックを設定',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 説明
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF3949AB).withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFF3949AB).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: Color(0xFF7986CB), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'キーホルダーがパスコードを設定するまでロックは開始されません。\nリンクを送ってキーホルダーに知らせてください。',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // ロック時間選択
            const Text(
              'ロック時間',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'どのくらいの時間ロックしますか？',
              style:
                  TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _durationOptions.map((option) {
                final isSelected =
                    _selectedDurationMinutes == option['minutes'];
                return GestureDetector(
                  onTap: () => setState(
                      () => _selectedDurationMinutes = option['minutes']),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF3949AB)
                          : Colors.white.withOpacity(0.07),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF5C6BC0)
                            : Colors.white.withOpacity(0.12),
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: const Color(0xFF3949AB).withOpacity(0.4),
                                blurRadius: 8,
                                spreadRadius: 1,
                              )
                            ]
                          : null,
                    ),
                    child: Text(
                      option['label'],
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withOpacity(0.7),
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 28),

            // カスタムメッセージ
            const Text(
              'メッセージ（任意）',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'キーホルダーへのメッセージや、ロックする理由を書きましょう',
              style:
                  TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _messageController,
              maxLines: 3,
              maxLength: 200,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: '例: 今日は勉強に集中したいので、18時まで解除しないでください',
                hintStyle:
                    TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 13),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      BorderSide(color: Colors.white.withOpacity(0.15)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF5C6BC0)),
                ),
                counterStyle:
                    TextStyle(color: Colors.white.withOpacity(0.4)),
              ),
            ),

            const SizedBox(height: 32),

            // 確認カード
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _buildConfirmRow(
                    Icons.timer_outlined,
                    'ロック時間',
                    _durationOptions.firstWhere(
                        (o) => o['minutes'] == _selectedDurationMinutes)['label'],
                  ),
                  const Divider(color: Colors.white12, height: 20),
                  _buildConfirmRow(
                    Icons.calendar_today_outlined,
                    '解除予定',
                    _calcEndTime(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // 開始ボタン
            ElevatedButton(
              onPressed: _isCreating ? null : _createSession,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3949AB),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 4,
              ),
              child: _isCreating
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        ),
                        SizedBox(width: 12),
                        Text('セッションを作成中...'),
                      ],
                    )
                  : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline),
                        SizedBox(width: 10),
                        Text(
                          '次へ（リンクを共有）',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF7986CB)),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
              color: Colors.white.withOpacity(0.6), fontSize: 13),
        ),
        const Spacer(),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  String _calcEndTime() {
    final endTime = DateTime.now()
        .add(Duration(minutes: _selectedDurationMinutes));
    return '${endTime.month}/${endTime.day} ${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';
  }
}
