import 'package:material_ui/material_ui.dart';
import '../l10n/app_localizations.dart';

/// Shared selected section so the app shell and the persistent bar stay in sync.
final ValueNotifier<int> minamiSelectedSection = ValueNotifier<int>(0);

/// Full-screen experiences (the roleplay game) hide the bottom bar.
final ValueNotifier<bool> minamiHideSectionNavigation =
    ValueNotifier<bool>(false);

/// App-wide navigation remains visible above every feature route and SNS deep link.
class MinamiSectionNavigation extends StatefulWidget {
  const MinamiSectionNavigation({
    super.key,
    required this.navigatorKey,
    this.initialIndex = 0,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final int initialIndex;

  /// Shareable, descriptive section URLs. The legacy `/?tab=<index>` form
  /// keeps working in [initialIndexForUri] and in the route generator.
  static const List<String> sectionRoutes = <String>[
    // Not '/': MaterialApp.home would shadow onGenerateRoute and keep
    // the section the app happened to start on.
    '/trang-chu',
    '/hoc-tap',
    '/tu-dien',
    '/cuoc-song',
    '/ca-nhan',
  ];

  static String routeForIndex(int index) =>
      sectionRoutes[index.clamp(0, sectionRoutes.length - 1)];

  static int initialIndexForUri(Uri uri) {
    var path = uri.path;
    while (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }

    final requestedTab = int.tryParse(uri.queryParameters['tab'] ?? '');
    if (path == '/' && requestedTab != null) {
      return requestedTab.clamp(0, 4);
    }

    if (path.startsWith('/profile/')) return 4;
    final sectionIndex = sectionRoutes.indexOf(path);
    if (sectionIndex > 0) return sectionIndex;
    switch (path) {
      case '/dictionary':
      case '/dictionary-home':
      case '/dictionary-ja':
      case '/dictionary-zh':
      case '/interpreter':
      case '/voice-translate':
        return 2;
      case '/chinese-lessons':
      case '/chinese-reader':
      case '/bjt':
      case '/bjt-lessons':
      case '/luyen-thi-bjt':
      case '/dokkai':
      case '/3d-studio':
      case '/studio-3d':
        return 1;
      case '/driving-license':
      case '/japan-life':
        return 3;
      case '/social':
      case '/register':
      case '/profile':
        return 4;
      default:
        return 0;
    }
  }

  @override
  State<MinamiSectionNavigation> createState() =>
      _MinamiSectionNavigationState();
}

class _MinamiSectionNavigationState extends State<MinamiSectionNavigation> {
  @override
  void initState() {
    super.initState();
    minamiSelectedSection.value = widget.initialIndex.clamp(0, 4);
  }

  @override
  void didUpdateWidget(covariant MinamiSectionNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIndex != widget.initialIndex) {
      minamiSelectedSection.value = widget.initialIndex.clamp(0, 4);
    }
  }

  static const _items = <({
    IconData icon,
    IconData selectedIcon,
  })>[
    (icon: Icons.home_outlined, selectedIcon: Icons.home_rounded),
    (icon: Icons.school_outlined, selectedIcon: Icons.school_rounded),
    (icon: Icons.search_outlined, selectedIcon: Icons.search_rounded),
    (icon: Icons.explore_outlined, selectedIcon: Icons.explore_rounded),
    (icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded),
  ];

  void _selectSection(int index) {
    if (index < 0 || index >= _items.length) return;
    minamiSelectedSection.value = index;

    // Replace the feature/deep-link stack with the selected home section.
    widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      MinamiSectionNavigation.routeForIndex(index),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: minamiHideSectionNavigation,
      builder: (context, hidden, child) =>
          hidden ? const SizedBox.shrink() : child!,
      child: SafeArea(
        top: false,
        child: Material(
          color: const Color(0xFFFAF8F6),
          elevation: 8,
          child: SizedBox(
            height: 68,
            child: ValueListenableBuilder<int>(
              valueListenable: minamiSelectedSection,
              builder: (context, selectedIndex, _) {
                final l10n = AppLocalizations.of(context)!;
                final labels = [l10n.navHome, l10n.navLearning, l10n.navDictionary, l10n.navLife, l10n.navPersonal];
                return Row(
                  children: [
                    ...List.generate(_items.length, (index) {
                    final item = _items[index];
                    final label = labels[index];
                    final selected = selectedIndex == index;
                    return Expanded(
                      child: Semantics(
                        button: true,
                        selected: selected,
                        label: label,
                        child: InkWell(
                          key: ValueKey('minami-nav-$index'),
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _selectSection(index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 2,
                              vertical: 5,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  selected ? item.selectedIcon : item.icon,
                                  size: 20,
                                  color: selected
                                      ? const Color(0xFF963D43)
                                      : const Color(0xFF77716E),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  label,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.1,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: selected
                                        ? const Color(0xFF963D43)
                                        : const Color(0xFF77716E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
