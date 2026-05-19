import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/category/category_balance_scope.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_transactions/widgets/transactions_form.dart';
import 'package:fintracker/section_transactions/widgets/category_transactions.dart';
import 'package:fintracker/section_transactions/widgets/transaction_list_view.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/shared/utils/dialogs.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_settings/type/type_detail.dart';
import 'package:fintracker/shared/widgets/entity_detail_layout.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class CategoryDetail extends StatefulWidget {
  final CategoryModel category;
  final SettingsController settingsController;
  final AuthController authController;
  final CategoryBalanceScope? balanceScope;

  const CategoryDetail({
    super.key,
    required this.category,
    required this.settingsController,
    required this.authController,
    this.balanceScope,
  });

  @override
  State<CategoryDetail> createState() => _CategoryDetailState();
}

class _CategoryDetailState extends State<CategoryDetail>
    with MultiSelectMixin<Map<String, dynamic>> {
  CategoryBalanceScope get _scope =>
      widget.balanceScope ?? const CategoryBalanceScope.allTime();

  Future<(double, List<Map<String, dynamic>>)> _fetchDetailData() async {
    final categoryId = widget.category.id;
    if (categoryId == null) return (0.0, <Map<String, dynamic>>[]);

    final canGetBalance = widget.authController.can(
      AppPermission.getCategoryBalanceById,
    );

    final results = await Future.wait([
      // Balance fetch
      canGetBalance
          ? () async {
              try {
                switch (_scope.type) {
                  case CategoryBalanceScopeType.month:
                    if (_scope.date == null) return 0.0;
                    return await CategoryController().getBalanceByMonth(
                      categoryId,
                      _scope.date!,
                    );
                  case CategoryBalanceScopeType.upToDate:
                    if (_scope.date == null) return 0.0;
                    return await CategoryController().getBalanceByDate(
                      categoryId,
                      _scope.date!,
                    );
                  case CategoryBalanceScopeType.allTime:
                    return await CategoryController().getBalanceById(
                      categoryId,
                    );
                }
              } catch (e) {
                debugPrint("Error fetching balance: $e");
                return 0.0;
              }
            }()
          : Future.value(0.0),
      // Transactions fetch
      () async {
        try {
          return await TransactionController().getTransactions(
            category: categoryId,
            getActiveOnly: !widget.settingsController.showHiddenItems,
            startDate: _scope.startDate,
            endDate: _scope.endDate,
          );
        } catch (e) {
          debugPrint("Error fetching transactions: $e");
          return <Map<String, dynamic>>[];
        }
      }(),
    ]);

    return (results[0] as double, results[1] as List<Map<String, dynamic>>);
  }

  @override
  void dispose() {
    _uiRefresh.dispose();
    super.dispose();
  }

  late final ValueNotifier<int> _uiRefresh;

  @override
  void initState() {
    super.initState();
    initMultiSelect();
    _uiRefresh = ValueNotifier<int>(0);
  }

  void _onSelectionChanged(int id) {
    setState(() {
      toggleSelection(id);
    });
  }

  void _showBulkDeleteDialog(List<int> ids) {
    showBulkOperationDialog(
      context: context,
      title: "Delete Transactions",
      message: "Are you sure you want to delete ${ids.length} transactions?",
      confirmLabel: "Delete",
      destructive: true,
      onConfirm: (dialogContext) async {
        final txController = TransactionController();
        for (var id in ids) {
          await txController.deleteTransaction(id);
        }
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext);
        clearSelection();
        _uiRefresh.value++;
      },
    );
  }

  void _showBulkToggleActiveDialog(List<int> ids, bool targetState) {
    showBulkOperationDialog(
      context: context,
      title: targetState ? "Show Transactions" : "Hide Transactions",
      message:
          "Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} transactions?",
      confirmLabel: targetState ? "Show" : "Hide",
      onConfirm: (dialogContext) async {
        final txController = TransactionController();
        await txController.toggleActive(ids, targetState);
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext);
        clearSelection();
        _uiRefresh.value++;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _uiRefresh,
      builder: (context, _, _) {
        return Scaffold(
          appBar: null,
          body: FutureBuilder<(double, List<Map<String, dynamic>>)>(
            future: _fetchDetailData(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return EntityDetailLayout(
                  title: widget.category.name ?? "Error",
                  stats: [],
                  listTitle: "Recent Transactions",
                  sliverList: SliverFillRemaining(
                    child: Center(child: Text("Error: ${snapshot.error}")),
                  ),
                );
              }

              final displayBalance = snapshot.data?.$1 ?? 0.0;
              final transactions = snapshot.data?.$2 ?? [];
              final isLoading =
                  snapshot.connectionState == ConnectionState.waiting;

              return EntityDetailLayout(
                title: widget.category.name ?? "N/A",
                stats: [
                  QuickStatData(
                    icon: Icons.type_specimen_rounded,
                    label: "Type",
                    value: widget.category.type?.name?.toUpperCase() ?? "N/A",
                    isLink: widget.category.type != null,
                    onTap: widget.category.type != null
                        ? () {
                            final type = widget.category.type;
                            if (type == null) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TypeDetail(
                                  type: type,
                                  settingsController: widget.settingsController,
                                  authController: widget.authController,
                                ),
                              ),
                            ).then((_) {
                              if (mounted) _uiRefresh.value++;
                            });
                          }
                        : null,
                  ),
                  if (widget.authController.can(
                    AppPermission.getCategoryBalanceById,
                  ))
                    QuickStatData(
                      icon: Icons.account_balance_rounded,
                      label: "Balance",
                      value: isLoading
                          ? "..."
                          : (displayBalance.isNaN || displayBalance.isInfinite)
                          ? "N/A"
                          : CurrencyFormatter.format(displayBalance),
                      note: _scope.label,
                    ),
                ],
                description:
                    (widget.authController.can(
                          AppPermission.pageCategoryDetail,
                        ) &&
                        widget.category.description != null &&
                        widget.category.description!.isNotEmpty)
                    ? widget.category.description
                    : null,
                listTitle: "Recent Activities",
                listHeader: isSelectionActive ? _buildSelectionBar() : null,
                actionButtons: [
                  if (widget.authController.can(
                    AppPermission.dbTransactionActivateAllForCategory,
                  ))
                    _buildActionButton(
                      context,
                      icon: Icons.playlist_add_check_rounded,
                      color: Colors.blue,
                      tooltip: "Activate All Transactions",
                      onTap: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text("Bulk Activate"),
                            content: const Text(
                              "Activate all transactions for this category?",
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
                          await TransactionController()
                              .activateAllTransactionsForCategory(
                                widget.category.id!,
                              );
                          _uiRefresh.value++;
                        }
                      },
                    ),
                  if (widget.authController.can(
                    AppPermission.dbTransactionSave,
                  )) ...[
                    const SizedBox(width: 8),
                    if (widget.category.type?.behaviour ==
                        TypeBehaviour.creditor)
                      _buildActionButton(
                        context,
                        icon: Icons.add_rounded,
                        color: Colors.green,
                        tooltip: "Add Income (+)",
                        onTap: () => _openTransactionForm(context, isTo: false),
                      )
                    else if (widget.category.type?.behaviour ==
                        TypeBehaviour.debtor)
                      _buildActionButton(
                        context,
                        icon: Icons.add_rounded,
                        color: Colors.green,
                        tooltip: "Add Expense (+)",
                        onTap: () => _openTransactionForm(context, isTo: true),
                      )
                    else ...[
                      _buildActionButton(
                        context,
                        icon: Icons.add_rounded,
                        color: Colors.green,
                        tooltip: "Add To (+)",
                        onTap: () => _openTransactionForm(context, isTo: true),
                      ),
                      const SizedBox(width: 8),
                      _buildActionButton(
                        context,
                        icon: Icons.remove_rounded,
                        color: Colors.red,
                        tooltip: "Add From (-)",
                        onTap: () => _openTransactionForm(context, isTo: false),
                      ),
                    ],
                  ],
                ],
                sliverList: isLoading
                    ? const SliverToBoxAdapter(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(40.0),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                      )
                    : SliverMainAxisGroup(
                        slivers: [
                          TransactionListView(
                            transactions: transactions,
                            settingsController: widget.settingsController,
                            authController: widget.authController,
                            focusCategoryId: widget.category.id,
                            onRefresh: () => _uiRefresh.value++,
                            maxItems: 5,
                            isSliver: true,
                            hideMonthHeader:
                                _scope.type == CategoryBalanceScopeType.month,
                            selectedIds: selectedIds.cast<int>().toSet(),
                            onSelectionChanged: _onSelectionChanged,
                          ),
                          if (transactions.length > 5)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  40,
                                ),
                                child: ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CategoryTransactions(
                                          category: widget.category,
                                          settingsController:
                                              widget.settingsController,
                                          authController: widget.authController,
                                          balanceScope: _scope,
                                        ),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    backgroundColor: Theme.of(context)
                                        .colorScheme
                                        .primary
                                        .withValues(alpha: 0.05),
                                    foregroundColor: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    elevation: 0,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        "VIEW ALL TRANSACTIONS",
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1,
                                            ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return InkWell(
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
    );
  }

  void _openTransactionForm(BuildContext context, {required bool isTo}) async {
    final result = await TransactionForm.show(
      context,
      authController: widget.authController,
      initialToCategoryId: isTo ? widget.category.id : null,
      initialFromCategoryId: isTo ? null : widget.category.id,
    );

    if (result == true) {
      if (!mounted) return;
      _uiRefresh.value++;
    }
  }

  Widget _buildSelectionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
        ),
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
          if (widget.authController.can(
            AppPermission.dbTransactionToggleActive,
          )) ...[
            IconButton(
              icon: const Icon(Icons.visibility_off_outlined),
              tooltip: "Hide",
              onPressed: () => _showBulkToggleActiveDialog(
                selectedIds.cast<int>().toList(),
                false,
              ),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              icon: const Icon(Icons.visibility_outlined),
              tooltip: "Show",
              onPressed: () => _showBulkToggleActiveDialog(
                selectedIds.cast<int>().toList(),
                true,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
          if (widget.authController.can(AppPermission.dbTransactionDelete))
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              tooltip: "Delete",
              onPressed: () =>
                  _showBulkDeleteDialog(selectedIds.cast<int>().toList()),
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
