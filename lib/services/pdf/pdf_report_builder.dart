import 'package:fintracker/models/category_model.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// ─────────────────────────────────────────────────────────────────────────────
// FORMAT CONFIGURATION
// ─────────────────────────────────────────────────────────────────────────────

/// Holds currency / date format settings used across all reports.
/// Override via [ReportBuilder.configure] at app startup if needed.
class ReportFormatConfig {
  final String currencyLocale;
  final String currencySymbol;
  final int decimalDigits;
  final String datePattern;
  final String dateTimePattern;

  const ReportFormatConfig({
    this.currencyLocale = 'en_IN',
    this.currencySymbol = 'Rs. ',
    this.decimalDigits = 2,
    this.datePattern = 'dd MMM yy',
    this.dateTimePattern = 'dd MMM yyyy HH:mm',
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// AGGREGATION RESULT TYPES
// ─────────────────────────────────────────────────────────────────────────────

/// Per-category inflow/outflow totals and transaction counts.
class CategoryAggregation {
  final Map<int, double> inflows;
  final Map<int, double> outflows;
  final Map<int, int> inCounts;
  final Map<int, int> outCounts;

  const CategoryAggregation({
    required this.inflows,
    required this.outflows,
    required this.inCounts,
    required this.outCounts,
  });
}

/// Full inflow/outflow statistics for a single category.
class CategoryStats {
  final double totalIn;
  final double totalOut;
  final int inCount;
  final int outCount;
  final double avgIn;
  final double avgOut;
  final double maxIn;
  final double minIn;
  final double maxOut;
  final double minOut;
  final double netFlow;

  const CategoryStats({
    required this.totalIn,
    required this.totalOut,
    required this.inCount,
    required this.outCount,
    required this.avgIn,
    required this.avgOut,
    required this.maxIn,
    required this.minIn,
    required this.maxOut,
    required this.minOut,
    required this.netFlow,
  });
}

/// A single row in a stats table.
class StatsRow {
  final String label;
  final String value;
  final pw.TextStyle? style;

  const StatsRow(this.label, this.value, {this.style});
}

// ─────────────────────────────────────────────────────────────────────────────
// REPORT BUILDER
// ─────────────────────────────────────────────────────────────────────────────

/// Central PDF report builder.
///
/// Every report is assembled from the static methods in this class.
/// To restyle all reports, only this file needs to change.
///
/// Three groups of responsibility:
///   • Formatting helpers   (currency, date, timestamp)
///   • PDF widget factories (header, footer, cards, tables)
///   • Data utilities       (privacy filter, aggregation, stats)
class ReportBuilder {
  // ── Color Palette ──────────────────────────────────────────────────────────
  static final PdfColor primaryColor = PdfColor.fromHex('#0F766E'); // Teal
  static final PdfColor textColor    = PdfColor.fromHex('#1E293B'); // Slate 800
  static final PdfColor labelColor   = PdfColor.fromHex('#64748B'); // Slate 500
  static final PdfColor borderColor  = PdfColor.fromHex('#E2E8F0'); // Slate 200
  static final PdfColor greenColor   = PdfColor.fromHex('#059669'); // Green
  static final PdfColor redColor     = PdfColor.fromHex('#DC2626'); // Red
  static final PdfColor altRowColor  = PdfColor.fromHex('#F8FAFC'); // Slate 50

  // ── Spacing ────────────────────────────────────────────────────────────────
  static const double pageMargin     = 36.0;
  static const double sectionSpacing = 24.0;
  static const double smallSpacing   = 12.0;

  // ── Format Configuration ───────────────────────────────────────────────────
  static ReportFormatConfig _config = const ReportFormatConfig();

  /// Override the default currency/date format at app startup.
  static void configure(ReportFormatConfig config) => _config = config;

  // ── Internal Formatters ────────────────────────────────────────────────────
  static NumberFormat get _currency => NumberFormat.currency(
        locale: _config.currencyLocale,
        symbol: _config.currencySymbol,
        decimalDigits: _config.decimalDigits,
      );

  static DateFormat get _date     => DateFormat(_config.datePattern);
  static DateFormat get _dateTime => DateFormat(_config.dateTimePattern);

  // ═══════════════════════════════════════════════════════════════════════════
  // FORMATTING HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Formats [amount] as a currency string (always positive).
  static String fmtCurrency(double amount) => _currency.format(amount.abs());

  /// Formats an ISO-8601 date string as a short date (e.g. "02 Jul 25").
  static String fmtDate(dynamic dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      return _date.format(DateTime.parse(dateStr.toString()));
    } catch (_) {
      return dateStr.toString();
    }
  }

  /// Returns the current date-time formatted for display in a report header.
  static String fmtNow() => _dateTime.format(DateTime.now());

  /// Returns a compact timestamp string safe for use in filenames.
  static String fmtTimestamp() =>
      DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());

  /// Alternating row background color for tables.
  static PdfColor rowColor(int index) =>
      index % 2 == 0 ? PdfColors.white : altRowColor;

  // ═══════════════════════════════════════════════════════════════════════════
  // PAGE-LEVEL WIDGETS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Standard report header: app brand, title, optional subtitle, timestamp.
  static pw.Widget buildPageHeader(String title, {String? subtitle}) {
    return pw.Column(children: [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'FINTRACKER',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: primaryColor,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: textColor,
                ),
              ),
              if (subtitle != null) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  subtitle,
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: labelColor,
                    fontStyle: pw.FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Generated:',
                style: pw.TextStyle(fontSize: 8, color: labelColor),
              ),
              pw.Text(
                fmtNow(),
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
      pw.Divider(color: borderColor, thickness: 1, height: 20),
    ]);
  }

  /// Standard page footer with "Page X of Y".
  static pw.Widget buildPageFooter(pw.Context context) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 20),
      child: pw.Text(
        'Page ${context.pageNumber} of ${context.pagesCount}',
        style: pw.TextStyle(fontSize: 8, color: labelColor),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SECTION WIDGETS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Bold section title with a short teal underline accent.
  static pw.Widget buildSectionTitle(String title) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 13,
            fontWeight: pw.FontWeight.bold,
            color: primaryColor,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Container(height: 1.5, width: 50, color: primaryColor),
      ],
    );
  }

  /// Two or three label/value pairs displayed side-by-side.
  static pw.Widget buildMetadataRow(
    String label1,
    String value1,
    String label2,
    String value2, {
    String? label3,
    String? value3,
  }) {
    pw.Widget item(String label, String value) => pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label,
                  style: pw.TextStyle(fontSize: 8, color: labelColor)),
              pw.Text(value,
                  style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                      color: textColor)),
            ],
          ),
        );

    return pw.Row(children: [
      item(label1, value1),
      item(label2, value2),
      if (label3 != null && value3 != null) item(label3, value3),
    ]);
  }

  /// A description/notes block with an italic body text.
  static pw.Widget buildDescription(String label, String text) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 8, color: labelColor)),
        pw.Text(
          text,
          style: pw.TextStyle(
              fontSize: 10, color: textColor, fontStyle: pw.FontStyle.italic),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // KPI CARDS
  // ═══════════════════════════════════════════════════════════════════════════

  /// A single KPI card. Wrap multiple cards in a [pw.Row] with [pw.SizedBox] gaps.
  static pw.Widget buildKPICard(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: altRowColor,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
          border: pw.Border.all(color: borderColor, width: 1),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label.toUpperCase(),
              style: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                  color: labelColor),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              value,
              style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: primaryColor),
            ),
          ],
        ),
      ),
    );
  }

  /// Convenience: a row of exactly 3 KPI cards.
  static pw.Widget buildKPIRow(
    String label1,
    String value1,
    String label2,
    String value2,
    String label3,
    String value3,
  ) {
    return pw.Row(children: [
      buildKPICard(label1, value1),
      pw.SizedBox(width: 12),
      buildKPICard(label2, value2),
      pw.SizedBox(width: 12),
      buildKPICard(label3, value3),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // INTERNAL TABLE CELL HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  static pw.Widget _headerCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: pw.Text(
          text,
          textAlign: align,
          style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white),
        ),
      );

  /// A standard body cell. Provide a custom [style] to override defaults.
  static pw.Widget buildCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    pw.TextStyle? style,
  }) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: pw.Text(
          text,
          textAlign: align,
          style: style ?? pw.TextStyle(fontSize: 8, color: textColor),
        ),
      );

  // ═══════════════════════════════════════════════════════════════════════════
  // REUSABLE TABLES
  // ═══════════════════════════════════════════════════════════════════════════

  /// Category summary table used in Type reports.
  ///
  /// Columns: Category Name | Status | Total Inflow | Total Outflow | Net Balance
  static pw.Widget buildCategoriesTable(
    List<CategoryModel> categories,
    Map<int, double> balances,
    Map<int, double> catInflows,
    Map<int, double> catOutflows,
  ) {
    return pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(1.2),
        2: pw.FlexColumnWidth(2),
        3: pw.FlexColumnWidth(2),
        4: pw.FlexColumnWidth(2.3),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: primaryColor),
          children: [
            _headerCell('Category Name'),
            _headerCell('Status', align: pw.TextAlign.center),
            _headerCell('Total Inflow', align: pw.TextAlign.right),
            _headerCell('Total Outflow', align: pw.TextAlign.right),
            _headerCell('Net Balance', align: pw.TextAlign.right),
          ],
        ),
        ...categories.asMap().entries.map((entry) {
          final idx = entry.key;
          final cat = entry.value;
          final bal = balances[cat.id] ?? 0.0;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: rowColor(idx)),
            children: [
              buildCell(cat.name ?? 'N/A'),
              buildCell(
                cat.isActive == true ? 'Active' : 'Hidden',
                align: pw.TextAlign.center,
                style: pw.TextStyle(
                  color: cat.isActive == true ? greenColor : labelColor,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8,
                ),
              ),
              buildCell(
                fmtCurrency(catInflows[cat.id] ?? 0.0),
                align: pw.TextAlign.right,
              ),
              buildCell(
                fmtCurrency(catOutflows[cat.id] ?? 0.0),
                align: pw.TextAlign.right,
              ),
              buildCell(
                fmtCurrency(bal),
                align: pw.TextAlign.right,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8,
                  color: bal >= 0 ? greenColor : redColor,
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  /// Transaction table for Type reports (shows From → To).
  ///
  /// Columns: Date | Description | From | To | Amount
  /// Shows up to [limit] rows (default 50).
  static pw.Widget buildTypeTransactionsTable(
    List<Map<String, dynamic>> transactions, {
    int limit = 50,
  }) {
    final rows = transactions.take(limit).toList();
    return pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(1.8),
        1: pw.FlexColumnWidth(2.5),
        2: pw.FlexColumnWidth(2.5),
        3: pw.FlexColumnWidth(2.5),
        4: pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: primaryColor),
          children: [
            _headerCell('Date'),
            _headerCell('Description'),
            _headerCell('From'),
            _headerCell('To'),
            _headerCell('Amount', align: pw.TextAlign.right),
          ],
        ),
        ...rows.asMap().entries.map((entry) {
          final idx = entry.key;
          final tx = entry.value;
          final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: rowColor(idx)),
            children: [
              buildCell(fmtDate(tx['date'])),
              buildCell(tx['description'] ?? 'N/A'),
              buildCell(tx['fromCategoryName'] ?? 'N/A'),
              buildCell(tx['toCategoryName'] ?? 'N/A'),
              buildCell(fmtCurrency(amount), align: pw.TextAlign.right),
            ],
          );
        }),
      ],
    );
  }

  /// Transaction table for Category reports (shows IN / OUT flow relative to the category).
  ///
  /// Columns: Date | Description | Related Category | Flow | Amount
  static pw.Widget buildCategoryTransactionsTable(
    List<Map<String, dynamic>> transactions,
    int categoryId,
  ) {
    return pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(1.8),
        1: pw.FlexColumnWidth(3),
        2: pw.FlexColumnWidth(3),
        3: pw.FlexColumnWidth(1.2),
        4: pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: primaryColor),
          children: [
            _headerCell('Date'),
            _headerCell('Description'),
            _headerCell('Related Category'),
            _headerCell('Flow', align: pw.TextAlign.center),
            _headerCell('Amount', align: pw.TextAlign.right),
          ],
        ),
        ...transactions.asMap().entries.map((entry) {
          final idx = entry.key;
          final tx = entry.value;
          final isInflow = tx['toCategoryId'] == categoryId;
          final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
          final relatedCat = isInflow
              ? (tx['fromCategoryName'] ?? 'N/A')
              : (tx['toCategoryName'] ?? 'N/A');
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: rowColor(idx)),
            children: [
              buildCell(fmtDate(tx['date'])),
              buildCell(tx['description'] ?? 'N/A'),
              buildCell(relatedCat),
              buildCell(
                isInflow ? 'IN' : 'OUT',
                align: pw.TextAlign.center,
                style: pw.TextStyle(
                  color: isInflow ? greenColor : redColor,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 8,
                ),
              ),
              buildCell(fmtCurrency(amount), align: pw.TextAlign.right),
            ],
          );
        }),
      ],
    );
  }

  /// Two-column Metric/Value stats table used in Category reports.
  static pw.Widget buildStatsTable(List<StatsRow> rows) {
    return pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.5),
      columnWidths: const {
        0: pw.FlexColumnWidth(3),
        1: pw.FlexColumnWidth(2),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: primaryColor),
          children: [
            _headerCell('Metric'),
            _headerCell('Value', align: pw.TextAlign.right),
          ],
        ),
        ...rows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: rowColor(idx)),
            children: [
              buildCell(row.label),
              buildCell(row.value, align: pw.TextAlign.right, style: row.style),
            ],
          );
        }),
      ],
    );
  }

  /// Average debit or credit analysis table used in Type reports.
  ///
  /// Only renders if at least one category has relevant transactions.
  /// Returns [pw.SizedBox] if the filtered list is empty (safe to spread into a list).
  static pw.Widget buildAverageAnalysisTable({
    required String title,
    required List<CategoryModel> categories,
    required Map<int, double> amounts,
    required Map<int, int> counts,
    required bool isOutflow, // true → debit analysis, false → credit analysis
  }) {
    final relevant = categories.where((c) => (counts[c.id] ?? 0) > 0).toList();
    if (relevant.isEmpty) return pw.SizedBox();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        buildSectionTitle(title),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(color: borderColor, width: 0.5),
          columnWidths: const {
            0: pw.FlexColumnWidth(3),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FlexColumnWidth(2.5),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: primaryColor),
              children: [
                _headerCell('Category Name'),
                _headerCell(
                  isOutflow ? 'Debit Count' : 'Credit Count',
                  align: pw.TextAlign.center,
                ),
                _headerCell(
                  isOutflow ? 'Total Outflow' : 'Total Inflow',
                  align: pw.TextAlign.right,
                ),
                _headerCell(
                  isOutflow ? 'Avg Per Debit' : 'Avg Per Credit',
                  align: pw.TextAlign.right,
                ),
              ],
            ),
            ...relevant.asMap().entries.map((entry) {
              final idx = entry.key;
              final cat = entry.value;
              final total = amounts[cat.id] ?? 0.0;
              final count = counts[cat.id] ?? 0;
              final avg = count > 0 ? total / count : 0.0;
              return pw.TableRow(
                decoration: pw.BoxDecoration(color: rowColor(idx)),
                children: [
                  buildCell(cat.name ?? 'N/A'),
                  buildCell('$count', align: pw.TextAlign.center),
                  buildCell(fmtCurrency(total), align: pw.TextAlign.right),
                  buildCell(
                    fmtCurrency(avg),
                    align: pw.TextAlign.right,
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 8,
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PRIVACY FILTER
  // ═══════════════════════════════════════════════════════════════════════════

  /// Removes any transaction where either the "from" or "to" category belongs
  /// to a My Account type.  Used when generating reports that may be shared
  /// with external parties (e.g., sharing a debtor statement).
  static List<Map<String, dynamic>> filterOutMyAccount(
    List<Map<String, dynamic>> transactions,
    List<CategoryModel> myAccountCategories,
  ) {
    if (myAccountCategories.isEmpty) return transactions;
    final ids = myAccountCategories
        .where((c) => c.id != null)
        .map((c) => c.id!)
        .toSet();
    return transactions.where((tx) {
      final from = tx['fromCategoryId'] as int?;
      final to   = tx['toCategoryId']   as int?;
      return !ids.contains(from) && !ids.contains(to);
    }).toList();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // AGGREGATION HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Computes per-category inflow / outflow totals and counts from a flat
  /// transaction list.  Only categories present in [categories] are tracked.
  static CategoryAggregation aggregateByCategory(
    List<Map<String, dynamic>> transactions,
    List<CategoryModel> categories,
  ) {
    final Map<int, double> inflows  = {};
    final Map<int, double> outflows = {};
    final Map<int, int>    inCnt   = {};
    final Map<int, int>    outCnt  = {};
    final catIds =
        categories.where((c) => c.id != null).map((c) => c.id!).toSet();

    for (final tx in transactions) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      final from   = tx['fromCategoryId'] as int?;
      final to     = tx['toCategoryId']   as int?;

      if (to != null && catIds.contains(to)) {
        inflows[to]  = (inflows[to]  ?? 0.0) + amount;
        inCnt[to]    = (inCnt[to]    ?? 0)   + 1;
      }
      if (from != null && catIds.contains(from)) {
        outflows[from] = (outflows[from] ?? 0.0) + amount;
        outCnt[from]   = (outCnt[from]   ?? 0)   + 1;
      }
    }

    return CategoryAggregation(
      inflows:  inflows,
      outflows: outflows,
      inCounts: inCnt,
      outCounts: outCnt,
    );
  }

  /// Computes full inflow/outflow statistics for a single category from a
  /// flat transaction list.
  static CategoryStats statsForCategory(
    List<Map<String, dynamic>> transactions,
    int categoryId,
  ) {
    double totalIn = 0, totalOut = 0;
    int inCount = 0, outCount = 0;
    final List<double> inAmounts  = [];
    final List<double> outAmounts = [];

    for (final tx in transactions) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      if (tx['toCategoryId']   == categoryId) {
        totalIn  += amount;
        inCount++;
        inAmounts.add(amount);
      }
      if (tx['fromCategoryId'] == categoryId) {
        totalOut += amount;
        outCount++;
        outAmounts.add(amount);
      }
    }

    double avg(List<double> l, double total) => l.isEmpty ? 0 : total / l.length;
    double max(List<double> l) =>
        l.isEmpty ? 0 : l.reduce((a, b) => a > b ? a : b);
    double min(List<double> l) =>
        l.isEmpty ? 0 : l.reduce((a, b) => a < b ? a : b);

    return CategoryStats(
      totalIn:  totalIn,
      totalOut: totalOut,
      inCount:  inCount,
      outCount: outCount,
      avgIn:    avg(inAmounts,  totalIn),
      avgOut:   avg(outAmounts, totalOut),
      maxIn:    max(inAmounts),
      minIn:    min(inAmounts),
      maxOut:   max(outAmounts),
      minOut:   min(outAmounts),
      netFlow:  totalIn - totalOut,
    );
  }
}
