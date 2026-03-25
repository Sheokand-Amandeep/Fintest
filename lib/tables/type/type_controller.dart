import 'package:sqflite/sqflite.dart';
import '../../core/database_service.dart';
import 'type_model.dart';
import '../category/category_controller.dart';

class TypeController {
  Future<int> insertType(TypeModel type) async {
    final db = await DatabaseService.database;
    return await db.insert(
      'type',
      type.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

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

  Future<int> updateType(TypeModel type) async {
    final db = await DatabaseService.database;
    return await db.update(
      'type',
      type.toMap(),
      where: 'id = ?',
      whereArgs: [type.id],
    );
  }

  Future<int> deleteType(int id) async {
    final db = await DatabaseService.database;
    return await db.delete(
      'type',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<bool> typeExists(String name, {int? excludeId}) async {
    final db = await DatabaseService.database;
    final result = await db.query(
      'type',
      where: excludeId == null ? 'name = ?' : 'name = ? AND id != ?',
      whereArgs: excludeId == null ? [name] : [name, excludeId],
    );
    return result.isNotEmpty;
  }

  Future<double> getBalanceByTypeId(int id) async {
    final CategoryController categoryController = CategoryController();
    final categories = await categoryController.getCategories(typeIds: [id]);

    double total = 0;
    for (var cat in categories) {
      if (cat.isActive == true) {
        total += await categoryController.getBalanceById(cat.id!);
      }
    }
    return total;
  }
}
