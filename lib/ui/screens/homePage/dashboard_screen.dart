import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/models/transactions_model.dart';
import 'package:fintracker/ui/screens/transactions/transactions_form.dart';
import 'package:fintracker/ui/screens/category/category_detail.dart';
import 'package:fintracker/ui/utils/transaction_utils.dart';

class DashboardScreen extends StatefulWidget {
  final SettingsController settingsController;
  final VoidCallback onSeeAllTransactions;

  const DashboardScreen({
    super.key,
    required this.settingsController,
    required this.onSeeAllTransactions,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final CategoryController _catController = CategoryController();
  final TransactionController _txController = TransactionController();

  bool _loading = true;
  double _totalNetWorth = 0.0;
  double _monthlyIncome = 0.0;
  double _monthlyExpense = 0.0;

  List<CategoryModel> _accounts = [];
  Map<int, double> _accountBalances = {};
  List<Map<String, dynamic>> _recentTransactions = [];
  List<MapEntry<String, double>> _topSpendingCategories = [];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    if (!mounted) return;
    setState(() => _loading = true);

    try {
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

      // 1. Fetch Accounts (general behaviour)
      final accounts = await _catController.getCategories(
        getActiveOnly: !widget.settingsController.showHiddenItems,
        behaviours: [TypeBehaviour.general],
      );

      final accountIds = accounts.map((a) => a.id).whereType<int>().toList();
      final accountBalances = await _catController.getBalancesForCategories(accountIds);

      double netWorth = 0.0;
      for (final id in accountIds) {
        netWorth += accountBalances[id] ?? 0.0;
      }

      // 2. Fetch this month's transactions
      final monthTransactions = await _txController.getTransactions(
        getActiveOnly: !widget.settingsController.showHiddenItems,
        startDate: startOfMonth,
        endDate: endOfMonth,
      );

      double income = 0.0;
      double expense = 0.0;
      final Map<String, double> categorySpending = {};

      for (final tx in monthTransactions) {
        final amt = (tx['amount'] is num ? (tx['amount'] as num).toDouble() : 0.0).abs();
        final color = TransactionUtils.getTransactionColor(tx);

        if (color == const Color(0xFFE53935) || color == Colors.red) {
          expense += amt;
          final catName = tx['toCategoryName']?.toString() ?? 'Other';
          categorySpending[catName] = (categorySpending[catName] ?? 0.0) + amt;
        } else if (color == const Color(0xFF2E7D32) || color == Colors.green) {
          income += amt;
        }
      }

      final sortedSpending = categorySpending.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      // 3. Fetch recent 8 transactions
      final recent = await _txController.getTransactions(
        getActiveOnly: !widget.settingsController.showHiddenItems,
      );

      if (mounted) {
        setState(() {
          _accounts = accounts;
          _accountBalances = accountBalances;
          _totalNetWorth = netWorth;
          _monthlyIncome = income;
          _monthlyExpense = expense;
          _topSpendingCategories = sortedSpending.take(4).toList();
          _recentTransactions = recent.take(6).toList();
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading dashboard: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final currencyFormat = NumberFormat.currency(symbol: '₹', decimalDigits: 2);
    final monthName = DateFormat('MMMM').format(DateTime.now());

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
        children: [
          // Net Worth & Monthly Financial Health Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [colorScheme.surfaceContainerHigh, colorScheme.surfaceContainerHighest]
                    : [colorScheme.primary, colorScheme.primary.withValues(alpha: 0.85)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withValues(alpha: isDark ? 0.1 : 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "TOTAL BALANCE",
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: isDark ? colorScheme.onSurfaceVariant : Colors.white70,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  currencyFormat.format(_totalNetWorth),
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: isDark ? colorScheme.onSurface : Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? colorScheme.surface : Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      // Monthly Income
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.arrow_downward_rounded, size: 16, color: Colors.greenAccent),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Income ($monthName)",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Outfit',
                                      fontSize: 11,
                                      color: isDark ? colorScheme.onSurfaceVariant : Colors.white70,
                                    ),
                                  ),
                                  Text(
                                    currencyFormat.format(_monthlyIncome),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Outfit',
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? colorScheme.onSurface : Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        height: 32,
                        width: 1,
                        color: isDark ? colorScheme.outlineVariant : Colors.white24,
                      ),
                      const SizedBox(width: 12),
                      // Monthly Expense
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.arrow_upward_rounded, size: 16, color: Colors.redAccent),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Spent ($monthName)",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Outfit',
                                      fontSize: 11,
                                      color: isDark ? colorScheme.onSurfaceVariant : Colors.white70,
                                    ),
                                  ),
                                  Text(
                                    currencyFormat.format(_monthlyExpense),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Outfit',
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? colorScheme.onSurface : Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Accounts Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "My Accounts",
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: 'Outfit',
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                "${_accounts.length} Total",
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_accounts.isEmpty)
            _buildEmptyState("No accounts set up yet.")
          else
            SizedBox(
              height: 105,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _accounts.length,
                separatorBuilder: (context, index) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final acc = _accounts[index];
                  final bal = _accountBalances[acc.id] ?? 0.0;
                  return InkWell(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CategoryDetail(
                            category: acc,
                            settingsController: widget.settingsController,
                          ),
                        ),
                      );
                      _loadDashboardData();
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 145,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? colorScheme.surfaceContainerLow : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: colorScheme.primaryContainer,
                                child: Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 16,
                                  color: colorScheme.primary,
                                ),
                              ),
                              Icon(Icons.chevron_right, size: 16, color: colorScheme.onSurfaceVariant),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                acc.name ?? "Account",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                currencyFormat.format(bal),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: bal >= 0 ? colorScheme.onSurface : Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 24),

          // Spending Breakdown Section
          if (_topSpendingCategories.isNotEmpty) ...[
            Text(
              "Top Spending This Month",
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'Outfit',
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? colorScheme.surfaceContainerLow : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
              ),
              child: Column(
                children: _topSpendingCategories.map((entry) {
                  final percent = _monthlyExpense > 0 ? (entry.value / _monthlyExpense) : 0.0;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              entry.key,
                              style: const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            Text(
                              "${currencyFormat.format(entry.value)} (${(percent * 100).toStringAsFixed(0)}%)",
                              style: TextStyle(
                                fontFamily: 'Outfit',
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: percent.clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: colorScheme.surfaceContainerHighest,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              percent > 0.4 ? Colors.redAccent : colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 24),
          ],

          // Recent Activity Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Recent Transactions",
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: 'Outfit',
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: widget.onSeeAllTransactions,
                child: const Text("See All"),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (_recentTransactions.isEmpty)
            _buildEmptyState("No recent transactions. Tap (+) below to add one!")
          else
            ..._recentTransactions.map((tx) {
              final amt = (tx['amount'] is num ? (tx['amount'] as num).toDouble() : 0.0);
              final color = TransactionUtils.getTransactionColor(tx);
              final isNegative = color == const Color(0xFFE53935) || color == Colors.red;
              final prefix = isNegative ? '-' : '+';
              final dateStr = tx['date'] != null
                  ? DateFormat('d MMM').format(DateTime.parse(tx['date'].toString()))
                  : '';
              final title = (tx['toCategoryName'] ?? tx['fromCategoryName'] ?? 'Transaction').toString();
              final subtitle = tx['description'] != null && tx['description'].toString().isNotEmpty
                  ? tx['description'].toString()
                  : "${tx['fromCategoryName']} → ${tx['toCategoryName']}";

              return Card(
                elevation: 0,
                margin: const EdgeInsets.symmetric(vertical: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.3)),
                ),
                color: isDark ? colorScheme.surfaceContainerLow : Colors.white,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  leading: CircleAvatar(
                    backgroundColor: (color ?? colorScheme.primary).withValues(alpha: 0.12),
                    child: Icon(
                      isNegative ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                      color: color ?? colorScheme.primary,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    "$dateStr • $subtitle",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Outfit', fontSize: 12, color: colorScheme.onSurfaceVariant),
                  ),
                  trailing: Text(
                    "$prefix${currencyFormat.format(amt.abs())}",
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: color ?? colorScheme.onSurface,
                    ),
                  ),
                  onTap: () async {
                    final txModel = TransactionModel.fromMap(tx);
                    final updated = await TransactionForm.show(
                      context,
                      transaction: txModel,
                    );
                    if (updated == true) {
                      _loadDashboardData();
                    }
                  },
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'Outfit',
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
