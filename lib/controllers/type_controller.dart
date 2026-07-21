import 'package:sqflite/sqflite.dart';
import 'package:fintracker/services/database_service.dart';
import 'package:fintracker/models/type_model.dart';

class TypeController {
  TypeController();
  Future<int> insertType(TypeModel type) async {
    final db = await DatabaseService.database;
    return await db.insert(
      'type',
      type.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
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
    return await db.delete('type', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteTypeWithCategories(int id) async {
    final db = await DatabaseService.database;
    await db.transaction((txn) async {
      final categories = await txn.query(
        'category',
        columns: ['id'],
        where: 'typeId = ?',
        whereArgs: [id],
      );

      for (var cat in categories) {
        final catId = cat['id'] as int;
        await txn.delete(
          'transactions',
          where: 'fromCategoryId = ? OR toCategoryId = ?',
          whereArgs: [catId, catId],
        );
      }

      await txn.delete('category', where: 'typeId = ?', whereArgs: [id]);
      await txn.delete('type', where: 'id = ?', whereArgs: [id]);
    });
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

  Future<double> getBalanceByTypeId(
    int id, {
    DateTime? month,
    DateTime? date,
  }) async {
    final balances = await getBalancesForTypes([id], month: month, date: date);
    return balances[id] ?? 0.0;
  }

  Future<Map<int, double>> getBalancesForTypes(
    List<int> ids, {
    DateTime? month,
    DateTime? date,
  }) async {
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

  Future<void> toggleActive(List<int> ids, bool isActive) async {
    if (ids.isEmpty) return;
    final db = await DatabaseService.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.update(
      'type',
      {'isActive': isActive ? 1 : 0},
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }
}
