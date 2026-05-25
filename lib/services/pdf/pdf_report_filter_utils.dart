import 'package:fintracker/models/category_model.dart';

/// Utilities for filtering transaction data based on account type and privacy requirements
class PdfReportFilterUtils {
  /// Filters transactions to exclude any involving my account categories
  /// Used for General account reports to ensure privacy when sharing with external parties
  static List<Map<String, dynamic>> filterMyAccountTransactions(
    List<Map<String, dynamic>> transactions,
    List<CategoryModel> myAccountCategories,
  ) {
    final myAccountIds = myAccountCategories
        .where((c) => c.id != null)
        .map((c) => c.id!)
        .toSet();
    
    return transactions.where((tx) {
      final fromId = tx['fromCategoryId'] as int?;
      final toId = tx['toCategoryId'] as int?;
      // Exclude if either side is a my account category
      return !myAccountIds.contains(fromId) && !myAccountIds.contains(toId);
    }).toList();
  }

  /// Filters transactions for one-way analysis (creditor/debtor)
  /// For creditor: only shows inflows (to category)
  /// For debtor: only shows outflows (from category)
  static List<Map<String, dynamic>> filterOneWayTransactions(
    List<Map<String, dynamic>> transactions,
    int categoryId,
    bool isInflow, // true for creditor (credit), false for debtor (debit)
  ) {
    return transactions.where((tx) {
      if (isInflow) {
        return tx['toCategoryId'] == categoryId;
      } else {
        return tx['fromCategoryId'] == categoryId;
      }
    }).toList();
  }

  /// Masks sensitive category names in transactions for privacy
  /// Replaces my account category names with generic labels
  static List<Map<String, dynamic>> maskMyAccountCategories(
    List<Map<String, dynamic>> transactions,
    List<CategoryModel> myAccountCategories,
  ) {
    final myAccountMap = {
      for (var cat in myAccountCategories)
        if (cat.id != null) cat.id!: cat.name
    };

    return transactions.map((tx) {
      final maskedTx = Map<String, dynamic>.from(tx);
      final fromId = tx['fromCategoryId'] as int?;
      final toId = tx['toCategoryId'] as int?;

      if (fromId != null && myAccountMap.containsKey(fromId)) {
        maskedTx['fromCategoryName'] = '[Personal Account]';
      }
      if (toId != null && myAccountMap.containsKey(toId)) {
        maskedTx['toCategoryName'] = '[Personal Account]';
      }

      return maskedTx;
    }).toList();
  }

  /// Calculates comprehensive statistics for transactions
  static Map<String, dynamic> calculateTransactionStats(
    List<Map<String, dynamic>> transactions,
    int categoryId,
  ) {
    double totalInflow = 0.0;
    double totalOutflow = 0.0;
    int inflowCount = 0;
    int outflowCount = 0;
    final List<double> inflowAmounts = [];
    final List<double> outflowAmounts = [];

    for (var tx in transactions) {
      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
      if (tx['toCategoryId'] == categoryId) {
        totalInflow += amount;
        inflowCount++;
        inflowAmounts.add(amount);
      } else if (tx['fromCategoryId'] == categoryId) {
        totalOutflow += amount;
        outflowCount++;
        outflowAmounts.add(amount);
      }
    }

    double avgInflow = inflowAmounts.isNotEmpty
        ? totalInflow / inflowAmounts.length
        : 0.0;
    double maxInflow = inflowAmounts.isNotEmpty
        ? inflowAmounts.reduce((a, b) => a > b ? a : b)
        : 0.0;
    double minInflow = inflowAmounts.isNotEmpty
        ? inflowAmounts.reduce((a, b) => a < b ? a : b)
        : 0.0;

    double avgOutflow = outflowAmounts.isNotEmpty
        ? totalOutflow / outflowAmounts.length
        : 0.0;
    double maxOutflow = outflowAmounts.isNotEmpty
        ? outflowAmounts.reduce((a, b) => a > b ? a : b)
        : 0.0;
    double minOutflow = outflowAmounts.isNotEmpty
        ? outflowAmounts.reduce((a, b) => a < b ? a : b)
        : 0.0;

    return {
      'totalInflow': totalInflow,
      'totalOutflow': totalOutflow,
      'inflowCount': inflowCount,
      'outflowCount': outflowCount,
      'avgInflow': avgInflow,
      'maxInflow': maxInflow,
      'minInflow': minInflow,
      'avgOutflow': avgOutflow,
      'maxOutflow': maxOutflow,
      'minOutflow': minOutflow,
      'netFlow': totalInflow - totalOutflow,
    };
  }
}
