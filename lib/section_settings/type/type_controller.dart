import 'package:sqflite/sqflite.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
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

  /// Calculates the aggregate balance for all active categories under a specific [id].
  /// 
  /// Supports filtering by [month] or [date].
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
    final CategoryController categoryController = CategoryController();
    // Fetch all categories for this type.
    final categories = await categoryController.getCategories(typeIds: [id]);

    // Extract active category IDs.
    final catIds = categories
        .where((c) => c.isActive == true)
        .map((c) => c.id!)
        .toList();
    if (catIds.isEmpty) return 0.0;

    // Get individual balances for these categories.
    final balances = await categoryController.getBalancesForCategories(
      catIds,
      month: month,
      date: date,
    );

    // Sum up all category balances.
    double total = 0.0;
    for (var cid in catIds) {
      total += balances[cid] ?? 0.0;
    }
    return total;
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
