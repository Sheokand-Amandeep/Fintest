import 'package:flutter/material.dart';
import 'package:fintracker/section_reports/logic/pdf_report_service.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_list_view.dart';
import 'package:fintracker/section_settings/category/category_form.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/shared/utils/dialogs.dart';
import 'package:fintracker/shared/widgets/entity_detail_layout.dart';
import 'package:fintracker/shared/widgets/bulk_selection_actions.dart';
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

class _TypeDetailState extends State<TypeDetail>
    with MultiSelectMixin<CategoryModel> {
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
    // Compute type balance in-memory from already-fetched per-category balances
    final typeBalance = balances.values.fold<double>(0.0, (sum, b) => sum + b);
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
    showBulkOperationDialog(
      context: context,
      title: "Delete Categories",
      message: "Are you sure you want to delete ${ids.length} categories?",
      confirmLabel: "Delete",
      destructive: true,
      onConfirm: (dialogContext) async {
        int deleted = 0;
        int failed = 0;
        final hasCascade = widget.authController.can(
          AppPermission.dbCategoryDeleteWithTransactions,
        );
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

        if (failed > 0 && mounted) {
          showInfoDialog(
            context: context,
            title: "Bulk Delete Result",
            message:
                "Successfully deleted $deleted categories.\nFailed to delete $failed categories because they have transactions and you don't have cascade delete permission.",
          );
        }
      },
    );
  }

  void _showBulkToggleActiveDialog(List<int> ids, bool targetState) {
    showBulkOperationDialog(
      context: context,
      title: targetState ? "Show Categories" : "Hide Categories",
      message:
          "Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} categories?",
      confirmLabel: targetState ? "Show" : "Hide",
      onConfirm: (dialogContext) async {
        await categoryController.toggleActive(ids, targetState);
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext);
        clearSelection();
        _dataFutureNotifier.value = _fetchCategoriesAndBalances();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Future<Map<String, dynamic>>>(
      valueListenable: _dataFutureNotifier,
      builder: (context, future, _) {
        return FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.hasError) {
              return Scaffold(
                body: Center(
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
                ),
              );
            }

            final data = snapshot.data ?? {};
            final categories =
                (data['categories'] as List<CategoryModel>?) ?? [];
            final balances = (data['balances'] as Map<int, double>?) ?? {};
            final typeBalance = (data['typeBalance'] as double?) ?? 0.0;

            return Scaffold(
              floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
              floatingActionButton: FloatingActionButton(
                heroTag: 'type_report_fab',
                mini: true,
                onPressed: () async {
                  try {
                    await PdfReportService.generateTypeReport(
                      type: widget.type,
                      categories: categories,
                      balances: balances,
                      typeBalance: typeBalance,
                    );
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to generate report: $e')),
                      );
                    }
                  }
                },
                child: const Icon(Icons.picture_as_pdf_rounded),
              ),
              body: EntityDetailLayout(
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
                  if (widget.authController.can(
                    AppPermission.dbCategoryActivateAllForType,
                  ))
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
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text("Cancel"),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: const Text("Activate"),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await categoryController.activateAllCategoriesForType(
                            widget.type.id!,
                          );
                          _dataFutureNotifier.value =
                              _fetchCategoriesAndBalances();
                        }
                      },
                    ),
                  if (widget.authController.can(
                    AppPermission.dbCategoryInsert,
                  )) ...[
                    const SizedBox(width: 8),
                    _buildActionButton(
                      context,
                      icon: Icons.add_rounded,
                      color: Colors.green,
                      tooltip: "Add Category",
                      onTap: () async {
                        final result = await Navigator.push<CategoryModel>(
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
                              _dataFutureNotifier.value =
                                  _fetchCategoriesAndBalances();
                            },
                            selectedIds: selectedIds.cast<int>().toSet(),
                            onSelectionChanged: _onSelectionChanged,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                          ),
                        ),
                      ),
              ),
            );
          },
        );
      },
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
    final canToggle = widget.authController.can(
      AppPermission.dbCategoryToggleActive,
    );
    return BulkSelectionActions.buildInlineBar(
      context,
      selectedCount: selectedIds.length,
      onHide: canToggle
          ? () => _showBulkToggleActiveDialog(
              selectedIds.cast<int>().toList(),
              false,
            )
          : null,
      onShow: canToggle
          ? () => _showBulkToggleActiveDialog(
              selectedIds.cast<int>().toList(),
              true,
            )
          : null,
      onDelete: widget.authController.can(AppPermission.dbCategoryDelete)
          ? () => _showBulkDeleteDialog(selectedIds.cast<int>().toList())
          : null,
      onClose: () => setState(clearSelection),
    );
  }
}
