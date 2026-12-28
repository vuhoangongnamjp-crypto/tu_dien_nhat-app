import 'package:flutter/material.dart';

/// Persistent MINAMI section shortcuts for learning screens opened above the
/// home shell. Works in Facebook's in-app browser where browser-back controls
/// may be hidden or difficult to reach.
class MinamiSectionNavigation extends StatelessWidget {
  const MinamiSectionNavigation({super.key});

  static const _items = <({IconData icon, String label})>[
    (icon: Icons.home_rounded, label: 'Trang chủ'),
    (icon: Icons.school_rounded, label: 'Học tập'),
    (icon: Icons.search_rounded, label: 'Từ điển'),
    (icon: Icons.explore_rounded, label: 'Cuộc sống'),
    (icon: Icons.person_rounded, label: 'Cá nhân'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Material(
        color: const Color(0xFFFAF8F6),
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
          child: Row(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).pushNamedAndRemoveUntil(
                    '/?tab=$index',
                    (route) => false,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(item.icon, size: 21, color: const Color(0xFF963D43)),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
