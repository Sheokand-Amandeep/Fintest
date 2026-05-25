import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:fintracker/services/pdf/pdf_report_io.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/services/pdf/pdf_report_filter_utils.dart';
import 'pdf_report_common_format.dart';

/// Generates PDF Category Reports for MY ACCOUNT categories
/// DATA-INTENSIVE: Shows maximum data and analytics for personal financial tracking
class PdfReportCategoryMyAccount {
  PdfReportCategoryMyAccount();

  /// Generates and shares a PDF report for MY ACCOUNT category
  Future<void> generateReport({
    required CategoryModel category,
    required double displayBalance,
    required List<Map<String, dynamic>> transactions,
  }) async {
    final pdf = pw.Document();

    final categoryId = category.id;
    if (categoryId == null) return;

    // Calculate comprehensive statistics
    final stats = PdfReportFilterUtils.calculateTransactionStats(
      transactions,
      categoryId,
    );

    final totalInflow = stats['totalInflow'] as double;
    final totalOutflow = stats['totalOutflow'] as double;
    final inflowCount = stats['inflowCount'] as int;
    final outflowCount = stats['outflowCount'] as int;
    final avgInflow = stats['avgInflow'] as double;
    final avgOutflow = stats['avgOutflow'] as double;
    final maxInflow = stats['maxInflow'] as double;
    final maxOutflow = stats['maxOutflow'] as double;
    final minInflow = stats['minInflow'] as double;
    final minOutflow = stats['minOutflow'] as double;
    final netFlow = stats['netFlow'] as double;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(PdfReportCommonFormat.pageMargin),
        build: (pw.Context context) {
          return [
            PdfReportCommonFormat.buildPageHeader(
              'My Account Category Report',
              subtitleText: 'Personal Account Category Analysis',
            ),

            // Metadata
            PdfReportCommonFormat.buildMetadataRow(
              'Category Name',
              category.name ?? 'N/A',
              'Parent Type',
              category.type?.name ?? 'N/A',
              label3: 'Total Transactions',
              value3: '${transactions.length}',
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

            // KPI Summary - Enhanced with more metrics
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
            pw.SizedBox(height: 12),
            pw.Row(
              children: [
                PdfReportCommonFormat.buildKPICard(
                  'Net Flow',
                  PdfReportCommonFormat.formatCurrency(netFlow),
                ),
                pw.SizedBox(width: 12),
                PdfReportCommonFormat.buildKPICard(
                  'Avg Inflow',
                  PdfReportCommonFormat.formatCurrency(avgInflow),
                ),
                pw.SizedBox(width: 12),
                PdfReportCommonFormat.buildKPICard(
                  'Avg Outflow',
                  PdfReportCommonFormat.formatCurrency(avgOutflow),
                ),
              ],
            ),
            pw.SizedBox(height: PdfReportCommonFormat.sectionSpacing),

            // Comprehensive Statistics Table
            PdfReportCommonFormat.buildSectionTitle('Detailed Analytics'),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfReportCommonFormat.borderColor,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.5),
                1: pw.FlexColumnWidth(1.5),
                2: pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfReportCommonFormat.primaryColor,
                  ),
                  children: [
                    PdfReportCommonFormat.buildTableHeaderCell('Metric'),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Inflow',
                      align: pw.TextAlign.right,
                    ),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Outflow',
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    PdfReportCommonFormat.buildTableCell('Transaction Count'),
                    PdfReportCommonFormat.buildTableCell(
                      '$inflowCount',
                      align: pw.TextAlign.right,
                    ),
                    PdfReportCommonFormat.buildTableCell(
                      '$outflowCount',
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    PdfReportCommonFormat.buildTableCell('Total Amount'),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(totalInflow),
                      align: pw.TextAlign.right,
                      style: pw.TextStyle(
                        color: PdfReportCommonFormat.greenColor,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(totalOutflow),
                      align: pw.TextAlign.right,
                      style: pw.TextStyle(
                        color: PdfReportCommonFormat.redColor,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    PdfReportCommonFormat.buildTableCell('Average Amount'),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(avgInflow),
                      align: pw.TextAlign.right,
                    ),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(avgOutflow),
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    PdfReportCommonFormat.buildTableCell('Maximum Amount'),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(maxInflow),
                      align: pw.TextAlign.right,
                    ),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(maxOutflow),
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    PdfReportCommonFormat.buildTableCell('Minimum Amount'),
                    PdfReportCommonFormat.buildTableCell(
                      PdfReportCommonFormat.formatCurrency(minInflow),
                      align: pw.TextAlign.right,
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

            // Transaction History
            PdfReportCommonFormat.buildSectionTitle('Transaction History'),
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
                ...transactions.asMap().entries.map((entry) {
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
        'MyAccount_${categoryNameSafe}_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
    await PdfReportIO.saveAndSharePdf(
      pdf,
      fileName,
      'Share My Account Category Report',
    );
  }
}
