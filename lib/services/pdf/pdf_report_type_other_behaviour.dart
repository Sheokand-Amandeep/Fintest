import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:fintracker/services/report_repository.dart';
import 'package:fintracker/services/pdf/pdf_report_io.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/models/category_model.dart';
import 'pdf_report_common_format.dart';

/// Generates PDF Type Reports for OTHER BEHAVIOUR types (Non-standard accounting types)
class PdfReportTypeOtherBehaviour {
  final ReportRepository _repository;

  PdfReportTypeOtherBehaviour([ReportRepository? repository])
    : _repository = repository ?? ReportRepository();

  Future<List<Map<String, dynamic>>> _fetchTransactionsForType(
    int typeId,
  ) async {
    return await _repository.fetchTransactionsForType(typeId);
  }

  /// Generates and shares a PDF report for OTHER BEHAVIOUR type
  Future<void> generateReport({
    required TypeModel type,
    required List<CategoryModel> categories,
    required Map<int, double> balances,
    required double typeBalance,
    List<CategoryModel>? myAccountCategories, // For privacy filtering
  }) async {
    final transactions = await _fetchTransactionsForType(type.id!);

    final pdf = pw.Document();

    // Calculate KPI Metrics via SQL summary aggregation
    final flowSummary = await _repository.fetchTypeFlowSummary(
      type.id!,
      categories.where((c) => c.id != null).map((c) => c.id!).toList(),
    );

    final totalInflow = (flowSummary['totalInflow'] as num?)?.toDouble() ?? 0.0;
    final totalOutflow =
        (flowSummary['totalOutflow'] as num?)?.toDouble() ?? 0.0;

    // Category aggregations
    final Map<int, double> catInflows = {};
    final Map<int, double> catOutflows = {};

    for (var tx in transactions) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      final fromId = tx['fromCategoryId'] as int?;
      final toId = tx['toCategoryId'] as int?;

      if (fromId != null && categories.any((c) => c.id == fromId)) {
        catOutflows[fromId] = (catOutflows[fromId] ?? 0.0) + amount;
      }
      if (toId != null && categories.any((c) => c.id == toId)) {
        catInflows[toId] = (catInflows[toId] ?? 0.0) + amount;
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(PdfReportCommonFormat.pageMargin),
        build: (pw.Context context) {
          return [
            PdfReportCommonFormat.buildPageHeader(
              'Special Type Analysis Report',
              subtitleText:
                  '${type.behaviour?.name.toUpperCase()} Type (Custom Classification)',
            ),

            // Metadata
            PdfReportCommonFormat.buildMetadataRow(
              'Type Name',
              type.name ?? 'N/A',
              'Classification',
              type.behaviour?.name.toUpperCase() ?? 'CUSTOM',
              label3: 'Categories Count',
              value3: '${categories.length}',
            ),
            pw.SizedBox(height: PdfReportCommonFormat.smallSpacing),

            // KPI Summary
            pw.Row(
              children: [
                PdfReportCommonFormat.buildKPICard(
                  'Type Balance',
                  PdfReportCommonFormat.formatCurrency(typeBalance),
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

            // Category Balances & Volumes Table
            PdfReportCommonFormat.buildSectionTitle(
              'Associated Categories & Balances',
            ),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfReportCommonFormat.borderColor,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(3),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(2),
                3: pw.FlexColumnWidth(2),
                4: pw.FlexColumnWidth(2.3),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfReportCommonFormat.primaryColor,
                  ),
                  children: [
                    PdfReportCommonFormat.buildTableHeaderCell('Category Name'),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Status',
                      align: pw.TextAlign.center,
                    ),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Total Inflow',
                      align: pw.TextAlign.right,
                    ),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Total Outflow',
                      align: pw.TextAlign.right,
                    ),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Net Balance',
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                ...categories.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final cat = entry.value;
                  final catBal = balances[cat.id] ?? 0.0;
                  final rowColor = PdfReportCommonFormat.getAlternatingRowColor(
                    idx,
                  );

                  return pw.TableRow(
                    decoration: pw.BoxDecoration(color: rowColor),
                    children: [
                      PdfReportCommonFormat.buildTableCell(cat.name ?? 'N/A'),
                      PdfReportCommonFormat.buildTableCell(
                        cat.isActive == true ? 'Active' : 'Hidden',
                        align: pw.TextAlign.center,
                        style: pw.TextStyle(
                          color: cat.isActive == true
                              ? PdfReportCommonFormat.greenColor
                              : PdfReportCommonFormat.labelColor,
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 8,
                        ),
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(
                          catInflows[cat.id] ?? 0.0,
                        ),
                        align: pw.TextAlign.right,
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(
                          catOutflows[cat.id] ?? 0.0,
                        ),
                        align: pw.TextAlign.right,
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(catBal),
                        align: pw.TextAlign.right,
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          color: catBal >= 0
                              ? PdfReportCommonFormat.greenColor
                              : PdfReportCommonFormat.redColor,
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            pw.SizedBox(height: PdfReportCommonFormat.sectionSpacing),

            // Recent Transactions
            PdfReportCommonFormat.buildSectionTitle(
              'Recent Transactions (Max 15)',
            ),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfReportCommonFormat.borderColor,
                width: 0.5,
              ),
              columnWidths: const {
                0: pw.FlexColumnWidth(2),
                1: pw.FlexColumnWidth(2.5),
                2: pw.FlexColumnWidth(2.5),
                3: pw.FlexColumnWidth(2.5),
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
                    PdfReportCommonFormat.buildTableHeaderCell('From Category'),
                    PdfReportCommonFormat.buildTableHeaderCell('To Category'),
                    PdfReportCommonFormat.buildTableHeaderCell(
                      'Amount',
                      align: pw.TextAlign.right,
                    ),
                  ],
                ),
                ...transactions.take(15).toList().asMap().entries.map((entry) {
                  final idx = entry.key;
                  final tx = entry.value;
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
                      PdfReportCommonFormat.buildTableCell(
                        tx['fromCategoryName'] ?? 'N/A',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        tx['toCategoryName'] ?? 'N/A',
                      ),
                      PdfReportCommonFormat.buildTableCell(
                        PdfReportCommonFormat.formatCurrency(
                          (tx['amount'] as num?)?.toDouble() ?? 0.0,
                        ),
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
    final typeNameSafe = (type.name ?? 'Type').replaceAll(
      RegExp(r'[^\w\-_]'),
      '_',
    );
    final fileName =
        'OtherBehaviour_${typeNameSafe}_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
    await PdfReportIO.saveAndSharePdf(
      pdf,
      fileName,
      'Share Special Type Report',
    );
  }
}
