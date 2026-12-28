import 'package:flutter/material.dart';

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
        return 1;
      case '/driving-license':
      case '/japan-life':
        return 3;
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
  late int _selectedIndex = widget.initialIndex.clamp(0, 4);

  static const _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home_rounded),
      label: 'Trang chủ',
    ),
    NavigationDestination(
      icon: Icon(Icons.school_outlined),
      selectedIcon: Icon(Icons.school_rounded),
      label: 'Học tập',
    ),
    NavigationDestination(
      icon: Icon(Icons.search_outlined),
      selectedIcon: Icon(Icons.search_rounded),
      label: 'Từ điển',
    ),
    NavigationDestination(
      icon: Icon(Icons.explore_outlined),
      selectedIcon: Icon(Icons.explore_rounded),
      label: 'Cuộc sống',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline_rounded),
      selectedIcon: Icon(Icons.person_rounded),
      label: 'Cá nhân',
    ),
  ];

  void _selectSection(int index) {
    if (index < 0 || index >= _destinations.length) return;
    setState(() => _selectedIndex = index);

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
      child: NavigationBar(
        height: 66,
        selectedIndex: _selectedIndex,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        backgroundColor: const Color(0xFFFAF8F6),
        indicatorColor: const Color(0xFFF1DFE0),
        onDestinationSelected: _selectSection,
        destinations: _destinations,
      ),
    );
  }
}
