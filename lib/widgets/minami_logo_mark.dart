import 'package:material_ui/material_ui.dart';

/// Small MINAMI brand mark (red Daruma logo) for section headers.
///
/// Used next to AppBar titles so every section carries the same brand
/// identity without cluttering the screen. Falls back to a simple red
/// "M" badge if the asset cannot be loaded.
class MinamiLogoMark extends StatelessWidget {
  const MinamiLogoMark({super.key, this.size = 34});

  final double size;

  static const String assetPath = 'assets/images/nhatnguminami_logo.webp';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo Nhật Ngữ MINAMI',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            color: const Color(0xFF963D43),
            alignment: Alignment.center,
            child: Text(
              'M',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: size * 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// AppBar title with the MINAMI logo mark on the left.
class MinamiAppBarTitle extends StatelessWidget {
  const MinamiAppBarTitle(this.title, {super.key, this.style});

  final String title;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const MinamiLogoMark(),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            title,
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
