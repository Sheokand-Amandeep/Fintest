import 'package:flutter/material.dart';
import 'package:fintracker/ui/utils/utils.dart'; // Ensure AppColors is here

/// Utility functions for transaction-related operations including color calculation
/// and date formatting for transaction displays.
class TransactionUtils {
  /// Determines the color to display for a transaction based on category behaviours.
  /// When [focusCategoryId] is provided, calculates color from the perspective of that category.
  /// Otherwise, uses the default transaction color logic.
  static Color? getTransactionColor(
    Map<String, dynamic> tx, {
    int? focusCategoryId,
  }) {
    if (focusCategoryId != null) {
      String? focusBehaviour;
      bool isFrom = false;
      bool isTo = false;

      if (tx['fromCategoryId'] == focusCategoryId) {
        focusBehaviour = tx['fromCategoryBehaviour']?.toString().toLowerCase();
        isFrom = true;
      }
      if (tx['toCategoryId'] == focusCategoryId) {
        focusBehaviour = tx['toCategoryBehaviour']?.toString().toLowerCase();
        isTo = true;
      }

      bool isRed = (focusBehaviour == 'debtor') || isFrom;
      bool isGreen = (focusBehaviour == 'creditor') || isTo;

      if (isRed && !isGreen) return AppColors.red;
      if (isGreen && !isRed) return AppColors.green;
      return null;
    } else {
      String toBehaviour =
          tx['toCategoryBehaviour']?.toString().toLowerCase() ?? '';
      String fromBehaviour =
          tx['fromCategoryBehaviour']?.toString().toLowerCase() ?? '';
      bool fromIsMyAccount = tx['fromCategoryIsMyAccount'] == 1;
      bool toIsMyAccount = tx['toCategoryIsMyAccount'] == 1;

      // detail view legacy logic explicitly uses general behavior and myAccount logic
      if (toBehaviour == 'debtor') return AppColors.red;
      if (fromBehaviour == 'creditor') return AppColors.green;

      if (fromBehaviour == 'general' &&
          fromIsMyAccount &&
          toBehaviour == 'general' &&
          !toIsMyAccount) {
        return AppColors.red;
      }
      if (fromBehaviour == 'general' &&
          !fromIsMyAccount &&
          toBehaviour == 'general' &&
          toIsMyAccount) {
        return AppColors.green;
      }

      bool isRed = (toBehaviour == 'debtor') || (fromIsMyAccount);
      bool isGreen = (fromBehaviour == 'creditor') || (toIsMyAccount);

      if (isRed && !isGreen) return AppColors.red;
      if (isGreen && !isRed) return AppColors.green;

      return Colors.grey;
    }
  }

  /// Returns the abbreviated month name for a given month number (1-12).
  /// Returns empty string if month is out of range.
  static String getMonthName(int month) {
    if (month >= 1 && month <= 12) return monthNames[month - 1];
    return '';
  }

  /// Generates a month-year key string for grouping transactions.
  /// Format: "MMM YY" (e.g., "Jan 24" for January 2024).
  static String getMonthYearKey(DateTime date) {
    final yearShort = (date.year % 100).toString().padLeft(2, '0');
    return "${getMonthName(date.month)} $yearShort";
  }
}
