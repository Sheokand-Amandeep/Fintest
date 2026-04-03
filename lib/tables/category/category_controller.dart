import 'package:sqflite/sqflite.dart';
import '../../core/database_service.dart';
import '../type/type_model.dart';
import 'category_model.dart';

String capitalize(String s) {
  return s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '';
}

class CategoryController {
  Future<int> insertCategory(CategoryModel category) async {
    final db = await DatabaseService.database;
    return await db.insert(
      'category',
      category.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> updateUpiIdByCategoryId(int id, String upiId) async {
    final db = await DatabaseService.database;

    return await db.update(
      'category',
      {'upiId': upiId, 'updatedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateDefaultToCategory(int categoryId, int? defaultToId) async {
    final db = await DatabaseService.database;
    return await db.update(
      'category',
      {'defaultToCategoryId': defaultToId, 'updatedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [categoryId],
    );
  }

  Future<int> updateDefaultFromCategory(int categoryId, int? defaultFromId) async {
    final db = await DatabaseService.database;
    return await db.update(
      'category',
      {'defaultFromCategoryId': defaultFromId, 'updatedAt': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [categoryId],
    );
  }

  Future<double> getBalanceById(int categoryId) async {
    final db = await DatabaseService.database;

    // Fetch category with type for behaviour
    final List<Map<String, dynamic>> categoryData = await db.rawQuery('''
      SELECT c.startvalue, t.behaviour 
      FROM category c 
      LEFT JOIN type t ON c.typeId = t.id 
      WHERE c.id = ?
    ''', [categoryId]);

    if (categoryData.isEmpty) return 0.0;

    final startvalue =
        (categoryData.first['startvalue'] as num?)?.toDouble() ?? 0.0;
    final behaviour = categoryData.first['behaviour']?.toString().toLowerCase();

    /// incoming transactions
    final incoming = await db.rawQuery(
      '''
    SELECT SUM(amount) as total
    FROM transactions
    WHERE toCategoryId = ? AND isActive = 1
  ''',
      [categoryId],
    );

    /// outgoing transactions
    final outgoing = await db.rawQuery(
      '''
    SELECT SUM(amount) as total
    FROM transactions
    WHERE fromCategoryId = ? AND isActive = 1
  ''',
      [categoryId],
    );

    double incomingSum = (incoming.first['total'] as num?)?.toDouble() ?? 0.0;
    double outgoingSum = (outgoing.first['total'] as num?)?.toDouble() ?? 0.0;

    double balance = startvalue + incomingSum - outgoingSum;

    if (behaviour == 'creditor') {
      balance *= -1;
    }

    return balance;
  }

  Future<double> getBalanceByBehaviour(TypeBehaviour behaviour) async {
    final categories = await getCategories(
      getActiveOnly: true,
      behaviours: [behaviour],
    );

    double total = 0;
    for (var cat in categories) {
      total += await getBalanceById(cat.id!);
    }
    return total;
  }

  Future<double> getBalanceByType(int typeId) async {
    final categories = await getCategories(
      getActiveOnly: true,
      typeIds: [typeId],
    );

    double total = 0;
    for (var cat in categories) {
      total += await getBalanceById(cat.id!);
    }
    return total;
  }


  Future<CategoryModel?> getCategoryById(int id) async {
    final db = await DatabaseService.database;

    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount, t.showQR, t.showUPI
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      WHERE c.id = ?
    ''', [id]);

    if (maps.isNotEmpty) {
      return CategoryModel.fromMap(maps.first);
    }

    return null;
  }

  Future<List<CategoryModel>> getCategories({
    bool getActiveOnly = false,
    List<int>? typeIds,
    List<TypeBehaviour>? behaviours,
    bool? isMyAccount,
  }) async {
    final db = await DatabaseService.database;

    List<String> conditions = [];
    List<dynamic> args = [];

    /// Active filter
    /// Active filter (Cascading)
    if (getActiveOnly) {
      conditions.add('c.isActive = ?');
      args.add(1);
      conditions.add('t.isActive = ?');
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
      final placeholders = List.generate(behaviours.length, (_) => '?').join(',');
      conditions.add('t.behaviour IN ($placeholders)');
      args.addAll(behaviours.map((b) => b.name));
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
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount, t.showQR, t.showUPI
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      $whereClause
    ''', args);

    return List.generate(maps.length, (i) {
      return CategoryModel.fromMap(maps[i]);
    });
  }

  Future<List<CategoryModel>> searchCategories(String query, {bool getActiveOnly = false}) async {
    final db = await DatabaseService.database;
    final String searchString = '%$query%';

    String whereClause = "(c.name LIKE ? OR c.description LIKE ? OR t.name LIKE ?)";
    if (getActiveOnly) {
      whereClause += " AND c.isActive = 1 AND t.isActive = 1";
    }

    final List<Map<String, dynamic>> maps = await db.rawQuery('''
      SELECT c.*, t.id as typeTableId, t.name as behaviourName, t.behaviour, t.isMyAccount, t.showQR, t.showUPI
      FROM category c
      LEFT JOIN type t ON c.typeId = t.id
      WHERE $whereClause
    ''', [searchString, searchString, searchString]);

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

  Map<TypeModel, List<CategoryModel>> groupCategories(
    List<CategoryModel> categories,
  ) {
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

    // Sort IDs to ensure consistent group order
    final sortedIds = groupedById.keys.toList()..sort();

    // Create the final grouped map in sorted order
    Map<TypeModel, List<CategoryModel>> finalGrouped = {};
    for (var id in sortedIds) {
      finalGrouped[typeMap[id]!] = groupedById[id]!;
    }

    return finalGrouped;
  }
}
