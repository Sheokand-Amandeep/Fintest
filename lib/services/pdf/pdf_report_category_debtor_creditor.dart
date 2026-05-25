import 'package:fintracker/services/pdf/pdf_report_io.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/services/pdf/pdf_report_filter_utils.dart';
import 'pdf_report_common_format.dart';

/// Generates PDF Category Reports with specialized Debtor/Creditor behavior analysis
/// PRIVACY: Filters out My Account transactions when sharing with external parties
class PdfReportCategoryDebtorCreditor {
  PdfReportCategoryDebtorCreditor();

  /// Generates and shares a PDF report for DEBTOR/CREDITOR category
  Future<void> generateReport({
    required CategoryModel category,
    required double displayBalance,
    required List<Map<String, dynamic>> transactions,
    List<CategoryModel>? myAccountCategories, // For privacy filtering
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
    int inflowCount = 0;
    int outflowCount = 0;

    final List<double> creditAmounts = [];
    final List<double> debitAmounts = [];

    for (var tx in filteredTransactions) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      if (tx['toCategoryId'] == categoryId) {
        totalInflow += amount;
        inflowCount++;
        creditAmounts.add(amount);
      } else if (tx['fromCategoryId'] == categoryId) {
        totalOutflow += amount;
        outflowCount++;
        debitAmounts.add(amount);
      }
    }

    // Calculate Statistics
    double avgOutflow = debitAmounts.isNotEmpty
        ? totalOutflow / debitAmounts.length
        : 0.0;
    double maxOutflow = debitAmounts.isNotEmpty
        ? debitAmounts.reduce((a, b) => a > b ? a : b)
        : 0.0;
    double minOutflow = debitAmounts.isNotEmpty
        ? debitAmounts.reduce((a, b) => a < b ? a : b)
        : 0.0;

    double avgInflow = creditAmounts.isNotEmpty
        ? totalInflow / creditAmounts.length
        : 0.0;
    double maxInflow = creditAmounts.isNotEmpty
        ? creditAmounts.reduce((a, b) => a > b ? a : b)
        : 0.0;
    double minInflow = creditAmounts.isNotEmpty
        ? creditAmounts.reduce((a, b) => a < b ? a : b)
        : 0.0;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(PdfReportCommonFormat.pageMargin),
        build: (pw.Context context) {
          return [
            PdfReportCommonFormat.buildPageHeader(
              'Financial Category Report',
              subtitleText:
                  '${category.name?.toUpperCase()} (${category.type?.name?.toUpperCase()})',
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
              ],
            ),
            pw.SizedBox(height: PdfReportCommonFormat.sectionSpacing),

            // ONE-WAY ANALYSIS: For Creditor, focus on Inflows (Credit)
            // For Debtor, focus on Outflows (Debit)
            if (category.type?.behaviour == TypeBehaviour.debtor) ...[
              PdfReportCommonFormat.buildSectionTitle(
                'Debtor Analysis (Outflow Focus)',
              ),
              pw.SizedBox(height: 10),
              pw.Table(
                border: pw.TableBorder.all(
                  color: PdfReportCommonFormat.borderColor,
                  width: 0.5,
                ),
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfReportCommonFormat.primaryColor,
                    ),
                    children: [
                      PdfReportCommonFormat.buildTableHeaderCell('Metric'),
                      PdfReportCommonFormat.buildTableHeaderCell(
                        'Value',
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Total Outstanding Amount',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(displayBalance),
                        align: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          color: PdfReportCommonFormat.redColor,
                        ),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Outflow (Debit) Transaction Count',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        '$outflowCount',
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Average Outflow per Transaction',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(avgOutflow),
                        align: pw.TextAlign.right,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Largest Single Outflow (Max)',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(maxOutflow),
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Smallest Single Outflow (Min)',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(minOutflow),
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: PdfReportCommonFormat.sectionSpacing),
            ],

            // ONE-WAY ANALYSIS: For Creditor, focus on Inflows (Credit)
            if (category.type?.behaviour == TypeBehaviour.creditor) ...[
              PdfReportCommonFormat.buildSectionTitle(
                'Creditor Analysis (Inflow Focus)',
              ),
              pw.SizedBox(height: 10),
              pw.Table(
                border: pw.TableBorder.all(
                  color: PdfReportCommonFormat.borderColor,
                  width: 0.5,
                ),
                children: [
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      color: PdfReportCommonFormat.primaryColor,
                    ),
                    children: [
                      PdfReportCommonFormat.buildTableHeaderCell('Metric'),
                      PdfReportCommonFormat.buildTableHeaderCell(
                        'Value',
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Total Receivable Amount',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(displayBalance),
                        align: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          color: PdfReportCommonFormat.greenColor,
                        ),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Inflow (Credit) Transaction Count',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        '$inflowCount',
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Average Inflow per Transaction',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(avgInflow),
                        align: pw.TextAlign.right,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Largest Single Inflow (Max)',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(maxInflow),
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      PdfReportCommonFormat.buildTableCell(
                        'Smallest Single Inflow (Min)',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(minInflow),
                        align: pw.TextAlign.right,
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: PdfReportCommonFormat.sectionSpacing),
            ],

            // Transaction History
            PdfReportCommonFormat.buildSectionTitle('Transaction History Logs'),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfReportCommonFormat.borderColor,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.5),
                1: pw.FlexColumnWidth(1.5),
                2: pw.FlexColumnWidth(4),
                // 3: pw.FlexColumnWidth(1.5),
                4: pw.FlexColumnWidth(3),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfReportCommonFormat.primaryColor,
                  ),
                  children: [
                    PdfReportCommonFormat.buildTableHeaderCell('Date'),
                    PdfReportCommonFormat.buildTableHeaderCell('Account'),
                    PdfReportCommonFormat.buildTableHeaderCell('Description'),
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
                      PdfReportCommonFormat.buildTableCell(relatedCat ?? 'N/A'),
                      PdfReportCommonFormat.buildTableCell(
                        tx['description'] ?? 'N/A',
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
        '${categoryNameSafe}_${DateFormat('MMMdd_HHmmss').format(DateTime.now())}.pdf';
    await PdfReportIO.saveAndSharePdf(pdf, fileName, 'Share Category Report');
  }
}
