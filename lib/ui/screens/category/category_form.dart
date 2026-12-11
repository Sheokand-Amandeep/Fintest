import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/controllers/type_controller.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/ui/screens/type/type_form.dart';
import 'package:fintracker/ui/utils/utils.dart';
import 'package:fintracker/ui/widgets/common/searchable_selector.dart';

class CategoryForm extends StatefulWidget {
  final CategoryModel? category;
  final TypeModel? initialType;

  const CategoryForm({super.key, this.category, this.initialType});

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  static const EdgeInsets _pagePadding = EdgeInsets.fromLTRB(24, 24, 24, 120);

  late final TextEditingController nameController;
  late final TextEditingController descriptionController;

  final CategoryController controller = CategoryController();
  final TypeController typeController = TypeController();

  List<TypeModel> availableTypes = [];
  TypeModel? selectedType;

  bool nameExists = false;

  Timer? _debounce;
  late final ValueNotifier<int> _uiRefresh;

  final FocusNode nameFocus = FocusNode();
  final FocusNode typeFocus = FocusNode();
  final FocusNode descFocus = FocusNode();

  late final String initialName;
  late final int? initialTypeId;
  late final String initialDesc;

  bool get isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();

    initialName = widget.category?.name ?? '';
    initialTypeId = widget.category?.typeId ?? widget.initialType?.id;
    initialDesc = widget.category?.description ?? '';

    nameController = TextEditingController(text: initialName);
    descriptionController = TextEditingController(text: initialDesc);

    selectedType = widget.category?.type ?? widget.initialType;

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
      debugPrint('Error loading types: $e');
    }

    _uiRefresh.value++;
  }

  bool _isDirty() {
    return nameController.text.trim() != initialName ||
        selectedType?.id != initialTypeId ||
        descriptionController.text.trim() != initialDesc;
  }

  Future<bool> _handleUnsavedChanges() async {
    if (!_isDirty()) return true;

    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Unsaved Changes',
            style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'You have unsaved changes. Do you want to save them before leaving?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, 'discard'),
              child: Text('Discard', style: TextStyle(color: Colors.red[700])),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'cancel'),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, 'save'),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (result == 'save') {
      await saveCategory();
      return false;
    }

    return result == 'discard';
  }

  Future<void> saveCategory() async {
    final String name = capitalize(nameController.text.trim());
    final String description = descriptionController.text.trim();

    if (name.isEmpty || selectedType == null) return;

    try {
      CategoryModel category;

      if (isEditing) {
        category = widget.category!
          ..name = name
          ..typeId = selectedType?.id
          ..type = selectedType
          ..description = description
          ..updatedAt = DateTime.now()
          ..isActive = true;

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
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Category already exists')));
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
      title: 'Select Category Type',
      itemTitle: (type) => type.name ?? '',
      isItemSelected: (type) => selectedType?.id == type.id,
      onItemSelected: (type) {
        setState(() => selectedType = type);

        Future.delayed(const Duration(milliseconds: 300), () {
          if (!mounted) return;
          _jumpToNextEmptyField();
        });
      },
      addNewLabel: 'Add New Type',
      onAddNew: () async {
        final result = await Navigator.push<dynamic>(
          context,
          MaterialPageRoute(builder: (context) => const TypeForm()),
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
      },
    );
  }

  Widget _buildSaveButton() {
    final bool canSave =
        !nameExists &&
        selectedType != null &&
        nameController.text.trim().isNotEmpty;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom > 0
            ? MediaQuery.of(context).viewInsets.bottom + 12
            : 24,
      ),
      child: SafeArea(
        top: false,
        child: ElevatedButton(
          onPressed: canSave ? saveCategory : null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
          ),
          child: Text(
            isEditing ? 'Update Category' : 'Create Category',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _uiRefresh,
      builder: (context, _, _) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop) return;

            final shouldPop = await _handleUnsavedChanges();

            if (shouldPop && context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              elevation: 0,
              title: Text(
                isEditing ? 'Edit Category' : 'Add Category',
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            body: SingleChildScrollView(
              padding: _pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameController,
                    focusNode: nameFocus,
                    textInputAction: TextInputAction.next,
                    autofocus: true,
                    onSubmitted: (_) {
                      _jumpToNextEmptyField();
                    },
                    onChanged: (value) {
                      if (_debounce?.isActive ?? false) {
                        _debounce!.cancel();
                      }

                      _debounce = Timer(
                        const Duration(milliseconds: 400),
                        () async {
                          final String name = capitalize(value.trim());

                          if (name.isEmpty) {
                            if (!mounted) return;

                            nameExists = false;
                            _uiRefresh.value++;
                            return;
                          }

                          final exists = await controller.categoryExists(
                            name,
                            excludeId: widget.category?.id,
                          );

                          if (!mounted) return;

                          nameExists = exists;
                          _uiRefresh.value++;
                        },
                      );
                    },
                    decoration: InputDecoration(
                      labelText: 'Category Name',
                      hintText: 'e.g. Salary, Groceries',
                      errorText: nameExists ? 'Category already exists' : null,
                      prefixIcon: const Icon(Icons.label_outline),
                    ),
                    style: const TextStyle(fontFamily: 'Outfit'),
                  ),
                  const SizedBox(height: 20),
                  _buildFieldSelector(
                    label: 'Category Type',
                    value: selectedType?.name ?? 'Select Type',
                    icon: Icons.category_outlined,
                    onTap: _showTypeSelector,
                    focusNode: typeFocus,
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
                      labelText: 'Description (Optional)',
                      hintText: 'Add some notes about this category...',
                      prefixIcon: Icon(Icons.description_outlined),
                      alignLabelWithHint: true,
                    ),
                    style: const TextStyle(fontFamily: 'Outfit'),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: _buildSaveButton(),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();

    nameController.dispose();
    descriptionController.dispose();

    nameFocus.dispose();
    typeFocus.dispose();
    descFocus.dispose();

    _uiRefresh.dispose();

    super.dispose();
  }
}
