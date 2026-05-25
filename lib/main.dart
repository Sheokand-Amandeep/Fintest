import 'package:flutter/material.dart';
import 'package:fintracker/ui/screens/homePage/home_screen.dart';
import 'package:fintracker/controllers/theme_controller.dart';
import 'package:fintracker/services/app_theme.dart';
import 'package:fintracker/controllers/settings_controller.dart';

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
    // Load persisted state (theme, settings, and auth) concurrently.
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
class MyApp extends StatefulWidget {
  final ThemeController themeController;
  final SettingsController settingsController;

  const MyApp({
    super.key,
    required this.themeController,
    required this.settingsController,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.themeController,
        widget.settingsController,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'FIntracker',
          debugShowCheckedModeBanner: false,
          themeMode: widget.themeController.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: HomeScreen(
                  themeController: widget.themeController,
                  settingsController: widget.settingsController,
                ),
        );
      },
    );
  }
}

class _LockScreen extends StatefulWidget {

  @override
  State<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<_LockScreen> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_rounded,
              size: 80,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            const Text(
              "App Locked",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                fontFamily: 'Outfit',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
