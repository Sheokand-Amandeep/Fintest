import 'package:material_ui/material_ui.dart';
import 'package:fintracker/ui/screens/category/category_list.dart';
import 'package:fintracker/ui/screens/transactions/transactions_screen.dart';
import 'package:fintracker/ui/screens/homePage/dashboard_screen.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/controllers/settings_controller.dart';

class HomeBody extends StatelessWidget {
  final String pageName;
  final SettingsController settingsController;
  final DateTime? startDate;
  final DateTime? endDate;
  final VoidCallback onSeeAllTransactions;

  const HomeBody({
    super.key,
    required this.pageName,
    required this.settingsController,
    required this.onSeeAllTransactions,
    this.startDate,
    this.endDate,
  });

  @override
  Widget build(BuildContext context) {
    switch (pageName) {
      case "Dashboard":
        return DashboardScreen(
          settingsController: settingsController,
          onSeeAllTransactions: onSeeAllTransactions,
        );
      case "Transactions":
        return TransactionsScreen(
          settingsController: settingsController,
          startDate: startDate,
          endDate: endDate,
        );
      case "Accounts":
      case "Balance":
        return CategoryList(
          settingsController: settingsController,
          allowedBehaviours: const [TypeBehaviour.general],
        );
      case "Categories":
      case "PNL":
        return CategoryList(
          settingsController: settingsController,
          allowedBehaviours: const [TypeBehaviour.debtor, TypeBehaviour.creditor],
        );
      default:
        return const Center(child: Text("Welcome to FinTracker"));
    }
  }
}
