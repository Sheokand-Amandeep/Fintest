import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/widgets/search_screen.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final VoidCallback onMenuPressed;
  final SettingsController settingsController;
  final AuthController authController;
  final String activeTab;
  final List<Widget> extraActions;

  const CustomAppBar({
    super.key,
    required this.onMenuPressed,
    required this.settingsController,
    required this.authController,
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
      title: AnimatedBuilder(
        animation: settingsController,
        builder: (context, _) {
          String displayTab = activeTab;

          if (activeTab == 'PNL') {
            final now = DateTime.now();
            final pnlMonth = settingsController.pnlMonth;

            final bool isCurrentMonth =
                pnlMonth.month == now.month && pnlMonth.year == now.year;

            if (!isCurrentMonth) {
              final monthNames = [
                "Jan",
                "Feb",
                "Mar",
                "Apr",
                "May",
                "Jun",
                "Jul",
                "Aug",
                "Sep",
                "Oct",
                "Nov",
                "Dec",
              ];
              final monthStr = monthNames[pnlMonth.month - 1];

              if (pnlMonth.year != now.year) {
                displayTab +=
                    " ($monthStr ${pnlMonth.year.toString().substring(2)})";
              } else {
                displayTab += " ($monthStr)";
              }
            }
          } else if (activeTab == 'Balance') {
            final now = DateTime.now();
            final balanceDate = settingsController.balanceDate;
            if (!DateUtils.isSameDay(balanceDate, now)) {
              final monthNames = [
                "Jan",
                "Feb",
                "Mar",
                "Apr",
                "May",
                "Jun",
                "Jul",
                "Aug",
                "Sep",
                "Oct",
                "Nov",
                "Dec",
              ];
              displayTab =
                  "${balanceDate.day} ${monthNames[balanceDate.month - 1]}";
            }
          }

          return Text(
            displayTab,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: Theme.of(context).colorScheme.primary,
            ),
          );
        },
      ),
      actions: [
        ...extraActions,
        if (authController.can(AppPermission.searchTransaction))
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SearchScreen(
                      settingsController: settingsController,
                      authController: authController,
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

