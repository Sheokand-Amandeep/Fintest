import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:fintracker/services/pdf/pdf_report_io.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/services/pdf/pdf_report_filter_utils.dart';
import 'pdf_report_common_format.dart';

/// Generates PDF Category Reports for GENERAL BEHAVIOUR categories (Debtor/Creditor but not My Account)
/// PRIVACY: Filters out all transactions involving My Account categories to protect personal financial data
/// when sharing reports with external parties (e.g., sharing a debtor report with the debtor)
class PdfReportCategoryGeneralBehaviour {
  PdfReportCategoryGeneralBehaviour();

  /// Generates and shares a PDF report for GENERAL BEHAVIOUR category
  /// Filters out any My Account transactions for privacy
  Future<void> generateReport({
    required CategoryModel category,
    required double displayBalance,
    required List<Map<String, dynamic>> transactions,
    List<CategoryModel>? myAccountCategories, // Required for privacy filtering
  }) async {
    final pdf = pw.Document();

    final categoryId = category.id;
    if (categoryId == null) return;

    // PRIVACY FILTER: Remove transactions involving My Account categories
    List<Map<String, dynamic>> filteredTransactions = transactions;
    if (myAccountCategories != null && myAccountCategories.isNotEmpty) {
      filteredTransactions = PdfReportFilterUtils.filterMyAccountTransactions(
        transactions,
        myAccountCategories,
      );
    }

    // Calculate Inflows and Outflows from filtered transactions
    double totalInflow = 0.0;
    double totalOutflow = 0.0;

    final List<double> creditAmounts = [];
    final List<double> debitAmounts = [];

    for (var tx in filteredTransactions) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      if (tx['toCategoryId'] == categoryId) {
        totalInflow += amount;
        creditAmounts.add(amount);
      } else if (tx['fromCategoryId'] == categoryId) {
        totalOutflow += amount;
        debitAmounts.add(amount);
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(PdfReportCommonFormat.pageMargin),
        build: (pw.Context context) {
          return [
            PdfReportCommonFormat.buildPageHeader(
              'Financial Category Report',
              subtitleText:
                  '${category.type?.behaviour?.name.toUpperCase()} Category Analysis (Privacy Filtered)',
            ),

            // Privacy Notice
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: PdfReportCommonFormat.alternatRowColor,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                border: pw.Border.all(
                  color: PdfReportCommonFormat.primaryColor,
                  width: 1,
                ),
              ),
              child: pw.Row(
                children: [
                  pw.Text('🔒', style: pw.TextStyle(fontSize: 12)),
                  pw.SizedBox(width: 8),
                  pw.Expanded(
                    child: pw.Text(
                      'PRIVACY FILTERED: This report excludes all transactions involving your personal My Account categories for safe sharing.',
                      style: pw.TextStyle(
                        fontSize: 8,
                        color: PdfReportCommonFormat.textColor,
                        fontStyle: pw.FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: PdfReportCommonFormat.smallSpacing),

            // Metadata
            PdfReportCommonFormat.buildMetadataRow(
              'Category Name',
              category.name ?? 'N/A',
              'Parent Type',
              category.type?.name ?? 'N/A',
              label3: 'Total Transactions',
              value3: '${filteredTransactions.length}',
            ),
            if (category.description != null &&
                category.description!.isNotEmpty) ...[
              pw.SizedBox(height: PdfReportCommonFormat.smallSpacing),
              PdfReportCommonFormat.buildDescriptionSection(
                'Description / Notes',
                category.description!,
              ),
            ],
            pw.SizedBox(height: PdfReportCommonFormat.smallSpacing),

            // KPI Summary
            pw.Row(
              children: [
                PdfReportCommonFormat.buildKPICard(
                  'Category Balance',
                  PdfReportCommonFormat.formatCurrency(displayBalance),
                ),
                pw.SizedBox(width: 12),
                PdfReportCommonFormat.buildKPICard(
                  'Total Inflows',
                  PdfReportCommonFormat.formatCurrency(totalInflow),
                ),
                pw.SizedBox(width: 12),
                PdfReportCommonFormat.buildKPICard(
                  'Total Outflows',
                  PdfReportCommonFormat.formatCurrency(totalOutflow),
                ),
              ],
            ),
            pw.SizedBox(height: PdfReportCommonFormat.sectionSpacing),

            // Transaction History
            PdfReportCommonFormat.buildSectionTitle('Transaction History Logs'),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfReportCommonFormat.borderColor,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(3),
                2: pw.FlexColumnWidth(3),
                3: pw.FlexColumnWidth(1.5),
                4: pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfReportCommonFormat.primaryColor,
                  ),
                  children: [
                    PdfReportCommonFormat.buildTableHeaderCell('Date'),
                    PdfReportCommonFormat.buildTableHeaderCell('Description'),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Related Category',
                    ),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Flow',
                      align: pw.TextAlign.center,
                    ),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Amount',
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                ...filteredTransactions.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final tx = entry.value;
                  final isToCategory = tx['toCategoryId'] == categoryId;
                  final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                  final relatedCat = isToCategory
                      ? tx['fromCategoryName']
                      : tx['toCategoryName'];
                  final rowColor = PdfReportCommonFormat.getAlternatingRowColor(
                    idx,
                  );

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(color: rowColor),
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatDate(tx['date']),
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        tx['description'] ?? 'N/A',
                      ),
                      PdfReportCommonFormat.buildTableCell(relatedCat ?? 'N/A'),
                      PdfReportCommonFormat.buildTableCell(
                        isToCategory ? 'IN' : 'OUT',
                        align: pw.TextAlign.center,
                        style: pw.TextStyle(
                          color: isToCategory
                              ? PdfReportCommonFormat.greenColor
                              : PdfReportCommonFormat.redColor,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(amount),
                        align: pw.TextAlign.right,
                      ),
                    ],
                  );
                }),
              ],
            ),
          ];
        },
        footer: (pw.Context context) =>
            PdfReportCommonFormat.buildPageFooter(context),
      ),
    );

    // Save and share
    final categoryNameSafe = (category.name ?? 'Category').replaceAll(
      RegExp(r'[^\w\-_]'),
      '_',
    );
    final fileName =
        'GeneralBehaviour_${categoryNameSafe}_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
    await PdfReportIO.saveAndSharePdf(pdf, fileName, 'Share Category Report');
  }
}
