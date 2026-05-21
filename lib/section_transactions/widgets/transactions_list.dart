import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_transactions/widgets/transactions_form.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_transactions/widgets/transaction_list_view.dart';
import 'package:fintracker/section_transactions/widgets/transaction_bulk_actions.dart';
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

class _TransactionListState extends State<TransactionList>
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: isSelectionActive
          ? TransactionBulkActions.buildAppBar(
              context: context,
              selectedIds: selectedIds.cast<int>().toSet(),
              authController: widget.authController,
              transactionController: controller,
              onClearSelection: () => setState(clearSelection),
              onSuccess: () {
                clearSelection();
                _transactionsFutureNotifier.value = _loadTransactions();
              },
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
      floatingActionButton:
          widget.authController.can(AppPermission.dbTransactionSave)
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
