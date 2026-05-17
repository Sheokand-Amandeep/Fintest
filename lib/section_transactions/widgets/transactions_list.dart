import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_transactions/widgets/transactions_form.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_transactions/widgets/transaction_list_view.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class TransactionList extends StatefulWidget {
  final SettingsController settingsController;
  final AuthController authController;
  final DateTime? startDate;
  final DateTime? endDate;

  const TransactionList({
    super.key,
    required this.settingsController,
    required this.authController,
    this.startDate,
    this.endDate,
  });

  @override
  State<TransactionList> createState() => _TransactionListState();
}

class _TransactionListState extends State<TransactionList> with MultiSelectMixin<Map<String, dynamic>> {
  final TransactionController controller = TransactionController();
  late final ValueNotifier<Future<List<Map<String, dynamic>>>>
  _transactionsFutureNotifier;

  Future<List<Map<String, dynamic>>> _loadTransactions() {
    return controller.getTransactions(
      getActiveOnly: !widget.settingsController.showHiddenItems,
      startDate: widget.startDate,
      endDate: widget.endDate,
    );
  }

  @override
  void initState() {
    super.initState();
    initMultiSelect();
    _transactionsFutureNotifier = ValueNotifier(_loadTransactions());
    widget.settingsController.addListener(_onSettingsChanged);
  }

  @override
  void didUpdateWidget(covariant TransactionList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.startDate != widget.startDate ||
        oldWidget.endDate != widget.endDate) {
      _transactionsFutureNotifier.value = _loadTransactions();
    }
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onSettingsChanged);
    _transactionsFutureNotifier.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) {
      _transactionsFutureNotifier.value = _loadTransactions();
    }
  }

  void _onSelectionChanged(int id) {
    setState(() {
      toggleSelection(id);
    });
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

  void _showBulkDeleteDialog(List<int> ids) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Transactions"),
        content: Text("Are you sure you want to delete ${ids.length} transactions?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              for (var id in ids) {
                await controller.deleteTransaction(id);
              }
              if (!context.mounted) return;
              Navigator.pop(context);
              clearSelection();
              _transactionsFutureNotifier.value = _loadTransactions();
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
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
          : null,
      backgroundColor: Colors.transparent,
      body: ValueListenableBuilder<Future<List<Map<String, dynamic>>>>(
        valueListenable: _transactionsFutureNotifier,
        builder: (context, future, _) {
          return FutureBuilder<List<Map<String, dynamic>>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final transactions = snapshot.data ?? [];

              return TransactionListView(
                transactions: transactions,
                settingsController: widget.settingsController,
                authController: widget.authController,
                selectedIds: selectedIds.cast<int>().toSet(),
                onSelectionChanged: _onSelectionChanged,
                onRefresh: () {
                  _transactionsFutureNotifier.value = _loadTransactions();
                },
              );
            },
          );
        },
      ),
      floatingActionButton: widget.authController.can(AppPermission.dbTransactionSave)
          ? FloatingActionButton(
              heroTag: 'add_fab',
              onPressed: () async {
                await TransactionForm.show(
                  context,
                  authController: widget.authController,
                );
                if (mounted) {
                  _transactionsFutureNotifier.value = _loadTransactions();
                }
              },
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}