import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A controller that manages the application's configuration and UI state.
///
/// It uses [ChangeNotifier] to alert the UI of changes and [SharedPreferences]
/// to persist user preferences across app restarts.
class SettingsController extends ChangeNotifier {
  static const String _showHiddenItemsKey = 'show_hidden_items';
  static const String _pnlMonthKey = 'pnl_month';
  static const String _balanceDateKey = 'balance_date';

  bool _showHiddenItems = false;
  DateTime _pnlMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _balanceDate = DateTime.now();

  /// Whether hidden categories/items should be visible in the UI.
  bool get showHiddenItems => _showHiddenItems;

  /// The month currently selected for Profit and Loss (PNL) calculations.
  DateTime get pnlMonth => _pnlMonth;

  /// The specific date used for balance sheet calculations.
  DateTime get balanceDate => _balanceDate;

  SettingsController();

  /// Loads persisted settings from local storage.
  ///
  /// This should be called during app initialization.
  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _showHiddenItems = prefs.getBool(_showHiddenItemsKey) ?? false;

    final now = DateTime.now();
    final savedPnlMonth = DateTime.tryParse(
      prefs.getString(_pnlMonthKey) ?? '',
    );
    final savedBalanceDate = DateTime.tryParse(
      prefs.getString(_balanceDateKey) ?? '',
    );

    _pnlMonth = savedPnlMonth != null
        ? DateTime(savedPnlMonth.year, savedPnlMonth.month, 1)
        : DateTime(now.year, now.month, 1);
    _balanceDate = savedBalanceDate ?? now;

    notifyListeners();
  }

  /// Updates and persists the visibility of hidden items.
  Future<void> setShowHiddenItems(bool value) async {
    _showHiddenItems = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showHiddenItemsKey, value);
    notifyListeners();
  }

  /// Sets the month for PNL calculations and persists it.
  Future<void> setPnlMonth(DateTime month) async {
    _pnlMonth = DateTime(month.year, month.month, 1);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pnlMonthKey, _pnlMonth.toIso8601String());
    notifyListeners();
  }

  /// Sets the target date for balance calculations.
  Future<void> setBalanceDate(DateTime date) async {
    _balanceDate = date;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_balanceDateKey, _balanceDate.toIso8601String());
    notifyListeners();
  }
}
