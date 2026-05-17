import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_balance_scope.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';

import 'package:fintracker/section_transactions/widgets/transaction_list_view.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class CategoryTransactions extends StatefulWidget {
  final CategoryModel category;
  final SettingsController settingsController;
  final AuthController authController;
  final CategoryBalanceScope balanceScope;

  const CategoryTransactions({
    super.key,
    required this.category,
    required this.settingsController,
    required this.authController,
    this.balanceScope = const CategoryBalanceScope.allTime(),
  });

  @override
  State<CategoryTransactions> createState() => _CategoryTransactionsState();
}

class _CategoryTransactionsState extends State<CategoryTransactions> with MultiSelectMixin<Map<String, dynamic>> {
  final TransactionController controller = TransactionController();
  late final ValueNotifier<Future<List<Map<String, dynamic>>>> _transactionsFutureNotifier;

  @override
  void initState() {
    super.initState();
    initMultiSelect();
    _transactionsFutureNotifier = ValueNotifier(_loadTransactions());
  }

  Future<List<Map<String, dynamic>>> _loadTransactions() {
    return TransactionController().getTransactions(
      category: widget.category.id,
      getActiveOnly: !widget.settingsController.showHiddenItems,
      startDate: widget.balanceScope.startDate,
      endDate: widget.balanceScope.endDate,
    );
  }

  @override
  void dispose() {
    _transactionsFutureNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: isSelectionActive
          ? AppBar(
              title: Text("${selectedIds.length} selected"),
              actions: [
                if (widget.authController.can(AppPermission.dbTransactionToggleActive)) ...[
                  IconButton(
                    icon: const Icon(Icons.visibility_off_outlined),
                    tooltip: "Hide",
                    onPressed: () => _showBulkToggleActiveDialog(selectedIds.cast<int>().toList(), false),
                  ),
                  IconButton(
                    icon: const Icon(Icons.visibility_outlined),
                    tooltip: "Show",
                    onPressed: () => _showBulkToggleActiveDialog(selectedIds.cast<int>().toList(), true),
                  ),
                ],
                if (widget.authController.can(AppPermission.dbTransactionDelete))
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => _showBulkDeleteDialog(
                      selectedIds.cast<int>().toList(),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(clearSelection),
                ),
              ],
            )
          : AppBar(
              title: Text(
                widget.category.name ?? '',
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
      body: ValueListenableBuilder<Future<List<Map<String, dynamic>>>>(
        valueListenable: _transactionsFutureNotifier,
        builder: (context, future, _) {
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text("Error loading transactions: ${snapshot.error}"),
                  ),
                );
              }
              final transactions = snapshot.data ?? [];

              return TransactionListView(
                transactions: transactions,
                settingsController: widget.settingsController,
                authController: widget.authController,
                focusCategoryId: widget.category.id,
                onRefresh: () {
                  clearSelection();
                  _transactionsFutureNotifier.value = _loadTransactions();
                },
                selectedIds: selectedIds.cast<int>().toSet(),
                onSelectionChanged: (id) {
                  setState(() {
                    toggleSelection(id);
                  });
                },
              );
            },
          );
        },
      ),
    );
  }

  void _showBulkDeleteDialog(List<int> ids) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Delete Transactions"),
        content: Text("Are you sure you want to delete ${ids.length} transactions?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              for (var id in ids) {
                await controller.deleteTransaction(id);
              }
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              clearSelection();
              _transactionsFutureNotifier.value = _loadTransactions();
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
        title: Text(targetState ? "Show Transactions" : "Hide Transactions"),
        content: Text("Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} transactions?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await controller.toggleActive(ids, targetState);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              clearSelection();
              _transactionsFutureNotifier.value = _loadTransactions();
            },
            child: Text(targetState ? "Show" : "Hide"),
          ),
        ],
      ),
    );
  }
}