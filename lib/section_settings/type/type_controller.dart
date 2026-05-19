import 'package:sqflite/sqflite.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

/// A controller that manages business logic for Transaction Types.
///
/// It handles CRUD operations for types and aggregate balance calculations
/// across all categories belonging to a specific type.
class TypeController {
  final AuthController authController;

  TypeController(this.authController);

  /// Inserts a new transaction type into the database.
  Future<int> insertType(TypeModel type) async {
    if (!authController.can(AppPermission.dbTypeInsert)) {
      throw SecurityException(
        "Permission denied to create type",
        permission: AppPermission.dbTypeInsert,
      );
    }
    final db = await DatabaseService.database;
    return await db.insert(
      'type',
      type.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves all transaction types from the database.
  ///
  /// [getActiveOnly]: If true, only returns types marked as active.
  Future<List<TypeModel>> getTypes({bool getActiveOnly = false}) async {
    if (!authController.can(AppPermission.getTypeList)) {
      throw SecurityException(
        "Permission denied to view type list",
        permission: AppPermission.getTypeList,
      );
    }
    final db = await DatabaseService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'type',
      where: getActiveOnly ? 'isActive = ?' : null,
      whereArgs: getActiveOnly ? [1] : null,
    );

    return List.generate(maps.length, (i) {
      return TypeModel.fromMap(maps[i]);
    });
  }

  /// Retrieves a specific transaction type by its [id].
  Future<TypeModel?> getTypeById(int id) async {
    if (!authController.can(AppPermission.pageTypeDetail) &&
        !authController.can(AppPermission.dbTypeUpdate)) {
      throw SecurityException(
        "Permission denied to view type detail",
        permission: AppPermission.pageTypeDetail,
      );
    }
    final db = await DatabaseService.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'type',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return TypeModel.fromMap(maps.first);
    }
    return null;
  }

  /// Updates an existing transaction type.
  Future<int> updateType(TypeModel type) async {
    if (!authController.can(AppPermission.dbTypeUpdate)) {
      throw SecurityException(
        "Permission denied to update type",
        permission: AppPermission.dbTypeUpdate,
      );
    }

    // Check if active status is being modified
    final existing = await getTypeById(type.id!);
    if (existing != null && existing.isActive != type.isActive) {
      if (!authController.can(AppPermission.dbTypeToggleActive)) {
        throw SecurityException(
          "Permission denied to change type active status",
          permission: AppPermission.dbTypeToggleActive,
        );
      }
    }

    final db = await DatabaseService.database;
    return await db.update(
      'type',
      type.toMap(),
      where: 'id = ?',
      whereArgs: [type.id],
    );
  }

  /// Deletes a transaction type from the database.
  Future<int> deleteType(int id) async {
    if (!authController.can(AppPermission.dbTypeDelete)) {
      throw SecurityException(
        "Permission denied to delete type",
        permission: AppPermission.dbTypeDelete,
      );
    }
    final db = await DatabaseService.database;
    return await db.delete('type', where: 'id = ?', whereArgs: [id]);
  }

  Future<bool> canDeleteType(int id) async {
    final db = await DatabaseService.database;
    final result = await db.query(
      'category',
      where: 'typeId = ?',
      whereArgs: [id],
      limit: 1,
    );
    return result.isEmpty;
  }

  Future<void> deleteTypeWithCategories(int id) async {
    if (!authController.can(AppPermission.dbTypeDeleteWithCategories)) {
      throw SecurityException(
        "Permission denied to delete type with categories",
        permission: AppPermission.dbTypeDeleteWithCategories,
      );
    }
    final db = await DatabaseService.database;
    await db.transaction((txn) async {
      // Find all categories for this type
      final categories = await txn.query(
        'category',
        columns: ['id'],
        where: 'typeId = ?',
        whereArgs: [id],
      );

      for (var cat in categories) {
        final catId = cat['id'] as int;
        // Delete all transactions for each category
        await txn.delete(
          'transactions',
          where: 'fromCategoryId = ? OR toCategoryId = ?',
          whereArgs: [catId, catId],
        );
      }

      // Delete all categories for this type
      await txn.delete('category', where: 'typeId = ?', whereArgs: [id]);

      // Finally delete the type
      await txn.delete('type', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Checks if a type with the given [name] already exists.
  ///
  /// [excludeId]: Optional ID to ignore (useful when checking uniqueness during an edit).
  Future<bool> typeExists(String name, {int? excludeId}) async {
    final db = await DatabaseService.database;
    final result = await db.query(
      'type',
      where: excludeId == null ? 'name = ?' : 'name = ? AND id != ?',
      whereArgs: excludeId == null ? [name] : [name, excludeId],
    );
    return result.isNotEmpty;
  }

  Future<double> getBalanceByTypeId(
    int id, {
    DateTime? month,
    DateTime? date,
  }) async {
    if (!authController.can(AppPermission.getTypeBalance)) {
      throw SecurityException(
        "Permission denied to view type balance detail",
        permission: AppPermission.getTypeBalance,
      );
    }
    final balances = await getBalancesForTypes([id], month: month, date: date);
    return balances[id] ?? 0.0;
  }

  /// Calculates the aggregate balances for a list of type [ids].
  ///
  /// Resolves the N+1 query issue by batch-fetching all categories and balances.
  Future<Map<int, double>> getBalancesForTypes(
    List<int> ids, {
    DateTime? month,
    DateTime? date,
  }) async {
    if (!authController.can(AppPermission.getTypeBalance)) {
      throw SecurityException(
        "Permission denied to view type balance detail",
        permission: AppPermission.getTypeBalance,
      );
    }
    if (ids.isEmpty) return {};

    final Map<int, double> typeBalances = {for (var id in ids) id: 0.0};
    final db = await DatabaseService.database;
    final placeholders = List.generate(ids.length, (_) => '?').join(',');

    String dateCondition = "";
    List<dynamic> dateArgs = [];
    if (month != null) {
      final startOfMonth = DateTime(
        month.year,
        month.month,
        1,
      ).toIso8601String();
      final endOfMonth = DateTime(
        month.year,
        month.month + 1,
        0,
        23,
        59,
        59,
      ).toIso8601String();
      dateCondition = " AND t.date >= ? AND t.date <= ?";
      dateArgs = [startOfMonth, endOfMonth];
    } else if (date != null) {
      final endOfDate = DateTime(
        date.year,
        date.month,
        date.day,
        23,
        59,
        59,
      ).toIso8601String();
      dateCondition = " AND t.date <= ?";
      dateArgs = [endOfDate];
    }

    final rows = await db.rawQuery(
      '''
      SELECT
        c.typeId as typeId,
        LOWER(ty.behaviour) as behaviour,
        SUM(CASE WHEN t.toCategoryId = c.id THEN t.amount ELSE 0 END) as incoming,
        SUM(CASE WHEN t.fromCategoryId = c.id THEN t.amount ELSE 0 END) as outgoing
      FROM category c
      JOIN type ty ON c.typeId = ty.id
      LEFT JOIN transactions t
        ON (t.toCategoryId = c.id OR t.fromCategoryId = c.id)
        AND COALESCE(t.isActive, 1) = 1$dateCondition
      WHERE c.typeId IN ($placeholders)
        AND COALESCE(c.isActive, 1) = 1
        AND COALESCE(ty.isActive, 1) = 1
      GROUP BY c.typeId, ty.behaviour
    ''',
      [...dateArgs, ...ids],
    );

    for (var row in rows) {
      final typeId = row['typeId'] as int;
      final incoming = (row['incoming'] as num?)?.toDouble() ?? 0.0;
      final outgoing = (row['outgoing'] as num?)?.toDouble() ?? 0.0;
      var balance = incoming - outgoing;
      if (row['behaviour'] == 'creditor') {
        balance *= -1;
      }
      typeBalances[typeId] = balance;
    }

    return typeBalances;
  }

  /// Toggles the [isActive] status for a list of type [ids].
  Future<void> toggleActive(List<int> ids, bool isActive) async {
    if (!authController.can(AppPermission.dbTypeToggleActive)) {
      throw SecurityException(
        "Permission denied to change type active status",
        permission: AppPermission.dbTypeToggleActive,
      );
    }
    if (ids.isEmpty) return;
    final db = await DatabaseService.database;
    await db.transaction((txn) async {
      for (var id in ids) {
        await txn.update(
          'type',
          {'isActive': isActive ? 1 : 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
  }
}
