import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/services/pdf/pdf_report_builder.dart';
import 'package:fintracker/services/pdf/pdf_report_io.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Generates a PDF report for any Category (My Account, Debtor, Creditor, General).
///
/// Layout adapts based on the parent type:
///
///  My Account → 6 KPI cards (full IN/OUT) + detailed analytics table + full history
///  Debtor     → 3 KPI cards (outflow focus) + debtor stats table + privacy-filtered history
///  Creditor   → 3 KPI cards (inflow focus) + creditor stats table + privacy-filtered history
///  General    → 3 KPI cards (simple balance) + privacy-filtered history
class PdfReportCategory {
  PdfReportCategory();

  /// Builds, saves, and shares the PDF report for [category].
  Future<void> generate({
    required CategoryModel category,
    required double displayBalance,         // pre-computed balance (already sign-adjusted)
    required List<Map<String, dynamic>> transactions, // all transactions for this category
    List<CategoryModel>? myAccountCategories, // for privacy filtering
  }) async {
    final categoryId = category.id;
    if (categoryId == null) return;

    // ── Determine category "personality" ──────────────────────────────────
    final bool isMyAccount = category.type?.isMyAccount == true;
    final bool isDebtor    = category.type?.behaviour == TypeBehaviour.debtor;
    final bool isCreditor  = category.type?.behaviour == TypeBehaviour.creditor;

    // ── Privacy filter (My Account categories see everything) ─────────────
    final filteredTx = isMyAccount
        ? transactions
        : ReportBuilder.filterOutMyAccount(
            transactions, myAccountCategories ?? []);

    // ── Statistics (computed from filtered transactions) ───────────────────
    final s = ReportBuilder.statsForCategory(filteredTx, categoryId);

    // ── Report title & subtitle ────────────────────────────────────────────
    final String title = isMyAccount ? 'My Account Category' : 'Category Report';
    final String subtitle = isMyAccount
        ? 'Personal Account Analysis'
        : '${category.name?.toUpperCase()} '
          '(${category.type?.name?.toUpperCase() ?? 'GENERAL'})';

    // ── Build PDF ──────────────────────────────────────────────────────────
    final pdf = pw.Document();

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(ReportBuilder.pageMargin),
      build: (context) => [
        // Header
        ReportBuilder.buildPageHeader(title, subtitle: subtitle),

        // Metadata
        ReportBuilder.buildMetadataRow(
          'Category',    category.name ?? 'N/A',
          'Parent Type', category.type?.name ?? 'N/A',
          label3: 'Transactions', value3: '${filteredTx.length}',
        ),
        if (category.description?.isNotEmpty == true) ...[
          pw.SizedBox(height: ReportBuilder.smallSpacing),
          ReportBuilder.buildDescription('Notes', category.description!),
        ],
        pw.SizedBox(height: ReportBuilder.smallSpacing),

        // ── KPI Cards ────────────────────────────────────────────────────────
        // My Account shows 6 cards (2 rows of 3): balance/inflows/outflows + netflow/avg
        if (isMyAccount) ...[
          ReportBuilder.buildKPIRow(
            'Balance',        ReportBuilder.fmtCurrency(displayBalance),
            'Total Inflows',  ReportBuilder.fmtCurrency(s.totalIn),
            'Total Outflows', ReportBuilder.fmtCurrency(s.totalOut),
          ),
          pw.SizedBox(height: 12),
          ReportBuilder.buildKPIRow(
            'Net Flow',    ReportBuilder.fmtCurrency(s.netFlow),
            'Avg Inflow',  ReportBuilder.fmtCurrency(s.avgIn),
            'Avg Outflow', ReportBuilder.fmtCurrency(s.avgOut),
          ),
        ]
        // Debtor: balance + total lent + total recovered
        else if (isDebtor) ...[
          pw.Row(children: [
            ReportBuilder.buildKPICard(
              'Outstanding', ReportBuilder.fmtCurrency(displayBalance)),
            pw.SizedBox(width: 12),
            ReportBuilder.buildKPICard(
              'Total Lent', ReportBuilder.fmtCurrency(s.totalOut)),
            pw.SizedBox(width: 12),
            ReportBuilder.buildKPICard(
              'Total Recovered', ReportBuilder.fmtCurrency(s.totalIn)),
          ]),
        ]
        // Creditor: balance + total received + total paid back
        else if (isCreditor) ...[
          pw.Row(children: [
            ReportBuilder.buildKPICard(
              'Outstanding', ReportBuilder.fmtCurrency(displayBalance)),
            pw.SizedBox(width: 12),
            ReportBuilder.buildKPICard(
              'Total Received', ReportBuilder.fmtCurrency(s.totalIn)),
            pw.SizedBox(width: 12),
            ReportBuilder.buildKPICard(
              'Total Paid Back', ReportBuilder.fmtCurrency(s.totalOut)),
          ]),
        ]
        // General: simple balance + inflow + outflow
        else ...[
          ReportBuilder.buildKPIRow(
            'Balance',        ReportBuilder.fmtCurrency(displayBalance),
            'Total Inflows',  ReportBuilder.fmtCurrency(s.totalIn),
            'Total Outflows', ReportBuilder.fmtCurrency(s.totalOut),
          ),
        ],

        pw.SizedBox(height: ReportBuilder.sectionSpacing),

        // ── Stats / Analytics Table ──────────────────────────────────────────
        // My Account: full two-sided analytics
        if (isMyAccount) ...[
          ReportBuilder.buildSectionTitle('Detailed Analytics'),
          pw.SizedBox(height: 10),
          ReportBuilder.buildStatsTable([
            StatsRow('Inflow Transaction Count',  '${s.inCount}'),
            StatsRow('Outflow Transaction Count', '${s.outCount}'),
            StatsRow(
              'Total Inflow',
              ReportBuilder.fmtCurrency(s.totalIn),
              style: pw.TextStyle(
                  color: ReportBuilder.greenColor,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8),
            ),
            StatsRow(
              'Total Outflow',
              ReportBuilder.fmtCurrency(s.totalOut),
              style: pw.TextStyle(
                  color: ReportBuilder.redColor,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8),
            ),
            StatsRow('Average Inflow',  ReportBuilder.fmtCurrency(s.avgIn)),
            StatsRow('Average Outflow', ReportBuilder.fmtCurrency(s.avgOut)),
            StatsRow('Largest Inflow',  ReportBuilder.fmtCurrency(s.maxIn)),
            StatsRow('Largest Outflow', ReportBuilder.fmtCurrency(s.maxOut)),
            StatsRow('Smallest Inflow',  ReportBuilder.fmtCurrency(s.minIn)),
            StatsRow('Smallest Outflow', ReportBuilder.fmtCurrency(s.minOut)),
            StatsRow(
              'Net Flow',
              ReportBuilder.fmtCurrency(s.netFlow),
              style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold, fontSize: 8),
            ),
          ]),
          pw.SizedBox(height: ReportBuilder.sectionSpacing),
        ]
        // Debtor: outflow-focused analysis
        else if (isDebtor) ...[
          ReportBuilder.buildSectionTitle('Debtor Analysis (Lending Focus)'),
          pw.SizedBox(height: 10),
          ReportBuilder.buildStatsTable([
            StatsRow(
              'Outstanding Amount',
              ReportBuilder.fmtCurrency(displayBalance),
              style: pw.TextStyle(
                  color: ReportBuilder.redColor,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8),
            ),
            StatsRow('Number of Times Lent',  '${s.outCount}'),
            StatsRow('Total Amount Lent',       ReportBuilder.fmtCurrency(s.totalOut)),
            StatsRow('Number of Recoveries',    '${s.inCount}'),
            StatsRow('Total Amount Recovered',  ReportBuilder.fmtCurrency(s.totalIn)),
            StatsRow(
              'Average Lending Amount',
              ReportBuilder.fmtCurrency(s.avgOut),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
            ),
            StatsRow('Largest Single Lending',  ReportBuilder.fmtCurrency(s.maxOut)),
            StatsRow('Smallest Single Lending', ReportBuilder.fmtCurrency(s.minOut)),
          ]),
          pw.SizedBox(height: ReportBuilder.sectionSpacing),
        ]
        // Creditor: inflow-focused analysis
        else if (isCreditor) ...[
          ReportBuilder.buildSectionTitle('Creditor Analysis (Collection Focus)'),
          pw.SizedBox(height: 10),
          ReportBuilder.buildStatsTable([
            StatsRow(
              'Outstanding Amount',
              ReportBuilder.fmtCurrency(displayBalance),
              style: pw.TextStyle(
                  color: ReportBuilder.greenColor,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8),
            ),
            StatsRow('Number of Times Received', '${s.inCount}'),
            StatsRow('Total Amount Received',      ReportBuilder.fmtCurrency(s.totalIn)),
            StatsRow('Number of Payments Made',    '${s.outCount}'),
            StatsRow('Total Amount Paid Back',     ReportBuilder.fmtCurrency(s.totalOut)),
            StatsRow(
              'Average Received Amount',
              ReportBuilder.fmtCurrency(s.avgIn),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
            ),
            StatsRow('Largest Single Receipt',  ReportBuilder.fmtCurrency(s.maxIn)),
            StatsRow('Smallest Single Receipt', ReportBuilder.fmtCurrency(s.minIn)),
          ]),
          pw.SizedBox(height: ReportBuilder.sectionSpacing),
        ],

        // ── Transaction History ──────────────────────────────────────────────
        ReportBuilder.buildSectionTitle('Transaction History'),
        pw.SizedBox(height: 10),
        ReportBuilder.buildCategoryTransactionsTable(filteredTx, categoryId),
      ],
      footer: ReportBuilder.buildPageFooter,
    ));

    // ── Save & Share ────────────────────────────────────────────────────────
    final safeName =
        (category.name ?? 'Category').replaceAll(RegExp(r'[^\w\-_]'), '_');
    final fileName =
        'Category_${safeName}_${ReportBuilder.fmtTimestamp()}.pdf';
    await PdfReportIO.saveAndSharePdf(
        pdf, fileName, 'Share Category Report');
  }
}
