import 'package:flutter/material.dart';
import 'category_controller.dart';
import 'category_model.dart';
import '../type/type_model.dart';
import '../type/type_controller.dart';
import 'dart:async';
import '../../screens/upi_scanner_screen.dart';
import '../../core/widgets/searchable_selector.dart';
import '../type/type_form.dart';

String capitalize(String s) {
  return s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '';
}

class CategoryForm extends StatefulWidget {
  final CategoryModel? category;

  const CategoryForm({super.key, this.category});

  @override
  State<CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<CategoryForm> {
  late TextEditingController nameController;
  late TextEditingController descriptionController;
  late TextEditingController startValueController;
  late TextEditingController upiIdController;
  final CategoryController controller = CategoryController();
  final TypeController typeController = TypeController();
  
  List<TypeModel> availableTypes = [];
  TypeModel? selectedType;
  bool nameExists = false;
  Timer? _debounce;

  final FocusNode nameFocus = FocusNode();
  final FocusNode typeFocus = FocusNode();
  final FocusNode valueFocus = FocusNode();
  final FocusNode descFocus = FocusNode();
  final FocusNode upiFocus = FocusNode();

  // For tracking changes
  late String initialName;
  late int? initialTypeId;
  late String initialValue;
  late String initialDesc;
  late String initialUpiId;

  bool get isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();

    initialName = widget.category?.name ?? "";
    initialTypeId = widget.category?.typeId;
    initialDesc = widget.category?.description ?? "";
    initialValue = widget.category?.startvalue?.toString() ?? "0";
    initialUpiId = widget.category?.upiId ?? "";

    nameController = TextEditingController(text: initialName);
    selectedType = widget.category?.type;
    descriptionController = TextEditingController(text: initialDesc);
    startValueController = TextEditingController(text: initialValue);
    upiIdController = TextEditingController(text: initialUpiId);

    _loadTypes();
  }

  Future<void> _loadTypes() async {
    final types = await typeController.getTypes();
    setState(() {
      availableTypes = types;
      if (isEditing && selectedType == null && initialTypeId != null) {
        selectedType = types.firstWhere((t) => t.id == initialTypeId, orElse: () => types.first);
      }
    });
  }

  bool _isDirty() {
    return nameController.text.trim() != initialName ||
        selectedType?.id != initialTypeId ||
        startValueController.text != initialValue ||
        descriptionController.text.trim() != initialDesc ||
        upiIdController.text.trim() != initialUpiId;
  }

  Future<bool> _onWillPop() async {
    if (!_isDirty()) return true;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Unsaved Changes", style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold)),
        content: const Text("You have unsaved changes. Do you want to save them before leaving?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: Text("Discard", style: TextStyle(color: Colors.red[700])),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'cancel'),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, 'save'),
            child: const Text("Save"),
          ),
        ],
      ),
    );

    if (result == 'save') {
      await saveCategory();
      return false; // saveCategory handles pop
    }
    return result == 'discard';
  }

  Future<void> saveCategory() async {
    String name = capitalize(nameController.text.trim());
    String description = descriptionController.text.trim();
    double startvalue = double.tryParse(startValueController.text) ?? 0.0;
    String upiId = upiIdController.text.trim();

    if (name.isEmpty) return;

    try {
      CategoryModel category;
      if (isEditing) {
        category = widget.category!;
        category.name = name;
        category.typeId = selectedType?.id;
        category.type = selectedType;
        category.description = description;
        category.startvalue = startvalue;
        category.upiId = upiId;
        category.updatedAt = DateTime.now();
        category.isActive = true;
        await controller.updateCategory(category);
      } else {
        category = CategoryModel(
          name: name,
          typeId: selectedType?.id,
          type: selectedType,
          description: description,
          startvalue: startvalue,
          upiId: upiId,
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
    if (startValueController.text.isEmpty) {
      FocusScope.of(context).requestFocus(valueFocus);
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
                  Text(label, style: TextStyle(fontFamily: 'Outfit', fontSize: 12, color: Colors.grey[600])),
                  const SizedBox(height: 2),
                  Text(value, style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.bold)),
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
      addNewLabel: "Add New Type",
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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isEditing ? "Edit Category" : "Add Category",
            style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
          ),
          elevation: 0,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Category Information",
                style: TextStyle(fontFamily: 'Outfit', 
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Fill in the details below to ${isEditing ? 'update' : 'create'} your category.",
                style: TextStyle(fontFamily: 'Outfit', fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 32),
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
                      setState(() => nameExists = false);
                      return;
                    }
                    bool exists = await controller.categoryExists(
                      name,
                      excludeId: widget.category?.id,
                    );
                    if (!mounted) return;
                    setState(() => nameExists = exists);
                  });
                },
                decoration: InputDecoration(
                  labelText: "Category Name",
                  hintText: "e.g. Salary, Groceries",
                  errorText: nameExists ? "Category already exists" : null,
                  prefixIcon: const Icon(Icons.label_outline),
                ),
                style: TextStyle(fontFamily: 'Outfit', ),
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
                controller: startValueController,
                focusNode: valueFocus,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                onSubmitted: (_) {
                  _jumpToNextEmptyField();
                },
                decoration: const InputDecoration(
                  labelText: "Initial Balance",
                  hintText: "0.00",
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                style: const TextStyle(fontFamily: 'Outfit'),
              ),
              if (selectedType?.showUPI == true) ...[
                const SizedBox(height: 20),
                TextField(
                  controller: upiIdController,
                  focusNode: upiFocus,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) {
                    _jumpToNextEmptyField();
                  },
                  decoration: InputDecoration(
                    labelText: "UPI ID",
                    hintText: "example@upi",
                    prefixIcon: const Icon(Icons.qr_code_2_rounded),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: () async {
                        final result = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(builder: (context) => const UpiScannerScreen()),
                        );
                        if (result != null && mounted) {
                          final extracted = _extractUpiId(result);
                          if (extracted != null) {
                            setState(() {
                              upiIdController.text = extracted;
                            });
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text("Invalid QR Code")),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  style: const TextStyle(fontFamily: 'Outfit'),
                ),
              ],
              const SizedBox(height: 20),
              TextField(
                controller: descriptionController,
                focusNode: descFocus,
                maxLines: 3,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (!nameExists && selectedType != null && nameController.text.trim().isNotEmpty) {
                    saveCategory();
                  }
                },
                decoration: const InputDecoration(
                  labelText: "Description (Optional)",
                  hintText: "Add some notes about this category...",
                  prefixIcon: Icon(Icons.description_outlined),
                  alignLabelWithHint: true,
                ),
                style: TextStyle(fontFamily: 'Outfit', ),
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: (nameExists || selectedType == null) ? null : saveCategory,
                child: Text(
                  isEditing ? "Update Category" : "Create Category",
                  style: TextStyle(fontFamily: 'Outfit', fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    nameController.dispose();
    descriptionController.dispose();
    startValueController.dispose();
    nameFocus.dispose();
    typeFocus.dispose();
    valueFocus.dispose();
    descFocus.dispose();
    upiFocus.dispose();
    upiIdController.dispose();
    super.dispose();
  }
}
