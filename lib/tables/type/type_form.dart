import 'package:flutter/material.dart';
import 'type_controller.dart';
import 'type_model.dart';
import 'dart:async';
import 'package:fintracker/core/auth_controller.dart';

String capitalize(String s) {
  return s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '';
}

class TypeForm extends StatefulWidget {
  final TypeModel? type;
  final AuthController authController;

  const TypeForm({
    super.key,
    this.type,
    required this.authController,
  });

  @override
  State<TypeForm> createState() => _TypeFormState();
}

class _TypeFormState extends State<TypeForm> {
  late TextEditingController nameController;
  final TypeController controller = TypeController();

  TypeBehaviour? selectedBehaviour;
  bool isActive = true;
  bool nameExists = false;
  bool isMyAccount = false;
  Timer? _debounce;
  late final ValueNotifier<int> _uiRefresh;

  final FocusNode nameFocus = FocusNode();

  bool get isEditing => widget.type != null;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.type?.name ?? "");
    selectedBehaviour = widget.type?.behaviour ?? TypeBehaviour.general;
    isMyAccount = widget.type?.isMyAccount ?? false;
    isActive = widget.type?.isActive ?? true;
    _uiRefresh = ValueNotifier<int>(0);
    nameController.addListener(() {
      _uiRefresh.value++;
    });
  }

  Future<void> saveType() async {
    String name = capitalize(nameController.text.trim());
    if (name.isEmpty || selectedBehaviour == null || nameExists) return;

    try {
      if (isEditing) {
        widget.type!.name = name;
        widget.type!.behaviour = selectedBehaviour;
        widget.type!.isMyAccount = isMyAccount;
        widget.type!.isActive = isActive;
        await controller.updateType(widget.type!);
        if (!mounted) return;
        Navigator.pop(context, widget.type!);
      } else {
        TypeModel type = TypeModel(
          name: name,
          behaviour: selectedBehaviour,
          isMyAccount: isMyAccount,
          isActive: isActive,
        );
        final id = await controller.insertType(type);
        type.id = id;
        if (!mounted) return;
        Navigator.pop(context, type);
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Error saving type")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing ? "Edit Type" : "Add Type",
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: _uiRefresh,
              builder: (context, _, _) => TextField(
                controller: nameController,
                focusNode: nameFocus,
                textInputAction: TextInputAction.next,
                onChanged: (value) {
                  if (_debounce?.isActive ?? false) _debounce!.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 400),
                    () async {
                      String name = capitalize(value.trim());
                      if (name.isEmpty) {
                        if (!mounted) return;
                        nameExists = false;
                        _uiRefresh.value++;
                        return;
                      }
                      bool exists = await controller.typeExists(
                        name,
                        excludeId: widget.type?.id,
                      );
                      if (!mounted) return;
                      nameExists = exists;
                      _uiRefresh.value++;
                    },
                  );
                },
                decoration: InputDecoration(
                  labelText: "Type Name",
                  hintText: "e.g. Real Account, Expense",
                  errorText: nameExists ? "Type name already exists" : null,
                  prefixIcon: const Icon(Icons.label_outline),
                ),
                style: const TextStyle(fontFamily: 'Outfit'),
                autofocus: true,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Behaviour",
              style: TextStyle(
                fontFamily: 'Outfit',
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<TypeBehaviour>(
              initialValue: selectedBehaviour,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.psychology_outlined),
                border: OutlineInputBorder(),
              ),
              items: TypeBehaviour.values.map((behaviour) {
                return DropdownMenuItem(
                  value: behaviour,
                  child: Text(
                    capitalize(behaviour.name),
                    style: const TextStyle(fontFamily: 'Outfit'),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                selectedBehaviour = value;
                _uiRefresh.value++;
              },
            ),
            const SizedBox(height: 20),
            SwitchListTile(
              title: const Text(
                "My Account",
                style: TextStyle(fontFamily: 'Outfit'),
              ),
              subtitle: Text(
                "Enable this if this type represents your own accounts (e.g. Bank, Cash)",
                style: Theme.of(context).textTheme.labelSmall,
              ),
              value: isMyAccount,
              onChanged: (value) {
                isMyAccount = value;
                _uiRefresh.value++;
              },
            ),

            if (isEditing)
              SwitchListTile(
                title: const Text(
                  "Is Active",
                  style: TextStyle(fontFamily: 'Outfit'),
                ),
                value: isActive,
                onChanged: (value) {
                  isActive = value;
                  _uiRefresh.value++;
                },
              ),
          ],
        ),
      ),
      bottomNavigationBar: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom > 0
              ? MediaQuery.of(context).viewInsets.bottom + 12
              : 24,
          top: 8,
        ),
        child: SafeArea(
          top: false,
          child: ElevatedButton(
            onPressed:
                (selectedBehaviour == null ||
                    nameController.text.trim().isEmpty ||
                    nameExists)
                ? null
                : saveType,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: Text(
              isEditing ? "Update Type" : "Create Type",
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    nameFocus.dispose();
    _debounce?.cancel();
    _uiRefresh.dispose();
    super.dispose();
  }
}
