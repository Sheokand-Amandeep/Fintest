import 'package:sqflite/sqflite.dart';
import 'package:fintracker/services/database_service.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/models/category_model.dart';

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

    // OPTIMIZATION: Combined incoming & outgoing transaction fetches into a single SQL query
    final aggregateData = await db.rawQuery(
      '''
      SELECT 
        c.id,
        t.behaviour,
        IFNULL(SUM(CASE WHEN tx.toCategoryId = c.id THEN tx.amount ELSE 0 END), 0) as incoming_total,
        IFNULL(SUM(CASE WHEN tx.fromCategoryId = c.id THEN tx.amount ELSE 0 END), 0) as outgoing_total
      FROM category c
      JOIN type t ON c.typeId = t.id
      LEFT JOIN transactions tx ON (tx.toCategoryId = c.id OR tx.fromCategoryId = c.id) 
        AND COALESCE(tx.isActive, 1) = 1 ${dateFilter.sql.replaceAll('date', 'tx.date')}
      WHERE c.id IN ($placeholders)
      GROUP BY c.id, t.behaviour
      ''',
      [...dateFilter.args, ...categoryIds],
    );

    final Map<int, double> balances = {for (var id in categoryIds) id: 0.0};

    for (final row in aggregateData) {
      final id = row['id'] as int;
      final incoming = (row['incoming_total'] as num).toDouble();
      final outgoing = (row['outgoing_total'] as num).toDouble();
      final behaviour = row['behaviour']?.toString().toLowerCase();

      final netBalance = incoming - outgoing;
      balances[id] = _applyBehaviourSign(netBalance, behaviour);
    }

    return balances;
  }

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

  Future<double> getBalanceById(int categoryId) async {
    return _getBalanceHelper(categoryId);
  }

  Future<double> getBalanceByDate(int categoryId, DateTime date) async {
    return _getBalanceHelper(
      categoryId,
      endDate: DateTime(date.year, date.month, date.day, 23, 59, 59),
    );
  }

  Future<double> getBalanceByMonth(int categoryId, DateTime month) async {
    return _getBalanceHelper(
      categoryId,
      startDate: DateTime(month.year, month.month, 1),
      endDate: DateTime(month.year, month.month + 1, 0, 23, 59, 59),
    );
  }

  Future<double> getBalanceByMonthUpToDate(
    int categoryId,
    DateTime date,
  ) async {
    return _getBalanceHelper(
      categoryId,
      startDate: DateTime(date.year, date.month, 1),
      endDate: DateTime(date.year, date.month, date.day, 23, 59, 59),
    );
  }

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

    // OPTIMIZATION: Consolidated structural queries into a single conditional sum
    final result = await db.rawQuery(
      '''
      SELECT 
        IFNULL(SUM(CASE WHEN t.toCategoryId = c.id THEN t.amount ELSE 0 END), 0) as incoming,
        IFNULL(SUM(CASE WHEN t.fromCategoryId = c.id THEN t.amount ELSE 0 END), 0) as outgoing
      FROM transactions t
      JOIN category c ON (t.toCategoryId = c.id OR t.fromCategoryId = c.id)
      JOIN type ty ON c.typeId = ty.id
      WHERE LOWER(ty.behaviour) = ? AND COALESCE(t.isActive, 1) = 1${dateFilter.sql}
    ''',
      [bhvStr, ...dateFilter.args],
    );

    if (result.isEmpty) return 0.0;
    final row = result.first;
    final incomingTotal = (row['incoming'] as num).toDouble();
    final outgoingTotal = (row['outgoing'] as num).toDouble();

    return _applyBehaviourSign(incomingTotal - outgoingTotal, bhvStr);
  }

  Future<double> getBalanceByType(
    int typeId, {
    DateTime? month,
    DateTime? date,
  }) async {
    final db = await DatabaseService.database;

    final List<Map<String, dynamic>> typeData = await db.query(
      'type',
      columns: ['behaviour'], // OPTIMIZATION: Only fetch needed column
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

    // OPTIMIZATION: Consolidated incoming and outgoing calculations into one DB call
    final result = await db.rawQuery(
      '''
      SELECT 
        IFNULL(SUM(CASE WHEN t.toCategoryId = c.id THEN t.amount ELSE 0 END), 0) as incoming,
        IFNULL(SUM(CASE WHEN t.fromCategoryId = c.id THEN t.amount ELSE 0 END), 0) as outgoing
      FROM transactions t
      JOIN category c ON (t.toCategoryId = c.id OR t.fromCategoryId = c.id)
      WHERE c.typeId = ? AND COALESCE(t.isActive, 1) = 1${dateFilter.sql}
    ''',
      [typeId, ...dateFilter.args],
    );

    if (result.isEmpty) return 0.0;
    final row = result.first;
    final incomingTotal = (row['incoming'] as num).toDouble();
    final outgoingTotal = (row['outgoing'] as num).toDouble();

    return _applyBehaviourSign(incomingTotal - outgoingTotal, behaviour);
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

    return maps.isNotEmpty ? CategoryModel.fromMap(maps.first) : null;
  }

  Future<List<CategoryModel>> getCategories({
    bool getActiveOnly = false,
    List<int>? typeIds,
    List<TypeBehaviour>? behaviours,
    bool? isMyAccount,
  }) async {
    final db = await DatabaseService.database;
    final conditions = <String>[];
    final args = <dynamic>[];

    if (getActiveOnly) {
      conditions.add('COALESCE(c.isActive, 1) = 1');
      conditions.add('COALESCE(t.isActive, 1) = 1');
    }

    if (typeIds != null && typeIds.isNotEmpty) {
      final placeholders = List.filled(typeIds.length, '?').join(',');
      conditions.add('c.typeId IN ($placeholders)');
      args.addAll(typeIds);
    }

    if (behaviours != null && behaviours.isNotEmpty) {
      final placeholders = List.filled(behaviours.length, '?').join(',');
      conditions.add('LOWER(t.behaviour) IN ($placeholders)');
      args.addAll(behaviours.map((b) => b.name.toLowerCase()));
    }

    if (isMyAccount != null) {
      conditions.add('t.isMyAccount = ?');
      args.add(isMyAccount ? 1 : 0);
    }

    final whereClause = conditions.isEmpty
        ? ""
        : "WHERE ${conditions.join(' AND ')}";

    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      $whereClause
    ''', args);

    return List.generate(maps.length, (i) => CategoryModel.fromMap(maps[i]));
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

    return List.generate(maps.length, (i) => CategoryModel.fromMap(maps[i]));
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

  Future<void> toggleActive(List<int> ids, bool isActive) async {
    if (ids.isEmpty) return;
    final db = await DatabaseService.database;
    final placeholders = List.filled(ids.length, '?').join(',');

    // OPTIMIZATION: Calculated time string once outside the call
    final nowStr = DateTime.now().toIso8601String();

    await db.update(
      'category',
      {'isActive': isActive ? 1 : 0, 'updatedAt': nowStr},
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
      columns: [
        'id',
      ], // OPTIMIZATION: Avoid fetching all data segments for true/false lookups
      where: excludeId == null ? 'name = ?' : 'name = ? AND id != ?',
      whereArgs: excludeId == null ? [name] : [name, excludeId],
      limit: 1,
    );

    return result.isNotEmpty;
  }

  Map<TypeModel, List<CategoryModel>> groupCategories(
    List<CategoryModel> categories, {
    bool isPnlView = false,
  }) {
    final Map<int, List<CategoryModel>> groupedById = {};
    final Map<int, TypeModel> typeMap = {};

    for (final category in categories) {
      final type = category.type;
      if (type == null || type.id == null) continue;

      groupedById.putIfAbsent(type.id!, () => []).add(category);
      typeMap[type.id!] = type;
    }

    final sortedTypes = typeMap.values.toList()
      ..sort((a, b) {
        if (isPnlView) {
          final aIsCreditor = a.behaviour == TypeBehaviour.creditor;
          final bIsCreditor = b.behaviour == TypeBehaviour.creditor;
          if (aIsCreditor != bIsCreditor) return aIsCreditor ? -1 : 1;
        } else {
          final aMyAcc = a.isMyAccount == true;
          final bMyAcc = b.isMyAccount == true;
          if (aMyAcc != bMyAcc) return aMyAcc ? -1 : 1;
        }

        // OPTIMIZATION: Fallback alphabetic sorting without redundant nesting loops
        return (a.name ?? "").toLowerCase().compareTo(
          (b.name ?? "").toLowerCase(),
        );
      });

    return {for (final type in sortedTypes) type: groupedById[type.id!]!};
  }
}

class _DateFilter {
  final String sql;
  final List<Object?> args;

  const _DateFilter({required this.sql, required this.args});
}
