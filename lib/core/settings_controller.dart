import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsController extends ChangeNotifier {
  bool _showHiddenTransactions = false;
  bool _showHiddenCategories = false;
  bool _showHiddenTypes = false;

  bool get showHiddenTransactions => _showHiddenTransactions;
  bool get showHiddenCategories => _showHiddenCategories;
  bool get showHiddenTypes => _showHiddenTypes;

  SettingsController();

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _showHiddenTransactions = prefs.getBool("show_hidden_transactions") ?? false;
    _showHiddenCategories = prefs.getBool("show_hidden_categories") ?? false;
    _showHiddenTypes = prefs.getBool("show_hidden_types") ?? false;
    notifyListeners();
  }

  Future<void> setShowHiddenTransactions(bool value) async {
    _showHiddenTransactions = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("show_hidden_transactions", value);
    notifyListeners();
  }

  Future<void> setShowHiddenCategories(bool value) async {
    _showHiddenCategories = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("show_hidden_categories", value);
    notifyListeners();
  }

  Future<void> setShowHiddenTypes(bool value) async {
    _showHiddenTypes = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("show_hidden_types", value);
    notifyListeners();
  }
}
