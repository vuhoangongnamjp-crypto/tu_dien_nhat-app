import 'package:material_ui/material_ui.dart';
import '../services/minami_locale_service.dart';

/// Compact, thumb-friendly language selector available throughout the app.
class MinamiLanguageSwitcher extends StatelessWidget {
  const MinamiLanguageSwitcher({super.key, this.compact = false});
  final bool compact;

  static const _options = <({Locale locale, String label, String flag})>[
    (locale: Locale('vi'), label: 'Tiếng Việt', flag: '🇻🇳'),
    (locale: Locale('ja'), label: '日本語', flag: '🇯🇵'),
    (locale: Locale('zh', 'CN'), label: '简体中文', flag: '🇨🇳'),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: MinamiLocaleService.locale,
      builder: (context, selected, _) => PopupMenuButton<Locale>(
        tooltip: 'Language / 言語 / Ngôn ngữ',
        icon: const Icon(Icons.language_rounded),
        padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
        onSelected: MinamiLocaleService.setLocale,
        itemBuilder: (context) => _options.map((option) {
          final active = selected.languageCode == option.locale.languageCode;
          return PopupMenuItem<Locale>(
            value: option.locale,
            child: Row(
              children: [
                Text(option.flag),
                const SizedBox(width: 10),
                Expanded(child: Text(option.label)),
                if (active) const Icon(Icons.check_rounded, size: 18),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
