import 'package:material_ui/material_ui.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:fintracker/ui/screens/transactions/transactions_form.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/widgets/transaction/transaction_list_view.dart';
import 'package:fintracker/ui/widgets/bulk_actions/bulk_selection_actions.dart';
import 'package:fintracker/ui/widgets/bulk_actions/show_bulk_op_dialog.dart';
import 'package:fintracker/ui/utils/multi_select_mixin.dart';

class TransactionsScreen extends StatefulWidget {
  final SettingsController settingsController;
  final DateTime? startDate;
  final DateTime? endDate;

  const TransactionsScreen({
    super.key,
    required this.settingsController,
    this.startDate,
    this.endDate,
  });

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen>
    with MultiSelectMixin<Map<String, dynamic>> {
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
  void didUpdateWidget(covariant TransactionsScreen oldWidget) {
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
      floatingActionButton: FloatingActionButton(
        heroTag: 'add_fab',
        onPressed: () async {
          await TransactionForm.show(context);
          if (mounted) {
            _transactionsFutureNotifier.value = _loadTransactions();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
