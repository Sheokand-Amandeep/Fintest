import 'package:flutter/material.dart';
import 'category_controller.dart';
import 'category_model.dart';
import 'category_balance_scope.dart';
import '../type/type_model.dart';
import '../transactions/transactions_controller.dart';
import '../transactions/transactions_form.dart';
import 'category_transactions.dart';
import '../transactions/transaction_list_view.dart';
import '../../core/utils.dart';
import '../../core/settings_controller.dart';
import '../../core/auth_controller.dart';
import '../type/type_detail.dart';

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

class _CategoryDetailState extends State<CategoryDetail> {
  CategoryBalanceScope get _scope =>
      widget.balanceScope ?? const CategoryBalanceScope.allTime();

  Future<double> _getBalance() {
    final categoryId = widget.category.id!;
    switch (_scope.type) {
      case CategoryBalanceScopeType.month:
        return CategoryController().getBalanceByMonth(categoryId, _scope.date!);
      case CategoryBalanceScopeType.upToDate:
        return CategoryController().getBalanceByDate(categoryId, _scope.date!);
      case CategoryBalanceScopeType.allTime:
        return CategoryController().getBalanceById(categoryId);
    }
  }

  @override
  void dispose() {
    _uiRefresh.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _getScopedTransactions() {
    return TransactionController().getTransactions(
      category: widget.category.id,
      getActiveOnly: !widget.settingsController.showHiddenItems,
      startDate: _scope.startDate,
      endDate: _scope.endDate,
    );
  }

  late final ValueNotifier<int> _uiRefresh;

  @override
  void initState() {
    super.initState();
    _uiRefresh = ValueNotifier<int>(0);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<int>(
      valueListenable: _uiRefresh,
      builder: (context, _, _) => Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              title: Text(
                widget.category.name ?? "N/A",
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              elevation: 0,
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Card(
                      elevation: 8,
                      shadowColor: Colors.black12,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            InkWell(
                              onTap: () {
                                if (widget.category.type != null) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TypeDetail(
                                        type: widget.category.type!,
                                        settingsController:
                                            widget.settingsController,
                                        authController: widget.authController,
                                      ),
                                    ),
                                  ).then((_) {
                                    _uiRefresh.value++;
                                  });
                                }
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12.0,
                                  vertical: 8.0,
                                ),
                                child: _buildQuickStat(
                                  context,
                                  Icons.type_specimen_rounded,
                                  "Type",
                                  widget.category.type?.name?.toUpperCase() ??
                                      "N/A",
                                  isLink: widget.category.type != null,
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 30,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurface.withValues(alpha: 0.1),
                            ),
                             if (widget.authController.can(AppPermission.viewCategoryBalanceDetail))
                               FutureBuilder<double>(
                                 future: _getBalance(),
                                 builder: (context, snapshot) {
                                   final displayBalance = snapshot.data ?? 0.0;
                                   return _buildQuickStat(
                                     context,
                                     Icons.account_balance_rounded,
                                     "Balance",
                                     "\u20B9${CurrencyFormatter.format(displayBalance)}",
                                     note: _scope.label,
                                   );
                                 },
                               ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (widget.authController.can(AppPermission.viewCategoryDescription) &&
                        widget.category.description != null &&
                        widget.category.description!.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "DESCRIPTION",
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.5),
                                      letterSpacing: 1,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.category.description!,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Recent Activities",
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Row(
                            children: [
                              if (widget.authController.can(AppPermission.bulkActivateTransactions))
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
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text("Cancel"),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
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
                              if (widget.authController.can(AppPermission.addTransaction)) ...[
                                const SizedBox(width: 8),
                                if (widget.category.type?.behaviour ==
                                    TypeBehaviour.creditor)
                                  _buildActionButton(
                                    context,
                                    icon: Icons.add_rounded,
                                    color: Colors.green,
                                    tooltip: "Add Income (+)",
                                    onTap: () => _openTransactionForm(
                                      context,
                                      isTo: false,
                                    ),
                                  )
                                else if (widget.category.type?.behaviour ==
                                    TypeBehaviour.debtor)
                                  _buildActionButton(
                                    context,
                                    icon: Icons.add_rounded,
                                    color: Colors.green,
                                    tooltip: "Add Expense (+)",
                                    onTap: () => _openTransactionForm(
                                      context,
                                      isTo: true,
                                    ),
                                  )
                                else ...[
                                  _buildActionButton(
                                    context,
                                    icon: Icons.add_rounded,
                                    color: Colors.green,
                                    tooltip: "Add To (+)",
                                    onTap: () => _openTransactionForm(
                                      context,
                                      isTo: true,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _buildActionButton(
                                    context,
                                    icon: Icons.remove_rounded,
                                    color: Colors.red,
                                    tooltip: "Add From (-)",
                                    onTap: () => _openTransactionForm(
                                      context,
                                      isTo: false,
                                    ),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _getScopedTransactions(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SliverToBoxAdapter(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(40.0),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  );
                }

                final transactions = snapshot.data ?? [];

                return TransactionListView(
                  transactions: transactions,
                  settingsController: widget.settingsController,
                  authController: widget.authController,
                  focusCategoryId: widget.category.id,
                  onRefresh: () => _uiRefresh.value++,
                  maxItems: 5,
                  isSliver: true,
                  hideMonthHeader: _scope.type == CategoryBalanceScopeType.month,
                );
              },
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _getScopedTransactions(),
                builder: (context, snapshot) {
                  if (snapshot.hasData && snapshot.data!.length > 5) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => CategoryTransactions(
                                category: widget.category,
                                settingsController: widget.settingsController,
                                authController: widget.authController,
                                balanceScope: _scope,
                              ),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          backgroundColor: colorScheme.primary.withValues(
                            alpha: 0.05,
                          ),
                          foregroundColor: colorScheme.primary,
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              "VIEW ALL TRANSACTIONS",
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                  ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
                    );
                  }
                  return const SizedBox(height: 100);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickStat(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    bool isLink = false,
    String? note,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: isLink ? colorScheme.primary : null,
            decoration: isLink ? TextDecoration.underline : null,
            decorationColor: isLink ? colorScheme.primary : null,
          ),
        ),
        Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        if (note != null) ...[
          const SizedBox(height: 2),
          Text(
            note,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.4),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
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
      setState(() {});
    }
  }
}
