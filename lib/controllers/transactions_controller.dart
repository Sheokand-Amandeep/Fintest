import 'package:sqflite/sqflite.dart';
import 'package:fintracker/services/database_service.dart';
import 'package:fintracker/models/transactions_model.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';

/// A controller that manages business logic for Transactions.
///
/// It handles CRUD operations, complex search queries, and logic for
/// suggesting likely categories based on user history.
class TransactionController {
  static const String _table = 'transactions';

  /// Shared SQL fragment for transaction field selection with category and type details.
  static const String _transactionSelectFields = '''
    t.*,
    fc.name AS fromCategoryName,
    ft.name AS fromCategoryType,
    ft.behaviour AS fromCategoryBehaviour,
    ft.isMyAccount AS fromCategoryIsMyAccount,
    tc.name AS toCategoryName,
    tt.name AS toCategoryType,
    tt.behaviour AS toCategoryBehaviour,
    tt.isMyAccount AS toCategoryIsMyAccount
  ''';

  /// Shared SQL fragment for joining transactions with categories and types.
  static const String _transactionJoinClause = '''
    LEFT JOIN category fc ON fc.id = t.fromCategoryId
    LEFT JOIN type ft ON fc.typeId = ft.id
    LEFT JOIN category tc ON tc.id = t.toCategoryId
    LEFT JOIN type tt ON tc.typeId = tt.id
  ''';

  /// Validates inputs, builds a [TransactionModel], and persists it in one atomic step.
  ///
  /// Throws a [FormatException] with a user-readable message if validation fails.
  Future<void> prepareAndSave({
    required bool isEditing,
    required TransactionModel? oldTransaction,
    required String amountStr,
    required String description,
    required int? fromCategoryId,
    required int? toCategoryId,
    required DateTime date,
    required bool isActive,
  }) async {
    // --- Validate ---
    final amount = double.tryParse(amountStr) ?? 0.0;
    if (amount <= 0.005) {
      throw const FormatException("Please enter a valid amount greater than 0");
    }
    if (fromCategoryId == null || toCategoryId == null) {
      throw const FormatException("Please select both From and To categories");
    }
    if (fromCategoryId == toCategoryId) {
      throw const FormatException("From and To categories cannot be the same");
    }

    // --- Build ---
    final now = DateTime.now();
    final transaction = TransactionModel(
      id: isEditing ? oldTransaction?.id : null,
      date: date,
      amount: amount.abs(),
      description: description.trim(),
      fromCategoryId: fromCategoryId,
      toCategoryId: toCategoryId,
      isActive: isActive,
      createdAt: isEditing ? (oldTransaction?.createdAt ?? now) : now,
      updatedAt: isEditing ? now : null,
    );

    // --- Save ---
    final db = await DatabaseService.database;
    if (isEditing && transaction.id != null) {
      await db.update(
        _table,
        transaction.toMap(),
        where: 'id = ?',
        whereArgs: [transaction.id],
      );
    } else {
      await db.insert(
        _table,
        transaction.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    }
  }

  /// Inserts a new transaction into the database.
  Future<int> insertTransaction(TransactionModel transaction) async {
    final db = await DatabaseService.database;
    return await db.insert(
      _table,
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Updates an existing transaction in the database.
  Future<int> updateTransaction(TransactionModel transaction) async {
    final db = await DatabaseService.database;
    return await db.update(
      _table,
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  /// Retrieves all distinct months for which there are active transactions.
  ///
  /// Returns a sorted list of [DateTime] objects representing the first of each month.
  Future<List<DateTime>> getActiveTransactionMonths() async {
    final db = await DatabaseService.database;
    final results = await db.rawQuery('''
      SELECT DISTINCT strftime('%Y-%m', date) as year_month
      FROM $_table
      WHERE isActive = 1
      ORDER BY year_month DESC
    ''');

    if (results.isEmpty) {
      final now = DateTime.now();
      return [DateTime(now.year, now.month)];
    }

    return results
        .map((row) {
          final ym = row['year_month'] as String?;
          if (ym == null || ym.length != 7) return null;
          final parts = ym.split('-');
          return DateTime(int.parse(parts[0]), int.parse(parts[1]));
        })
        .whereType<DateTime>()
        .toList();
  }

  /// Fetches transactions from the database based on filters.
  Future<List<Map<String, dynamic>>> getTransactions({
    bool getActiveOnly = false,
    int? category,
    String nature = "any",
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseService.database;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (getActiveOnly) {
      conditions.add('COALESCE(t.isActive, 1) = 1');
    }

    if (startDate != null) {
      conditions.add('t.date >= ?');
      args.add(startDate.toIso8601String());
    }

    if (endDate != null) {
      final endOfDate = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      ).toIso8601String();
      conditions.add('t.date <= ?');
      args.add(endOfDate);
    }

    if (category != null) {
      if (nature == "to") {
        conditions.add('t.toCategoryId = ?');
        args.add(category);
      } else if (nature == "from") {
        conditions.add('t.fromCategoryId = ?');
        args.add(category);
      } else {
        conditions.add('(t.toCategoryId = ? OR t.fromCategoryId = ?)');
        args.add(category);
        args.add(category);
      }
    }

    final String whereClause = conditions.isEmpty
        ? ""
        : "WHERE ${conditions.join(' AND ')}";

    return await db.rawQuery('''
      SELECT $_transactionSelectFields
      FROM $_table t
      $_transactionJoinClause
      $whereClause
      ORDER BY t.date DESC
    ''', args);
  }

  /// Searches transactions based on description, category name, or amount.
  Future<List<Map<String, dynamic>>> searchTransactions(
    String query, {
    bool getActiveOnly = false,
  }) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return [];

    final db = await DatabaseService.database;
    final String searchPattern = '%$trimmedQuery%';
    final double? queryAmount = double.tryParse(trimmedQuery);

    final conditions = <String>[
      if (queryAmount != null)
        '''(
          t.description LIKE ? OR
          fc.name LIKE ? OR
          tc.name LIKE ? OR
          ft.name LIKE ? OR
          tt.name LIKE ? OR
          t.date LIKE ? OR
          t.amount = ?
        )'''
      else
        '''(
          t.description LIKE ? OR
          fc.name LIKE ? OR
          tc.name LIKE ? OR
          ft.name LIKE ? OR
          tt.name LIKE ? OR
          t.date LIKE ?
        )''',
    ];

    final args = <dynamic>[
      searchPattern,
      searchPattern,
      searchPattern,
      searchPattern,
      searchPattern,
      searchPattern,
    ];
    if (queryAmount != null) args.add(queryAmount);

    if (getActiveOnly) {
      conditions.add('COALESCE(t.isActive, 1) = 1');
      conditions.add('COALESCE(fc.isActive, 1) = 1');
      conditions.add('COALESCE(tc.isActive, 1) = 1');
      conditions.add('COALESCE(ft.isActive, 1) = 1');
      conditions.add('COALESCE(tt.isActive, 1) = 1');
    }

    return await db.rawQuery('''
      SELECT $_transactionSelectFields
      FROM $_table t
      $_transactionJoinClause
      WHERE ${conditions.join(' AND ')}
      ORDER BY t.date DESC
    ''', args);
  }

  /// Toggles the [isActive] status for a list of transaction [ids] in a single operation.
  Future<void> toggleActive(List<int> ids, bool isActive) async {
    if (ids.isEmpty) return;
    final db = await DatabaseService.database;
    final placeholders = List.filled(ids.length, '?').join(',');

    // OPTIMIZATION: Extract date-string generation once outside the dynamic map mutation payload
    final dynamicDateStr = DateTime.now().toIso8601String();

    await db.update(
      _table,
      {'isActive': isActive ? 1 : 0, 'updatedAt': dynamicDateStr},
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  /// Deletes a transaction from the database by [id].
  Future<int> deleteTransaction(int id) async {
    final db = await DatabaseService.database;
    return await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  /// Deletes multiple transactions in a single database operation.
  Future<int> deleteTransactions(List<int> ids) async {
    if (ids.isEmpty) return 0;
    final db = await DatabaseService.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    return await db.delete(
      _table,
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  /// Re-activates all transactions associated with a specific category.
  Future<int> activateAllTransactionsForCategory(int categoryId) async {
    final db = await DatabaseService.database;

    // OPTIMIZATION: Avoid updating rows where status state matching criteria is already met
    return await db.update(
      _table,
      {'isActive': 1, 'updatedAt': DateTime.now().toIso8601String()},
      where:
          '(fromCategoryId = ? OR toCategoryId = ?) AND COALESCE(isActive, 0) != 1',
      whereArgs: [categoryId, categoryId],
    );
  }

  /// Suggests categories for the "To" or "From" fields based on past usage history.
  Future<List<CategoryModel>> getSuggestedCategories({
    required int? baseCategoryId,
    required bool suggestsTo,
    List<TypeBehaviour>? allowedBehaviours,
    int limit = 5,
  }) async {
    final db = await DatabaseService.database;

    final String queryField = suggestsTo ? 'toCategoryId' : 'fromCategoryId';
    final String baseField = suggestsTo ? 'fromCategoryId' : 'toCategoryId';

    final conditions = <String>["c.isActive = 1"];
    final args = <dynamic>[];

    if (baseCategoryId != null) {
      conditions.add('t.$baseField = ?');
      args.add(baseCategoryId);
    }

    if (allowedBehaviours != null && allowedBehaviours.isNotEmpty) {
      final placeholders = List.filled(allowedBehaviours.length, '?').join(',');
      conditions.add("ty.behaviour IN ($placeholders)");
      args.addAll(allowedBehaviours.map((b) => b.name));
    }

    final results = await db.rawQuery(
      '''
      SELECT 
        c.*, 
        ty.name as behaviourName, ty.behaviour, ty.isMyAccount,
        COUNT(*) as frequency, 
        MAX(t.date) as last_used
      FROM $_table t
      JOIN category c ON t.$queryField = c.id
      JOIN type ty ON c.typeId = ty.id
      WHERE ${conditions.join(' AND ')}
      GROUP BY t.$queryField
      ORDER BY last_used DESC, frequency DESC
      LIMIT ?
    ''',
      [...args, limit],
    );

    return results.map((map) => CategoryModel.fromMap(map)).toList();
  }
}
