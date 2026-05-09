import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fintracker/screens/widgets/home_body.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quick_actions/quick_actions.dart';
import '../core/theme_controller.dart';
import '../core/settings_controller.dart';
import '../tables/transactions/transactions_form.dart';

import 'widgets/custom_app_bar.dart';
import 'widgets/bottom_nav_bar.dart';
import 'widgets/menu_sidebar.dart';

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
  String activeTab = "Balance";
  bool _isOpeningShortcutTransaction = false;

  DateTime? _startDate;
  DateTime? _endDate;
  List<Map<String, dynamic>> tabs = [
    {"label": "Balance", "icon": Icons.account_balance_wallet_outlined},
    {"label": "PNL", "icon": Icons.analytics_outlined},
    {"label": "Transactions", "icon": Icons.list_rounded},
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

      final saved = await TransactionForm.show(context);

      if (!mounted) return;
      _isOpeningShortcutTransaction = false;

      if (saved == true) {
        SystemNavigator.pop();
      }
    });
  }

  Future<void> saveTabOrder() async {
    final prefs = await SharedPreferences.getInstance();

    List<String> order = tabs.map((tab) => tab['label'] as String).toList();

    prefs.setStringList("tab_order", order);
  }

  Future<void> loadTabOrder() async {
    final prefs = await SharedPreferences.getInstance();

    List<String>? savedOrder = prefs.getStringList("tab_order");

    if (savedOrder != null) {
      tabs.sort(
        (a, b) => savedOrder
            .indexOf(a['label'])
            .compareTo(savedOrder.indexOf(b['label'])),
      );
    }

    String? savedTab = prefs.getString("last_active_tab");

    if (savedTab != null) {
      activeTab = savedTab;
    }

    setState(() {});
  }

  void reorderTabs(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }

      final item = tabs.removeAt(oldIndex);
      tabs.insert(newIndex, item);
    });
    saveCurrentTab();
    saveTabOrder();
  }

  Future<void> saveCurrentTab() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString("last_active_tab", activeTab);
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initialDateRange = _startDate != null && _endDate != null
        ? DateTimeRange(start: _startDate!, end: _endDate!)
        : null;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: initialDateRange,
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  void _clearDateFilter() {
    setState(() {
      _startDate = null;
      _endDate = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool hasDateFilter = _startDate != null || _endDate != null;
    final List<Widget> extraActions = activeTab == 'Transactions'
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
        : activeTab == 'Balance'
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
                          initialDate: widget.settingsController.balanceDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          widget.settingsController.setBalanceDate(picked);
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
        onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
        settingsController: widget.settingsController,
        activeTab: activeTab,
        extraActions: extraActions,
      ),
      drawer: MenuSidebar(
        themeController: widget.themeController,
        settingsController: widget.settingsController,
      ),
      body: HomeBody(
        pageName: activeTab,
        settingsController: widget.settingsController,
        startDate: _startDate,
        endDate: _endDate,
      ),
      bottomNavigationBar: BottomNavBar(
        activeTab: activeTab,
        tabs: tabs,
        onTap: (index) {
          setState(() {
            activeTab = tabs[index]['label'];
          });
          saveCurrentTab();
        },
        onReorder: reorderTabs,
      ),
    );
  }
}
