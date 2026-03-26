import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'database_service.dart';

class ExcelService {
  static Future<void> exportToExcel() async {
    final db = await DatabaseService.database;
    var excel = Excel.createExcel();
    excel.delete('Sheet1'); // Remove default sheet

    // Export Type table
    var typeSheet = excel['Type'];
    var types = await db.query('type');
    typeSheet.appendRow([
      TextCellValue('id'),
      TextCellValue('name'),
      TextCellValue('behaviour'),
      TextCellValue('isMyAccount'),
      TextCellValue('upi'),
      TextCellValue('isActive')
    ]);
    for (var row in types) {
      typeSheet.appendRow([
        TextCellValue(row['id']?.toString() ?? ''),
        TextCellValue(row['name']?.toString() ?? ''),
        TextCellValue(row['behaviour']?.toString() ?? ''),
        TextCellValue(row['isMyAccount']?.toString() ?? ''),
        TextCellValue(row['upi']?.toString() ?? ''),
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
      TextCellValue('type'),
      TextCellValue('startvalue'),
      TextCellValue('description'),
      TextCellValue('upiId'),
      TextCellValue('defaultToCategoryId'),
      TextCellValue('defaultFromCategoryId'),
      TextCellValue('isActive'),
      TextCellValue('createdAt'),
      TextCellValue('updatedAt'),
    ]);
    for (var row in categories) {
      categorySheet.appendRow([
        TextCellValue(row['id']?.toString() ?? ''),
        TextCellValue(row['name']?.toString() ?? ''),
        TextCellValue(row['typeId']?.toString() ?? ''),
        TextCellValue(row['type']?.toString() ?? ''),
        TextCellValue(row['startvalue']?.toString() ?? ''),
        TextCellValue(row['description']?.toString() ?? ''),
        TextCellValue(row['upiId']?.toString() ?? ''),
        TextCellValue(row['defaultToCategoryId']?.toString() ?? ''),
        TextCellValue(row['defaultFromCategoryId']?.toString() ?? ''),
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
      TextCellValue('type'),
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
        TextCellValue(row['type']?.toString() ?? ''),
        TextCellValue(row['fromCategoryId']?.toString() ?? ''),
        TextCellValue(row['amount']?.toString() ?? ''),
        TextCellValue(row['toCategoryId']?.toString() ?? ''),
        TextCellValue(row['description']?.toString() ?? ''),
        TextCellValue(row['isActive']?.toString() ?? ''),
        TextCellValue(row['createdAt']?.toString() ?? ''),
        TextCellValue(row['updatedAt']?.toString() ?? ''),
      ]);
    }

    var fileBytes = excel.save();
    if (fileBytes != null) {
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/DatabaseBackup.xlsx';
      File(path)
        ..createSync(recursive: true)
        ..writeAsBytesSync(fileBytes);
      await Share.shareXFiles([XFile(path)], text: 'Database Backup');
    }
  }

  static Future<void> importFromExcel() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    if (result != null && result.files.single.path != null) {
      var bytes = File(result.files.single.path!).readAsBytesSync();
      var excel = Excel.decodeBytes(bytes);
      final db = await DatabaseService.database;

      await db.transaction((txn) async {
        // Import Type
        var typeSheet = excel.tables['Type'];
        if (typeSheet != null) {
          for (var i = 1; i < typeSheet.maxRows; i++) {
            var row = typeSheet.row(i);
            if (row.isEmpty || row[0] == null) continue;
            var id = _parseCell(row[0]);
            var name = _parseCell(row[1]);
            var behaviour = _parseCell(row[2]);
            var isMyAccount = _parseCell(row[3]);
            var upi = _parseCell(row[4]);
            var isActive = _parseCell(row[5]);

            var data = {
              'id': int.tryParse(id),
              'name': name == '' ? null : name,
              'behaviour': behaviour == '' ? null : behaviour,
              'isMyAccount': int.tryParse(isMyAccount) ?? 0,
              'upi': int.tryParse(upi) ?? 0,
              'isActive': int.tryParse(isActive) ?? 1,
            };

            var existing = await txn.query('type', where: 'id = ?', whereArgs: [data['id']]);
            if (existing.isNotEmpty) {
              await txn.update('type', data, where: 'id = ?', whereArgs: [data['id']]);
            } else {
              await txn.insert('type', data);
            }
          }
        }

        // Import Category
        var categorySheet = excel.tables['Category'];
        if (categorySheet != null) {
          for (var i = 1; i < categorySheet.maxRows; i++) {
            var row = categorySheet.row(i);
            if (row.isEmpty || row[0] == null) continue;
            var id = _parseCell(row[0]);
            var name = _parseCell(row[1]);
            var typeId = _parseCell(row[2]);
            var type = _parseCell(row[3]);
            var startvalue = _parseCell(row[4]);
            var description = _parseCell(row[5]);
            var upiId = _parseCell(row[6]);
            var defaultToCategoryId = _parseCell(row[7]);
            var defaultFromCategoryId = _parseCell(row[8]);
            var isActive = _parseCell(row[9]);
            var createdAt = _parseCell(row[10]);
            var updatedAt = _parseCell(row[11]);

            var data = {
              'id': int.tryParse(id),
              'name': name == '' ? null : name,
              'typeId': int.tryParse(typeId),
              'type': type == '' ? null : type,
              'startvalue': double.tryParse(startvalue) ?? 0.0,
              'description': description == '' ? null : description,
              'upiId': upiId == '' ? null : upiId,
              'defaultToCategoryId': int.tryParse(defaultToCategoryId),
              'defaultFromCategoryId': int.tryParse(defaultFromCategoryId),
              'isActive': int.tryParse(isActive) ?? 1,
              'createdAt': createdAt == '' ? null : createdAt,
              'updatedAt': updatedAt == '' ? null : updatedAt,
            };

            var existing = await txn.query('category', where: 'id = ?', whereArgs: [data['id']]);
            if (existing.isNotEmpty) {
              await txn.update('category', data, where: 'id = ?', whereArgs: [data['id']]);
            } else {
              await txn.insert('category', data);
            }
          }
        }

        // Import Transactions
        var txSheet = excel.tables['Transactions'];
        if (txSheet != null) {
          for (var i = 1; i < txSheet.maxRows; i++) {
            var row = txSheet.row(i);
            if (row.isEmpty || row[0] == null) continue;
            var id = _parseCell(row[0]);
            var date = _parseCell(row[1]);
            var type = _parseCell(row[2]);
            var fromCategoryId = _parseCell(row[3]);
            var amount = _parseCell(row[4]);
            var toCategoryId = _parseCell(row[5]);
            var description = _parseCell(row[6]);
            var isActive = _parseCell(row[7]);
            var createdAt = _parseCell(row[8]);
            var updatedAt = _parseCell(row[9]);

            var data = {
              'id': int.tryParse(id),
              'date': date == '' ? null : date,
              'type': type == '' ? null : type,
              'fromCategoryId': int.tryParse(fromCategoryId),
              'amount': double.tryParse(amount) ?? 0.0,
              'toCategoryId': int.tryParse(toCategoryId),
              'description': description == '' ? null : description,
              'isActive': int.tryParse(isActive) ?? 1,
              'createdAt': createdAt == '' ? null : createdAt,
              'updatedAt': updatedAt == '' ? null : updatedAt,
            };

            var existing = await txn.query('transactions', where: 'id = ?', whereArgs: [data['id']]);
            if (existing.isNotEmpty) {
              await txn.update('transactions', data, where: 'id = ?', whereArgs: [data['id']]);
            } else {
              await txn.insert('transactions', data);
            }
          }
        }
      });
    }
  }

  static String _parseCell(Data? cell) {
    if (cell == null || cell.value == null) return '';
    return cell.value.toString();
  }
}
