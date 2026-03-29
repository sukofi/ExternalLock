import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../services/session_service.dart';

class ShareLinkScreen extends ConsumerWidget {
  final String sessionId;
  final String shareToken;

  const ShareLinkScreen({
    super.key,
    required this.sessionId,
    required this.shareToken,
  });

  // TODO: 実際のデプロイURLに変更してください
  static const String _baseKeyholderUrl =
      'https://your-project-id.web.app/keyholder';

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
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 20),

            // アイコン
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF43A047), Color(0xFF2E7D32)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF43A047).withOpacity(0.4),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.share_outlined,
                size: 46,
                color: Colors.white,
              ),
            ),

            const SizedBox(height: 24),
            const Text(
              'キーホルダーにリンクを送ってください',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'キーホルダー（あなたを信頼する人）がこのリンクにアクセスして、パスコードを設定するとロックが開始されます。\n\nあなたはパスコードを知ることができません。',
              style: TextStyle(
                color: Colors.white.withOpacity(0.65),
                fontSize: 14,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 32),

            // リンク表示
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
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
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.5), fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _shareUrl,
                    style: const TextStyle(
                      color: Color(0xFF7986CB),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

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
                side: BorderSide(color: Colors.white.withOpacity(0.2)),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // シェアボタン
            ElevatedButton.icon(
              onPressed: () {
                Share.share(
                  'ExternalLockのキーホルダーとして、私のロックを管理してください。\n\nリンク: $_shareUrl\n\nこのリンクを開いてパスコードを設定してください。',
                  subject: 'ExternalLock - キーホルダーリクエスト',
                );
              },
              icon: const Icon(Icons.share),
              label: const Text('共有する'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF3949AB),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const Spacer(),

            // 次のステップ
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_empty,
                      color: Colors.orange, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'キーホルダーがパスコードを設定するまでお待ちください。設定が完了すると通知が届きます。',
                      style: TextStyle(
                        color: Colors.orange.withOpacity(0.9),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 待機画面へ
            TextButton(
              onPressed: () => context.go('/waiting/$sessionId'),
              child: const Text(
                '待機画面へ →',
                style: TextStyle(color: Color(0xFF7986CB)),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
