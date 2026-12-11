import 'package:material_ui/material_ui.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/ui/utils/utils.dart';

/// A widget for displaying a category selection item in the transaction form.
/// Shows the category name, balance, and validation state.
class CategoryItem extends StatelessWidget {
  final CategoryModel? category;
  final bool isTo;
  final double? currentBalance;
  final double amount;
  final VoidCallback onTap;

  const CategoryItem({
    super.key,
    required this.category,
    required this.isTo,
    required this.currentBalance,
    required this.amount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    bool shouldShowRed = false;
    if (!isTo &&
        category?.type?.isMyAccount == true &&
        currentBalance != null) {
      if (amount > currentBalance! + 0.005) {
        shouldShowRed = true;
      }
    }

    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          if (category?.name != null)
            Text(
              isTo ? "To" : "From",
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            category?.name ?? (isTo ? "Select To" : "Select From"),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: category == null
                  ? colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                  : colorScheme.onSurface,
            ),
          ),
          if (category != null) ...[
            const SizedBox(height: 4),
            Text(
              CurrencyFormatter.format(currentBalance ?? 0.0),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: shouldShowRed
                    ? colorScheme.error
                    : colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
