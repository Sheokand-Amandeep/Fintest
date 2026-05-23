import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:fintracker/section_reports/data/report_repository.dart';
import 'package:fintracker/shared/services/database_service.dart';

void main() {
  group('ReportRepository (in-memory DB)', () {
    late Database db;
    final repo = ReportRepository();

    setUpAll(() async {
      // Initialize sqflite ffi for Dart VM tests
      sqfliteFfiInit();
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);

      // Create schema (mirrors DatabaseService._onCreate)
      await db.execute('''
        CREATE TABLE type (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT UNIQUE,
          behaviour TEXT,
          isMyAccount INTEGER DEFAULT 0,
          isActive INTEGER DEFAULT 1
        )
      ''');

      await db.execute('''
        CREATE TABLE category (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT UNIQUE,
          typeId INTEGER,
          description TEXT,
          isActive INTEGER,
          createdAt TEXT,
          updatedAt TEXT,
          FOREIGN KEY(typeId) REFERENCES type(id)
        )
      ''');

      await db.execute('''
        CREATE TABLE transactions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT,
          fromCategoryId INTEGER,
          amount REAL,
          toCategoryId INTEGER,
          description TEXT,
          isActive INTEGER,
          createdAt TEXT,
          updatedAt TEXT,
          FOREIGN KEY(fromCategoryId) REFERENCES category(id),
          FOREIGN KEY(toCategoryId) REFERENCES category(id)
        )
      ''');

      // Seed simple data: 1 type, 2 categories, 2 transactions
      final typeIdRes = await db.insert('type', {
        'name': 'Asset',
        'behaviour': 'credit',
        'isMyAccount': 0,
        'isActive': 1,
      });
      final cat1 = await db.insert('category', {
        'name': 'Savings',
        'typeId': typeIdRes,
        'isActive': 1,
      });
      final cat2 = await db.insert('category', {
        'name': 'Checking',
        'typeId': typeIdRes,
        'isActive': 1,
      });

      await db.insert('transactions', {
        'date': '2026-05-01',
        'fromCategoryId': cat1,
        'toCategoryId': cat2,
        'amount': 100.0,
        'description': 'Transfer',
        'isActive': 1,
      });
      await db.insert('transactions', {
        'date': '2026-05-02',
        'fromCategoryId': cat2,
        'toCategoryId': cat1,
        'amount': 50.0,
        'description': 'Transfer back',
        'isActive': 1,
      });

      // Tell DatabaseService to use this in-memory DB for repository calls
      await DatabaseService.setTestDatabase(db);
    });

    tearDownAll(() async {
      await db.close();
    });

    test('fetchAggregatesForType returns correct totals', () async {
      final agg = await repo.fetchAggregatesForType(1);

      expect(agg['txCount'], 2);
      expect((agg['totalAmount'] as num).toDouble(), 150.0);
      expect((agg['maxAmount'] as num).toDouble(), 100.0);
      expect((agg['minAmount'] as num).toDouble(), 50.0);
    });

    test('fetchTransactionsForType returns rows', () async {
      final rows = await repo.fetchTransactionsForType(1);
      expect(rows, isNotEmpty);
      expect(rows.first.containsKey('amount'), isTrue);
    });

    test('fetchTypeFlowSummary returns inflow/outflow totals', () async {
      final summary = await repo.fetchTypeFlowSummary(1, [1, 2]);

      expect((summary['totalInflow'] as num?)?.toDouble(), 150.0);
      expect((summary['totalOutflow'] as num?)?.toDouble(), 150.0);
      expect(summary['inflowCount'], 2);
      expect(summary['outflowCount'], 2);
    });
  });
}
