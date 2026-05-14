import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A controller that manages the application's configuration and UI state.
/// 
/// It uses [ChangeNotifier] to alert the UI of changes and [SharedPreferences]
/// to persist user preferences across app restarts.
class SettingsController extends ChangeNotifier {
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
    _showHiddenItems = prefs.getBool("show_hidden_items") ?? false;

    // Default to current month and today's date if not specified.
    _pnlMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    _balanceDate = DateTime.now();
    await prefs.setString("pnl_month", _pnlMonth.toIso8601String());

    notifyListeners();
  }

  /// Updates and persists the visibility of hidden items.
  Future<void> setShowHiddenItems(bool value) async {
    _showHiddenItems = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("show_hidden_items", value);
    notifyListeners();
  }

  /// Sets the month for PNL calculations and persists it.
  Future<void> setPnlMonth(DateTime month) async {
    _pnlMonth = DateTime(month.year, month.month, 1);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("pnl_month", _pnlMonth.toIso8601String());
    notifyListeners();
  }

  /// Sets the target date for balance calculations.
  Future<void> setBalanceDate(DateTime date) async {
    _balanceDate = date;
    notifyListeners();
  }
}

