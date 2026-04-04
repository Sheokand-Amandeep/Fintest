import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsController extends ChangeNotifier {
  bool _showHiddenItems = false;
  DateTime _pnlMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _balanceDate = DateTime.now();

  bool get showHiddenItems => _showHiddenItems;
  DateTime get pnlMonth => _pnlMonth;
  DateTime get balanceDate => _balanceDate;

  SettingsController();

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _showHiddenItems = prefs.getBool("show_hidden_items") ?? false;
    
    _pnlMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    _balanceDate = DateTime.now();
    await prefs.setString("pnl_month", _pnlMonth.toIso8601String());
    
    notifyListeners();
  }

  Future<void> setShowHiddenItems(bool value) async {
    _showHiddenItems = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("show_hidden_items", value);
    notifyListeners();
  }

  Future<void> setPnlMonth(DateTime month) async {
    _pnlMonth = DateTime(month.year, month.month, 1);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("pnl_month", _pnlMonth.toIso8601String());
    notifyListeners();
  }

  Future<void> setBalanceDate(DateTime date) async {
    _balanceDate = date;
    notifyListeners();
  }
}
