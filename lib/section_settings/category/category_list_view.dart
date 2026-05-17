import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_card.dart';
import 'package:fintracker/section_settings/category/category_form.dart';
import 'package:fintracker/section_settings/category/category_detail.dart';
import 'package:fintracker/section_settings/category/category_balance_scope.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

class CategoryListView extends StatefulWidget {
  final List<CategoryModel> categories;
  final Map<int, double>? balances;
  final SettingsController settingsController;
  final AuthController authController;
  final VoidCallback onRefresh;
  final bool isPnlView;
  final bool hideZeroBalance;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final CategoryBalanceScope? detailBalanceScope;
  final Set<int>? selectedIds;
  final Function(int)? onSelectionChanged;
  final Function(List<int>)? onDeleteSelected;

  const CategoryListView({
    super.key,
    required this.categories,
    this.balances,
    required this.settingsController,
    required this.authController,
    required this.onRefresh,
    this.isPnlView = false,
    this.hideZeroBalance = false,
    this.shrinkWrap = false,
    this.physics,
    this.detailBalanceScope,
    this.selectedIds,
    this.onSelectionChanged,
    this.onDeleteSelected,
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

        final canEdit = widget.authController.can(AppPermission.dbCategoryUpdate);
        final canToggleActive =
            widget.authController.can(AppPermission.dbCategoryToggleActive);
        final canMultiSelect =
            widget.authController.can(AppPermission.dbCategoryToggleActive);
        final isSelected = widget.selectedIds?.contains(category.id) ?? false;

        return Dismissible(
          key: ValueKey(category.id),
          direction: (canEdit && canToggleActive)
              ? DismissDirection.horizontal
              : canEdit
                  ? DismissDirection.startToEnd
                  : canToggleActive
                      ? DismissDirection.endToStart
                      : DismissDirection.none,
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
                  builder: (_) => CategoryForm(
                    category: category,
                    authController: widget.authController,
                  ),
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
          child: CategoryCard(
            category: category,
            balance: balance,
            authController: widget.authController,
            isPnlView: widget.isPnlView,
            isSelected: isSelected,
            onTap: () async {
              if (widget.selectedIds != null && widget.selectedIds!.isNotEmpty) {
                widget.onSelectionChanged?.call(category.id!);
              } else {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CategoryDetail(
                      category: category,
                      settingsController: widget.settingsController,
                      authController: widget.authController,
                      balanceScope: widget.detailBalanceScope,
                    ),
                  ),
                );
                widget.onRefresh();
              }
            },
            onLongPress: canMultiSelect
                ? () {
                    widget.onSelectionChanged?.call(category.id!);
                  }
                : canEdit || canToggleActive
                    ? () => showDeleteDialog(category)
                    : null,
          ),
        );
      },
    );
  }
}

