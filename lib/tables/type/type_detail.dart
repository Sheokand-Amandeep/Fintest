import 'package:flutter/material.dart';
import 'type_model.dart';
import '../category/category_model.dart';
import '../category/category_controller.dart';
import '../category/category_list_view.dart';
import '../category/category_form.dart';
import '../../core/settings_controller.dart';
import 'type_controller.dart';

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
                      widget.type.name ?? "Type Detail",
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.9),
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
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildDetailRow(
                              Icons.psychology_outlined,
                              "Behaviour",
                              widget.type.behaviour?.name.toUpperCase() ??
                                  "N/A",
                            ),
                            const Divider(height: 24),
                            _buildToggleRow(
                              Icons.account_balance_wallet_outlined,
                              "My Account",
                              widget.type.isMyAccount ?? false,
                              (val) async {
                                setState(() => widget.type.isMyAccount = val);
                                await TypeController().updateType(widget.type);
                              },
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
                          const Text(
                            "Associated Categories",
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.add_rounded,
                                  color: Colors.green,
                                ),
                                tooltip: "Add Category",
                                onPressed: () async {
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
                              IconButton(
                                icon: const Icon(
                                  Icons.playlist_add_check_rounded,
                                  color: Colors.blue,
                                ),
                                onPressed: () async {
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
                                tooltip: "Activate All Categories",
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

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.teal),
        const SizedBox(width: 16),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Outfit',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildToggleRow(
    IconData icon,
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Row(
      children: [
        Icon(icon, color: Colors.teal),
        const SizedBox(width: 16),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.teal,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
