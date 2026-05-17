import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/models/transactions_model.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/section_transactions/widgets/transactions_form.dart';
import 'package:fintracker/section_transactions/widgets/transaction_detail.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/widgets/sticky_header_sliver_group.dart';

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
  final Set<int>? selectedIds;
  final Function(int)? onSelectionChanged;
  final Function(List<int>)? onDeleteSelected;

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
    this.selectedIds,
    this.onSelectionChanged,
    this.onDeleteSelected,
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
      if (tx['date'] == null) continue;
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
    final yearShort = (date.year % 100).toString().padLeft(2, '0');
    return "${months[date.month - 1]} $yearShort";
  }

  double _calculateNetChange(List<Map<String, dynamic>> txns) {
    double net = 0.0;
    for (var tx in txns) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;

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
    final slivers = <Widget>[];

    for (var key in _groupKeys) {
      final groupTransactions = _groupedTransactions[key]!;
      final netChange = _netChanges[key] ?? 0.0;

      slivers.add(
        StickyHeaderSliverGroup(
          header: !widget.hideMonthHeader
              ? Container(
                  alignment: Alignment.center,
                  margin: const EdgeInsets.only(
                    top: 8,
                    bottom: 2,
                    left: 1,
                    right: 1,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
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
                        key.toUpperCase(),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withValues(alpha: 0.6),
                          letterSpacing: 1.5,
                        ),
                      ),
                      Text(
                        "NET: ${netChange >= 0 ? '+' : ''}${CurrencyFormatter.format(netChange)}",
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: netChange >= 0
                              ? AppColors.green
                              : AppColors.red,
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
          height: widget.hideMonthHeader ? 0 : 36,
          slivers: [
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final tx = groupTransactions[index];
                final isSelected =
                    widget.selectedIds?.contains(tx['id']) ?? false;
                final isSelectionMode = widget.selectedIds?.isNotEmpty ?? false;
                return TransactionListItem(
                  tx: tx,
                  settingsController: widget.settingsController,
                  authController: widget.authController,
                  focusCategoryId: widget.focusCategoryId,
                  onRefresh: widget.onRefresh,
                  onDelete: (id) => _showDeleteDialog(id),
                  onToggleActive: (transaction) =>
                      _toggleTransactionActive(transaction),
                  isSelected: isSelected,
                  isSelectionMode: isSelectionMode,
                  onSelectionChanged: widget.onSelectionChanged,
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

class TransactionListItem extends StatelessWidget {
  final Map<String, dynamic> tx;
  final SettingsController settingsController;
  final AuthController authController;
  final int? focusCategoryId;
  final VoidCallback onRefresh;
  final Function(int) onDelete;
  final Function(TransactionModel) onToggleActive;
  final bool isSelected;
  final bool isSelectionMode;
  final Function(int)? onSelectionChanged;

  const TransactionListItem({
    super.key,
    required this.tx,
    required this.settingsController,
    required this.authController,
    this.focusCategoryId,
    required this.onRefresh,
    required this.onDelete,
    required this.onToggleActive,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onSelectionChanged,
  });

  Color? _getTransactionColor(Map<String, dynamic> tx) {
    if (focusCategoryId != null) {
      String? focusBehaviour;
      bool isFrom = false;
      bool isTo = false;
      
      if (tx['fromCategoryId'] == focusCategoryId) {
        focusBehaviour = tx['fromCategoryBehaviour'];
        isFrom = true;
      }
      if (tx['toCategoryId'] == focusCategoryId) {
        focusBehaviour = tx['toCategoryBehaviour'];
        isTo = true;
      }
      
      bool isRed = (focusBehaviour == 'debtor') || isFrom;
      bool isGreen = (focusBehaviour == 'creditor') || isTo;
      
      if (isRed && !isGreen) return AppColors.red;
      if (isGreen && !isRed) return AppColors.green;
      return null;
    } else {
      bool isRed = (tx['toCategoryBehaviour'] == 'debtor') || (tx['fromCategoryIsMyAccount'] == 1);
      bool isGreen = (tx['fromCategoryBehaviour'] == 'creditor') || (tx['toCategoryIsMyAccount'] == 1);
      
      if (isRed && !isGreen) return AppColors.red;
      if (isGreen && !isRed) return AppColors.green;
      return null;
    }
  }

  String _getTransactionTitle(Map<String, dynamic> tx) {
    final fromName = tx['fromCategoryName'] ?? 'N/A';
    final toName = tx['toCategoryName'] ?? 'N/A';

    if (focusCategoryId != null) {
      if (tx['fromCategoryId'] == focusCategoryId && tx['toCategoryId'] != focusCategoryId) {
        return toName;
      } else if (tx['toCategoryId'] == focusCategoryId && tx['fromCategoryId'] != focusCategoryId) {
        return fromName;
      }
    }
    return "$fromName → $toName";
  }

  @override
  Widget build(BuildContext context) {
    final transactionModel = TransactionModel.fromMap(tx);
    final color = _getTransactionColor(tx);
    if (tx['date'] == null) return const SizedBox.shrink();
    final date = DateTime.parse(tx['date']);

    final canEdit = authController.can(AppPermission.dbTransactionUpdate);
    final canToggleActive = authController.can(
      AppPermission.dbTransactionToggleActive,
    );
    final canMultiSelect = authController.can(
      AppPermission.dbTransactionToggleActive,
    );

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
                color: isSelected
                    ? Theme.of(context).primaryColor
                    : Colors.grey.withValues(alpha: 0.1),
                width: isSelected ? 2 : 1,
              ),
            ),
            color: isSelected
                ? Theme.of(context).primaryColor.withValues(alpha: 0.05)
                : null,
            child: InkWell(
              onTap: () async {
                if (isSelectionMode && onSelectionChanged != null) {
                  onSelectionChanged!(tx['id']);
                } else {
                  await showDialog(
                    context: context,
                    builder: (context) => TransactionDetailDialog(
                      tx: tx,
                      settingsController: settingsController,
                      authController: authController,
                      onRefresh: onRefresh,
                    ),
                  );
                }
              },
              onLongPress: canMultiSelect && onSelectionChanged != null
                  ? () => onSelectionChanged!(tx['id'])
                  : canEdit || canToggleActive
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
                    if (isSelected)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Icon(
                          Icons.check_circle,
                          color: Theme.of(context).primaryColor,
                          size: 20,
                        ),
                      ),
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: (color ?? AppColors.grey).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        date.day.toString(),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: color ?? Theme.of(context).colorScheme.onSurface,
                            ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _getTransactionTitle(tx),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (authController.can(
                                AppPermission.pageTransactionDetail,
                              ) &&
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
                          CurrencyFormatter.format(
                            (tx['amount'] as num?)?.toDouble() ?? 0.0,
                          ),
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

