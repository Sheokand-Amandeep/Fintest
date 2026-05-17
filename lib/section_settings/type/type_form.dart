import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/type/type_controller.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'dart:async';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/widgets/base_form_layout.dart';
import 'package:fintracker/shared/utils/utils.dart';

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
  late final TextEditingController nameController;
  late final TypeController controller;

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
    controller = TypeController(widget.authController);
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
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  bool _isDirty() {
    return nameController.text.trim() != (widget.type?.name ?? "") ||
        selectedBehaviour != (widget.type?.behaviour ?? TypeBehaviour.general) ||
        isMyAccount != (widget.type?.isMyAccount ?? false) ||
        isActive != (widget.type?.isActive ?? true);
  }

  @override
  Widget build(BuildContext context) {
    return BaseFormLayout(
      title: isEditing ? "Edit Type" : "Add Type",
      saveButtonText: isEditing ? "Update Type" : "Create Type",
      onSave:
          (selectedBehaviour == null ||
                  nameController.text.trim().isEmpty ||
                  nameExists)
              ? null
              : saveType,
      isDirty: _isDirty(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<int>(
            valueListenable: _uiRefresh,
            builder:
                (context, _, _) => TextField(
                  controller: nameController,
                  focusNode: nameFocus,
                  textInputAction: TextInputAction.next,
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
                      bool exists = await controller.typeExists(
                        name,
                        excludeId: widget.type?.id,
                      );
                      if (!mounted) return;
                      nameExists = exists;
                      _uiRefresh.value++;
                    });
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
            style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<int>(
            valueListenable: _uiRefresh,
            builder:
                (context, _, _) => DropdownButtonFormField<TypeBehaviour>(
                  initialValue: selectedBehaviour,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.psychology_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items:
                      TypeBehaviour.values.map((behaviour) {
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
          ),
          const SizedBox(height: 20),
          ValueListenableBuilder<int>(
            valueListenable: _uiRefresh,
            builder:
                (context, _, _) => SwitchListTile(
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
          ),
          if (isEditing)
            ValueListenableBuilder<int>(
              valueListenable: _uiRefresh,
              builder:
                  (context, _, _) => SwitchListTile(
                    title: const Text(
                      "Is Active",
                      style: TextStyle(fontFamily: 'Outfit'),
                    ),
                    value: isActive,
                    onChanged: widget.authController.can(AppPermission.dbTypeToggleActive)
                        ? (value) {
                            isActive = value;
                            _uiRefresh.value++;
                          }
                        : null,
                  ),
            ),
        ],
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

