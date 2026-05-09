import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'core/theme_controller.dart';
import 'core/app_theme.dart';
import 'core/settings_controller.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final themeController = ThemeController();
  final settingsController = SettingsController();

  try {
    await Future.wait([
      themeController.loadTheme(),
      settingsController.loadSettings(),
    ]);
  } catch (e) {
    debugPrint("Critical error during app initialization: $e");
  }

  runApp(
    MyApp(
      themeController: themeController,
      settingsController: settingsController,
    ),
  );
}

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
    return AnimatedBuilder(
      animation: Listenable.merge([themeController, settingsController]),

      builder: (context, _) {
        return MaterialApp(
          title: 'FIntracker',
          debugShowCheckedModeBanner: false,
          themeMode: themeController.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: HomeScreen(
            themeController: themeController,
            settingsController: settingsController,
          ),
        );
      },
    );
  }
}
