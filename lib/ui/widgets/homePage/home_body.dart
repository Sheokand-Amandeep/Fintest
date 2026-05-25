import 'package:flutter/material.dart';
import 'package:fintracker/ui/screens/category/category_list.dart';
import 'package:fintracker/ui/screens/transactions/transactions_screen.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/controllers/settings_controller.dart';

class HomeBody extends StatelessWidget {
  final String pageName;
  final SettingsController settingsController;
  final DateTime? startDate;
  final DateTime? endDate;

  const HomeBody({
    super.key,
    required this.pageName,
    required this.settingsController,
    this.startDate,
    this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    if (pageName == "Balance") {
      return CategoryList(
        settingsController: settingsController,
        allowedBehaviours: const [TypeBehaviour.general],
      );
    } else if (pageName == "PNL") {
      return CategoryList(
        settingsController: settingsController,
        allowedBehaviours: const [TypeBehaviour.debtor, TypeBehaviour.creditor],
      );
    } else if (pageName == "Transactions") {
      return TransactionsScreen(
        settingsController: settingsController,
        startDate: startDate,
        endDate: endDate,
      );
    } else {
      return const Center(child: Text("Welcome to FinTracker"));
    }
  }
}
