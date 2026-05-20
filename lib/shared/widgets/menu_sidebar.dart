import 'package:flutter/material.dart';
import 'package:fintracker/shared/theme/theme_controller.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/services/excel_service.dart';
import 'package:fintracker/section_settings/type/type_list.dart';
import 'package:fintracker/section_profile/user_profile_screen.dart';
import 'package:fintracker/section_profile/app_notes_screen.dart';

class MenuSidebar extends StatelessWidget {
  static const String _appName = 'Fintracker App';
  static const String _appVersion = 'v1.0.0';
  static const double _maxDrawerWidth = 360;

  final ThemeController themeController;
  final SettingsController settingsController;
  final AuthController authController;

  const MenuSidebar({
    super.key,
    required this.themeController,
    required this.settingsController,
    required this.authController,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final drawerWidth = (MediaQuery.of(context).size.width * 0.8).clamp(
      280.0,
      _maxDrawerWidth,
    );

    return Drawer(
      width: drawerWidth,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
        ),
        child: Column(
          children: [
            DrawerHeader(
              padding: EdgeInsets.zero,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.primary,
                      colorScheme.primary.withValues(alpha: 0.8),
                    ],
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white30, width: 2),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: Colors.white,
                          size: 40,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Fintracker",
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                children: [
                  _buildHeader("Account"),
                  _buildMenuItem(
                    context,
                    icon: Icons.person_outline_rounded,
                    title: "User Profile",
                    subtitle: authController.currentRole.name.toUpperCase(),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              UserProfileScreen(authController: authController),
                        ),
                      );
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Divider(height: 16),
                  ),
                  if (authController.can(AppPermission.getChangeTheme)) ...[
                    _buildHeader("Personalization"),
                    _buildMenuItem(
                      context,
                      icon: Icons.palette_outlined,
                      title: "Theme Mode",
                      subtitle: themeController.themeMode.name.toUpperCase(),
                      onTap: () => _showThemeDialog(context),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(height: 16),
                    ),
                  ],
                  if (authController.can(
                        AppPermission.getShowInactiveRecords,
                      ) ||
                      authController.can(AppPermission.pageAppNotes))
                    _buildHeader("Preferences"),
                  if (authController.can(AppPermission.getShowInactiveRecords))
                    _buildSwitchItem(
                      icon: Icons.visibility_off_outlined,
                      title: "Hidden Items",
                      subtitle: "Show inactive records",
                      value: settingsController.showHiddenItems,
                      onChanged: (val) =>
                          settingsController.setShowHiddenItems(val),
                    ),
                  if (authController.can(AppPermission.pageAppNotes))
                    _buildMenuItem(
                      context,
                      icon: Icons.note_alt_outlined,
                      title: "App Notes",
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AppNotesScreen(),
                          ),
                        );
                      },
                    ),
                  if (authController.can(AppPermission.dbTypeInsert) ||
                      authController.can(AppPermission.getExportToExcel) ||
                      authController.can(AppPermission.getImportFromExcel))
                    _buildHeader("Data Management"),
                  if (authController.can(AppPermission.dbTypeInsert) ||
                      authController.can(AppPermission.getTypeList))
                    _buildMenuItem(
                      context,
                      icon: Icons.style_outlined,
                      title: "Manage Types",
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TypeList(
                              settingsController: settingsController,
                              authController: authController,
                            ),
                          ),
                        );
                      },
                    ),

                  if (authController.can(AppPermission.getExportToExcel))
                    _buildMenuItem(
                      context,
                      icon: Icons.upload_file_outlined,
                      title: "Export to Excel",
                      onTap: () async {
                        final scaffoldMessenger = ScaffoldMessenger.of(context);
                        Navigator.pop(context);
                        scaffoldMessenger.showSnackBar(
                          const SnackBar(
                            content: Text('Exporting database...'),
                          ),
                        );
                        await _runDatabaseTransfer(
                          scaffoldMessenger,
                          ExcelService.exportToExcel,
                          failurePrefix: 'Export failed',
                        );
                      },
                    ),
                  if (authController.can(AppPermission.getImportFromExcel))
                    _buildMenuItem(
                      context,
                      icon: Icons.download_outlined,
                      title: "Import from Excel",
                      onTap: () async {
                        final scaffoldMessenger = ScaffoldMessenger.of(context);
                        Navigator.pop(context);
                        await _runDatabaseTransfer(
                          scaffoldMessenger,
                          ExcelService.importFromExcel,
                          successMessage: 'Import completed successfully.',
                          failurePrefix: 'Import failed',
                        );
                      },
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Divider(),
                  const SizedBox(height: 16),
                  Text(
                    _appName,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),

                  Text(
                    _appVersion,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.grey[600],
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 0),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Theme.of(context).primaryColor, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 13,
                color: Colors.grey,
              ),
            )
          : null,
      trailing: const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: onTap,
    );
  }

  Widget _buildSwitchItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 0),
      secondary: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: Colors.grey[700], size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 13,
          color: Colors.grey,
        ),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  void _showThemeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          "Select Theme",
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption(
              context,
              "Light",
              Icons.light_mode_outlined,
              ThemeMode.light,
            ),
            _buildThemeOption(
              context,
              "Dark",
              Icons.dark_mode_outlined,
              ThemeMode.dark,
            ),
            _buildThemeOption(
              context,
              "System Default",
              Icons.settings_suggest_outlined,
              ThemeMode.system,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    String title,
    IconData icon,
    ThemeMode mode,
  ) {
    final isSelected = themeController.themeMode == mode;
    return ListTile(
      leading: Icon(
        icon,
        color: isSelected ? Theme.of(context).primaryColor : Colors.grey,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: 'Outfit',
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? Theme.of(context).primaryColor : null,
        ),
      ),
      trailing: isSelected
          ? Icon(
              Icons.check_circle,
              color: Theme.of(context).primaryColor,
              size: 20,
            )
          : null,
      onTap: () async {
        await themeController.setTheme(mode);
        if (context.mounted) {
          Navigator.pop(context);
        }
      },
    );
  }

  Future<void> _runDatabaseTransfer(
    ScaffoldMessengerState scaffoldMessenger,
    Future<void> Function() action, {
    String? successMessage,
    required String failurePrefix,
  }) async {
    try {
      await action();
      if (successMessage != null) {
        scaffoldMessenger.showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } catch (e) {
      scaffoldMessenger.showSnackBar(
        SnackBar(content: Text('$failurePrefix: $e')),
      );
    }
  }
}
