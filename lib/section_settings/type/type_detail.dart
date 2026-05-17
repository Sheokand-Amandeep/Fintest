import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_list_view.dart';
import 'package:fintracker/section_settings/category/category_form.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/shared/widgets/entity_detail_layout.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class TypeDetail extends StatefulWidget {
  final TypeModel type;
  final SettingsController settingsController;
  final AuthController authController;

  const TypeDetail({
    super.key,
    required this.type,
    required this.settingsController,
    required this.authController,
  });

  @override
  State<TypeDetail> createState() => _TypeDetailState();
}

class _TypeDetailState extends State<TypeDetail> with MultiSelectMixin<CategoryModel> {
  final CategoryController categoryController = CategoryController();
  late final ValueNotifier<Future<Map<String, dynamic>>> _dataFutureNotifier;

  @override
  void initState() {
    super.initState();
    initMultiSelect();
    _dataFutureNotifier = ValueNotifier(_fetchCategoriesAndBalances());
  }

  Future<Map<String, dynamic>> _fetchCategoriesAndBalances() async {
    final categories = await categoryController.getCategories(
      typeIds: [widget.type.id!],
      getActiveOnly: !widget.settingsController.showHiddenItems,
    );
    final balances = await categoryController.getBalancesForCategories(
      categories.map((c) => c.id!).toList(),
    );
    final typeBalance = await categoryController.getBalanceByType(
      widget.type.id!,
    );
    return {
      'categories': categories,
      'balances': balances,
      'typeBalance': typeBalance,
    };
  }

  void _onSelectionChanged(int id) {
    setState(() {
      toggleSelection(id);
    });
  }

  void _showBulkDeleteDialog(List<int> ids) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Delete Categories"),
        content: Text("Are you sure you want to delete ${ids.length} categories?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              int deleted = 0;
              int failed = 0;
              final hasCascade = widget.authController.can(AppPermission.dbCategoryDeleteWithTransactions);
              for (var id in ids) {
                final canDelete = await categoryController.canDeleteCategory(id);
                if (canDelete) {
                  await categoryController.deleteCategory(id);
                  deleted++;
                } else if (hasCascade) {
                  await categoryController.deleteCategoryWithTransactions(id);
                  deleted++;
                } else {
                  failed++;
                }
              }
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              clearSelection();
              _dataFutureNotifier.value = _fetchCategoriesAndBalances();

              if (failed > 0) {
                if (!mounted) return;
                showDialog(
                  context: context,
                  builder: (innerContext) => AlertDialog(
                    title: const Text("Bulk Delete Result"),
                    content: Text("Successfully deleted $deleted categories.\nFailed to delete $failed categories because they have transactions and you don't have cascade delete permission."),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(innerContext),
                        child: const Text("OK"),
                      ),
                    ],
                  ),
                );
              }
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  void _showBulkToggleActiveDialog(List<int> ids, bool targetState) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(targetState ? "Show Categories" : "Hide Categories"),
        content: Text("Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} categories?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await categoryController.toggleActive(ids, targetState);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              clearSelection();
              _dataFutureNotifier.value = _fetchCategoriesAndBalances();
            },
            child: Text(targetState ? "Show" : "Hide"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ValueListenableBuilder<Future<Map<String, dynamic>>>(
        valueListenable: _dataFutureNotifier,
        builder: (context, future, _) {
          return FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "Failed to load data",
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          snapshot.error.toString(),
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => setState(() {}),
                          child: const Text("Retry"),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final data = snapshot.data ?? {};
              final categories =
                  (data['categories'] as List<CategoryModel>?) ?? [];
              final balances = (data['balances'] as Map<int, double>?) ?? {};
              final typeBalance = (data['typeBalance'] as double?) ?? 0.0;

              return EntityDetailLayout(
                title: widget.type.name ?? "N/A",
                stats: [
                  QuickStatData(
                    icon: Icons.psychology_outlined,
                    label: "Behaviour",
                    value: widget.type.behaviour?.name.toUpperCase() ?? "N/A",
                  ),
                  if (widget.authController.can(AppPermission.getTypeBalance))
                    QuickStatData(
                      icon: Icons.account_balance_rounded,
                      label: "Balance of Type",
                      value: CurrencyFormatter.format(typeBalance),
                    ),
                ],
                listTitle: "Associated Categories",
                listHeader: isSelectionActive ? _buildSelectionBar() : null,
                actionButtons: [
                  if (widget.authController.can(AppPermission.dbCategoryActivateAllForType))
                    _buildActionButton(
                      context,
                      icon: Icons.playlist_add_check_rounded,
                      color: Colors.blue,
                      tooltip: "Activate All Categories",
                      onTap: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text("Bulk Activate"),
                            content: const Text(
                              "Activate all categories for this type?",
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(
                                  context,
                                  false,
                                ),
                                child: const Text("Cancel"),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(
                                  context,
                                  true,
                                ),
                                child: const Text("Activate"),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await categoryController
                              .activateAllCategoriesForType(
                                widget.type.id!,
                              );
                          _dataFutureNotifier.value =
                              _fetchCategoriesAndBalances();
                        }
                      },
                    ),
                  if (widget.authController.can(AppPermission.dbCategoryInsert)) ...[
                    const SizedBox(width: 8),
                    _buildActionButton(
                      context,
                      icon: Icons.add_rounded,
                      color: Colors.green,
                      tooltip: "Add Category",
                      onTap: () async {
                        final result =
                            await Navigator.push<CategoryModel>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => CategoryForm(
                                  initialType: widget.type,
                                authController: widget.authController,
                                ),
                              ),
                            );
                        if (result != null && mounted) {
                          _dataFutureNotifier.value =
                              _fetchCategoriesAndBalances();
                        }
                      },
                    ),
                  ],
                ],
                sliverList: categories.isEmpty
                  ? const SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Text("No categories found for this type"),
                        ),
                      ),
                    )
                  : SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        child: CategoryListView(
                          categories: categories,
                          balances: balances,
                          settingsController: widget.settingsController,
                          authController: widget.authController,
                           onRefresh: () {
                             clearSelection();
                             _dataFutureNotifier.value = _fetchCategoriesAndBalances();
                           },
                           selectedIds: selectedIds.cast<int>().toSet(),
                           onSelectionChanged: _onSelectionChanged,
                           shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                        ),
                      ),
                    ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _dataFutureNotifier.dispose();
    super.dispose();
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
      ),
    );
  }

  Widget _buildSelectionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Text(
            "${selectedIds.length} SELECTED",
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w900,
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 1,
            ),
          ),
          const Spacer(),
          if (widget.authController.can(AppPermission.dbCategoryToggleActive)) ...[
             IconButton(
              icon: const Icon(Icons.visibility_off_outlined),
              tooltip: "Hide",
              onPressed: () => _showBulkToggleActiveDialog(selectedIds.cast<int>().toList(), false),
              visualDensity: VisualDensity.compact,
            ),
             IconButton(
              icon: const Icon(Icons.visibility_outlined),
              tooltip: "Show",
              onPressed: () => _showBulkToggleActiveDialog(selectedIds.cast<int>().toList(), true),
              visualDensity: VisualDensity.compact,
            ),
          ],
          if (widget.authController.can(AppPermission.dbCategoryDelete))
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: "Delete",
              onPressed: () => _showBulkDeleteDialog(selectedIds.cast<int>().toList()),
              visualDensity: VisualDensity.compact,
            ),
          IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: "Close",
            onPressed: () => setState(clearSelection),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

