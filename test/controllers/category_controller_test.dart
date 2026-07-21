import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/database_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CategoryController', () {
    late Database db;
    late CategoryController categoryController;
    late TransactionController transactionController;

    setUp(() async {
      db = await openTestDatabase();
      await seedBasicFinanceData(db);
      categoryController = CategoryController();
      transactionController = TransactionController();
    });

    tearDown(() async {
      await closeTestDatabase(db);
    });

    test('calculates signed balances by category behaviour', () async {
      await transactionController.prepareAndSave(
        isEditing: false,
        oldTransaction: null,
        amountStr: '50',
        description: 'Groceries',
        fromCategoryId: 1,
        toCategoryId: 2,
        date: DateTime(2026, 1, 15),
        isActive: true,
      );
      await transactionController.prepareAndSave(
        isEditing: false,
        oldTransaction: null,
        amountStr: '100',
        description: 'Credit card bill',
        fromCategoryId: 1,
        toCategoryId: 3,
        date: DateTime(2026, 2, 10),
        isActive: true,
      );

      final balances = await categoryController.getBalancesForCategories([
        1,
        2,
        3,
      ]);

      expect(balances[1], closeTo(-150, 0.001));
      expect(balances[2], closeTo(50, 0.001));
      expect(balances[3], closeTo(-100, 0.001));
    });

    test('applies month filters to category balances', () async {
      await transactionController.prepareAndSave(
        isEditing: false,
        oldTransaction: null,
        amountStr: '50',
        description: 'January groceries',
        fromCategoryId: 1,
        toCategoryId: 2,
        date: DateTime(2026, 1, 15),
        isActive: true,
      );
      await transactionController.prepareAndSave(
        isEditing: false,
        oldTransaction: null,
        amountStr: '100',
        description: 'February groceries',
        fromCategoryId: 1,
        toCategoryId: 2,
        date: DateTime(2026, 2, 10),
        isActive: true,
      );

      final balances = await categoryController.getBalancesForCategories(
        [1, 2],
        month: DateTime(2026, 1),
      );

      expect(balances[1], closeTo(-50, 0.001));
      expect(balances[2], closeTo(50, 0.001));
    });
  });
}
