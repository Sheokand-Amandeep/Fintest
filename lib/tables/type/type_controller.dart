import 'package:sqflite/sqflite.dart';
import '../../core/database_service.dart';
import 'type_model.dart';
import '../category/category_controller.dart';

/// A controller that manages business logic for Transaction Types.
/// 
/// It handles CRUD operations for types and aggregate balance calculations
/// across all categories belonging to a specific type.
class TypeController {
  /// Inserts a new transaction type into the database.
  Future<int> insertType(TypeModel type) async {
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
    final db = await DatabaseService.database;
    return await db.delete('type', where: 'id = ?', whereArgs: [id]);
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
}

