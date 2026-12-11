import 'package:material_ui/material_ui.dart';
import 'package:fintracker/ui/widgets/homePage/search_screen.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/utils/utils.dart';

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
      title: AnimatedBuilder(
        animation: settingsController,
        builder: (context, _) {
          final displayTab = _displayTitleForTab(activeTab);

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

  String _displayTitleForTab(String tab) {
    final now = DateTime.now();

    if (tab == 'Categories' || tab == 'PNL') {
      final pnlMonth = settingsController.pnlMonth;
      final isCurrentMonth =
          pnlMonth.month == now.month && pnlMonth.year == now.year;
      final baseName = tab == 'PNL' ? 'Categories' : tab;
      if (isCurrentMonth) return baseName;

      final monthStr = monthNames[pnlMonth.month - 1];
      if (pnlMonth.year != now.year) {
        return "$baseName ($monthStr ${pnlMonth.year.toString().substring(2)})";
      }
      return "$baseName ($monthStr)";
    }

    if (tab == 'Accounts' || tab == 'Balance') {
      final baseName = tab == 'Balance' ? 'Accounts' : tab;
      final balanceDate = settingsController.balanceDate;
      if (!DateUtils.isSameDay(balanceDate, now)) {
        return "$baseName (${balanceDate.day} ${monthNames[balanceDate.month - 1]})";
      }
      return baseName;
    }

    return tab;
  }
}
