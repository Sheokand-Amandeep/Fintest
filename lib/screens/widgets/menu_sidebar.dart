import 'package:flutter/material.dart';
import '../../core/theme_controller.dart';
import '../../core/settings_controller.dart';


class MenuSidebar extends StatelessWidget {
  final ThemeController themeController;
  final SettingsController settingsController;

  const MenuSidebar({
    super.key,
    required this.themeController,
    required this.settingsController,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    
    return Drawer(
      width: MediaQuery.of(context).size.width * 0.8,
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
                        child: const Icon(Icons.account_balance_wallet_rounded, 
                          color: Colors.white, size: 40),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Finance Manager",
                        style: TextStyle(fontFamily: 'Outfit', 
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
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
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
                    child: Divider(height: 32),
                  ),
                  _buildHeader("Preferences"),
                  _buildSwitchItem(
                    icon: Icons.visibility_off_outlined,
                    title: "Hidden Transactions",
                    subtitle: "Show inactive records",
                    value: settingsController.showHiddenTransactions,
                    onChanged: (val) => settingsController.setShowHiddenTransactions(val),
                  ),
                  _buildSwitchItem(
                    icon: Icons.category_outlined,
                    title: "Hidden Categories",
                    subtitle: "Show inactive categories",
                    value: settingsController.showHiddenCategories,
                    onChanged: (val) => settingsController.setShowHiddenCategories(val),
                  ),
                  _buildSwitchItem(
                    icon: Icons.style_outlined,
                    title: "Hidden Types",
                    subtitle: "Show inactive types",
                    value: settingsController.showHiddenTypes,
                    onChanged: (val) => settingsController.setShowHiddenTypes(val),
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
                    "Balance Management App",
                    style: TextStyle(fontFamily: 'Outfit', 
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),
                  Text(
                    "v1.0.0",
                    style: TextStyle(fontFamily: 'Outfit', 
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
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(fontFamily: 'Outfit', 
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Colors.grey[600],
          letterSpacing: 1.5,
        ),
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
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
        style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, fontSize: 16),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: Colors.grey),
      ),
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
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
        style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, fontSize: 16),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontFamily: 'Outfit', fontSize: 13, color: Colors.grey),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  void _showThemeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Select Theme", style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption(context, "Light", Icons.light_mode_outlined, ThemeMode.light),
            _buildThemeOption(context, "Dark", Icons.dark_mode_outlined, ThemeMode.dark),
            _buildThemeOption(context, "System Default", Icons.settings_suggest_outlined, ThemeMode.system),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeOption(BuildContext context, String title, IconData icon, ThemeMode mode) {
    final isSelected = themeController.themeMode == mode;
    return ListTile(
      leading: Icon(icon, color: isSelected ? Theme.of(context).primaryColor : Colors.grey),
      title: Text(title, style: TextStyle(fontFamily: 'Outfit', 
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? Theme.of(context).primaryColor : null,
      )),
      trailing: isSelected ? Icon(Icons.check_circle, color: Theme.of(context).primaryColor, size: 20) : null,
      onTap: () {
        themeController.setTheme(mode);
        Navigator.pop(context);
      },
    );
  }
}
