import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ShareLinkScreen extends ConsumerWidget {
  final String sessionId;
  final String shareToken;

  const ShareLinkScreen({
    super.key,
    required this.sessionId,
    required this.shareToken,
  });

  static const String _baseKeyholderUrl = 'https://external-lock-sukofi.web.app';

  String get _shareUrl => '$_baseKeyholderUrl?token=$shareToken';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          'リンクを共有',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 16),

          // アイコン
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF43A047), Color(0xFF2E7D32)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(Icons.share_outlined, size: 40, color: Colors.white),
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'キーホルダーにリンクを送ってください',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            'キーホルダーがこのリンクにアクセスしてパスコードを設定するとロックが開始されます。\nあなたはパスコードを知ることができません。',
            style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13, height: 1.6),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),

          // リンク表示
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'キーホルダー用リンク',
                  style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11),
                ),
                const SizedBox(height: 6),
                Text(
                  _shareUrl,
                  style: const TextStyle(color: Color(0xFF7986CB), fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // コピーボタン
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _shareUrl));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('リンクをコピーしました'),
                  duration: Duration(seconds: 2),
                  backgroundColor: Color(0xFF3949AB),
                ),
              );
            },
            icon: const Icon(Icons.copy_outlined),
            label: const Text('リンクをコピー'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withOpacity(0.25)),
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 28),

          // 次のステップ説明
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
                const Icon(Icons.hourglass_empty, color: Colors.orange, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'キーホルダーがパスコードを設定するまでお待ちください。',
                    style: TextStyle(color: Colors.orange.withOpacity(0.85), fontSize: 13, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 待機画面へ
          TextButton(
            onPressed: () => context.go('/waiting/$sessionId'),
            child: const Text(
              '待機画面へ →',
              style: TextStyle(color: Color(0xFF7986CB), fontSize: 15),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
