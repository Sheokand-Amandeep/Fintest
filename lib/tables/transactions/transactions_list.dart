import 'package:flutter/material.dart';
import 'transactions_controller.dart';
import 'transactions_form.dart';
import '../../core/settings_controller.dart';
import 'transaction_list_view.dart';

class TransactionList extends StatefulWidget {
  final SettingsController settingsController;
  final DateTime? startDate;
  final DateTime? endDate;

  const TransactionList({
    super.key,
    required this.settingsController,
    this.startDate,
    this.endDate,
  });

  @override
  State<TransactionList> createState() => _TransactionListState();
}

class _TransactionListState extends State<TransactionList> {
  final TransactionController controller = TransactionController();

  @override
  void initState() {
    super.initState();
    widget.settingsController.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: controller.getTransactions(
          getActiveOnly: !widget.settingsController.showHiddenItems,
          startDate: widget.startDate,
          endDate: widget.endDate,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final transactions = snapshot.data ?? [];

          return TransactionListView(
            transactions: transactions,
            settingsController: widget.settingsController,
            onRefresh: () => setState(() {}),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'add_fab',
        onPressed: () async {
          await TransactionForm.show(context);
          if (mounted) setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
