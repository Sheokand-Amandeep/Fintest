import 'package:material_ui/material_ui.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/ui/screens/category/category_form.dart';
import 'package:fintracker/ui/screens/category/category_detail.dart';
import 'package:fintracker/ui/utils/category_balance_scope.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/utils/utils.dart';

class CategoryListView extends StatefulWidget {
  final List<CategoryModel> categories;
  final Map<int, double>? balances;
  final SettingsController settingsController;
  final VoidCallback onRefresh;
  final bool isPnlView;
  final bool hideZeroBalance;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final CategoryBalanceScope? detailBalanceScope;
  final Set<int>? selectedIds;
  final Function(int)? onSelectionChanged;

  const CategoryListView({
    super.key,
    required this.categories,
    this.balances,
    required this.settingsController,
    required this.onRefresh,
    this.isPnlView = false,
    this.hideZeroBalance = false,
    this.shrinkWrap = false,
    this.physics,
    this.detailBalanceScope,
    this.selectedIds,
    this.onSelectionChanged,
  });

  @override
  State<CategoryListView> createState() => _CategoryListViewState();
}

class _CategoryListViewState extends State<CategoryListView> {
  final CategoryController controller = CategoryController();

  void showDeleteDialog(CategoryModel category) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Category"),
          content: const Text("Are you sure? This cannot be undone."),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                await controller.deleteCategory(category.id!);
                if (!context.mounted) return;
                Navigator.pop(context);
                widget.onRefresh();
              },
              child: const Text("Delete"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: EdgeInsets.zero,
      shrinkWrap: widget.shrinkWrap,
      physics: widget.physics,
      itemCount: widget.categories.length,
      itemBuilder: (context, index) {
        final category = widget.categories[index];
        final balance = widget.balances?[category.id] ?? 0.0;

        if (widget.hideZeroBalance && balance.abs() < 0.005) {
          return const SizedBox.shrink();
        }

        final isSelected = widget.selectedIds?.contains(category.id) ?? false;

        return Dismissible(
          key: ValueKey(category.id),
          direction: DismissDirection.horizontal,
          background: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 20),
            child: const Icon(Icons.edit, color: Colors.green),
          ),
          secondaryBackground: Container(
            margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: Icon(
              category.isActive == false ? Icons.visibility : Icons.block,
              color: Colors.orange,
            ),
          ),
          confirmDismiss: (direction) async {
            if (direction == DismissDirection.startToEnd) {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CategoryForm(category: category),
                ),
              );
              if (result != null) widget.onRefresh();
              return false;
            }
            if (direction == DismissDirection.endToStart) {
              category.isActive = !(category.isActive ?? true);
              await controller.updateCategory(category);
              widget.onRefresh();
              return true;
            }
            return false;
          },
          child: _CategoryCard(
            category: category,
            balance: balance,
            isPnlView: widget.isPnlView,
            isSelected: isSelected,
            onTap: () async {
              if (widget.selectedIds != null &&
                  widget.selectedIds!.isNotEmpty) {
                widget.onSelectionChanged?.call(category.id!);
              } else {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CategoryDetail(
                      category: category,
                      settingsController: widget.settingsController,
                      balanceScope: widget.detailBalanceScope,
                    ),
                  ),
                );
                widget.onRefresh();
              }
            },
            onLongPress: () => widget.onSelectionChanged?.call(category.id!),
          ),
        );
      },
    );
  }
}

// Merged from category_card.dart (Made private as it's only used here)
class _CategoryCard extends StatelessWidget {
  final CategoryModel category;
  final double balance;
  final bool isPnlView;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isSelected;

  const _CategoryCard({
    required this.category,
    required this.balance,
    required this.isPnlView,
    required this.onTap,
    this.onLongPress,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    Color color = AppStyles.getTypeColor(category.type?.behaviour);

    if (category.type?.behaviour == TypeBehaviour.general) {
      color = balance >= 0 ? AppColors.green : AppColors.red;
    }

    final shadows = color == AppColors.green
        ? AppStyles.greenShadow
        : color == AppColors.red
        ? AppStyles.redShadow
        : AppStyles.greyShadow;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0.25),
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(boxShadow: shadows),
          child: Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isSelected
                    ? Theme.of(context).primaryColor
                    : Colors.grey.withValues(alpha: 0.05),
                width: isSelected ? 2 : 1,
              ),
            ),
            color: isSelected
                ? Theme.of(context).primaryColor.withValues(alpha: 0.05)
                : null,
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    if (isSelected)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Icon(
                          Icons.check_circle,
                          color: Theme.of(context).primaryColor,
                          size: 20,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        category.name ?? "",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          CurrencyFormatter.format(balance),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: color,
                              ),
                        ),
                        if (category.isActive == false)
                          const Icon(
                            Icons.visibility_off_outlined,
                            color: Colors.orange,
                            size: 14,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
