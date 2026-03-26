import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsController extends ChangeNotifier {
  bool _showHiddenItems = false;

  bool get showHiddenItems => _showHiddenItems;

  SettingsController();

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _showHiddenItems = prefs.getBool("show_hidden_items") ?? false;
    notifyListeners();
  }

  Future<void> setShowHiddenItems(bool value) async {
    _showHiddenItems = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("show_hidden_items", value);
    notifyListeners();
  }
}
