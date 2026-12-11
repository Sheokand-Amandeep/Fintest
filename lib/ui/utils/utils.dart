import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'package:fintracker/models/type_model.dart';

/// List of abbreviated month names for display purposes.
const List<String> monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Formats currency amounts in Indian Rupees (₹) with proper decimal handling.
/// Removes trailing zeros and decimal point when not needed for cleaner display.
class CurrencyFormatter {
  static final NumberFormat _formatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  /// Formats a double amount as a currency string in Indian Rupees.
  /// Normalizes very small amounts (< 0.005) to 0.0 and removes unnecessary trailing zeros.
  static String format(double amount) {
    final normalizedAmount = amount.abs() < 0.005 ? 0.0 : amount;
    var formatted = _formatter.format(normalizedAmount);

    if (formatted.endsWith('.00')) {
      formatted = formatted.substring(0, formatted.length - 3);
    } else if (formatted.endsWith('0')) {
      formatted = formatted.substring(0, formatted.length - 1);
    }

    return formatted;
  }
}

/// Capitalizes the first letter of a string.
/// Returns empty string if input is empty.
String capitalize(String s) {
  return s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '';
}

/// Centralized color constants for consistent theming across the app.
class AppColors {
  static const Color primary = Color(0xFF0F766E);
  static const Color accent = Color(0xFFD97706);
  static const Color total = Color(0xFF0F766E);

  static const Color green = Color(0xFF059669);
  static const Color red = Color(0xFFDC2626);
  static const Color grey = Color(0xFF64748B);
}

/// Centralized styling utilities including shadows, icons, and color helpers.
class AppStyles {
  static List<BoxShadow> get greenShadow => [
    BoxShadow(
      color: AppColors.green.withValues(alpha: 0.1),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get redShadow => [
    BoxShadow(
      color: AppColors.red.withValues(alpha: 0.1),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> get greyShadow => [
    BoxShadow(
      color: AppColors.grey.withValues(alpha: 0.1),
      blurRadius: 8,
      offset: const Offset(0, 2),
    ),
  ];

  /// Returns the appropriate icon for a given [TypeBehaviour].
  /// [isMyAccount] determines the icon for general behaviour types.
  static IconData getTypeIcon(
    TypeBehaviour? behaviour, {
    bool isMyAccount = false,
  }) {
    if (behaviour == null) return Icons.help_outline;

    return switch (behaviour) {
      TypeBehaviour.creditor => Icons.add_circle_outline,
      TypeBehaviour.debtor => Icons.remove_circle_outline,
      TypeBehaviour.general =>
        isMyAccount
            ? Icons.account_balance_wallet_outlined
            : Icons.person_outline,
    };
  }

  /// Returns the appropriate color for a given [TypeBehaviour].
  /// Returns grey color if behaviour is null.
  static Color getTypeColor(TypeBehaviour? behaviour) {
    if (behaviour == null) return AppColors.grey;

    return switch (behaviour) {
      TypeBehaviour.creditor => AppColors.green,
      TypeBehaviour.debtor => AppColors.red,
      TypeBehaviour.general => AppColors.primary,
    };
  }
}
