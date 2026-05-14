import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'core/theme_controller.dart';
import 'core/app_theme.dart';
import 'core/settings_controller.dart';

/// The entry point of the Fintracker application.
/// 
/// This function initializes essential services and controllers before launching the app.
void main() async {
  // Ensures Flutter bindings are initialized for asynchronous operations.
  WidgetsFlutterBinding.ensureInitialized();

  // Instantiate controllers that manage app-wide state.
  final themeController = ThemeController();
  final settingsController = SettingsController();

  try {
    // Load persisted state (theme and settings) concurrently.
    await Future.wait([
      themeController.loadTheme(),
      settingsController.loadSettings(),
    ]);
  } catch (e) {
    // Log any initialization failures to the console.
    debugPrint("Critical error during app initialization: $e");
  }

  // Launch the root widget of the application.
  runApp(
    MyApp(
      themeController: themeController,
      settingsController: settingsController,
    ),
  );
}

/// The root widget of the Fintracker application.
/// 
/// It sets up the [MaterialApp] and integrates the [ThemeController] and [SettingsController]
/// to handle dynamic theme changes and global settings.
class MyApp extends StatelessWidget {
  final ThemeController themeController;
  final SettingsController settingsController;

  const MyApp({
    super.key,
    required this.themeController,
    required this.settingsController,
  });

  @override
  Widget build(BuildContext context) {
    // Use AnimatedBuilder to rebuild the MaterialApp whenever theme or settings change.
    return AnimatedBuilder(
      animation: Listenable.merge([themeController, settingsController]),

      builder: (context, _) {
        return MaterialApp(
          title: 'FIntracker',
          debugShowCheckedModeBanner: false,
          themeMode: themeController.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          // The main landing screen of the app.
          home: HomeScreen(
            themeController: themeController,
            settingsController: settingsController,
          ),
        );
      },
    );
  }
}

