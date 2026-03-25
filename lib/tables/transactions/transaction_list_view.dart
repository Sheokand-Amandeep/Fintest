import 'package:flutter/material.dart';
import 'transactions_model.dart';
import 'transactions_controller.dart';
import '../../core/utils.dart';
import 'transactions_form.dart';
import '../../screens/widgets/transaction_detail.dart';
import '../../core/settings_controller.dart';

class TransactionListView extends StatefulWidget {
  final List<Map<String, dynamic>> transactions;
  final SettingsController settingsController;
  final VoidCallback onRefresh;
  final String? title;
  final int? maxItems;
  final bool isSliver;

  const TransactionListView({
    super.key,
    required this.transactions,
    required this.settingsController,
    required this.onRefresh,
    this.title,
    this.maxItems,
    this.isSliver = false,
  });

  @override
  State<TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<TransactionListView> {
  final TransactionController controller = TransactionController();

  Future<void> _deactivateTransaction(TransactionModel transaction) async {
    transaction.isActive = false;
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
      "January",
      "February",
      "March",
      "April",
      "May",
      "June",
      "July",
      "August",
      "September",
      "October",
      "November",
      "December",
    ];
    return "${months[date.month - 1]} ${date.year}";
  }

  double _calculateNetChange(List<Map<String, dynamic>> txns) {
    double net = 0.0;
    for (var tx in txns) {
      final amount = (tx['amount'] as num).toDouble();
      final fromBehaviour = tx['fromCategoryBehaviour'];
      final fromIsMyAccount = tx['fromCategoryIsMyAccount'] == 1;
      final toBehaviour = tx['toCategoryBehaviour'];
      final toIsMyAccount = tx['toCategoryIsMyAccount'] == 1;

      if (toBehaviour?.toString().toLowerCase() == 'general' && toIsMyAccount) {
        net += amount;
      }
      if (fromBehaviour?.toString().toLowerCase() == 'general' && fromIsMyAccount) {
        net -= amount;
      }
    }
    return net;
  }

  @override
  Widget build(BuildContext context) {
    final transactions = widget.maxItems != null
        ? widget.transactions.take(widget.maxItems!).toList()
        : widget.transactions;

    if (transactions.isEmpty) {
      final emptyWidget = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history_toggle_off, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 2),
            Text(
              "No transactions yet",
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 18,
                color: Colors.grey[400],
              ),
            ),
          ],
        ),
      );
      return widget.isSliver
          ? SliverToBoxAdapter(child: emptyWidget)
          : emptyWidget;
    }

    final groupedMap = _groupTransactions(transactions);
    final groupKeys = groupedMap.keys.toList();

    List<Widget> sliverChildren = [];
    for (var key in groupKeys) {
      final groupTransactions = groupedMap[key]!;
      final netChange = _calculateNetChange(groupTransactions);

      sliverChildren.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(1, 5, 1, 1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                key.toUpperCase(),
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.grey[600],
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                "${netChange >= 0 ? '+' : ''}₹${CurrencyFormatter.format(netChange)}",
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: netChange >= 0 ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
        ),
      );

      for (var tx in groupTransactions) {
        sliverChildren.add(
          TransactionListItem(
            tx: tx,
            settingsController: widget.settingsController,
            onRefresh: widget.onRefresh,
            onDelete: (id) => _showDeleteDialog(id),
            onDeactivate: (transaction) => _deactivateTransaction(transaction),
          ),
        );
      }
    }

    if (widget.isSliver) {
      return SliverList(delegate: SliverChildListDelegate(sliverChildren));
    }

    return ListView(children: sliverChildren);
  }
}

class TransactionListItem extends StatelessWidget {
  final Map<String, dynamic> tx;
  final SettingsController settingsController;
  final VoidCallback onRefresh;
  final Function(int) onDelete;
  final Function(TransactionModel) onDeactivate;

  const TransactionListItem({
    super.key,
    required this.tx,
    required this.settingsController,
    required this.onRefresh,
    required this.onDelete,
    required this.onDeactivate,
  });

  Color _getTransactionColor(Map<String, dynamic> tx) {
    final fromBehaviour = tx['fromCategoryBehaviour'];
    final fromIsMyAccount = tx['fromCategoryIsMyAccount'] == 1;
    final toBehaviour = tx['toCategoryBehaviour'];
    final toIsMyAccount = tx['toCategoryIsMyAccount'] == 1;

    if (toBehaviour == 'Debtor') return Colors.red;
    if (fromBehaviour == 'Creditor') return Colors.green;
    if (fromBehaviour == 'General' && fromIsMyAccount && toBehaviour == 'General' && !toIsMyAccount) return Colors.red;
    if (fromBehaviour == 'General' && !fromIsMyAccount && toBehaviour == 'General' && toIsMyAccount) return Colors.green;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    final transactionModel = TransactionModel.fromMap(tx);
    final color = _getTransactionColor(tx);
    final date = DateTime.parse(tx['date']);

    return Dismissible(
      key: ValueKey(tx['id']),
      background: Container(
        margin: const EdgeInsets.only(left: 5, right: 15),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 5, right: 15),
        child: const Icon(Icons.edit, color: Colors.green),
      ),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.centerRight,
        margin: const EdgeInsets.only(left: 5),
        padding: const EdgeInsets.only(right: 5),
        child: const Icon(Icons.block, color: Colors.orange),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          final result = await TransactionForm.show(
            context,
            transaction: transactionModel,
          );
          if (result == true) onRefresh();
          return false;
        } else {
          await onDeactivate(transactionModel);
          return true;
        }
      },
      child: Card(
        child: InkWell(
          onTap: () async {
            await showDialog(
              context: context,
              builder: (context) => TransactionDetailDialog(
                tx: tx,
                settingsController: settingsController,
                onRefresh: onRefresh,
              ),
            );
          },
          onLongPress: () => onDelete(tx['id']),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    date.day.toString(),
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${tx['fromCategoryName'] ?? 'N/A'} → ${tx['toCategoryName'] ?? 'N/A'}",
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      "₹${CurrencyFormatter.format((tx['amount'] as num).toDouble())}",
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
