import 'package:flutter/material.dart';
import 'transactions_controller.dart';
import 'transactions_form.dart';
import '../../core/settings_controller.dart';
import '../../core/auth_controller.dart';
import 'transaction_list_view.dart';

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

class _TransactionListState extends State<TransactionList> {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                onRefresh: () {
                  _transactionsFutureNotifier.value = _loadTransactions();
                },
              );
            },
          );
        },
      ),
      floatingActionButton: widget.authController.can(AppPermission.addTransaction)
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
