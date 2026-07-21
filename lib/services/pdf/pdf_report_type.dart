import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/services/pdf/pdf_report_builder.dart';
import 'package:fintracker/services/pdf/pdf_report_io.dart';
import 'package:fintracker/services/report_repository.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Generates a PDF report for any Type (My Account, Debtor, Creditor, General).
///
/// All variants share the same layout structure — the content adapts based on
/// the type's [isMyAccount] flag and [TypeBehaviour]:
///
///   1. Page header (title changes per type)
///   2. Metadata row (type name, behaviour, category count)
///   3. KPI cards  (balance, total inflows, total outflows)
///   4. Categories & Balances table
///   5. [conditional] Average Debit analysis   (hidden for creditor-only types)
///   6. [conditional] Average Credit analysis  (hidden for debtor-only types)
///   7. Recent Transactions table (privacy-filtered for non-myAccount types)
class PdfReportType {
  final ReportRepository _repo;

  PdfReportType([ReportRepository? repo]) : _repo = repo ?? ReportRepository();

  /// Builds, saves, and shares the PDF report for [type].
  Future<void> generate({
    required TypeModel type,
    required List<CategoryModel> categories,
    required Map<int, double> balances,  // pre-computed balance per category id
    required double typeBalance,          // pre-computed balance for the whole type
    List<CategoryModel>? myAccountCategories, // used for privacy filtering
  }) async {
    final typeId = type.id!;

    // ── 1. Fetch transactions from DB ──────────────────────────────────────
    final allTransactions = await _repo.fetchTransactionsForType(typeId);

    // ── 2. Privacy filter (skip for My Account types — no secrets there) ──
    final transactions = type.isMyAccount == true
        ? allTransactions
        : ReportBuilder.filterOutMyAccount(
            allTransactions, myAccountCategories ?? []);

    // ── 3. Per-category aggregation ────────────────────────────────────────
    final agg = ReportBuilder.aggregateByCategory(transactions, categories);

    // ── 4. Type-level totals from DB (more accurate than summing filtered list)
    final flow = await _repo.fetchTypeFlowSummary(
      typeId,
      categories.where((c) => c.id != null).map((c) => c.id!).toList(),
    );
    final totalInflow  = (flow['totalInflow']  as num?)?.toDouble() ?? 0.0;
    final totalOutflow = (flow['totalOutflow'] as num?)?.toDouble() ?? 0.0;

    // ── 5. Determine report title & which analysis sections to show ────────
    final bool isMyAccount    = type.isMyAccount == true;
    final bool isDebtor       = type.behaviour == TypeBehaviour.debtor;
    final bool isCreditor     = type.behaviour == TypeBehaviour.creditor;
    final bool showDebitAnal  = !isCreditor; // skip debit table if purely creditor
    final bool showCreditAnal = !isDebtor;   // skip credit table if purely debtor

    final String title = isMyAccount
        ? 'My Account Type Summary'
        : 'Type Analysis Report';
    final String subtitle = isMyAccount
        ? 'Personal Financial Account'
        : '${type.behaviour?.name.toUpperCase() ?? 'GENERAL'} Type';

    // ── 6. Build PDF ───────────────────────────────────────────────────────
    final pdf = pw.Document();

    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(ReportBuilder.pageMargin),
      build: (context) => [
        // Header
        ReportBuilder.buildPageHeader(title, subtitle: subtitle),

        // Metadata
        ReportBuilder.buildMetadataRow(
          'Type Name',  type.name ?? 'N/A',
          'Behaviour',  type.behaviour?.name.toUpperCase() ?? 'N/A',
          label3: 'Categories', value3: '${categories.length}',
        ),
        pw.SizedBox(height: ReportBuilder.smallSpacing),

        // KPI Cards
        ReportBuilder.buildKPIRow(
          'Balance',        ReportBuilder.fmtCurrency(typeBalance),
          'Total Inflows',  ReportBuilder.fmtCurrency(totalInflow),
          'Total Outflows', ReportBuilder.fmtCurrency(totalOutflow),
        ),
        pw.SizedBox(height: ReportBuilder.sectionSpacing),

        // Categories & Balances table
        ReportBuilder.buildSectionTitle('Categories & Balances'),
        pw.SizedBox(height: 10),
        ReportBuilder.buildCategoriesTable(
          categories, balances, agg.inflows, agg.outflows),
        pw.SizedBox(height: ReportBuilder.sectionSpacing),

        // Average Debit Analysis (skipped for creditor-only types)
        if (showDebitAnal) ...[
          ReportBuilder.buildAverageAnalysisTable(
            title: 'Average Debit Analysis',
            categories: categories,
            amounts: agg.outflows,
            counts: agg.outCounts,
            isOutflow: true,
          ),
          pw.SizedBox(height: ReportBuilder.sectionSpacing),
        ],

        // Average Credit Analysis (skipped for debtor-only types)
        if (showCreditAnal) ...[
          ReportBuilder.buildAverageAnalysisTable(
            title: 'Average Credit Analysis',
            categories: categories,
            amounts: agg.inflows,
            counts: agg.inCounts,
            isOutflow: false,
          ),
          pw.SizedBox(height: ReportBuilder.sectionSpacing),
        ],

        // Recent Transactions
        ReportBuilder.buildSectionTitle('Recent Transactions (Max 50)'),
        pw.SizedBox(height: 10),
        ReportBuilder.buildTypeTransactionsTable(transactions),
      ],
      footer: ReportBuilder.buildPageFooter,
    ));

    // ── 7. Save & Share ────────────────────────────────────────────────────
    final safeName =
        (type.name ?? 'Type').replaceAll(RegExp(r'[^\w\-_]'), '_');
    final fileName = 'Type_${safeName}_${ReportBuilder.fmtTimestamp()}.pdf';
    await PdfReportIO.saveAndSharePdf(pdf, fileName, 'Share Type Report');
  }
}
