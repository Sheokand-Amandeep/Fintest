import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_list.dart';
import 'package:fintracker/section_transactions/widgets/transactions_list.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';


class HomeBody extends StatelessWidget {
  final String pageName;
  final SettingsController settingsController;
  final AuthController authController;
  final DateTime? startDate;
  final DateTime? endDate;

  const HomeBody({
    super.key,
    required this.pageName,
    required this.settingsController,
    required this.authController,
    this.startDate,
    this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    if (pageName == "Balance") {
      return CategoryList(
        settingsController: settingsController,
        authController: authController,
        allowedBehaviours: const [TypeBehaviour.general],
      );
    } else if (pageName == "PNL") {
      return CategoryList(
        settingsController: settingsController,
        authController: authController,
        allowedBehaviours: const [TypeBehaviour.debtor, TypeBehaviour.creditor],
      );
    } else if (pageName == "Transactions") {
      return TransactionList(
        settingsController: settingsController,
        authController: authController,
        startDate: startDate,
        endDate: endDate,
      );
    } else {
      return const Center(child: Text("Welcome to FIntracker"));
    }

  }
}

