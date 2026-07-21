import 'package:sqflite/sqflite.dart';
import 'database_service.dart';

/// Repository for report-related data access and aggregations.
///
/// Centralizes SQL used by PDF report generators so queries and
/// performance optimizations live in one place.
class ReportRepository {
  ReportRepository();

  /// Fetches transactions related to the given `typeId`.
  ///
  /// Returns a list of rows as maps. Callers can compute presentation-layer
  /// aggregates or request separate aggregate methods below.
  Future<List<Map<String, dynamic>>> fetchTransactionsForType(
    int typeId,
  ) async {
    final Database db = await DatabaseService.database;

    final rows = await db.rawQuery(
      '''
      SELECT t.*, 
             fc.name AS fromCategoryName, 
             tc.name AS toCategoryName
      FROM transactions t
      LEFT JOIN category fc ON t.fromCategoryId = fc.id
      LEFT JOIN category tc ON t.toCategoryId = tc.id
      WHERE (fc.typeId = ? OR tc.typeId = ?) AND t.isActive = 1
      ORDER BY date DESC
    ''',
      [typeId, typeId],
    );

    return rows;
  }

  /// Fetches aggregate metrics for a given `typeId` (sum/count/min/max).
  Future<Map<String, Object?>> fetchAggregatesForType(int typeId) async {
    final Database db = await DatabaseService.database;

    final agg = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(t.amount), 0) as totalAmount,
        COUNT(t.id) as txCount,
        COALESCE(MAX(t.amount), 0) as maxAmount,
        COALESCE(MIN(t.amount), 0) as minAmount
      FROM transactions t
      LEFT JOIN category c_from ON t.fromCategoryId = c_from.id
      LEFT JOIN category c_to ON t.toCategoryId = c_to.id
      WHERE (c_from.typeId = ? OR c_to.typeId = ?) AND t.isActive = 1
    ''',
      [typeId, typeId],
    );

    return agg.isNotEmpty ? agg.first : <String, Object?>{};
  }

  /// Fetches inflow and outflow totals for a set of category IDs within a type.
  Future<Map<String, Object?>> fetchTypeFlowSummary(
    int typeId,
    List<int> categoryIds,
  ) async {
    if (categoryIds.isEmpty) {
      return {
        'totalInflow': 0.0,
        'totalOutflow': 0.0,
        'inflowCount': 0,
        'outflowCount': 0,
      };
    }

    final Database db = await DatabaseService.database;
    final placeholders = List.filled(categoryIds.length, '?').join(', ');
    final params = [
      ...categoryIds, // toCategoryId IN   (totalInflow)
      ...categoryIds, // fromCategoryId NOT IN (totalInflow)
      ...categoryIds, // fromCategoryId IN  (totalOutflow)
      ...categoryIds, // toCategoryId NOT IN  (totalOutflow)
      ...categoryIds, // toCategoryId IN   (inflowCount)
      ...categoryIds, // fromCategoryId NOT IN (inflowCount)
      ...categoryIds, // fromCategoryId IN  (outflowCount)
      ...categoryIds, // toCategoryId NOT IN  (outflowCount)
      ...categoryIds, // WHERE fromCategoryId IN
      ...categoryIds, // WHERE toCategoryId IN
    ];

    // FIX: Exclude internal transfers (both sides in this type) to avoid
    // double-counting the same transaction as both an inflow and an outflow.
    // An "inflow" is money entering from OUTSIDE this type.
    // An "outflow" is money leaving TO OUTSIDE this type.
    final result = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN t.toCategoryId IN ($placeholders)
                            AND t.fromCategoryId NOT IN ($placeholders)
                        THEN t.amount ELSE 0 END), 0) AS totalInflow,
        COALESCE(SUM(CASE WHEN t.fromCategoryId IN ($placeholders)
                            AND t.toCategoryId NOT IN ($placeholders)
                        THEN t.amount ELSE 0 END), 0) AS totalOutflow,
        COALESCE(SUM(CASE WHEN t.toCategoryId IN ($placeholders)
                            AND t.fromCategoryId NOT IN ($placeholders)
                        THEN 1 ELSE 0 END), 0) AS inflowCount,
        COALESCE(SUM(CASE WHEN t.fromCategoryId IN ($placeholders)
                            AND t.toCategoryId NOT IN ($placeholders)
                        THEN 1 ELSE 0 END), 0) AS outflowCount
      FROM transactions t
      WHERE t.isActive = 1
        AND (t.fromCategoryId IN ($placeholders) OR t.toCategoryId IN ($placeholders))
    ''', params);

    return result.isNotEmpty
        ? result.first
        : {
            'totalInflow': 0.0,
            'totalOutflow': 0.0,
            'inflowCount': 0,
            'outflowCount': 0,
          };
  }
}
