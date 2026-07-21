import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/database_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TransactionController', () {
    late Database db;
    late TransactionController controller;

    setUp(() async {
      db = await openTestDatabase();
      await seedBasicFinanceData(db);
      controller = TransactionController();
    });

    tearDown(() async {
      await closeTestDatabase(db);
    });

    test('rejects non-positive amounts before writing', () async {
      await expectLater(
        controller.prepareAndSave(
          isEditing: false,
          oldTransaction: null,
          amountStr: '0',
          description: 'Invalid',
          fromCategoryId: 1,
          toCategoryId: 2,
          date: DateTime(2026, 1, 10),
          isActive: true,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('greater than 0'),
          ),
        ),
      );

      final rows = await db.query('transactions');
      expect(rows, isEmpty);
    });

    test('rejects transfers within the same category', () async {
      await expectLater(
        controller.prepareAndSave(
          isEditing: false,
          oldTransaction: null,
          amountStr: '25',
          description: 'Invalid transfer',
          fromCategoryId: 1,
          toCategoryId: 1,
          date: DateTime(2026, 1, 10),
          isActive: true,
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('cannot be the same'),
          ),
        ),
      );
    });

    test('saves valid transactions with joined category details', () async {
      await controller.prepareAndSave(
        isEditing: false,
        oldTransaction: null,
        amountStr: '42.50',
        description: 'Weekly groceries',
        fromCategoryId: 1,
        toCategoryId: 2,
        date: DateTime(2026, 1, 10),
        isActive: true,
      );

      final transactions = await controller.getTransactions(getActiveOnly: true);

      expect(transactions, hasLength(1));
      expect(transactions.single['amount'], 42.5);
      expect(transactions.single['description'], 'Weekly groceries');
      expect(transactions.single['fromCategoryName'], 'Cash');
      expect(transactions.single['toCategoryName'], 'Groceries');
      expect(transactions.single['fromCategoryType'], 'Assets');
      expect(transactions.single['toCategoryType'], 'Expenses');
    });

    test('search trims input and matches category type names', () async {
      await controller.prepareAndSave(
        isEditing: false,
        oldTransaction: null,
        amountStr: '100',
        description: 'Card payment',
        fromCategoryId: 1,
        toCategoryId: 3,
        date: DateTime(2026, 2, 1),
        isActive: true,
      );

      final byType = await controller.searchTransactions(' credit cards ');
      final blank = await controller.searchTransactions('   ');

      expect(byType, hasLength(1));
      expect(byType.single['toCategoryName'], 'Visa Card');
      expect(blank, isEmpty);
    });
  });
}
