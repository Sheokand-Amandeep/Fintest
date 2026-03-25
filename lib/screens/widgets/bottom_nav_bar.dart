import 'package:flutter/material.dart';

class BottomNavBar extends StatelessWidget {
  final String activeTab;
  final List<Map<String, dynamic>> tabs;
  final Function(int) onTap;
  final Function(int, int) onReorder;

  const BottomNavBar({
    super.key,
    required this.activeTab,
    required this.tabs,
    required this.onTap,
    required this.onReorder,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      height: 75,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            offset: const Offset(0, -5),
            blurRadius: 10,
          ),
        ],
      ),
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        onReorder: onReorder,
        itemCount: tabs.length,
        proxyDecorator: (widget, index, animation) {
          return Material(color: Colors.transparent, child: widget);
        },
        itemBuilder: (context, index) {
          final tab = tabs[index];
          final isActive = activeTab == tab['label'];

          return GestureDetector(
            key: ValueKey(tab['label']),
            onTap: () => onTap(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 120,
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: isActive
                    ? colorScheme.primary.withValues(alpha: 0.1)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    tab['icon'],
                    size: 24,
                    color: isActive ? colorScheme.primary : Colors.grey[400],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tab['label'],
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                      color: isActive ? colorScheme.primary : Colors.grey[400],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
