import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';

class CsvService {
  static String _escapeCsv(String? text) {
    if (text == null) return '';
    final escaped = text.replaceAll('"', '""');
    if (escaped.contains(',') || escaped.contains('\n') || escaped.contains('"')) {
      return '"$escaped"';
    }
    return escaped;
  }

  static Future<void> exportCategoryTransactionsCsv({
    required CategoryModel category,
    required List<Map<String, dynamic>> transactions,
    required Map<int, String> categoryNames,
  }) async {
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
    final buffer = StringBuffer();

    buffer.writeln('Date,Type,Counterparty/Category,Amount,Description');

    for (final tx in transactions) {
      final rawDate = tx['date'];
      String dateStr = '';
      if (rawDate != null) {
        try {
          final dt = rawDate is DateTime ? rawDate : DateTime.parse(rawDate.toString());
          dateStr = dateFormat.format(dt);
        } catch (_) {
          dateStr = rawDate.toString();
        }
      }

      final toCatId = tx['toCategoryId'] as int?;
      final fromCatId = tx['fromCategoryId'] as int?;
      final isIncoming = toCatId == category.id;
      final typeStr = isIncoming ? 'Received/In' : 'Paid/Out';
      
      final otherId = isIncoming ? fromCatId : toCatId;
      final otherNameFromMap = isIncoming ? tx['fromCategoryName'] : tx['toCategoryName'];
      final otherName = otherNameFromMap?.toString() ??
          (otherId != null ? categoryNames[otherId] : null) ??
          'Unknown';
      
      final amt = tx['amount'];
      final amountStr = amt != null ? (amt is num ? amt.toDouble() : double.tryParse(amt.toString()) ?? 0.0).toStringAsFixed(2) : '0.00';
      final descStr = _escapeCsv(tx['description']?.toString());

      buffer.writeln('$dateStr,$typeStr,${_escapeCsv(otherName)},$amountStr,$descStr');
    }

    final dir = await getTemporaryDirectory();
    final cleanCategoryName = (category.name ?? 'Category').replaceAll(RegExp(r'[^\w\s-]'), '');
    final filePath = '${dir.path}/${cleanCategoryName}_Report.csv';
    final file = File(filePath);
    await file.writeAsString(buffer.toString());

    await Share.shareXFiles([XFile(filePath)], text: '${category.name} Report (CSV)');
  }

  static Future<void> exportTypeTransactionsCsv({
    required TypeModel type,
    required List<CategoryModel> categories,
    required Map<int, double> balances,
    required double totalBalance,
  }) async {
    final buffer = StringBuffer();
    buffer.writeln('Category,Balance');

    for (final cat in categories) {
      final name = _escapeCsv(cat.name ?? '');
      final bal = balances[cat.id] ?? 0.0;
      buffer.writeln('$name,${bal.toStringAsFixed(2)}');
    }
    buffer.writeln('Total,${totalBalance.toStringAsFixed(2)}');

    final dir = await getTemporaryDirectory();
    final cleanTypeName = (type.name ?? 'Type').replaceAll(RegExp(r'[^\w\s-]'), '');
    final filePath = '${dir.path}/${cleanTypeName}_Summary.csv';
    final file = File(filePath);
    await file.writeAsString(buffer.toString());

    await Share.shareXFiles([XFile(filePath)], text: '${type.name} Summary (CSV)');
  }
}
