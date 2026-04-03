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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.type.name ?? "Type Detail",
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    _buildDetailRow(
                      Icons.psychology_outlined,
                      "Behaviour",
                      widget.type.behaviour?.name.toUpperCase() ?? "N/A",
                    ),
                    const Divider(height: 32),
                    _buildToggleRow(
                      Icons.account_balance_wallet_outlined,
                      "My Account",
                      widget.type.isMyAccount ?? false,
                      (val) async {
                        setState(() => widget.type.isMyAccount = val);
                        await TypeController().updateType(widget.type);
                      },
                    ),
                    const Divider(height: 32),
                    _buildToggleRow(
                      Icons.qr_code_2_rounded,
                      "UPI",
                      widget.type.upi ?? false,
                      (val) async {
                        setState(() => widget.type.upi = val);
                        await TypeController().updateType(widget.type);
                      },
                    ),
                    const Divider(height: 32),
                    _buildToggleRow(
                      Icons.check_circle_outline,
                      "Status",
                      widget.type.isActive ?? true,
                      (val) async {
                        setState(() => widget.type.isActive = val);
                        await TypeController().updateType(widget.type);
                        if (mounted) {
                          setState(() {});
                        } // Ensure parent widgets visually reflect active state when returning
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Row(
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
                      icon: const Icon(Icons.add_rounded, color: Colors.green),
                      tooltip: "Add Category",
                      onPressed: () async {
                        final result = await Navigator.push<CategoryModel>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CategoryForm(
                              initialType: widget.type,
                            ),
                          ),
                        );
                        if (result != null && mounted) setState(() {});
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.playlist_add_check_rounded, color: Colors.blue),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text("Bulk Activate"),
                            content: const Text("Activate all categories for this type?"),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
                              TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Activate")),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await categoryController.activateAllCategoriesForType(widget.type.id!);
                          if (mounted) setState(() {});
                        }
                      },
                      tooltip: "Activate All Categories",
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<CategoryModel>>(
              future: categoryController.getCategories(
                typeIds: [widget.type.id!],
                getActiveOnly: !widget.settingsController.showHiddenItems,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final categories = snapshot.data ?? [];
                if (categories.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Text("No categories found for this type"),
                    ),
                  );
                }
                return CategoryListView(
                  categories: categories,
                  settingsController: widget.settingsController,
                  onRefresh: () => setState(() {}),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                );
              },
            ),
          ],
        ),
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
