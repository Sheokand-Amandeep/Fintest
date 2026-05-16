import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:fintracker/shared/services/database_service.dart';

class ExcelService {
  static Future<void> exportToExcel() async {
    final db = await DatabaseService.database;
    var excel = Excel.createExcel();

    // Export Type table
    var typeSheet = excel['Type'];
    var types = await db.query('type');
    typeSheet.appendRow([
      TextCellValue('id'),
      TextCellValue('name'),
      TextCellValue('behaviour'),
      TextCellValue('isMyAccount'),
      TextCellValue('isActive'),
    ]);
    for (var row in types) {
      typeSheet.appendRow([
        TextCellValue(row['id']?.toString() ?? ''),
        TextCellValue(row['name']?.toString() ?? ''),
        TextCellValue(row['behaviour']?.toString() ?? ''),
        TextCellValue(row['isMyAccount']?.toString() ?? ''),
        TextCellValue(row['isActive']?.toString() ?? ''),
      ]);
    }

    // Export Category table
    var categorySheet = excel['Category'];
    var categories = await db.query('category');
    categorySheet.appendRow([
      TextCellValue('id'),
      TextCellValue('name'),
      TextCellValue('typeId'),
      TextCellValue('description'),
      TextCellValue('isActive'),
      TextCellValue('createdAt'),
      TextCellValue('updatedAt'),
    ]);
    for (var row in categories) {
      categorySheet.appendRow([
        TextCellValue(row['id']?.toString() ?? ''),
        TextCellValue(row['name']?.toString() ?? ''),
        TextCellValue(row['typeId']?.toString() ?? ''),
        TextCellValue(row['description']?.toString() ?? ''),
        TextCellValue(row['isActive']?.toString() ?? ''),
        TextCellValue(row['createdAt']?.toString() ?? ''),
        TextCellValue(row['updatedAt']?.toString() ?? ''),
      ]);
    }

    // Export Transactions table
    var transactionsSheet = excel['Transactions'];
    var transactions = await db.query('transactions');
    transactionsSheet.appendRow([
      TextCellValue('id'),
      TextCellValue('date'),
      TextCellValue('fromCategoryId'),
      TextCellValue('amount'),
      TextCellValue('toCategoryId'),
      TextCellValue('description'),
      TextCellValue('isActive'),
      TextCellValue('createdAt'),
      TextCellValue('updatedAt'),
    ]);
    for (var row in transactions) {
      transactionsSheet.appendRow([
        TextCellValue(row['id']?.toString() ?? ''),
        TextCellValue(row['date']?.toString() ?? ''),
        TextCellValue(row['fromCategoryId']?.toString() ?? ''),
        TextCellValue(row['amount']?.toString() ?? ''),
        TextCellValue(row['toCategoryId']?.toString() ?? ''),
        TextCellValue(row['description']?.toString() ?? ''),
        TextCellValue(row['isActive']?.toString() ?? ''),
        TextCellValue(row['createdAt']?.toString() ?? ''),
        TextCellValue(row['updatedAt']?.toString() ?? ''),
      ]);
    }

    excel.delete('Sheet1'); // Remove default sheet now that others exist
    var fileBytes = excel.save();
    if (fileBytes != null) {
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/DatabaseBackup.xlsx';
      final file = File(path);
      await file.create(recursive: true);
      await file.writeAsBytes(fileBytes);
      await Share.shareXFiles([XFile(path)], text: 'Database Backup');
    }
  }

  static Future<void> importFromExcel() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      final bytes = await File(path).readAsBytes();
      final parsed = await compute(_parseExcelToRows, bytes);
      final db = await DatabaseService.database;

      await db.transaction((txn) async {
        // Import Type
        final typeRows = parsed['Type'];
        if (typeRows != null) {
          for (var i = 1; i < typeRows.length; i++) {
            final row = typeRows[i];
            if (row.isEmpty || row[0] == '') continue;
            final idStr = row.isNotEmpty ? row[0] : '';
            final name = row.length > 1 ? row[1] : '';
            final behaviour = row.length > 2 ? row[2] : '';
            final isMyAccount = row.length > 3 ? row[3] : '';
            final isActive = row.length > 4 ? row[4] : '';

            final data = {
              'id': int.tryParse(idStr),
              'name': name == '' ? null : name,
              'behaviour': behaviour == '' ? null : behaviour,
              'isMyAccount': int.tryParse(isMyAccount) ?? 0,
              'isActive': int.tryParse(isActive) ?? 1,
            };

            final existing = await txn.query(
              'type',
              where: 'id = ?',
              whereArgs: [data['id']],
            );
            if (existing.isNotEmpty) {
              await txn.update(
                'type',
                data,
                where: 'id = ?',
                whereArgs: [data['id']],
              );
            } else {
              await txn.insert('type', data);
            }
          }
        }

        // Import Category
        final categoryRows = parsed['Category'];
        if (categoryRows != null) {
          for (var i = 1; i < categoryRows.length; i++) {
            final row = categoryRows[i];
            if (row.isEmpty || row[0] == '') continue;
            final idStr = row.isNotEmpty ? row[0] : '';
            final name = row.length > 1 ? row[1] : '';
            final typeId = row.length > 2 ? row[2] : '';
            final description = row.length > 3 ? row[3] : '';
            final isActive = row.length > 4 ? row[4] : '';
            final createdAt = row.length > 5 ? row[5] : '';
            final updatedAt = row.length > 6 ? row[6] : '';

            final data = {
              'id': int.tryParse(idStr),
              'name': name == '' ? null : name,
              'typeId': int.tryParse(typeId),
              'description': description == '' ? null : description,
              'isActive': int.tryParse(isActive) ?? 1,
              'createdAt': createdAt == '' ? null : createdAt,
              'updatedAt': updatedAt == '' ? null : updatedAt,
            };

            final existing = await txn.query(
              'category',
              where: 'id = ?',
              whereArgs: [data['id']],
            );
            if (existing.isNotEmpty) {
              await txn.update(
                'category',
                data,
                where: 'id = ?',
                whereArgs: [data['id']],
              );
            } else {
              await txn.insert('category', data);
            }
          }
        }

        // Import Transactions
        final txRows = parsed['Transactions'];
        if (txRows != null) {
          for (var i = 1; i < txRows.length; i++) {
            final row = txRows[i];
            if (row.isEmpty || row[0] == '') continue;
            final idStr = row.isNotEmpty ? row[0] : '';
            final date = row.length > 1 ? row[1] : '';
            final fromCategoryId = row.length > 2 ? row[2] : '';
            final amount = row.length > 3 ? row[3] : '';
            final toCategoryId = row.length > 4 ? row[4] : '';
            final description = row.length > 5 ? row[5] : '';
            final isActive = row.length > 6 ? row[6] : '';
            final createdAt = row.length > 7 ? row[7] : '';
            final updatedAt = row.length > 8 ? row[8] : '';

            final data = {
              'id': int.tryParse(idStr),
              'date': date == '' ? null : date,
              'fromCategoryId': int.tryParse(fromCategoryId),
              'amount': double.tryParse(amount) ?? 0.0,
              'toCategoryId': int.tryParse(toCategoryId),
              'description': description == '' ? null : description,
              'isActive': int.tryParse(isActive) ?? 1,
              'createdAt': createdAt == '' ? null : createdAt,
              'updatedAt': updatedAt == '' ? null : updatedAt,
            };

            final existing = await txn.query(
              'transactions',
              where: 'id = ?',
              whereArgs: [data['id']],
            );
            if (existing.isNotEmpty) {
              await txn.update(
                'transactions',
                data,
                where: 'id = ?',
                whereArgs: [data['id']],
              );
            } else {
              await txn.insert('transactions', data);
            }
          }
        }
      });
    }
  }
}

// Runs on a background isolate to parse Excel into serializable rows.
Map<String, List<List<String>>> _parseExcelToRows(Uint8List bytes) {
  final excel = Excel.decodeBytes(bytes);
  final Map<String, List<List<String>>> parsed = {};
  for (final tableName in excel.tables.keys) {
    final table = excel.tables[tableName];
    if (table == null) continue;
    final List<List<String>> rows = [];
    for (var r = 0; r < table.maxRows; r++) {
      final rawRow = table.row(r);
      final List<String> rowVals = rawRow.map((cell) {
        if (cell == null || cell.value == null) return '';
        return cell.value.toString();
      }).toList();
      rows.add(rowVals);
    }
    parsed[tableName] = rows;
  }
  return parsed;
}

