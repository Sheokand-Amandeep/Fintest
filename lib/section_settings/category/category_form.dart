import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/type/type_controller.dart';
import 'dart:async';
import 'package:fintracker/shared/widgets/searchable_selector.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_settings/type/type_form.dart';
import 'package:fintracker/shared/widgets/base_form_layout.dart';

class CategoryForm extends StatefulWidget {
  final CategoryModel? category;
  final TypeModel? initialType;
  final AuthController authController;

  const CategoryForm({
    super.key,
    this.category,
    this.initialType,
    required this.authController,
  });

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late TextEditingController nameController;
  late TextEditingController descriptionController;
  final CategoryController controller = CategoryController();
  late final TypeController typeController;

  List<TypeModel> availableTypes = [];
  TypeModel? selectedType;
  bool nameExists = false;
  Timer? _debounce;
  late final ValueNotifier<int> _uiRefresh;

  final FocusNode nameFocus = FocusNode();
  final FocusNode typeFocus = FocusNode();
  final FocusNode valueFocus = FocusNode();
  final FocusNode descFocus = FocusNode();

  // For tracking changes
  late String initialName;
  late int? initialTypeId;
  String initialValue = "";
  late String initialDesc;

  bool get isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    typeController = TypeController(widget.authController);

    initialName = widget.category?.name ?? "";
    initialTypeId = widget.category?.typeId ?? widget.initialType?.id;
    initialDesc = widget.category?.description ?? "";

    nameController = TextEditingController(text: initialName);
    selectedType = widget.category?.type ?? widget.initialType;
    descriptionController = TextEditingController(text: initialDesc);

    _uiRefresh = ValueNotifier<int>(0);
    _loadTypes();
  }

  Future<void> _loadTypes() async {
    try {
      final types = await typeController.getTypes();
      availableTypes = types;
      if (isEditing && selectedType == null && initialTypeId != null) {
        selectedType = types.firstWhere(
          (t) => t.id == initialTypeId,
          orElse: () => types.first,
        );
      }
    } catch (e) {
      debugPrint("Error loading types: $e");
    }
    _uiRefresh.value++;
  }

  bool _isDirty() {
    return nameController.text.trim() != initialName ||
        selectedType?.id != initialTypeId ||
        descriptionController.text.trim() != initialDesc;
  }

  Future<void> saveCategory() async {
    String name = capitalize(nameController.text.trim());
    String description = descriptionController.text.trim();

    if (name.isEmpty) return;

    try {
      CategoryModel category;
      if (isEditing) {
        category = widget.category!;
        category.name = name;
        category.typeId = selectedType?.id;
        category.type = selectedType;
        category.description = description;
        category.updatedAt = DateTime.now();
        category.isActive = true;
        await controller.updateCategory(category);
      } else {
        category = CategoryModel(
          name: name,
          typeId: selectedType?.id,
          type: selectedType,
          description: description,
          isActive: true,
          createdAt: DateTime.now(),
        );
        final id = await controller.insertCategory(category);
        category.id = id;
      }
      if (!mounted) return;
      Navigator.pop(context, category);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Category already exists")));
    }
  }

  void _jumpToNextEmptyField() {
    if (nameController.text.trim().isEmpty) {
      FocusScope.of(context).requestFocus(nameFocus);
      return;
    }
    if (selectedType == null) {
      FocusScope.of(context).requestFocus(typeFocus);
      _showTypeSelector();
      return;
    }
    FocusScope.of(context).requestFocus(descFocus);
  }

  Widget _buildFieldSelector({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    FocusNode? focusNode,
  }) {
    return InkWell(
      onTap: onTap,
      focusNode: focusNode,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.teal, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  void _showTypeSelector() {
    SearchableSelector.show<TypeModel>(
      context: context,
      items: availableTypes,
      title: "Select Category Type",
      itemTitle: (type) => type.name ?? "",
      isItemSelected: (type) => selectedType?.id == type.id,
      onItemSelected: (type) {
        setState(() => selectedType = type);
        Future.delayed(const Duration(milliseconds: 300), () {
          if (!mounted) return;
          _jumpToNextEmptyField();
        });
      },
      addNewLabel: widget.authController.can(AppPermission.dbTypeInsert)
          ? "Add New Type"
          : null,
      onAddNew: widget.authController.can(AppPermission.dbTypeInsert)
          ? () async {
              final result = await Navigator.push<dynamic>(
                context,
                MaterialPageRoute(
                  builder: (context) => TypeForm(
                    authController: widget.authController,
                  ),
                ),
              );

              if (result != null) {
                await _loadTypes();
                if (result is TypeModel) {
                  setState(() {
                    selectedType = availableTypes.firstWhere(
                      (t) => t.id == result.id,
                      orElse: () => result,
                    );
                  });
                }
                if (!mounted) return;
                _jumpToNextEmptyField();
              }
            }
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _uiRefresh,
      builder:
          (context, _, _) => BaseFormLayout(
            title: isEditing ? "Edit Category" : "Add Category",
            saveButtonText: isEditing ? "Update Category" : "Create Category",
            onSave: (nameExists || selectedType == null) ? null : saveCategory,
            isDirty: _isDirty(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  focusNode: nameFocus,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) {
                    _jumpToNextEmptyField();
                  },
                  onChanged: (value) {
                    if (_debounce?.isActive ?? false) _debounce!.cancel();
                    _debounce = Timer(const Duration(milliseconds: 400), () async {
                      String name = capitalize(value.trim());
                      if (name.isEmpty) {
                        if (!mounted) return;
                        nameExists = false;
                        _uiRefresh.value++;
                        return;
                      }
                      bool exists = await controller.categoryExists(
                        name,
                        excludeId: widget.category?.id,
                      );
                      if (!mounted) return;
                      nameExists = exists;
                      _uiRefresh.value++;
                    });
                  },
                  decoration: InputDecoration(
                    labelText: "Category Name",
                    hintText: "e.g. Salary, Groceries",
                    errorText: nameExists ? "Category already exists" : null,
                    prefixIcon: const Icon(Icons.label_outline),
                  ),
                  style: const TextStyle(fontFamily: 'Outfit'),
                  autofocus: true,
                ),
                const SizedBox(height: 20),
                _buildFieldSelector(
                  label: "Category Type",
                  value: selectedType?.name ?? "Select Type",
                  icon: Icons.category_outlined,
                  onTap: _showTypeSelector,
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: descriptionController,
                  focusNode: descFocus,
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (!nameExists &&
                        selectedType != null &&
                        nameController.text.trim().isNotEmpty) {
                      saveCategory();
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: "Description (Optional)",
                    hintText: "Add some notes about this category...",
                    prefixIcon: Icon(Icons.description_outlined),
                    alignLabelWithHint: true,
                  ),
                  style: const TextStyle(fontFamily: 'Outfit'),
                ),
              ],
            ),
          ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    nameController.dispose();
    descriptionController.dispose();
    nameFocus.dispose();
    typeFocus.dispose();
    valueFocus.dispose();
    descFocus.dispose();
    _uiRefresh.dispose();
    super.dispose();
  }
}

