import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A controller that manages the application's theme mode (Light, Dark, or System).
///
/// It leverages [ChangeNotifier] to update the UI reactively when the theme changes
/// and persists the user's choice using [SharedPreferences].
class ThemeController extends ChangeNotifier {
  static const String _themeModeKey = 'theme_mode';

  // Default to system settings if no preference is saved.
  ThemeMode _themeMode = ThemeMode.system;

  /// Returns the current [ThemeMode] of the application.
  ThemeMode get themeMode => _themeMode;

  ThemeController();

  /// Updates the application's theme mode and persists it to local storage.
  ///
  /// [mode] is the new [ThemeMode] to apply.
  Future<void> setTheme(ThemeMode mode) async {
    _themeMode = mode;

    final prefs = await SharedPreferences.getInstance();
    // Persist the theme mode name (e.g., 'light', 'dark', 'system').
    await prefs.setString(_themeModeKey, mode.name);

    // Notify listeners (like MyApp) to trigger a UI rebuild.
    notifyListeners();
  }

  /// Loads the persisted theme mode from [SharedPreferences].
  ///
  /// This is typically called during the app's initialization sequence.
  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();

    final savedTheme = prefs.getString(_themeModeKey);

    if (savedTheme != null) {
      // Find the matching ThemeMode enum value by its name.
      _themeMode = ThemeMode.values.firstWhere(
        (e) => e.name == savedTheme,
        orElse: () => ThemeMode.system,
      );
    }

    // Refresh UI with the loaded theme.
    notifyListeners();
  }
}
