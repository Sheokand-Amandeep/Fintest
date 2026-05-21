import 'package:sqflite/sqflite.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/category/category_model.dart';

/// A controller that manages business logic for Categories.
///
/// It handles CRUD operations and complex balance calculations based on
/// transaction history and accounting behaviors (Debtor/Creditor).
class CategoryController {
  _DateFilter _buildDateFilter({
    String column = 'date',
    DateTime? date,
    DateTime? month,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (month != null) {
      return _DateFilter(
        sql: ' AND $column >= ? AND $column <= ?',
        args: [
          DateTime(month.year, month.month, 1).toIso8601String(),
          DateTime(
            month.year,
            month.month + 1,
            0,
            23,
            59,
            59,
          ).toIso8601String(),
        ],
      );
    }

    if (date != null) {
      return _DateFilter(
        sql: ' AND $column <= ?',
        args: [
          DateTime(
            date.year,
            date.month,
            date.day,
            23,
            59,
            59,
          ).toIso8601String(),
        ],
      );
    }

    final conditions = <String>[];
    final args = <Object?>[];
    if (startDate != null) {
      conditions.add('AND $column >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      conditions.add('AND $column <= ?');
      args.add(endDate.toIso8601String());
    }

    return _DateFilter(
      sql: conditions.isEmpty ? '' : ' ${conditions.join(' ')}',
      args: args,
    );
  }

  double _applyBehaviourSign(double balance, String? behaviour) {
    return behaviour == 'creditor' ? -balance : balance;
  }

  /// Calculates the current balance for a list of categories.
  ///
  /// Supports filtering by a specific [date] or a specific [month].
  /// The balance is calculated as (Incoming - Outgoing) and then adjusted based
  /// on the category's accounting behaviour (e.g., flipping signs for expenses).
  Future<Map<int, double>> getBalancesForCategories(
    List<int> categoryIds, {
    DateTime? date,
    DateTime? month,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if (categoryIds.isEmpty) return {};
    final db = await DatabaseService.database;
    final dateFilter = _buildDateFilter(
      date: date,
      month: month,
      startDate: startDate,
      endDate: endDate,
    );

    final placeholders = List.generate(
      categoryIds.length,
      (_) => '?',
    ).join(',');

    // Fetch incoming
    final incoming = await db.rawQuery(
      '''
      SELECT toCategoryId as id, SUM(amount) as total
      FROM transactions
      WHERE toCategoryId IN ($placeholders) AND COALESCE(isActive, 1) = 1${dateFilter.sql}
      GROUP BY toCategoryId
    ''',
      [...categoryIds, ...dateFilter.args],
    );

    // Fetch outgoing
    final outgoing = await db.rawQuery(
      '''
      SELECT fromCategoryId as id, SUM(amount) as total
      FROM transactions
      WHERE fromCategoryId IN ($placeholders) AND COALESCE(isActive, 1) = 1${dateFilter.sql}
      GROUP BY fromCategoryId
    ''',
      [...categoryIds, ...dateFilter.args],
    );

    // Fetch behaviours
    final behavioursData = await db.rawQuery('''
      SELECT c.id, t.behaviour
      FROM category c
      JOIN type t ON c.typeId = t.id
      WHERE c.id IN ($placeholders)
    ''', categoryIds);

    Map<int, String> behaviours = {
      for (var row in behavioursData)
        (row['id'] as int): (row['behaviour']?.toString().toLowerCase() ?? ''),
    };

    Map<int, double> balances = {for (var id in categoryIds) id: 0.0};

    for (var row in incoming) {
      final id = row['id'] as int;
      balances[id] =
          (balances[id] ?? 0.0) + ((row['total'] as num?)?.toDouble() ?? 0.0);
    }

    for (var row in outgoing) {
      final id = row['id'] as int;
      balances[id] =
          (balances[id] ?? 0.0) - ((row['total'] as num?)?.toDouble() ?? 0.0);
    }

    // Apply behaviour reversal
    // Income (creditor): Positive balance means more money received.
    // Expense (debtor): Positive balance means more money spent.
    // Account (general): Positive balance means more money in.
    balances.forEach((id, balance) {
      balances[id] = _applyBehaviourSign(balance, behaviours[id]);
    });

    return balances;
  }

  /// Inserts a new category into the database.
  Future<int> insertCategory(CategoryModel category) async {
    final db = await DatabaseService.database;
    return await db.insert(
      'category',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<double> _getBalanceHelper(
    int categoryId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final balances = await getBalancesForCategories(
      [categoryId],
      startDate: startDate,
      endDate: endDate,
    );
    return balances[categoryId] ?? 0.0;
  }

  /// Retrieves the lifetime balance for a single category.
  Future<double> getBalanceById(int categoryId) async {
    return _getBalanceHelper(categoryId);
  }

  Future<double> getBalanceByDate(int categoryId, DateTime date) async {
    final endOfDate = DateTime(date.year, date.month, date.day, 23, 59, 59);
    return _getBalanceHelper(categoryId, endDate: endOfDate);
  }

  Future<double> getBalanceByMonth(int categoryId, DateTime month) async {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 0, 23, 59, 59);
    return _getBalanceHelper(
      categoryId,
      startDate: startOfMonth,
      endDate: endOfMonth,
    );
  }

  Future<double> getBalanceByMonthUpToDate(
    int categoryId,
    DateTime date,
  ) async {
    final startOfMonth = DateTime(date.year, date.month, 1);
    final endOfDate = DateTime(date.year, date.month, date.day, 23, 59, 59);
    return _getBalanceHelper(
      categoryId,
      startDate: startOfMonth,
      endDate: endOfDate,
    );
  }

  /// Calculates the aggregate balance for all categories sharing a specific [behaviour].
  Future<double> getBalanceByBehaviour(
    TypeBehaviour behaviour, {
    DateTime? month,
    DateTime? date,
  }) async {
    final db = await DatabaseService.database;
    final String bhvStr = behaviour.name.toLowerCase();

    final dateFilter = _buildDateFilter(
      column: 't.date',
      date: date,
      month: month,
    );

    // Incoming transactions
    final incomingResult = await db.rawQuery(
      '''
      SELECT IFNULL(SUM(t.amount), 0) as total
      FROM transactions t
      JOIN category c ON t.toCategoryId = c.id
      JOIN type ty ON c.typeId = ty.id
      WHERE LOWER(ty.behaviour) = ? AND COALESCE(t.isActive, 1) = 1${dateFilter.sql}
    ''',
      [bhvStr, ...dateFilter.args],
    );
    final incomingTotal =
        (incomingResult.first['total'] as num?)?.toDouble() ?? 0.0;

    // Outgoing transactions
    final outgoingResult = await db.rawQuery(
      '''
      SELECT IFNULL(SUM(t.amount), 0) as total
      FROM transactions t
      JOIN category c ON t.fromCategoryId = c.id
      JOIN type ty ON c.typeId = ty.id
      WHERE LOWER(ty.behaviour) = ? AND COALESCE(t.isActive, 1) = 1${dateFilter.sql}
    ''',
      [bhvStr, ...dateFilter.args],
    );
    final outgoingTotal =
        (outgoingResult.first['total'] as num?)?.toDouble() ?? 0.0;

    double balance = incomingTotal - outgoingTotal;

    return _applyBehaviourSign(balance, bhvStr);
  }

  Future<double> getBalanceByType(
    int typeId, {
    DateTime? month,
    DateTime? date,
  }) async {
    final db = await DatabaseService.database;

    final List<Map<String, dynamic>> typeData = await db.query(
      'type',
      where: 'id = ?',
      whereArgs: [typeId],
    );
    if (typeData.isEmpty) return 0.0;
    final behaviour = typeData.first['behaviour']?.toString().toLowerCase();

    final dateFilter = _buildDateFilter(
      column: 't.date',
      date: date,
      month: month,
    );

    // Incoming transactions
    final incomingResult = await db.rawQuery(
      '''
      SELECT IFNULL(SUM(t.amount), 0) as total
      FROM transactions t
      JOIN category c ON t.toCategoryId = c.id
      WHERE c.typeId = ? AND COALESCE(t.isActive, 1) = 1${dateFilter.sql}
    ''',
      [typeId, ...dateFilter.args],
    );
    final incomingTotal =
        (incomingResult.first['total'] as num?)?.toDouble() ?? 0.0;

    // Outgoing transactions
    final outgoingResult = await db.rawQuery(
      '''
      SELECT IFNULL(SUM(t.amount), 0) as total
      FROM transactions t
      JOIN category c ON t.fromCategoryId = c.id
      WHERE c.typeId = ? AND COALESCE(t.isActive, 1) = 1${dateFilter.sql}
    ''',
      [typeId, ...dateFilter.args],
    );
    final outgoingTotal =
        (outgoingResult.first['total'] as num?)?.toDouble() ?? 0.0;

    double balance = incomingTotal - outgoingTotal;

    return _applyBehaviourSign(balance, behaviour);
  }

  Future<CategoryModel?> getCategoryById(int id) async {
    final db = await DatabaseService.database;

    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      WHERE c.id = ?
    ''',
      [id],
    );

    if (maps.isNotEmpty) {
      return CategoryModel.fromMap(maps.first);
    }

    return null;
  }

  /// Retrieves a list of categories based on various filters.
  ///
  /// [getActiveOnly]: If true, only returns categories and types that are marked as active.
  /// [typeIds]: Filter by specific type IDs.
  /// [behaviours]: Filter by accounting behaviours.
  /// [isMyAccount]: Filter by whether the category belongs to "My Account" (e.g., bank, cash).
  Future<List<CategoryModel>> getCategories({
    bool getActiveOnly = false,
    List<int>? typeIds,
    List<TypeBehaviour>? behaviours,
    bool? isMyAccount,
  }) async {
    final db = await DatabaseService.database;

    List<String> conditions = [];
    List<dynamic> args = [];

    /// Active filter (cascading — includes type and category chain)
    if (getActiveOnly) {
      conditions.add('COALESCE(c.isActive, 1) = ?');
      args.add(1);
      conditions.add('COALESCE(t.isActive, 1) = ?');
      args.add(1);
    }

    /// Type filter
    if (typeIds != null && typeIds.isNotEmpty) {
      final placeholders = List.generate(typeIds.length, (_) => '?').join(',');
      conditions.add('c.typeId IN ($placeholders)');
      args.addAll(typeIds);
    }

    /// Behaviour filter
    if (behaviours != null && behaviours.isNotEmpty) {
      final placeholders = List.generate(
        behaviours.length,
        (_) => '?',
      ).join(',');
      conditions.add('LOWER(t.behaviour) IN ($placeholders)');
      args.addAll(behaviours.map((b) => b.name.toLowerCase()));
    }

    /// MyAccount filter
    if (isMyAccount != null) {
      conditions.add('t.isMyAccount = ?');
      args.add(isMyAccount ? 1 : 0);
    }

    String whereClause = "";
    if (conditions.isNotEmpty) {
      whereClause = "WHERE ${conditions.join(' AND ')}";
    }

    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      $whereClause
    ''', args);

    return List.generate(maps.length, (i) {
      return CategoryModel.fromMap(maps[i]);
    });
  }

  Future<List<CategoryModel>> searchCategories(
    String query, {
    bool getActiveOnly = false,
  }) async {
    final db = await DatabaseService.database;
    final String searchString = '%$query%';

    String whereClause =
        "(c.name LIKE ? OR c.description LIKE ? OR t.name LIKE ?)";
    if (getActiveOnly) {
      whereClause += " AND c.isActive = 1 AND t.isActive = 1";
    }

    final List<Map<String, dynamic>> maps = await db.rawQuery(
      '''
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      WHERE $whereClause
    ''',
      [searchString, searchString, searchString],
    );

    return List.generate(maps.length, (i) {
      return CategoryModel.fromMap(maps[i]);
    });
  }

  Future<int> updateCategory(CategoryModel category) async {
    final db = await DatabaseService.database;

    return await db.update(
      'category',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<int> deleteCategory(int id) async {
    final db = await DatabaseService.database;
    return await db.delete('category', where: 'id = ?', whereArgs: [id]);
  }

  Future<bool> canDeleteCategory(int id) async {
    final db = await DatabaseService.database;
    final result = await db.query(
      'transactions',
      where: 'fromCategoryId = ? OR toCategoryId = ?',
      whereArgs: [id, id],
      limit: 1,
    );
    return result.isEmpty;
  }

  Future<void> deleteCategoryWithTransactions(int id) async {
    final db = await DatabaseService.database;
    await db.transaction((txn) async {
      await txn.delete(
        'transactions',
        where: 'fromCategoryId = ? OR toCategoryId = ?',
        whereArgs: [id, id],
      );
      await txn.delete('category', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Toggles the [isActive] status for a list of category [ids].
  Future<void> toggleActive(List<int> ids, bool isActive) async {
    if (ids.isEmpty) return;
    final db = await DatabaseService.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.update(
      'category',
      {
        'isActive': isActive ? 1 : 0,
        'updatedAt': DateTime.now().toIso8601String(),
      },
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  Future<int> activateAllCategoriesForType(int typeId) async {
    final db = await DatabaseService.database;
    return await db.update(
      'category',
      {'isActive': 1, 'updatedAt': DateTime.now().toIso8601String()},
      where: 'typeId = ?',
      whereArgs: [typeId],
    );
  }

  Future<bool> categoryExists(String name, {int? excludeId}) async {
    final db = await DatabaseService.database;

    final result = await db.query(
      'category',
      where: excludeId == null ? 'name = ?' : 'name = ? AND id != ?',
      whereArgs: excludeId == null ? [name] : [name, excludeId],
    );

    return result.isNotEmpty;
  }

  /// Groups a list of categories by their associated [TypeModel].
  ///
  /// [isPnlView]: If true, sorts categories to prioritize Income.
  /// Otherwise, prioritizes "My Account" items for a Balance Sheet view.
  Map<TypeModel, List<CategoryModel>> groupCategories(
    List<CategoryModel> categories, {
    bool isPnlView = false,
  }) {
    // Use an id-based map to group categories first
    Map<int, List<CategoryModel>> groupedById = {};
    Map<int, TypeModel> typeMap = {};

    for (var category in categories) {
      final type = category.type;
      if (type == null || type.id == null) continue;

      if (!groupedById.containsKey(type.id)) {
        groupedById[type.id!] = [];
        typeMap[type.id!] = type;
      }
      groupedById[type.id!]!.add(category);
    }

    // Sort types based on P&L and Balance view requirements
    final sortedTypes = typeMap.values.toList()
      ..sort((a, b) {
        if (isPnlView) {
          // In P&L, Income (Creditor) comes first
          if (a.behaviour == TypeBehaviour.creditor &&
              b.behaviour != TypeBehaviour.creditor) {
            return -1;
          }
          if (b.behaviour == TypeBehaviour.creditor &&
              a.behaviour != TypeBehaviour.creditor) {
            return 1;
          }
        } else {
          // In Balance, My Account (Cash/Bank) comes first
          if (a.isMyAccount == true && b.isMyAccount != true) {
            return -1;
          }
          if (b.isMyAccount == true && a.isMyAccount != true) {
            return 1;
          }
        }

        // Secondary sorting: Alphabetical
        final nameA = (a.name ?? "").toLowerCase();
        final nameB = (b.name ?? "").toLowerCase();
        return nameA.compareTo(nameB);
      });

    // Create the final grouped map in sorted order
    Map<TypeModel, List<CategoryModel>> finalGrouped = {};
    for (var type in sortedTypes) {
      finalGrouped[type] = groupedById[type.id!]!;
    }

    return finalGrouped;
  }
}

class _DateFilter {
  final String sql;
  final List<Object?> args;

  const _DateFilter({required this.sql, required this.args});
}
