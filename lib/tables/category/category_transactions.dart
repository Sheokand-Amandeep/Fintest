import 'package:flutter/material.dart';
import 'category_balance_scope.dart';
import 'category_model.dart';
import '../transactions/transactions_controller.dart';

import '../transactions/transaction_list_view.dart';
import '../../core/settings_controller.dart';
import '../../core/auth_controller.dart';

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

class _CategoryTransactionsState extends State<CategoryTransactions> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.category.name ?? '',
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: TransactionController().getTransactions(
          category: widget.category.id,
          getActiveOnly: !widget.settingsController.showHiddenItems,
          startDate: widget.balanceScope.startDate,
          endDate: widget.balanceScope.endDate,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final transactions = snapshot.data ?? [];

          return TransactionListView(
            transactions: transactions,
            settingsController: widget.settingsController,
            authController: widget.authController,
            focusCategoryId: widget.category.id,
            onRefresh: () => setState(() {}),
          );
        },
      ),
    );
  }
}
