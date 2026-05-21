import 'dart:io';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import 'package:fintracker/shared/services/database_service.dart';

class ExcelService {
  static const String _backupFileName = 'DatabaseBackup.xlsx';
  static const String _shareText = 'Database Backup';

  static const List<_ExcelTableSpec> _tables = [
    _ExcelTableSpec(
      tableName: 'type',
      sheetName: 'Type',
      columns: [
        _ExcelColumn('id', _ColumnType.integer),
        _ExcelColumn('name', _ColumnType.text),
        _ExcelColumn('behaviour', _ColumnType.text),
        _ExcelColumn('isMyAccount', _ColumnType.integer, defaultValue: 0),
        _ExcelColumn('isActive', _ColumnType.integer, defaultValue: 1),
      ],
    ),
    _ExcelTableSpec(
      tableName: 'category',
      sheetName: 'Category',
      columns: [
        _ExcelColumn('id', _ColumnType.integer),
        _ExcelColumn('name', _ColumnType.text),
        _ExcelColumn('typeId', _ColumnType.integer),
        _ExcelColumn('description', _ColumnType.text),
        _ExcelColumn('isActive', _ColumnType.integer, defaultValue: 1),
        _ExcelColumn('createdAt', _ColumnType.text),
        _ExcelColumn('updatedAt', _ColumnType.text),
      ],
    ),
    _ExcelTableSpec(
      tableName: 'transactions',
      sheetName: 'Transactions',
      columns: [
        _ExcelColumn('id', _ColumnType.integer),
        _ExcelColumn('date', _ColumnType.text),
        _ExcelColumn('fromCategoryId', _ColumnType.integer),
        _ExcelColumn('amount', _ColumnType.decimal, defaultValue: 0.0),
        _ExcelColumn('toCategoryId', _ColumnType.integer),
        _ExcelColumn('description', _ColumnType.text),
        _ExcelColumn('isActive', _ColumnType.integer, defaultValue: 1),
        _ExcelColumn('createdAt', _ColumnType.text),
        _ExcelColumn('updatedAt', _ColumnType.text),
      ],
    ),
  ];

  static Future<void> exportToExcel() async {
    final db = await DatabaseService.database;
    final excel = Excel.createExcel();

    for (final spec in _tables) {
      final sheet = excel[spec.sheetName];
      sheet.appendRow(
        spec.columns.map((column) {
          return TextCellValue(column.name);
        }).toList(),
      );

      final rows = await db.query(spec.tableName, columns: spec.columnNames);
      for (final row in rows) {
        sheet.appendRow(
          spec.columns.map((column) {
            return TextCellValue(row[column.name]?.toString() ?? '');
          }).toList(),
        );
      }
    }

    excel.delete('Sheet1');
    final fileBytes = excel.save();
    if (fileBytes == null) return;

    final directory = await getTemporaryDirectory();
    final path = '${directory.path}/$_backupFileName';
    final file = File(path);
    await file.create(recursive: true);
    await file.writeAsBytes(fileBytes);
    await Share.shareXFiles([XFile(path)], text: _shareText);
  }

  static Future<void> importFromExcel() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    final path = result?.files.single.path;
    if (path == null) return;

    final bytes = await File(path).readAsBytes();
    final parsed = await compute(_parseExcelToRows, bytes);
    final db = await DatabaseService.database;

    await db.transaction((txn) async {
      for (final spec in _tables) {
        final rows = parsed[spec.sheetName];
        if (rows == null || rows.length <= 1) continue;

        final headers = rows.first;
        for (var i = 1; i < rows.length; i++) {
          final data = spec.parseRow(rows[i], headers: headers);
          if (data == null) continue;

          final id = data['id'] as int;
          final updated = await txn.update(
            spec.tableName,
            data,
            where: 'id = ?',
            whereArgs: [id],
          );
          if (updated == 0) {
            await txn.insert(
              spec.tableName,
              data,
              conflictAlgorithm: ConflictAlgorithm.abort,
            );
          }
        }
      }
    });
  }
}

enum _ColumnType { text, integer, decimal }

class _ExcelColumn {
  final String name;
  final _ColumnType type;
  final Object? defaultValue;

  const _ExcelColumn(this.name, this.type, {this.defaultValue});

  Object? parse(String value) {
    if (value.isEmpty) return defaultValue;

    return switch (type) {
      _ColumnType.text => value,
      _ColumnType.integer => int.tryParse(value) ?? defaultValue,
      _ColumnType.decimal => double.tryParse(value) ?? defaultValue,
    };
  }
}

class _ExcelTableSpec {
  final String tableName;
  final String sheetName;
  final List<_ExcelColumn> columns;

  const _ExcelTableSpec({
    required this.tableName,
    required this.sheetName,
    required this.columns,
  });

  List<String> get columnNames => columns.map((column) => column.name).toList();

  Map<String, Object?>? parseRow(List<String> row, {List<String>? headers}) {
    if (row.isEmpty) return null;

    final values = <String, String>{};
    for (var i = 0; i < row.length; i++) {
      final key = headers != null && i < headers.length ? headers[i] : null;
      if (key != null && key.isNotEmpty) values[key] = row[i];
    }

    final idValue = values['id'] ?? row.first;
    final id = int.tryParse(idValue);
    if (id == null) return null;

    return {
      for (var i = 0; i < columns.length; i++)
        columns[i].name: columns[i].parse(
          values.isEmpty
              ? (i < row.length ? row[i] : '')
              : values[columns[i].name] ?? '',
        ),
    };
  }
}

Map<String, List<List<String>>> _parseExcelToRows(Uint8List bytes) {
  final excel = Excel.decodeBytes(bytes);
  final parsed = <String, List<List<String>>>{};

  for (final tableName in excel.tables.keys) {
    final table = excel.tables[tableName];
    if (table == null) continue;

    parsed[tableName] = [
      for (var r = 0; r < table.maxRows; r++)
        [
          for (final cell in table.row(r))
            if (cell?.value == null) '' else cell!.value.toString(),
        ],
    ];
  }

  return parsed;
}
