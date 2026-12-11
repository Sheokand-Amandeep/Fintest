import 'package:material_ui/material_ui.dart';

class BulkSelectionActions {
  static PreferredSizeWidget buildAppBar({
    required int selectedCount,
    VoidCallback? onHide,
    VoidCallback? onShow,
    VoidCallback? onDelete,
    required VoidCallback onClose,
  }) {
    return AppBar(
      title: Text('$selectedCount selected'),
      actions: [
        ..._visibilityActions(onHide: onHide, onShow: onShow),
        if (onDelete != null)
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Delete',
            onPressed: onDelete,
          ),
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close',
          onPressed: onClose,
        ),
      ],
    );
  }

  static Widget buildInlineBar(
    BuildContext context, {
    required int selectedCount,
    VoidCallback? onHide,
    VoidCallback? onShow,
    VoidCallback? onDelete,
    required VoidCallback onClose,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Text(
            '$selectedCount SELECTED',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: colorScheme.primary,
              letterSpacing: 1,
            ),
          ),
          const Spacer(),
          ..._visibilityActions(
            onHide: onHide,
            onShow: onShow,
            visualDensity: VisualDensity.compact,
          ),
          if (onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: 'Delete',
              onPressed: onDelete,
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Close',
            onPressed: onClose,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  static List<Widget> _visibilityActions({
    VoidCallback? onHide,
    VoidCallback? onShow,
    VisualDensity? visualDensity,
  }) {
    return [
      if (onHide != null)
        IconButton(
          icon: const Icon(Icons.visibility_off_outlined),
          tooltip: 'Hide',
          onPressed: onHide,
          visualDensity: visualDensity,
        ),
      if (onShow != null)
        IconButton(
          icon: const Icon(Icons.visibility_outlined),
          tooltip: 'Show',
          onPressed: onShow,
          visualDensity: visualDensity,
        ),
    ];
  }
}
