import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../services/session_service.dart';
import '../services/auth_service.dart';
import '../services/lock_service.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  final String sessionId;

  const UnlockScreen({super.key, required this.sessionId});

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  final List<String> _enteredDigits = [];
  bool _isVerifying = false;
  bool _hasError = false;
  int _attemptCount = 0;
  static const int _maxAttempts = 5;

  void _addDigit(String digit) {
    if (_enteredDigits.length >= 6 || _isVerifying) return;
    setState(() {
      _enteredDigits.add(digit);
      _hasError = false;
    });

    if (_enteredDigits.length >= 4) {
      // 4桁以上入力されたら自動検証
    }
  }

  void _removeDigit() {
    if (_enteredDigits.isEmpty || _isVerifying) return;
    setState(() {
      _enteredDigits.removeLast();
      _hasError = false;
    });
  }

  void _clearAll() {
    setState(() {
      _enteredDigits.clear();
      _hasError = false;
    });
  }

  Future<void> _verifyPasscode() async {
    if (_enteredDigits.length < 4 || _isVerifying) return;

    if (_attemptCount >= _maxAttempts) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('試行回数の上限に達しました。しばらく時間をおいてから再試行してください。'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isVerifying = true);

    try {
      final passcode = _enteredDigits.join();
      final sessionService = ref.read(sessionServiceProvider);
      final isValid =
          await sessionService.verifyPasscode(widget.sessionId, passcode);

      if (isValid) {
        // ロック解除
        final user = ref.read(authStateProvider).valueOrNull;
        if (user != null) {
          await sessionService.completeSession(widget.sessionId, user.uid);
        }
        await ref.read(lockServiceProvider).disableLock();

        if (mounted) {
          _showSuccessDialog();
        }
      } else {
        setState(() {
          _hasError = true;
          _enteredDigits.clear();
          _attemptCount++;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'パスコードが間違っています。残り${_maxAttempts - _attemptCount}回試行できます。',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('検証中にエラーが発生しました: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        title: const Text(
          'ロック解除成功！',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_open, color: Colors.green, size: 48),
            const SizedBox(height: 12),
            Text(
              'デジタルデトックス完了です！よく頑張りました！',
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
              backgroundColor: const Color(0xFF43A047),
            ),
            child: const Text('ホームへ',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = _attemptCount >= _maxAttempts;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D1A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => context.go('/locked/${widget.sessionId}'),
        ),
        title: const Text(
          'ロックを解除',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            const SizedBox(height: 32),

            // アイコン
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _hasError
                    ? Colors.red.withOpacity(0.15)
                    : const Color(0xFF3949AB).withOpacity(0.15),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _hasError
                      ? Colors.red.withOpacity(0.4)
                      : const Color(0xFF3949AB).withOpacity(0.4),
                  width: 2,
                ),
              ),
              child: Icon(
                _hasError ? Icons.lock_open : Icons.key_outlined,
                size: 40,
                color: _hasError ? Colors.red : const Color(0xFF7986CB),
              ),
            ),

            const SizedBox(height: 20),
            const Text(
              'パスコードを入力',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'キーホルダーから教えてもらったパスコードを入力してください',
              style: TextStyle(
                color: Colors.white.withOpacity(0.55),
                fontSize: 13,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 32),

            // ドット表示
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(6, (index) {
                final isFilled = index < _enteredDigits.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: isFilled ? 16 : 14,
                  height: isFilled ? 16 : 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hasError
                        ? Colors.red
                        : (isFilled
                            ? const Color(0xFF5C6BC0)
                            : Colors.white.withOpacity(0.2)),
                    border: Border.all(
                      color: _hasError
                          ? Colors.red
                          : (isFilled
                              ? const Color(0xFF5C6BC0)
                              : Colors.white.withOpacity(0.3)),
                    ),
                  ),
                );
              }),
            ),

            const SizedBox(height: 8),
            Text(
              '${_enteredDigits.length} / 4-6桁',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.3), fontSize: 12),
            ),

            const Spacer(),

            // テンキー
            if (isLocked)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '試行回数の上限に達しました。\nしばらく時間をおいてから再試行してください。',
                  style: TextStyle(color: Colors.red),
                  textAlign: TextAlign.center,
                ),
              )
            else ...[
              _buildNumpad(context),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: (_enteredDigits.length >= 4 && !_isVerifying)
                    ? _verifyPasscode
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3949AB),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  disabledBackgroundColor:
                      const Color(0xFF3949AB).withOpacity(0.3),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isVerifying
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          ),
                          SizedBox(width: 10),
                          Text('確認中...'),
                        ],
                      )
                    : const Text(
                        '解除する',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
              ),
            ],

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildNumpad(BuildContext context) {
    final buttons = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '⌫'],
    ];

    return Column(
      children: buttons.map((row) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: row.map((label) {
            return _buildNumpadButton(label);
          }).toList(),
        );
      }).toList(),
    );
  }

  Widget _buildNumpadButton(String label) {
    final isSpecial = label == 'C' || label == '⌫';

    return Padding(
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        width: 76,
        height: 64,
        child: ElevatedButton(
          onPressed: _isVerifying
              ? null
              : () {
                  if (label == '⌫') {
                    _removeDigit();
                  } else if (label == 'C') {
                    _clearAll();
                  } else {
                    _addDigit(label);
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: isSpecial
                ? Colors.white.withOpacity(0.08)
                : Colors.white.withOpacity(0.1),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: label == '⌫' ? 20 : 24,
              fontWeight:
                  isSpecial ? FontWeight.normal : FontWeight.w500,
              color: isSpecial
                  ? Colors.white.withOpacity(0.6)
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
