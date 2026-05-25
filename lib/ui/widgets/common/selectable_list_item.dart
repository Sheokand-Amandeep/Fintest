import 'package:flutter/material.dart';

/// A base widget for selectable list items with common patterns.
/// Provides selection state visualization and tap/long-press handling.
class SelectableListItem extends StatelessWidget {
  final Widget child;
  final bool isSelected;
  final bool isSelectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? selectionColor;

  const SelectableListItem({
    super.key,
    required this.child,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onTap,
    this.onLongPress,
    this.selectionColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = selectionColor ?? Theme.of(context).primaryColor;

    return Container(
      decoration: BoxDecoration(
        border: Border.all(
          color: isSelected ? color : Colors.grey.withValues(alpha: 0.05),
          width: isSelected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? color : Colors.grey.withValues(alpha: 0.05),
            width: isSelected ? 2 : 1,
          ),
        ),
        color: isSelected ? color.withValues(alpha: 0.05) : null,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(16),
          child: Row(
            children: [
              if (isSelected)
                Padding(
                  padding: const EdgeInsets.only(left: 12, right: 8),
                  child: Icon(
                    Icons.check_circle,
                    color: color,
                    size: 20,
                  ),
                ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
