import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/models/category_model.dart';
import 'pdf_report_type.dart';
import 'pdf_report_category.dart';

/// Entry point for all PDF report generation.
///
/// Call [generateTypeReport] from a Type detail screen, or
/// [generateCategoryReport] from a Category detail screen.
///
/// The actual PDF layout is handled by [PdfReportType] and [PdfReportCategory];
/// this class exists purely as a stable, easy-to-find public API.
class PdfReportService {
  /// Generates and shares a Type PDF report.
  ///
  /// The report content adapts automatically based on [type.isMyAccount]
  /// and [type.behaviour] — no need to pass a report variant flag.
  static Future<void> generateTypeReport({
    required TypeModel type,
    required List<CategoryModel> categories,
    required Map<int, double> balances,
    required double typeBalance,
    List<CategoryModel>? myAccountCategories,
  }) async {
    await PdfReportType().generate(
      type: type,
      categories: categories,
      balances: balances,
      typeBalance: typeBalance,
      myAccountCategories: myAccountCategories,
    );
  }

  /// Generates and shares a Category PDF report.
  ///
  /// The report content adapts automatically based on [category.type.isMyAccount]
  /// and [category.type.behaviour] — no need to pass a report variant flag.
  static Future<void> generateCategoryReport({
    required CategoryModel category,
    required double displayBalance,
    required List<Map<String, dynamic>> transactions,
    List<CategoryModel>? myAccountCategories,
  }) async {
    await PdfReportCategory().generate(
      category: category,
      displayBalance: displayBalance,
      transactions: transactions,
      myAccountCategories: myAccountCategories,
    );
  }
}
