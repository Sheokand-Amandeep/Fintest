import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Configuration for PDF formatting values used across reports.
class PdfReportFormatConfig {
  final String currencyLocale;
  final String currencySymbol;
  final int decimalDigits;
  final String datePattern;
  final String dateTimePattern;

  const PdfReportFormatConfig({
    this.currencyLocale = 'en_IN',
    this.currencySymbol = 'Rs. ',
    this.decimalDigits = 2,
    this.datePattern = 'dd MMM yy',
    this.dateTimePattern = 'dd MMM yyyy HH:mm',
  });
}

/// Common styling, colors, and formatting utilities shared across all PDF reports
class PdfReportCommonFormat {
  // ==================== Color Palette ====================
  static final primaryColor = PdfColor.fromHex('#0F766E'); // Teal
  static final textColor = PdfColor.fromHex('#1E293B'); // Slate 800
  static final labelColor = PdfColor.fromHex('#64748B'); // Slate 500
  static final borderColor = PdfColor.fromHex('#E2E8F0'); // Slate 200
  static final greenColor = PdfColor.fromHex('#059669'); // Green
  static final redColor = PdfColor.fromHex('#DC2626'); // Red
  static final alternatRowColor = PdfColor.fromHex('#F8FAFC'); // Slate 50

  // ==================== Page Format Constants ====================
  static const pageMargin = 36.0;
  static const sectionSpacing = 24.0;
  static const smallSpacing = 12.0;
  static const dividerHeight = 20.0;

  // ==================== Format Configuration ====================
  static PdfReportFormatConfig _formatConfig = const PdfReportFormatConfig();

  static void configure(PdfReportFormatConfig config) {
    _formatConfig = config;
  }

  static NumberFormat get _currencyFormat => NumberFormat.currency(
    locale: _formatConfig.currencyLocale,
    symbol: _formatConfig.currencySymbol,
    decimalDigits: _formatConfig.decimalDigits,
  );

  static DateFormat get _dateFormat => DateFormat(_formatConfig.datePattern);

  static DateFormat get _dateTimeFormat =>
      DateFormat(_formatConfig.dateTimePattern);

  // ==================== Currency Formatting ====================
  static String formatCurrency(double amount) {
    return _currencyFormat.format(amount.abs());
  }

  // ==================== Date Formatting ====================
  static String formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return _dateFormat.format(date);
    } catch (_) {
      return dateStr;
    }
  }

  static String formatDateWithTime(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return _dateTimeFormat.format(date);
    } catch (_) {
      return dateStr;
    }
  }

  // ==================== PDF Widgets - Headers & Titles ====================
  /// Builds the standard page header with app branding, title, and generation timestamp
  static pw.Widget buildPageHeader(
    String reportTitle, {
    String appBranding = 'FINTRACKER',
    String? subtitleText,
  }) {
    return pw.Column(
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  appBranding,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  reportTitle,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                    color: textColor,
                  ),
                ),
                if (subtitleText != null) ...[
                  pw.SizedBox(height: 2),
                  pw.Text(
                    subtitleText,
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
                  'Date Generated:',
                  style: pw.TextStyle(fontSize: 8, color: labelColor),
                ),
                pw.Text(
                  _dateTimeFormat.format(DateTime.now()),
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
        pw.Divider(color: borderColor, thickness: 1, height: dividerHeight),
      ],
    );
  }

  /// Builds a section title with an underline accent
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

  // ==================== PDF Widgets - KPI Cards ====================
  /// Builds a styled KPI metric card for key statistics display
  static pw.Widget buildKPICard(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: alternatRowColor,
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
                color: labelColor,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: primaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== PDF Widgets - Table Components ====================
  /// Builds a styled table header cell with white text on colored background
  static pw.Widget buildTableHeaderCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      ),
    );
  }

  /// Builds a standard table cell with optional styling
  static pw.Widget buildTableCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
    pw.TextStyle? style,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(
        text,
        textAlign: align,
        style: style ?? pw.TextStyle(fontSize: 8, color: textColor),
      ),
    );
  }

  /// Builds a two-column metadata row (typically used in headers)
  static pw.Widget buildMetadataRow(
    String label1,
    String value1,
    String label2,
    String value2, {
    String? label3,
    String? value3,
  }) {
    final items = [
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label1,
              style: pw.TextStyle(fontSize: 8, color: labelColor),
            ),
            pw.Text(
              value1,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label2,
              style: pw.TextStyle(fontSize: 8, color: labelColor),
            ),
            pw.Text(
              value2,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    ];

    if (label3 != null && value3 != null) {
      items.add(
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                label3,
                style: pw.TextStyle(fontSize: 8, color: labelColor),
              ),
              pw.Text(
                value3,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return pw.Row(children: items);
  }

  /// Builds a description/notes section with label and italic text
  static pw.Widget buildDescriptionSection(String label, String description) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 8, color: labelColor)),
        pw.Text(
          description,
          style: pw.TextStyle(
            fontSize: 10,
            color: textColor,
            fontStyle: pw.FontStyle.italic,
          ),
        ),
      ],
    );
  }

  // ==================== PDF Widgets - Page Footer ====================
  /// Builds a standard page footer with page numbering
  static pw.Widget buildPageFooter(pw.Context context, {String? customText}) {
    return pw.Container(
      alignment: pw.Alignment.centerRight,
      margin: const pw.EdgeInsets.only(top: 20),
      child: pw.Text(
        customText ?? 'Page ${context.pageNumber} of ${context.pagesCount}',
        style: pw.TextStyle(fontSize: 8, color: labelColor),
      ),
    );
  }

  // ==================== Utility - Row Color Alternation ====================
  /// Returns alternating row colors for better table readability
  static PdfColor getAlternatingRowColor(int index) {
    return index % 2 == 0 ? PdfColors.white : alternatRowColor;
  }
}
