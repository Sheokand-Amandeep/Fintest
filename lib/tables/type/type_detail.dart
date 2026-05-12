import 'package:flutter/material.dart';
import 'type_model.dart';
import '../category/category_model.dart';
import '../category/category_controller.dart';
import '../category/category_list_view.dart';
import '../category/category_form.dart';
import '../../core/settings_controller.dart';
import '../../core/utils.dart';

class TypeDetail extends StatefulWidget {
  final TypeModel type;
  final SettingsController settingsController;

  const TypeDetail({
    super.key,
    required this.type,
    required this.settingsController,
  });

  @override
  State<TypeDetail> createState() => _TypeDetailState();
}

class _TypeDetailState extends State<TypeDetail> {
  final CategoryController categoryController = CategoryController();

  Future<Map<String, dynamic>> _fetchCategoriesAndBalances() async {
    final categories = await categoryController.getCategories(
      typeIds: [widget.type.id!],
      getActiveOnly: !widget.settingsController.showHiddenItems,
    );
    final balances = await categoryController.getBalancesForCategories(
      categories.map((c) => c.id!).toList(),
    );
    return {'categories': categories, 'balances': balances};
  }

  Future<double> _getBalance() {
    return categoryController.getBalanceByType(widget.type.id!);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            title: Text(
              widget.type.name ?? "N/A",
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
            elevation: 0,
          ),
          SliverToBoxAdapter(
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
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Expanded(
                            child: _buildQuickStat(
                              context,
                              Icons.psychology_outlined,
                              "Behaviour",
                              widget.type.behaviour?.name.toUpperCase() ??
                                  "N/A",
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 30,
                            color: colorScheme.onSurface.withValues(alpha: 0.1),
                          ),
                          Expanded(
                            child: FutureBuilder<double>(
                              future: _getBalance(),
                              builder: (context, snapshot) {
                                final displayBalance = snapshot.data ?? 0.0;
                                return _buildQuickStat(
                                  context,
                                  Icons.account_balance_rounded,
                                  "Balance of Type",
                                  "\u20B9${CurrencyFormatter.format(displayBalance)}",
                                );
                              },
                            ),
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
                        Text(
                          "Associated Categories",
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            _buildActionButton(
                              context,
                              icon: Icons.playlist_add_check_rounded,
                              color: Colors.blue,
                              tooltip: "Activate All Categories",
                              onTap: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text("Bulk Activate"),
                                    content: const Text(
                                      "Activate all categories for this type?",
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
                                  await categoryController
                                      .activateAllCategoriesForType(
                                        widget.type.id!,
                                      );
                                  if (mounted) setState(() {});
                                }
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildActionButton(
                              context,
                              icon: Icons.add_rounded,
                              color: Colors.green,
                              tooltip: "Add Category",
                              onTap: () async {
                                final result =
                                    await Navigator.push<CategoryModel>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CategoryForm(
                                          initialType: widget.type,
                                        ),
                                      ),
                                    );
                                if (result != null && mounted) {
                                  setState(() {});
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          FutureBuilder<Map<String, dynamic>>(
            future: _fetchCategoriesAndBalances(),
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

              final data = snapshot.data ?? {};
              final categories =
                  (data['categories'] as List<CategoryModel>?) ?? [];
              final balances = (data['balances'] as Map<int, double>?) ?? {};

              if (categories.isEmpty) {
                return const SliverToBoxAdapter(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Text("No categories found for this type"),
                    ),
                  ),
                );
              }

              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: CategoryListView(
                    categories: categories,
                    balances: balances,
                    settingsController: widget.settingsController,
                    onRefresh: () => setState(() {}),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickStat(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Column(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.6),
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
    return Tooltip(
      message: tooltip,
      child: InkWell(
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
      ),
    );
  }
}
