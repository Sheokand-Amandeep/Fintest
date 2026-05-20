import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fintracker/section_transactions/widgets/home_body.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:fintracker/shared/theme/theme_controller.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_transactions/widgets/transactions_form.dart';

import 'package:fintracker/shared/widgets/custom_app_bar.dart';
import 'package:fintracker/shared/widgets/bottom_nav_bar.dart';
import 'package:fintracker/shared/widgets/menu_sidebar.dart';

class HomeScreen extends StatefulWidget {
  final ThemeController themeController;
  final SettingsController settingsController;
  final AuthController authController;

  const HomeScreen({
    super.key,
    required this.themeController,
    required this.settingsController,
    required this.authController,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ValueNotifier<String> activeTab = ValueNotifier<String>("Balance");
  final ValueNotifier<DateTime?> startDate = ValueNotifier<DateTime?>(null);
  final ValueNotifier<DateTime?> endDate = ValueNotifier<DateTime?>(null);
  bool _isOpeningShortcutTransaction = false;

  final List<NavTab> tabs = [
    const NavTab(label: "Balance", icon: Icons.account_balance_wallet_outlined),
    const NavTab(label: "PNL", icon: Icons.analytics_outlined),
    const NavTab(label: "Transactions", icon: Icons.list_rounded),
  ];

  @override
  void initState() {
    super.initState();
    loadTabOrder();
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

      if (!widget.authController.can(AppPermission.dbTransactionSave)) {
        _isOpeningShortcutTransaction = false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("You don't have permission to add transactions"),
          ),
        );
        return;
      }

      final saved = await TransactionForm.show(
        context,
        authController: widget.authController,
      );

      if (!mounted) return;
      _isOpeningShortcutTransaction = false;

      if (saved == true) {
        SystemNavigator.pop();
      }
    });
  }

  Future<void> saveTabOrder() async {
    final prefs = await SharedPreferences.getInstance();

    final order = tabs.map((tab) => tab.label).toList();

    prefs.setStringList("tab_order", order);
  }

  Future<void> loadTabOrder() async {
    final prefs = await SharedPreferences.getInstance();

    List<String>? savedOrder = prefs.getStringList("tab_order");

    if (savedOrder != null) {
      int orderOf(NavTab tab) {
        final index = savedOrder.indexOf(tab.label);
        return index == -1 ? tabs.length : index;
      }

      tabs.sort((a, b) => orderOf(a).compareTo(orderOf(b)));
    }

    String? savedTab = prefs.getString("last_active_tab");

    if (savedTab != null) {
      activeTab.value = savedTab;
    }

    // No need for setState here since ValueNotifier handles updates
  }

  void reorderTabs(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }

    final item = tabs.removeAt(oldIndex);
    tabs.insert(newIndex, item);
    saveCurrentTab();
    saveTabOrder();
  }

  Future<void> saveCurrentTab() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString("last_active_tab", activeTab.value);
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
                final List<Widget> extraActions =
                    currentActiveTab == 'Transactions'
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
                    : currentActiveTab == 'Balance'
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
                    authController: widget.authController,
                    activeTab: currentActiveTab,
                    extraActions: extraActions,
                  ),
                  drawer: MenuSidebar(
                    themeController: widget.themeController,
                    settingsController: widget.settingsController,
                    authController: widget.authController,
                  ),
                  body: HomeBody(
                    pageName: currentActiveTab,
                    settingsController: widget.settingsController,
                    authController: widget.authController,
                    startDate: currentStartDate,
                    endDate: currentEndDate,
                  ),
                  bottomNavigationBar: BottomNavBar(
                    activeTab: currentActiveTab,
                    tabs: tabs,
                    onTap: (index) {
                      activeTab.value = tabs[index].label;
                      saveCurrentTab();
                    },
                    onReorder: reorderTabs,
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
