import 'package:material_ui/material_ui.dart';
import 'package:fintracker/ui/utils/category_balance_scope.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:fintracker/ui/widgets/transaction/transaction_list_view.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/widgets/bulk_actions/bulk_selection_actions.dart';
import 'package:fintracker/ui/widgets/bulk_actions/show_bulk_op_dialog.dart';
import 'package:fintracker/ui/utils/multi_select_mixin.dart';

class CategoryTransactions extends StatefulWidget {
  final CategoryModel category;
  final SettingsController settingsController;
  final CategoryBalanceScope balanceScope;

  const CategoryTransactions({
    super.key,
    required this.category,
    required this.settingsController,
    this.balanceScope = const CategoryBalanceScope.allTime(),
  });

  @override
  State<CategoryTransactions> createState() => _CategoryTransactionsState();
}

class _CategoryTransactionsState extends State<CategoryTransactions>
    with MultiSelectMixin<Map<String, dynamic>> {
  final TransactionController controller = TransactionController();
  late final ValueNotifier<Future<List<Map<String, dynamic>>>>
  _transactionsFutureNotifier;

  @override
  void initState() {
    super.initState();
    initMultiSelect();
    _transactionsFutureNotifier = ValueNotifier(_loadTransactions());
  }

  Future<List<Map<String, dynamic>>> _loadTransactions() {
    return controller.getTransactions(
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

  void _showBulkDeleteDialog(List<int> ids) {
    showBulkOperationDialog(
      context: context,
      title: "Delete Transactions",
      message: "Are you sure you want to delete ${ids.length} transactions?",
      confirmLabel: "Delete",
      destructive: true,
      onConfirm: (dialogContext) async {
        await controller.deleteTransactions(ids);
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext);
        clearSelection();
        _transactionsFutureNotifier.value = _loadTransactions();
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
        await controller.toggleActive(ids, targetState);
        if (!dialogContext.mounted) return;
        Navigator.pop(dialogContext);
        clearSelection();
        _transactionsFutureNotifier.value = _loadTransactions();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: isSelectionActive
          ? BulkSelectionActions.buildAppBar(
              selectedCount: selectedIds.length,
              onHide: () => _showBulkToggleActiveDialog(
                selectedIds.cast<int>().toList(),
                false,
              ),
              onShow: () => _showBulkToggleActiveDialog(
                selectedIds.cast<int>().toList(),
                true,
              ),
              onDelete: () =>
                  _showBulkDeleteDialog(selectedIds.cast<int>().toList()),
              onClose: () => setState(() {
                clearSelection();
              }),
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
                    child: Text(
                      "Error loading transactions: ${snapshot.error}",
                    ),
                  ),
                );
              }
              final transactions = snapshot.data ?? [];

              return TransactionListView(
                transactions: transactions,
                settingsController: widget.settingsController,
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
}
