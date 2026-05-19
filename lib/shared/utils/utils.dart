import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/type/type_model.dart';

const List<String> monthNames = [
  "Jan",
  "Feb",
  "Mar",
  "Apr",
  "May",
  "Jun",
  "Jul",
  "Aug",
  "Sep",
  "Oct",
  "Nov",
  "Dec",
];

class CurrencyFormatter {
  static String format(double amount) {
    // Handle negative zero and rounding
    double absoluteAmount = amount.abs();
    if (absoluteAmount < 0.005) absoluteAmount = 0.0;

    String sign = amount < -0.005 ? "-" : "";

    String amountStr = absoluteAmount.toStringAsFixed(2);
    List<String> parts = amountStr.split('.');
    String integerPart = parts[0];
    String decimalPart = parts[1];

    String formattedInteger;
    if (integerPart.length <= 3) {
      formattedInteger = integerPart;
    } else {
      String lastThree = integerPart.substring(integerPart.length - 3);
      String remaining = integerPart.substring(0, integerPart.length - 3);

      String formattedRemaining = "";
      int count = 0;
      for (int i = remaining.length - 1; i >= 0; i--) {
        formattedRemaining = remaining[i] + formattedRemaining;
        count++;
        if (count == 2 && i > 0) {
          formattedRemaining = ",$formattedRemaining";
          count = 0;
        }
      }
      formattedInteger = "$formattedRemaining,$lastThree";
    }

    if (decimalPart == "00") {
      return "₹$sign$formattedInteger";
    } else {
      // Remove trailing zero if second digit is 0 (e.g., .40 -> .4)
      if (decimalPart.endsWith("0")) {
        decimalPart = decimalPart.substring(0, 1);
      }
      return "₹$sign$formattedInteger.$decimalPart";
    }
  }
}

String capitalize(String s) {
  return s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '';
}

class AppColors {
  // Brand colors
  static const Color primary = Color(0xFF0F766E); // Deep Teal
  static const Color accent = Color(0xFFD97706); // Rich Amber
  static const Color total = Color(0xFF0F766E);

  // Semantic financial colors
  static const Color green = Color(0xFF059669); // Emerald Green
  static const Color red = Color(0xFFDC2626); // Vibrant Red
  static const Color grey = Color(0xFF64748B); // Slate Grey
}

class AppStyles {
  static List<BoxShadow> greenShadow = [
    BoxShadow(
      color: AppColors.green.withValues(alpha: 0.1),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];
  static List<BoxShadow> redShadow = [
    BoxShadow(
      color: AppColors.red.withValues(alpha: 0.1),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];
  static List<BoxShadow> greyShadow = [
    BoxShadow(
      color: AppColors.grey.withValues(alpha: 0.1),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  static IconData getTypeIcon(
    TypeBehaviour? behaviour, {
    bool isMyAccount = false,
  }) {
    if (behaviour == null) return Icons.help_outline;

    switch (behaviour) {
      case TypeBehaviour.creditor:
        return Icons.add_circle_outline;
      case TypeBehaviour.debtor:
        return Icons.remove_circle_outline;
      case TypeBehaviour.general:
        return isMyAccount
            ? Icons.account_balance_wallet_outlined
            : Icons.person_outline;
    }
  }

  static Color getTypeColor(
    TypeBehaviour? behaviour, {
    bool isMyAccount = false,
  }) {
    if (behaviour == null) return AppColors.grey;

    switch (behaviour) {
      case TypeBehaviour.creditor:
        return AppColors.green;
      case TypeBehaviour.debtor:
        return AppColors.red;
      case TypeBehaviour.general:
        return AppColors.primary;
    }
  }
}

