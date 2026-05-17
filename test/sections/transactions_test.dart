import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_transactions/models/transactions_model.dart';

void main() {
  sqfliteFfiInit();

  late dynamic db;

  setUpAll(() async {
    final factory = databaseFactoryFfi;
    db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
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
              isActive INTEGER DEFAULT 1,
              createdAt TEXT,
              updatedAt TEXT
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
              isActive INTEGER DEFAULT 1,
              createdAt TEXT,
              updatedAt TEXT
            )
          ''');

          // Seed some data for testing
          await db.insert('type', {'name': 'Asset', 'behaviour': 'debtor', 'isMyAccount': 1});
          await db.insert('category', {'name': 'Cash', 'typeId': 1});
          await db.insert('category', {'name': 'Groceries', 'typeId': 1});
        },
      ),
    );

    await DatabaseService.setTestDatabase(db);
  });

  tearDownAll(() async {
    await db.close();
  });

  group('TransactionModel Tests', () {
    test('toMap() converts model to database map correctly', () {
      final date = DateTime(2023, 1, 1);
      final transaction = TransactionModel(
        id: 1,
        date: date,
        fromCategoryId: 1,
        amount: 50.0,
        toCategoryId: 2,
        description: 'Testing toMap',
        isActive: true,
      );

      final map = transaction.toMap();

      expect(map['id'], 1);
      expect(map['date'], date.toIso8601String());
      expect(map['amount'], 50.0);
      expect(map['isActive'], 1);
    });

    test('fromMap() creates model from database map correctly', () {
      final map = {
        'id': 1,
        'date': '2023-01-01T00:00:00.000',
        'fromCategoryId': 1,
        'amount': 50.0,
        'toCategoryId': 2,
        'description': 'Testing fromMap',
        'isActive': 1,
      };

      final transaction = TransactionModel.fromMap(map);

      expect(transaction.id, 1);
      expect(transaction.amount, 50.0);
      expect(transaction.isActive, true);
      expect(transaction.date, DateTime.parse('2023-01-01T00:00:00.000'));
    });
  });

  group('TransactionController Tests', () {
    final controller = TransactionController();

    test('insertTransaction inserts data and returns new ID', () async {
      final transaction = TransactionModel(
        date: DateTime.now(),
        fromCategoryId: 1,
        amount: 100.0,
        toCategoryId: 2,
        description: 'First test transaction',
      );

      final id = await controller.insertTransaction(transaction);
      expect(id, isPositive);

      final results = await controller.getTransactions();
      expect(results.length, 1);
      expect(results.first['description'], 'First test transaction');
    });

    test('getTransactions filters by date correctly', () async {
      // Add a transaction in the past
      await controller.insertTransaction(TransactionModel(
        date: DateTime(2020, 1, 1),
        fromCategoryId: 1,
        amount: 10.0,
        toCategoryId: 2,
        description: 'Past transaction',
      ));

      final results = await controller.getTransactions(
        startDate: DateTime(2023, 1, 1),
      );

      // Should only see the 100.0 transaction from previous test, not the 2020 one
      expect(results.any((t) => t['description'] == 'Past transaction'), isFalse);
    });

    test('searchTransactions finds matches in description and amount', () async {
      final resultsDesc = await controller.searchTransactions('First');
      expect(resultsDesc.length, 1);

      final resultsAmount = await controller.searchTransactions('100');
      expect(resultsAmount.length, 1);
    });

    test('updateTransaction modifies existing entry', () async {
      final all = await controller.getTransactions();
      final target = TransactionModel.fromMap(all.first);
      
      target.description = 'Updated description';
      await controller.updateTransaction(target);

      final updated = await controller.getTransactions();
      expect(updated.any((t) => t['description'] == 'Updated description'), isTrue);
    });

    test('toggleActive hides transaction from getActiveOnly list', () async {
      final all = await controller.getTransactions();
      final id = all.first['id'];

      await controller.toggleActive([id], false);

      final activeOnly = await controller.getTransactions(getActiveOnly: true);
      expect(activeOnly.any((t) => t['id'] == id), isFalse);
    });

    test('getTransactions filters by category and nature correctly', () async {
      // Add a transaction where category 2 is "to"
      await controller.insertTransaction(TransactionModel(
        date: DateTime.now(),
        fromCategoryId: 1,
        amount: 25.0,
        toCategoryId: 2,
        description: 'Target Category 2',
      ));

      final resultsTo = await controller.getTransactions(category: 2, nature: 'to');
      expect(resultsTo.every((t) => t['toCategoryId'] == 2), isTrue);

      final resultsFrom = await controller.getTransactions(category: 2, nature: 'from');
      expect(resultsFrom.any((t) => t['fromCategoryId'] == 2), isFalse);
    });

    test('getSuggestedCategories returns logical suggestions', () async {
      // With baseCategoryId = 1, should suggest category 2 since we used it in previous tests
      final suggestions = await controller.getSuggestedCategories(
        baseCategoryId: 1,
        suggestsTo: true,
      );
      
      expect(suggestions, isNotEmpty);
      expect(suggestions.any((c) => c.id == 2), isTrue);
    });
  });
}
