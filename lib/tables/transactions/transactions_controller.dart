import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:android_intent_plus/android_intent.dart';


import '../../core/database_service.dart';
import 'transactions_model.dart';
import '../category/category_controller.dart';
import '../category/category_model.dart';
import '../type/type_model.dart';

class TransactionController {
  final CategoryController categoryController = CategoryController();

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

  /// Save a UPI-related transaction and optionally update the category's UPI ID.
  /// Returns the saved transaction's ID (or existing ID when editing).
  Future<int?> saveUpiTransaction({
    required bool isEditing,
    required TransactionModel? oldTransaction,
    required String amountStr,
    required String description,
    required int fromCategoryId,
    required CategoryModel toCategory,
    required DateTime date,
    required bool isActive,
    String?
    upiIdToSave, // If non-null, saves this UPI ID to the category record
  }) async {
    // Optionally persist the UPI ID to the category
    if (upiIdToSave != null && upiIdToSave.isNotEmpty) {
      toCategory.upiId = upiIdToSave;
      await categoryController.updateCategory(toCategory);
    }

    final transaction = buildTransaction(
      isEditing: isEditing,
      oldTransaction: oldTransaction,
      amountStr: amountStr,
      description: description,
      fromCategoryId: fromCategoryId,
      toCategoryId: toCategory.id,
      date: date,
      isActive: isActive,
    );

    if (isEditing) {
      await updateTransaction(transaction);
      return transaction.id;
    } else {
      return await insertTransaction(transaction);
    }
  }

  /// Build and launch a UPI deep link using a pure URL (no Android intent).
  /// Uses LaunchMode.externalNonBrowserApplication so the UPI app opens
  /// as a fully separate task, not overlaid on top of the Flutter app.
  Future<bool> launchUpiUrl({
    required String upiId,
    required String amountStr,
    required String description,
    required String categoryName,
  }) async {
    final String tn =
        description.trim().isNotEmpty ? description.trim() : categoryName;
    final String upiUrlStr =
        'upi://pay?pa=${Uri.encodeComponent(upiId)}'
        '&pn=Amandeep'
        '&tn=${Uri.encodeComponent(tn)}'
        '&am=$amountStr'
        '&cu=INR';

    if (Platform.isAndroid) {
      final AndroidIntent intent = AndroidIntent(
        action: 'action_view',
        data: upiUrlStr,
      );
      try {
        await intent.launch();
        return true;
      } catch (e) {
        // Fallback to url_launcher if intent fails
        final Uri upiUri = Uri.parse(upiUrlStr);
        return await launchUrl(upiUri, mode: LaunchMode.externalApplication);
      }
    } else {
      final Uri upiUri = Uri.parse(upiUrlStr);
      try {
        return await launchUrl(
          upiUri,
          mode: LaunchMode.externalNonBrowserApplication,
        );
      } catch (_) {
        return false;
      }
    }
  }

  /// 🔥 NEW: Save handler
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

    /// Active filter
    /// Active filter (Cascading)
    if (getActiveOnly) {
      conditions.add('t.isActive = ?');
      args.add(1);
      conditions.add('fc.isActive = ?');
      args.add(1);
      conditions.add('tc.isActive = ?');
      args.add(1);
      conditions.add('ft.isActive = ?');
      args.add(1);
      conditions.add('tt.isActive = ?');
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
          " AND t.isActive = 1 AND fc.isActive = 1 AND tc.isActive = 1 AND ft.isActive = 1 AND tt.isActive = 1";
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
          ty.name as behaviourName, ty.behaviour, ty.isMyAccount, ty.upi,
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
        ty.name as behaviourName, ty.behaviour, ty.isMyAccount, ty.upi,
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
