import 'package:flutter/material.dart';
import 'transactions_model.dart';
import 'transactions_controller.dart';
import '../../core/utils.dart';
import 'transactions_form.dart';
import '../../screens/widgets/transaction_detail.dart';
import '../../core/settings_controller.dart';
import '../../core/auth_controller.dart';

class TransactionListView extends StatefulWidget {
  final List<Map<String, dynamic>> transactions;
  final SettingsController settingsController;
  final AuthController authController;
  final VoidCallback onRefresh;
  final String? title;
  final int? maxItems;
  final bool isSliver;
  final int? focusCategoryId;
  final bool hideMonthHeader;

  const TransactionListView({
    super.key,
    required this.transactions,
    required this.settingsController,
    required this.authController,
    required this.onRefresh,
    this.title,
    this.maxItems,
    this.isSliver = false,
    this.focusCategoryId,
    this.hideMonthHeader = false,
  });

  @override
  State<TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<TransactionListView> {
  final TransactionController controller = TransactionController();

  Map<String, List<Map<String, dynamic>>> _groupedTransactions = {};
  Map<String, double> _netChanges = {};
  List<String> _groupKeys = [];

  @override
  void initState() {
    super.initState();
    _processTransactions();
  }

  @override
  void didUpdateWidget(TransactionListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transactions != widget.transactions) {
      _processTransactions();
    }
  }

  void _processTransactions() {
    // 1. Calculate net changes using the FULL list of transactions
    final allGrouped = _groupTransactions(widget.transactions);
    _netChanges = {
      for (var key in allGrouped.keys)
        key: _calculateNetChange(allGrouped[key]!),
    };

    // 2. Truncate transactions for display
    final displayTransactions = widget.maxItems != null
        ? widget.transactions.take(widget.maxItems!).toList()
        : widget.transactions;

    _groupedTransactions = _groupTransactions(displayTransactions);
    _groupKeys = _groupedTransactions.keys.toList();
  }

  Future<void> _toggleTransactionActive(TransactionModel transaction) async {
    transaction.isActive = !(transaction.isActive ?? true);
    await controller.updateTransaction(transaction);
    widget.onRefresh();
  }

  void _showDeleteDialog(int id) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Transaction"),
          content: const Text(
            "Are you sure you want to delete this transaction?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                await controller.deleteTransaction(id);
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

  Map<String, List<Map<String, dynamic>>> _groupTransactions(
    List<Map<String, dynamic>> txns,
  ) {
    Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var tx in txns) {
      final date = DateTime.parse(tx['date']);
      final key = _getMonthYearKey(date);
      if (!grouped.containsKey(key)) {
        grouped[key] = [];
      }
      grouped[key]!.add(tx);
    }
    return grouped;
  }

  String _getMonthYearKey(DateTime date) {
    final months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];
    return "${months[date.month - 1]} ${date.year.toString().substring(2)}";
  }

  double _calculateNetChange(List<Map<String, dynamic>> txns) {
    double net = 0.0;
    for (var tx in txns) {
      final amount = (tx['amount'] as num).toDouble();

      if (widget.focusCategoryId != null) {
        if (tx['toCategoryId'] == widget.focusCategoryId) net += amount;
        if (tx['fromCategoryId'] == widget.focusCategoryId) net -= amount;
      } else {
        final fromIsMyAccount = tx['fromCategoryIsMyAccount'] == 1;
        final toIsMyAccount = tx['toCategoryIsMyAccount'] == 1;

        if (toIsMyAccount) net += amount;
        if (fromIsMyAccount) net -= amount;
      }
    }
    return net;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.transactions.isEmpty) {
      final emptyWidget = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_toggle_off, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 2),
            Text(
              "No transactions yet",
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: Colors.grey[400]),
            ),
          ],
        ),
      );
      return widget.isSliver
          ? SliverToBoxAdapter(child: emptyWidget)
          : emptyWidget;
    }

    final slivers = _buildTransactionSlivers(context);

    if (widget.isSliver) {
      return SliverMainAxisGroup(slivers: slivers);
    }

    return CustomScrollView(slivers: slivers);
  }

  List<Widget> _buildTransactionSlivers(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final slivers = <Widget>[];

    for (var key in _groupKeys) {
      final groupTransactions = _groupedTransactions[key]!;
      final netChange = _netChanges[key] ?? 0.0;

      slivers.add(
        SliverMainAxisGroup(
          slivers: [
            if (!widget.hideMonthHeader)
              SliverPersistentHeader(
                pinned: true,
                delegate: _MonthHeaderDelegate(
                  month: key,
                  netChange: netChange,
                  colorScheme: colorScheme,
                ),
              ),
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final tx = groupTransactions[index];
                return TransactionListItem(
                  tx: tx,
                  settingsController: widget.settingsController,
                  authController: widget.authController,
                  focusCategoryId: widget.focusCategoryId,
                  onRefresh: widget.onRefresh,
                  onDelete: (id) => _showDeleteDialog(id),
                  onToggleActive: (transaction) =>
                      _toggleTransactionActive(transaction),
                );
              }, childCount: groupTransactions.length),
            ),
          ],
        ),
      );
    }

    return slivers;
  }
}

class _MonthHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String month;
  final double netChange;
  final ColorScheme colorScheme;

  const _MonthHeaderDelegate({
    required this.month,
    required this.netChange,
    required this.colorScheme,
  });

  static const double _height = 36;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: colorScheme.surface,
      elevation: overlapsContent ? 2 : 0,
      child: Container(
        alignment: Alignment.center,
        margin: const EdgeInsets.only(top: 8, bottom: 2, left: 1, right: 1),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.grey.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
          border: const Border(
            left: BorderSide(color: AppColors.primary, width: 3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              month.toUpperCase(),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
                letterSpacing: 1.5,
              ),
            ),
            Text(
              "NET: ${netChange >= 0 ? '+' : ''}\u20B9${CurrencyFormatter.format(netChange)}",
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: netChange >= 0 ? AppColors.green : AppColors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _MonthHeaderDelegate oldDelegate) {
    return month != oldDelegate.month ||
        netChange != oldDelegate.netChange ||
        colorScheme != oldDelegate.colorScheme;
  }
}

class TransactionListItem extends StatelessWidget {
  final Map<String, dynamic> tx;
  final SettingsController settingsController;
  final AuthController authController;
  final int? focusCategoryId;
  final VoidCallback onRefresh;
  final Function(int) onDelete;
  final Function(TransactionModel) onToggleActive;

  const TransactionListItem({
    super.key,
    required this.tx,
    required this.settingsController,
    required this.authController,
    this.focusCategoryId,
    required this.onRefresh,
    required this.onDelete,
    required this.onToggleActive,
  });

  Color _getTransactionColor(Map<String, dynamic> tx) {
    if (focusCategoryId != null) {
      if (tx['toCategoryId'] == focusCategoryId) return AppColors.green;
      if (tx['fromCategoryId'] == focusCategoryId) return AppColors.red;
      return AppColors.grey;
    } else {
      final fromIsMyAccount = tx['fromCategoryIsMyAccount'] == 1;
      final toIsMyAccount = tx['toCategoryIsMyAccount'] == 1;

      if (fromIsMyAccount && !toIsMyAccount) return AppColors.red;
      if (!fromIsMyAccount && toIsMyAccount) return AppColors.green;
      return AppColors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactionModel = TransactionModel.fromMap(tx);
    final color = _getTransactionColor(tx);
    final date = DateTime.parse(tx['date']);

    final canEdit = authController.can(AppPermission.updateTransaction);
    final canToggleActive =
        authController.can(AppPermission.changeTransactionActiveStatus);

    return Dismissible(
      key: ValueKey(tx['id']),
      direction: (canEdit && canToggleActive)
          ? DismissDirection.horizontal
          : canEdit
              ? DismissDirection.startToEnd
              : canToggleActive
                  ? DismissDirection.endToStart
                  : DismissDirection.none,
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: AppColors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 15),
        child: const Icon(Icons.edit, color: AppColors.green),
      ),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.centerRight,
        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        padding: const EdgeInsets.only(right: 15),
        child: Icon(
          transactionModel.isActive == false ? Icons.visibility : Icons.block,
          color: Colors.orange,
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          final result = await TransactionForm.show(
            context,
            authController: authController,
            transaction: transactionModel,
          );
          if (result == true) onRefresh();
          return false;
        } else {
          await onToggleActive(transactionModel);
          return true;
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.25),
        child: Container(
          decoration: BoxDecoration(
            boxShadow: color == AppColors.green
                ? AppStyles.greenShadow
                : color == AppColors.red
                ? AppStyles.redShadow
                : AppStyles.greyShadow,
          ),
          child: Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: Colors.grey.withValues(alpha: 0.1),
                width: 1,
              ),
            ),
            child: InkWell(
              onTap: () async {
                await showDialog(
                  context: context,
                  builder: (context) => TransactionDetailDialog(
                    tx: tx,
                    settingsController: settingsController,
                    authController: authController,
                    onRefresh: onRefresh,
                  ),
                );
              },
              onLongPress: authController.can(AppPermission.deleteTransaction)
                  ? () => onDelete(tx['id'])
                  : null,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        date.day.toString(),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: color,
                            ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${tx['fromCategoryName'] ?? 'N/A'} → ${tx['toCategoryName'] ?? 'N/A'}",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (authController.can(AppPermission.viewTransactionDescription) &&
                              tx['description'] != null &&
                              tx['description'].toString().isNotEmpty)
                            Text(
                              tx['description'],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.5),
                                  ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "₹${CurrencyFormatter.format((tx['amount'] as num).toDouble())}",
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: color,
                              ),
                        ),
                        if (transactionModel.isActive == false)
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
