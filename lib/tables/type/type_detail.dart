import 'package:flutter/material.dart';
import 'type_model.dart';
import '../category/category_model.dart';
import '../category/category_controller.dart';
import '../category/category_list_view.dart';
import '../category/category_form.dart';
import '../../core/settings_controller.dart';
import 'package:fintracker/core/auth_controller.dart';
import '../../core/utils.dart';

class TypeDetail extends StatefulWidget {
  final TypeModel type;
  final SettingsController settingsController;
  final AuthController authController;

  const TypeDetail({
    super.key,
    required this.type,
    required this.settingsController,
    required this.authController,
  });

  @override
  State<TypeDetail> createState() => _TypeDetailState();
}

class _TypeDetailState extends State<TypeDetail> {
  final CategoryController categoryController = CategoryController();
  late final ValueNotifier<Future<Map<String, dynamic>>> _dataFutureNotifier;

  @override
  void initState() {
    super.initState();
    _dataFutureNotifier = ValueNotifier(_fetchCategoriesAndBalances());
  }

  Future<Map<String, dynamic>> _fetchCategoriesAndBalances() async {
    final categories = await categoryController.getCategories(
      typeIds: [widget.type.id!],
      getActiveOnly: !widget.settingsController.showHiddenItems,
    );
    final balances = await categoryController.getBalancesForCategories(
      categories.map((c) => c.id!).toList(),
    );
    final typeBalance = await categoryController.getBalanceByType(
      widget.type.id!,
    );
    return {
      'categories': categories,
      'balances': balances,
      'typeBalance': typeBalance,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: ValueListenableBuilder<Future<Map<String, dynamic>>>(
        valueListenable: _dataFutureNotifier,
        builder: (context, future, _) {
          return FutureBuilder<Map<String, dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          "Failed to load data",
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          snapshot.error.toString(),
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => setState(() {}),
                          child: const Text("Retry"),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final data = snapshot.data ?? {};
              final categories =
                  (data['categories'] as List<CategoryModel>?) ?? [];
              final balances = (data['balances'] as Map<int, double>?) ?? {};
              final typeBalance = (data['typeBalance'] as double?) ?? 0.0;

              return CustomScrollView(
                slivers: [
                  SliverAppBar(
                    title: Text(
                      widget.type.name ?? "N/A",
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  Expanded(
                                    child: _buildQuickStat(
                                      context,
                                      Icons.psychology_outlined,
                                      "Behaviour",
                                      widget.type.behaviour?.name
                                              .toUpperCase() ??
                                          "N/A",
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 30,
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.1,
                                    ),
                                  ),
                                   if (widget.authController.can(AppPermission.viewTypeBalanceDetail))
                                     Expanded(
                                       child: _buildQuickStat(
                                         context,
                                         Icons.account_balance_rounded,
                                         "Balance of Type",
                                         "\u20B9${CurrencyFormatter.format(typeBalance)}",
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
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Row(
                                  children: [
                                     if (widget.authController.can(AppPermission.bulkActivateCategories))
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
                                                   onPressed: () => Navigator.pop(
                                                     context,
                                                     false,
                                                   ),
                                                   child: const Text("Cancel"),
                                                 ),
                                                 TextButton(
                                                   onPressed: () => Navigator.pop(
                                                     context,
                                                     true,
                                                   ),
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
                                             _dataFutureNotifier.value =
                                                 _fetchCategoriesAndBalances();
                                           }
                                         },
                                       ),
                                     if (widget.authController.can(AppPermission.createCategory)) ...[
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
                                                    authController: widget.authController,
                                                   ),
                                                 ),
                                               );
                                           if (result != null && mounted) {
                                             _dataFutureNotifier.value =
                                                 _fetchCategoriesAndBalances();
                                           }
                                         },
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
                  if (categories.isEmpty)
                    const SliverToBoxAdapter(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Text("No categories found for this type"),
                        ),
                      ),
                    )
                  else
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        child: CategoryListView(
                          categories: categories,
                          balances: balances,
                          settingsController: widget.settingsController,
                          authController: widget.authController,
                          onRefresh: () => _dataFutureNotifier.value =
                              _fetchCategoriesAndBalances(),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _dataFutureNotifier.dispose();
    super.dispose();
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
