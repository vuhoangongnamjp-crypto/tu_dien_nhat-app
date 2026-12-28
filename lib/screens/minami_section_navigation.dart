import 'package:flutter/material.dart';

/// Shared selected section so the app shell and the persistent bar stay in sync.
final ValueNotifier<int> minamiSelectedSection = ValueNotifier<int>(0);

/// App-wide section navigation rendered outside the route Navigator. Keeping
/// it here means every feature page and every deep link retains navigation,
/// including links opened inside Facebook, Instagram and other in-app browsers.
class MinamiSectionNavigation extends StatefulWidget {
  const MinamiSectionNavigation({
    super.key,
    required this.navigatorKey,
    this.initialIndex = 0,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final int initialIndex;

  static int initialIndexForUri(Uri uri) {
    final path = uri.path == '/'
        ? '/'
        : uri.path.replaceFirst(RegExp(r'/+
    if (path == '/' && requestedTab != null) {
      return requestedTab.clamp(0, 4);
    }

    switch (path) {
      case '/dictionary':
      case '/dictionary-ja':
      case '/dictionary-zh':
        return 2;
      case '/chinese-lessons':
      case '/chinese-reader':
      case '/bjt':
      case '/bjt-lessons':
      case '/studio-3d':
        return 1;
      case '/driving-license':
      case '/japan-life':
        return 3;
      case '/interpreter':
      case '/voice-translate':
        return 2;
      case '/social':
      case '/register':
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

  static const _items = <({IconData icon, IconData selectedIcon, String label})>[
    (icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Trang chủ'),
    (icon: Icons.school_outlined, selectedIcon: Icons.school_rounded, label: 'Học tập'),
    (icon: Icons.search_outlined, selectedIcon: Icons.search_rounded, label: 'Từ điển'),
    (icon: Icons.explore_outlined, selectedIcon: Icons.explore_rounded, label: 'Cuộc sống'),
    (icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded, label: 'Cá nhân'),
  ];

  void _selectSection(int index) {
    if (index < 0 || index >= _items.length) return;
    minamiSelectedSection.value = index;

    // Replace the feature/deep-link stack with the requested home section.
    // This avoids stale Facebook in-app-browser history trapping the learner
    // inside a standalone feature route.
    widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/?tab=$index',
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Material(
        color: const Color(0xFFFAF8F6),
        elevation: 8,
        child: SizedBox(
          height: 64,
          child: ValueListenableBuilder<int>(
            valueListenable: minamiSelectedSection,
            builder: (context, selectedIndex, _) {
              return Row(
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final selected = selectedIndex == index;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: item.label,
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
                                item.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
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
              );
            },
          ),
        ),
      ),
    );
  }
}
), '');
    final requestedTab = int.tryParse(uri.queryParameters['tab'] ?? '');
    if (uri.path == '/' && requestedTab != null) {
      return requestedTab.clamp(0, 4);
    }

    switch (uri.path) {
      case '/dictionary':
      case '/dictionary-ja':
      case '/dictionary-zh':
        return 2;
      case '/chinese-lessons':
      case '/chinese-reader':
      case '/bjt':
      case '/bjt-lessons':
      case '/studio-3d':
        return 1;
      case '/driving-license':
      case '/japan-life':
        return 3;
      case '/interpreter':
      case '/voice-translate':
        return 2;
      case '/social':
      case '/register':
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

  static const _items = <({IconData icon, IconData selectedIcon, String label})>[
    (icon: Icons.home_outlined, selectedIcon: Icons.home_rounded, label: 'Trang chủ'),
    (icon: Icons.school_outlined, selectedIcon: Icons.school_rounded, label: 'Học tập'),
    (icon: Icons.search_outlined, selectedIcon: Icons.search_rounded, label: 'Từ điển'),
    (icon: Icons.explore_outlined, selectedIcon: Icons.explore_rounded, label: 'Cuộc sống'),
    (icon: Icons.person_outline_rounded, selectedIcon: Icons.person_rounded, label: 'Cá nhân'),
  ];

  void _selectSection(int index) {
    if (index < 0 || index >= _items.length) return;
    minamiSelectedSection.value = index;

    // Replace the feature/deep-link stack with the requested home section.
    // This avoids stale Facebook in-app-browser history trapping the learner
    // inside a standalone feature route.
    widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/?tab=$index',
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Material(
        color: const Color(0xFFFAF8F6),
        elevation: 8,
        child: SizedBox(
          height: 64,
          child: ValueListenableBuilder<int>(
            valueListenable: minamiSelectedSection,
            builder: (context, selectedIndex, _) {
              return Row(
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final selected = selectedIndex == index;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: item.label,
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
                                item.label,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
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
              );
            },
          ),
        ),
      ),
    );
  }
}
