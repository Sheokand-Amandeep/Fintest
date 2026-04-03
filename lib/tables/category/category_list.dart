import 'package:flutter/material.dart';
import 'category_controller.dart';
import 'category_model.dart';
import 'category_form.dart';
import '../../tables/type/type_model.dart';
import '../../core/utils.dart';
import '../../core/settings_controller.dart';
import 'category_list_view.dart';

class CategoryList extends StatefulWidget {
  final SettingsController settingsController;
  final List<TypeBehaviour>? allowedBehaviours;
  const CategoryList({
    super.key,
    required this.settingsController,
    this.allowedBehaviours,
  });


  @override
  State<CategoryList> createState() => _CategoryListState();
}

class _CategoryListState extends State<CategoryList> {
  CategoryController controller = CategoryController();

  @override
  void initState() {
    super.initState();
    widget.settingsController.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<CategoryModel>>(
        future: controller.getCategories(
          getActiveOnly: !widget.settingsController.showHiddenItems,
          behaviours: widget.allowedBehaviours,
        ),

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("No Categories Found"));
          }
          final categories = snapshot.data!;
          final grouped = controller.groupCategories(categories);

          return CustomScrollView(
            slivers: [
              ...grouped.entries.map((entry) {
                final type = entry.key;
                final items = entry.value;

                return SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(1, 5, 5, 1),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              (type.name ?? "UNKNOWN").toUpperCase(),
                              style: const TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                                color: Colors.grey,
                              ),
                            ),
                            FutureBuilder<double>(
                              future: type.id != null
                                  ? controller.getBalanceByType(
                                      type.id!,
                                    )
                                  : Future.value(0.0),
                              builder: (context, snapshot) {
                                if (!snapshot.hasData) return const SizedBox();
                                final displayBalance = snapshot.data!;
                                return Text(
                                  "Total: ₹${CurrencyFormatter.format(displayBalance)}",
                                  style: const TextStyle(
                                    fontFamily: 'Outfit',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.teal,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: CategoryListView(
                        categories: items,
                        settingsController: widget.settingsController,
                        onRefresh: () => setState(() {}),
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                      ),
                    ),
                  ],
                );
              }),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const CategoryForm()),
          );
          if (result != null) setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
