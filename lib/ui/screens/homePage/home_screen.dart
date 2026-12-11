import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:fintracker/controllers/theme_controller.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/screens/transactions/transactions_form.dart';
import 'package:fintracker/ui/widgets/homePage/custom_app_bar.dart';
import 'package:fintracker/ui/widgets/homePage/bottom_nav_bar.dart';
import 'package:fintracker/ui/widgets/homePage/home_body.dart';
import 'package:fintracker/ui/screens/homePage/menu_sidebar.dart';

class HomeScreen extends StatefulWidget {
  final ThemeController themeController;
  final SettingsController settingsController;

  const HomeScreen({
    super.key,
    required this.themeController,
    required this.settingsController,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ValueNotifier<String> activeTab = ValueNotifier<String>("Dashboard");
  final ValueNotifier<DateTime?> startDate = ValueNotifier<DateTime?>(null);
  final ValueNotifier<DateTime?> endDate = ValueNotifier<DateTime?>(null);
  bool _isOpeningShortcutTransaction = false;

  final List<NavTab> tabs = [
    const NavTab(
      label: "Dashboard",
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
    ),
    const NavTab(
      label: "Transactions",
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
    ),
    const NavTab(
      label: "Accounts",
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
    ),
    const NavTab(
      label: "Categories",
      icon: Icons.category_outlined,
      activeIcon: Icons.category_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedTab();
    _initQuickActions();
  }

  void _initQuickActions() {
    const QuickActions quickActions = QuickActions();
    quickActions.initialize((String shortcutType) {
      if (shortcutType == 'new_transaction') {
        _openShortcutTransactionForm();
      }
    });

    quickActions.setShortcutItems(<ShortcutItem>[
      const ShortcutItem(
        type: 'new_transaction',
        localizedTitle: 'New Transaction',
        icon: 'action_new',
      ),
    ]);
  }

  void _openShortcutTransactionForm() {
    if (_isOpeningShortcutTransaction) return;
    _isOpeningShortcutTransaction = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _isOpeningShortcutTransaction = false;
        return;
      }

      final saved = await TransactionForm.show(context);

      if (!mounted) return;
      _isOpeningShortcutTransaction = false;

      if (saved == true) {
        SystemNavigator.pop();
      }
    });
  }

  Future<void> _loadSavedTab() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTab = prefs.getString("last_active_tab");
    if (savedTab != null) {
      // Map legacy tabs if any
      if (savedTab == "Balance") {
        activeTab.value = "Accounts";
      } else if (savedTab == "PNL") {
        activeTab.value = "Categories";
      } else if (tabs.any((t) => t.label == savedTab)) {
        activeTab.value = savedTab;
      }
    }
  }

  Future<void> _saveCurrentTab(String tab) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString("last_active_tab", tab);
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initialDateRange = startDate.value != null && endDate.value != null
        ? DateTimeRange(start: startDate.value!, end: endDate.value!)
        : null;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: initialDateRange,
    );
    if (picked != null) {
      startDate.value = picked.start;
      endDate.value = picked.end;
    }
  }

  void _clearDateFilter() {
    startDate.value = null;
    endDate.value = null;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: activeTab,
      builder: (context, currentActiveTab, _) {
        return ValueListenableBuilder<DateTime?>(
          valueListenable: startDate,
          builder: (context, currentStartDate, _) {
            return ValueListenableBuilder<DateTime?>(
              valueListenable: endDate,
              builder: (context, currentEndDate, _) {
                final bool hasDateFilter =
                    currentStartDate != null || currentEndDate != null;

                final List<Widget> extraActions = currentActiveTab == 'Transactions'
                    ? [
                        if (hasDateFilter)
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            onPressed: _clearDateFilter,
                            tooltip: "Clear Date Filter",
                          ),
                        IconButton(
                          icon: Icon(
                            Icons.calendar_month,
                            color: hasDateFilter
                                ? Theme.of(context).colorScheme.primary
                                : null,
                          ),
                          onPressed: () => _pickDateRange(context),
                          tooltip: "Filter by Date",
                        ),
                      ]
                    : currentActiveTab == 'Accounts' || currentActiveTab == 'Balance'
                        ? [
                            ListenableBuilder(
                              listenable: widget.settingsController,
                              builder: (context, _) {
                                final isToday = DateUtils.isSameDay(
                                  widget.settingsController.balanceDate,
                                  DateTime.now(),
                                );
                                return Row(
                                  children: [
                                    if (!isToday)
                                      IconButton(
                                        icon: const Icon(Icons.close, size: 20),
                                        onPressed: () => widget.settingsController
                                            .setBalanceDate(DateTime.now()),
                                        tooltip: "Reset to Today",
                                      ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.calendar_today,
                                        color: !isToday
                                            ? Theme.of(context).colorScheme.primary
                                            : null,
                                      ),
                                      onPressed: () async {
                                        final picked = await showDatePicker(
                                          context: context,
                                          initialDate:
                                              widget.settingsController.balanceDate,
                                          firstDate: DateTime(2000),
                                          lastDate: DateTime(2100),
                                        );
                                        if (picked != null) {
                                          widget.settingsController.setBalanceDate(
                                            picked,
                                          );
                                        }
                                      },
                                      tooltip: "Select Date",
                                    ),
                                  ],
                                );
                              },
                            ),
                          ]
                        : [];

                return Scaffold(
                  key: _scaffoldKey,
                  appBar: CustomAppBar(
                    onMenuPressed: () =>
                        _scaffoldKey.currentState?.openDrawer(),
                    settingsController: widget.settingsController,
                    activeTab: currentActiveTab,
                    extraActions: extraActions,
                  ),
                  drawer: MenuSidebar(
                    themeController: widget.themeController,
                    settingsController: widget.settingsController,
                  ),
                  body: HomeBody(
                    pageName: currentActiveTab,
                    settingsController: widget.settingsController,
                    startDate: currentStartDate,
                    endDate: currentEndDate,
                    onSeeAllTransactions: () {
                      activeTab.value = "Transactions";
                      _saveCurrentTab("Transactions");
                    },
                  ),
                  floatingActionButton: FloatingActionButton(
                    onPressed: () async {
                      final saved = await TransactionForm.show(context);
                      if (saved == true && mounted) {
                        setState(() {});
                      }
                    },
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    tooltip: "New Transaction",
                    child: const Icon(Icons.add_rounded, size: 28),
                  ),
                  bottomNavigationBar: BottomNavBar(
                    activeTab: currentActiveTab,
                    tabs: tabs,
                    onTap: (index) {
                      final newTab = tabs[index].label;
                      activeTab.value = newTab;
                      _saveCurrentTab(newTab);
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    activeTab.dispose();
    startDate.dispose();
    endDate.dispose();
    super.dispose();
  }
}
