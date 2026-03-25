import 'package:flutter/material.dart';
import '../../tables/category/category_list.dart';
import '../../tables/transactions/transactions_list.dart';
import '../../tables/type/type_list.dart';
import '../../core/settings_controller.dart';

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
    if (pageName == "Categories") {
      return CategoryList(settingsController: settingsController);
    } else if (pageName == "Transactions") {
      return TransactionList(
        settingsController: settingsController,
        startDate: startDate,
        endDate: endDate,
      );
    } else if (pageName == "Types") {
      return TypeList(settingsController: settingsController);
    } else {
      return const Center(child: Text("Welcome to LearnFromBasics"));
    }
  }
}
