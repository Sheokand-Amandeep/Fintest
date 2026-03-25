import 'package:flutter/material.dart';

import 'search_screen.dart';
import '../../core/settings_controller.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onMenuPressed;
  final SettingsController settingsController;
  final String activeTab;
  final List<Widget> extraActions;

  const CustomAppBar({
    super.key,
    required this.onMenuPressed,
    required this.settingsController,
    required this.activeTab,
    this.extraActions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      centerTitle: false,
      elevation: 0,
      backgroundColor: Colors.transparent,
      leading: Padding(
        padding: const EdgeInsets.only(left: 8.0),
        child: IconButton(
          onPressed: onMenuPressed,
          icon: const Icon(Icons.menu_rounded, size: 28),
          tooltip: "Menu",
        ),
      ),
      title: Text(
        activeTab,
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      actions: [
        ...extraActions,
        Padding(
          padding: const EdgeInsets.only(right: 8.0),
          child: IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SearchScreen(
                    settingsController: settingsController,
                    initialSearchContext: activeTab,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.search_rounded, size: 26),
            tooltip: "Search",
          ),
        ),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
