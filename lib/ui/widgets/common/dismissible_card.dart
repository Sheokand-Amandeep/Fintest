import 'package:material_ui/material_ui.dart';

/// A reusable dismissible card widget with common patterns for edit and toggle actions.
/// Used across category and transaction list views to reduce code duplication.
class DismissibleCard extends StatelessWidget {
  final Key? itemKey;
  final Widget child;
  final VoidCallback? onEdit;
  final VoidCallback? onToggle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;
  final Color? selectionColor;
  final String? toggleIcon;
  final Color? toggleColor;

  const DismissibleCard({
    super.key,
    required this.itemKey,
    required this.child,
    this.onEdit,
    this.onToggle,
    this.onTap,
    this.onLongPress,
    this.isSelected = false,
    this.selectionColor,
    this.toggleIcon,
    this.toggleColor,
  });

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: itemKey ?? const Key('dismissible_card'),
      direction: DismissDirection.horizontal,
      background: _buildEditBackground(context),
      secondaryBackground: _buildToggleBackground(context),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd && onEdit != null) {
          onEdit!();
          return false;
        }
        if (direction == DismissDirection.endToStart && onToggle != null) {
          onToggle!();
          return true;
        }
        return false;
      },
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected
                ? (selectionColor ?? Theme.of(context).primaryColor)
                : Colors.grey.withValues(alpha: 0.05),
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
              color: isSelected
                  ? (selectionColor ?? Theme.of(context).primaryColor)
                  : Colors.grey.withValues(alpha: 0.05),
              width: isSelected ? 2 : 1,
            ),
          ),
          color: isSelected
              ? (selectionColor ?? Theme.of(context).primaryColor).withValues(
                  alpha: 0.05,
                )
              : null,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            borderRadius: BorderRadius.circular(16),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _buildEditBackground(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.only(left: 20),
      child: const Icon(Icons.edit, color: Colors.green),
    );
  }

  Widget _buildToggleBackground(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      child: Icon(
        toggleIcon != null ? Icons.visibility : Icons.block,
        color: toggleColor ?? Colors.orange,
      ),
    );
  }
}
