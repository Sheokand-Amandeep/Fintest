import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/home_screen.dart';
import 'package:fintracker/shared/theme/theme_controller.dart';
import 'package:fintracker/shared/theme/app_theme.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

/// The entry point of the Fintracker application.
///
/// This function initializes essential services and controllers before launching the app.
void main() async {
  // Ensures Flutter bindings are initialized for asynchronous operations.
  WidgetsFlutterBinding.ensureInitialized();

  // Instantiate controllers that manage app-wide state.
  final themeController = ThemeController();
  final settingsController = SettingsController();
  final authController = AuthController();

  try {
    // Load persisted state (theme, settings, and auth) concurrently.
    await Future.wait([
      themeController.loadTheme(),
      settingsController.loadSettings(),
      authController.loadAuthData(),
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
      authController: authController,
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
  final AuthController authController;

  const MyApp({
    super.key,
    required this.themeController,
    required this.settingsController,
    required this.authController,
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
      widget.authController.lockApp();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.themeController,
        widget.settingsController,
        widget.authController,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'FIntracker',
          debugShowCheckedModeBanner: false,
          themeMode: widget.themeController.themeMode,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          home: widget.authController.isAppLocked
              ? _LockScreen(authController: widget.authController)
              : HomeScreen(
                  themeController: widget.themeController,
                  settingsController: widget.settingsController,
                  authController: widget.authController,
                ),
        );
      },
    );
  }
}

class _LockScreen extends StatefulWidget {
  final AuthController authController;
  const _LockScreen({required this.authController});

  @override
  State<_LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<_LockScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _attemptUnlock());
  }

  Future<void> _attemptUnlock() async {
    final success = await widget.authController.authenticateWithBiometrics(
      reason: 'Please authenticate to unlock FIntracker',
    );
    if (success) {
      widget.authController.unlockApp();
    }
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
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _attemptUnlock,
              icon: const Icon(Icons.fingerprint_rounded),
              label: const Text("Unlock"),
            ),
          ],
        ),
      ),
    );
  }
}
