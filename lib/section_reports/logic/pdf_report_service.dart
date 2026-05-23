import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'pdf_report_type_my_account.dart';
import 'pdf_report_type_general_behaviour.dart';
import 'pdf_report_type_other_behaviour.dart';
import 'pdf_report_category_my_account.dart';
import 'pdf_report_category_general_behaviour.dart';
import 'pdf_report_category_debtor_creditor.dart';

/// Main PDF Report Service that delegates to specialized report generators
class PdfReportService {
  /// Generates appropriate Type Report based on type classification
  ///
  /// Delegates to:
  /// - PdfReportTypeMyAccount: For types where isMyAccount == true
  /// - PdfReportTypeGeneralBehaviour: For debtor/creditor types (not my account)
  /// - PdfReportTypeOtherBehaviour: For other custom type behaviours
  static Future<void> generateTypeReport({
    required TypeModel type,
    required List<CategoryModel> categories,
    required Map<int, double> balances,
    required double typeBalance,
  }) async {
    if (type.isMyAccount == true) {
      // MY ACCOUNT type report
      await PdfReportTypeMyAccount().generateReport(
        type: type,
        categories: categories,
        balances: balances,
        typeBalance: typeBalance,
      );
    } else if (type.behaviour == TypeBehaviour.debtor ||
        type.behaviour == TypeBehaviour.creditor) {
      // GENERAL BEHAVIOUR type report (Debtor/Creditor)
      await PdfReportTypeGeneralBehaviour().generateReport(
        type: type,
        categories: categories,
        balances: balances,
        typeBalance: typeBalance,
      );
    } else {
      // OTHER BEHAVIOUR type report (Custom classifications)
      await PdfReportTypeOtherBehaviour().generateReport(
        type: type,
        categories: categories,
        balances: balances,
        typeBalance: typeBalance,
      );
    }
  }

  /// Generates appropriate Category Report based on category type classification
  ///
  /// Delegates to:
  /// - PdfReportCategoryMyAccount: For categories in my account types
  /// - PdfReportCategoryGeneralBehaviour: For categories in general behaviour types (not my account)
  /// - PdfReportCategoryDebtorCreditor: For debtor/creditor categories with statistics
  static Future<void> generateCategoryReport({
    required CategoryModel category,
    required double displayBalance,
    required List<Map<String, dynamic>> transactions,
  }) async {
    if (category.type?.isMyAccount == true) {
      // MY ACCOUNT category report
      await PdfReportCategoryMyAccount().generateReport(
        category: category,
        displayBalance: displayBalance,
        transactions: transactions,
      );
    } else if (category.type?.behaviour == TypeBehaviour.debtor ||
        category.type?.behaviour == TypeBehaviour.creditor) {
      // DEBTOR/CREDITOR category report with specialized statistics
      await PdfReportCategoryDebtorCreditor().generateReport(
        category: category,
        displayBalance: displayBalance,
        transactions: transactions,
      );
    } else {
      // GENERAL BEHAVIOUR category report (other types)
      await PdfReportCategoryGeneralBehaviour().generateReport(
        category: category,
        displayBalance: displayBalance,
        transactions: transactions,
      );
    }
  }
}
