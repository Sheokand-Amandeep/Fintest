import 'package:sqflite/sqflite.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_transactions/models/transactions_model.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/type/type_model.dart';

/// A controller that manages business logic for Transactions.
/// 
/// It handles CRUD operations, complex search queries, and logic for 
/// suggesting likely categories based on user history.
class TransactionController {
  final CategoryController categoryController = CategoryController();

  /// Validates a transaction's basic properties before saving.
  /// 
  /// Returns a [String] error message if validation fails, or [null] if valid.
  String? validateTransaction({
    required String amountStr,
    required int? fromCategoryId,
    required int? toCategoryId,
  }) {
    final amount = double.tryParse(amountStr) ?? 0.0;

    if (amount <= 0.005) {
      return "Please enter a valid amount greater than 0";
    }

    if (fromCategoryId == null || toCategoryId == null) {
      return "Please select both From and To categories";
    }

    if (fromCategoryId == toCategoryId) {
      return "From and To categories cannot be the same";
    }

    return null; // No error
  }

  /// Constructs a [TransactionModel] from raw UI inputs.
  TransactionModel buildTransaction({
    required bool isEditing,
    required TransactionModel? oldTransaction,
    required String amountStr,
    required String description,
    required int? fromCategoryId,
    required int? toCategoryId,
    required DateTime date,
    required bool isActive,
  }) {
    return TransactionModel(
      id: isEditing ? oldTransaction!.id : null,
      date: date,
      amount: double.parse(amountStr).abs(),
      description: description.trim(),
      fromCategoryId: fromCategoryId,
      toCategoryId: toCategoryId,
      isActive: isActive,
      createdAt: isEditing ? oldTransaction!.createdAt : DateTime.now(),
      updatedAt: isEditing ? DateTime.now() : null,
    );
  }


  Future<void> saveTransaction({
    required bool isEditing,
    required TransactionModel transaction,
  }) async {
    if (isEditing) {
      await updateTransaction(transaction);
    } else {
      await insertTransaction(transaction);
    }
  }

  Future<int> insertTransaction(TransactionModel transaction) async {
    final db = await DatabaseService.database;

    return await db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  /// Retrieves all distinct months for which there are active transactions.
  /// 
  /// Returns a sorted list of [DateTime] objects representing the first of each month.
  Future<List<DateTime>> getActiveTransactionMonths() async {
    final db = await DatabaseService.database;
    final results = await db.rawQuery('''
      SELECT DISTINCT substr(date, 1, 7) as year_month
      FROM transactions
      WHERE isActive = 1
      ORDER BY year_month DESC
    ''');

    List<DateTime> months = [];
    for (var row in results) {
      final String? ym = row['year_month'] as String?;
      if (ym != null && ym.length == 7) {
        final parts = ym.split('-');
        if (parts.length == 2) {
          final year = int.tryParse(parts[0]);
          final month = int.tryParse(parts[1]);
          if (year != null && month != null) {
            months.add(DateTime(year, month));
          }
        }
      }
    }
    
    if (months.isEmpty) {
      months.add(DateTime(DateTime.now().year, DateTime.now().month));
    }
    
    return months;
  }

  /// Fetches transactions from the database based on filters.
  /// 
  /// [getActiveOnly]: If true, filters out inactive transactions and categories.
  /// [category]: Optional category ID to filter by.
  /// [nature]: If filtering by category, specifies if it should be "to", "from", or "any".
  /// [startDate]/[endDate]: Optional date range filters.
  Future<List<Map<String, dynamic>>> getTransactions({
    bool getActiveOnly = false,
    dynamic category,
    String nature = "any",
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await DatabaseService.database;

    List<String> conditions = [];
    List<dynamic> args = [];

    /// Active filter (cascading — includes type and category chain)
    if (getActiveOnly) {
      conditions.add('COALESCE(t.isActive, 1) = ?');
      args.add(1);
    }

    /// Date filter
    if (startDate != null) {
      conditions.add('t.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      final adjustedEndDate = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      );
      conditions.add('t.date <= ?');
      args.add(adjustedEndDate.toIso8601String());
    }

    /// Category filter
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

    String whereClause = "";
    if (conditions.isNotEmpty) {
      whereClause = "WHERE ${conditions.join(' AND ')}";
    }

    return await db.rawQuery('''
      SELECT
        t.*,
        fc.name AS fromCategoryName,
        ft.name AS fromCategoryType,
        ft.behaviour AS fromCategoryBehaviour,
        ft.isMyAccount AS fromCategoryIsMyAccount,
        tc.name AS toCategoryName,
        tt.name AS toCategoryType,
        tt.behaviour AS toCategoryBehaviour,
        tt.isMyAccount AS toCategoryIsMyAccount
      FROM transactions t
      LEFT JOIN category fc ON fc.id = t.fromCategoryId
      LEFT JOIN type ft ON fc.typeId = ft.id
      LEFT JOIN category tc ON tc.id = t.toCategoryId
      LEFT JOIN type tt ON tc.typeId = tt.id
      $whereClause
      ORDER BY t.date DESC
    ''', args);
  }

  Future<List<Map<String, dynamic>>> searchTransactions(
    String query, {
    bool getActiveOnly = false,
  }) async {
    final db = await DatabaseService.database;
    final String searchString = '%$query%';

    // Try to parse query as a number for amount searching
    final double? queryAmount = double.tryParse(query);

    List<dynamic> args = [searchString, searchString, searchString];
    String amountClause = "";

    if (queryAmount != null) {
      amountClause = "OR t.amount = ?";
      args.add(queryAmount);
    }

    String whereClause =
        "(t.description LIKE ? OR fc.name LIKE ? OR tc.name LIKE ? $amountClause)";

    if (getActiveOnly) {
      whereClause +=
          " AND COALESCE(t.isActive, 1) = 1 AND COALESCE(fc.isActive, 1) = 1 AND COALESCE(tc.isActive, 1) = 1 AND COALESCE(ft.isActive, 1) = 1 AND COALESCE(tt.isActive, 1) = 1";
    }

    return await db.rawQuery('''
      SELECT
        t.*,
        fc.name AS fromCategoryName,
        fc.isActive AS fromCategoryIsActive,
        ft.name AS fromCategoryType,
        ft.isActive AS fromCategoryTypeIsActive,
        ft.behaviour AS fromCategoryBehaviour,
        ft.isMyAccount AS fromCategoryIsMyAccount,
        tc.name AS toCategoryName,
        tc.isActive AS toCategoryIsActive,
        tt.name AS toCategoryType,
        tt.isActive AS toCategoryTypeIsActive,
        tt.behaviour AS toCategoryBehaviour,
        tt.isMyAccount AS toCategoryIsMyAccount
      FROM transactions t
      LEFT JOIN category fc ON fc.id = t.fromCategoryId
      LEFT JOIN type ft ON fc.typeId = ft.id
      LEFT JOIN category tc ON tc.id = t.toCategoryId
      LEFT JOIN type tt ON tc.typeId = tt.id
      WHERE $whereClause
      ORDER BY t.date DESC
    ''', args);
  }

  Future<int> updateTransaction(TransactionModel transaction) async {
    final db = await DatabaseService.database;

    return await db.update(
      'transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  /// Toggles the [isActive] status for a list of transaction [ids].
  Future<void> toggleActive(List<int> ids, bool isActive) async {
    if (ids.isEmpty) return;
    final db = await DatabaseService.database;
    await db.transaction((txn) async {
      for (var id in ids) {
        await txn.update(
          'transactions',
          {'isActive': isActive ? 1 : 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
  }

  Future<int> deleteTransaction(int id) async {
    final db = await DatabaseService.database;

    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> activateAllTransactionsForCategory(int categoryId) async {
    final db = await DatabaseService.database;
    return await db.update(
      'transactions',
      {'isActive': 1, 'updatedAt': DateTime.now().toIso8601String()},
      where: '(fromCategoryId = ? OR toCategoryId = ?)',
      whereArgs: [categoryId, categoryId],
    );
  }

  /// Suggests categories for the "To" or "From" fields based on past usage.
  /// 
  /// [baseCategoryId]: The ID of the category already selected in the opposite field.
  /// [suggestsTo]: If true, suggests a "To" category based on the selected "From" category.
  /// [allowedBehaviours]: Restrict suggestions to specific accounting behaviours.
  Future<List<CategoryModel>> getSuggestedCategories({
    required int? baseCategoryId,
    required bool suggestsTo,
    List<TypeBehaviour>? allowedBehaviours,
    int limit = 3,
  }) async {
    final db = await DatabaseService.database;

    final String queryField = suggestsTo ? 'toCategoryId' : 'fromCategoryId';
    final String baseField = suggestsTo ? 'fromCategoryId' : 'toCategoryId';

    String behaviourCondition = "";
    List<dynamic> args = [];

    if (allowedBehaviours != null && allowedBehaviours.isNotEmpty) {
      final placeholders = List.generate(
        allowedBehaviours.length,
        (_) => '?',
      ).join(',');
      behaviourCondition = "AND ty.behaviour IN ($placeholders)";
      args.addAll(allowedBehaviours.map((b) => b.name));
    }

    if (baseCategoryId == null) {
      // If no base category, suggest most recently used categories for this slot
      final List<Map<String, dynamic>> results = await db.rawQuery(
        '''
        SELECT 
          c.*, 
          ty.name as behaviourName, ty.behaviour, ty.isMyAccount,
          COUNT(*) as frequency, 
          MAX(t.date) as last_used
        FROM transactions t
        JOIN category c ON t.$queryField = c.id
        JOIN type ty ON c.typeId = ty.id
        WHERE c.isActive = 1 $behaviourCondition
        GROUP BY t.$queryField
        ORDER BY last_used DESC, frequency DESC
        LIMIT ?
      ''',
        [...args, limit],
      );

      return results.map((map) => CategoryModel.fromMap(map)).toList();
    }

    final List<Map<String, dynamic>> results = await db.rawQuery(
      '''
      SELECT 
        c.*, 
        ty.name as behaviourName, ty.behaviour, ty.isMyAccount,
        COUNT(*) as frequency, 
        MAX(t.date) as last_used
      FROM transactions t
      JOIN category c ON t.$queryField = c.id
      JOIN type ty ON c.typeId = ty.id
      WHERE t.$baseField = ? AND c.isActive = 1 $behaviourCondition
      GROUP BY t.$queryField
      ORDER BY last_used DESC, frequency DESC
      LIMIT ?
    ''',
      [baseCategoryId, ...args, limit],
    );

    return results.map((map) => CategoryModel.fromMap(map)).toList();
  }
}

