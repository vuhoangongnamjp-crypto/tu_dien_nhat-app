import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/affiliate_links.dart';
import 'minami_logo_mark.dart';

/// Card for an A8.net affiliate program.
///
/// Always shows the PR disclosure badge (「PR・広告」/ "Liên kết quảng
/// cáo"), the MINAMI logo for brand consistency, and loads the program's
/// 1x1 tracking pixel. Tapping opens the affiliate link in the external
/// browser/app, which also works from the Facebook in-app browser.
class AffiliateCard extends StatelessWidget {
  const AffiliateCard({
    super.key,
    required this.program,
    required this.icon,
    this.accentColor = const Color(0xFF963D43),
    this.onOpen,
  });

  final AffiliateProgram program;
  final IconData icon;
  final Color accentColor;

  /// Test seam: replaces the real external launch when provided.
  final Future<void> Function(Uri uri)? onOpen;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.parse(program.url);
    if (onOpen != null) {
      await onOpen!(uri);
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Không mở được liên kết. Bạn thử lại sau nhé.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE7E2DE)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const MinamiLogoMark(size: 26),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFF3D5B5)),
                    ),
                    child: const Text(
                      'PR・広告 · Liên kết quảng cáo',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF9A3412),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Spacer(),
                Icon(icon, color: accentColor, size: 24),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              program.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              program.description,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Color(0xFF4B5563),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _open(context),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(program.ctaLabel),
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'MINAMI có thể nhận hoa hồng nếu bạn đăng ký qua liên kết này, không làm tăng chi phí của bạn. Giá và điều kiện do nhà cung cấp quyết định.',
              style: TextStyle(
                  fontSize: 11, height: 1.45, color: Color(0xFF77716E)),
            ),
            // A8 impression pixel (1x1). Invisible; failures are ignored so
            // the card never breaks when the pixel host is unreachable.
            Image.network(
              program.pixelUrl,
              width: 1,
              height: 1,
              fit: BoxFit.fill,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox(width: 1, height: 1),
            ),
          ],
        ),
      ),
    );
  }
}
