import 'package:flutter/material.dart';
import 'category_controller.dart';
import 'category_model.dart';
import '../type/type_model.dart';
import '../transactions/transactions_controller.dart';
import '../transactions/transactions_form.dart';
import 'category_transactions.dart';
import '../transactions/transaction_list_view.dart';
import '../../core/utils.dart';
import '../../core/settings_controller.dart';
import '../../screens/upi_scanner_screen.dart';
import '../type/type_detail.dart';

class CategoryDetail extends StatefulWidget {
  final CategoryModel category;
  final SettingsController settingsController;

  const CategoryDetail({
    super.key,
    required this.category,
    required this.settingsController,
  });

  @override
  State<CategoryDetail> createState() => _CategoryDetailState();
}

class _CategoryDetailState extends State<CategoryDetail> {
  Future<void> _upiScanId() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (context) => const UpiScannerScreen()),
    );

    if (result == null) return;

    final upiId = _extractUpiId(result);

    if (upiId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Invalid UPI QR")));
      return;
    }

    await CategoryController().updateUpiIdByCategoryId(
      widget.category.id!,
      upiId,
    );

    setState(() {
      widget.category.upiId = upiId;
    });

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("UPI ID saved: $upiId")));
  }

  String? _extractUpiId(String qrData) {
    if (qrData.isEmpty) return null;

    // Try as URI
    final uri = Uri.tryParse(qrData);
    if (uri != null && uri.queryParameters.containsKey('pa')) {
      return uri.queryParameters['pa'];
    }

    // Check if it contains 'pa=' manually (sometimes tryParse fails on upi://)
    if (qrData.contains('pa=')) {
      final regExp = RegExp(r'pa=([^&]+)');
      final match = regExp.firstMatch(qrData);
      if (match != null) {
        return match.group(1);
      }
    }

    // If it's just a UPI ID (contains @)
    if (qrData.contains('@')) {
      return qrData.trim();
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            pinned: true,
            leading: const BackButton(color: Colors.white),
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colorScheme.primary,
                      colorScheme.primary.withValues(alpha: 0.8),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 48),
                    Text(
                      widget.category.name ?? "N/A",
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (widget.category.upiId == "" &&
                        widget.category.type?.upi == true)
                      ElevatedButton.icon(
                        onPressed: _upiScanId,
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 18,
                        ),
                        label: Text(
                          widget.category.upiId == ""
                              ? "SCAN UPI QR"
                              : "UPDATE UPI ID",
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    if (!(widget.category.upiId == "" ||
                        widget.category.upiId == null))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          widget.category.upiId!,
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -24),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Card(
                      elevation: 8,
                      shadowColor: Colors.black12,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                InkWell(
                                  onTap: () {
                                    if (widget.category.type != null) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => TypeDetail(
                                            type: widget.category.type!,
                                            settingsController:
                                                widget.settingsController,
                                          ),
                                        ),
                                      ).then((_) {
                                        if (mounted) setState(() {});
                                      });
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12.0,
                                      vertical: 8.0,
                                    ),
                                    child: _buildQuickStat(
                                      context,
                                      Icons.type_specimen_rounded,
                                      "Type",
                                      widget.category.type?.name
                                              ?.toUpperCase() ??
                                          "N/A",
                                      isLink: widget.category.type != null,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 30,
                                  color: Colors.grey[200],
                                ),
                                FutureBuilder<double>(
                                  future: CategoryController().getBalanceById(
                                    widget.category.id!,
                                  ),
                                  builder: (context, snapshot) {
                                    final displayBalance = snapshot.data ?? 0.0;
                                    return _buildQuickStat(
                                      context,
                                      Icons.account_balance_rounded,
                                      "Balance",
                                      "₹${CurrencyFormatter.format(displayBalance)}",
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Recent Activities",
                                style: TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                "Last 5 transactions",
                                style: TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 13,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              _buildActionButton(
                                context,
                                icon: Icons.playlist_add_check_rounded,
                                color: Colors.blue,
                                tooltip: "Activate All Transactions",
                                onTap: () async {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text("Bulk Activate"),
                                      content: const Text(
                                        "Activate all transactions for this category?",
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: const Text("Cancel"),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: const Text("Activate"),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true) {
                                    await TransactionController()
                                        .activateAllTransactionsForCategory(
                                          widget.category.id!,
                                        );
                                    if (mounted) setState(() {});
                                  }
                                },
                              ),
                              const SizedBox(width: 8),
                              if (widget.category.type?.behaviour ==
                                  TypeBehaviour.creditor)
                                _buildActionButton(
                                  context,
                                  icon: Icons.add_rounded,
                                  color: Colors.green,
                                  tooltip: "Add Income (+)",
                                  onTap: () => _openTransactionForm(
                                    context,
                                    isTo: false,
                                  ),
                                )
                              else if (widget.category.type?.behaviour ==
                                  TypeBehaviour.debtor)
                                _buildActionButton(
                                  context,
                                  icon: Icons.add_rounded,
                                  color: Colors.green,
                                  tooltip: "Add Expense (+)",
                                  onTap: () =>
                                      _openTransactionForm(context, isTo: true),
                                )
                              else ...[
                                _buildActionButton(
                                  context,
                                  icon: Icons.add_rounded,
                                  color: Colors.green,
                                  tooltip: "Add To (+)",
                                  onTap: () =>
                                      _openTransactionForm(context, isTo: true),
                                ),
                                const SizedBox(width: 8),
                                _buildActionButton(
                                  context,
                                  icon: Icons.remove_rounded,
                                  color: Colors.red,
                                  tooltip: "Add From (-)",
                                  onTap: () => _openTransactionForm(
                                    context,
                                    isTo: false,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: TransactionController().getTransactions(
              category: widget.category.id,
              getActiveOnly: false,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(40.0),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                );
              }

              final transactions = snapshot.data ?? [];

              return TransactionListView(
                transactions: transactions,
                settingsController: widget.settingsController,
                onRefresh: () => setState(() {}),
                maxItems: 5,
                isSliver: true,
              );
            },
          ),
          SliverToBoxAdapter(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: TransactionController().getTransactions(
                category: widget.category.id,
                getActiveOnly: false,
              ),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data!.length > 5) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CategoryTransactions(
                              category: widget.category,
                              settingsController: widget.settingsController,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        backgroundColor: colorScheme.primary.withValues(
                          alpha: 0.05,
                        ),
                        foregroundColor: colorScheme.primary,
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "VIEW ALL TRANSACTIONS",
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  );
                }
                return const SizedBox(height: 100);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    bool isLink = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Icon(icon, size: 20, color: Colors.grey[400]),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isLink ? colorScheme.primary : null,
            decoration: isLink ? TextDecoration.underline : null,
            decorationColor: isLink ? colorScheme.primary : null,
          ),
        ),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: 10,
            color: Colors.grey,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
    );
  }

  void _openTransactionForm(BuildContext context, {required bool isTo}) async {
    final result = await TransactionForm.show(
      context,
      initialToCategoryId: isTo ? widget.category.id : null,
      initialFromCategoryId: isTo ? null : widget.category.id,
    );

    if (result == true) {
      if (!mounted) return;
      setState(() {});
    }
  }
}
