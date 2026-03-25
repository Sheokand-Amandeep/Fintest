import 'package:flutter/material.dart';
import 'type_controller.dart';
import 'type_model.dart';
import 'dart:async';

String capitalize(String s) {
  return s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '';
}

class TypeForm extends StatefulWidget {
  final TypeModel? type;

  const TypeForm({super.key, this.type});

  @override
  State<TypeForm> createState() => _TypeFormState();
}

class _TypeFormState extends State<TypeForm> {
  late TextEditingController nameController;
  final TypeController controller = TypeController();

  TypeBehaviour? selectedBehaviour;
  bool isMyAccount = false;
  bool showQR = false;
  bool showUPI = false;
  bool isActive = true;
  bool nameExists = false;
  Timer? _debounce;

  final FocusNode nameFocus = FocusNode();

  bool get isEditing => widget.type != null;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.type?.name ?? "");
    selectedBehaviour = widget.type?.behaviour ?? TypeBehaviour.general;
    isMyAccount = widget.type?.isMyAccount ?? false;
    showQR = widget.type?.showQR ?? false;
    showUPI = widget.type?.showUPI ?? false;
    isActive = widget.type?.isActive ?? true;
    nameController.addListener(() => setState(() {}));
  }

  Future<void> saveType() async {
    String name = capitalize(nameController.text.trim());
    if (name.isEmpty || selectedBehaviour == null || nameExists) return;

    try {
      if (isEditing) {
        widget.type!.name = name;
        widget.type!.behaviour = selectedBehaviour;
        widget.type!.isMyAccount = isMyAccount;
        widget.type!.showQR = showQR;
        widget.type!.showUPI = showUPI;
        widget.type!.isActive = isActive;
        await controller.updateType(widget.type!);
      } else {
        TypeModel type = TypeModel(
          name: name,
          behaviour: selectedBehaviour,
          isMyAccount: isMyAccount,
          showQR: showQR,
          showUPI: showUPI,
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
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Type Information",
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Fill in the details below to ${isEditing ? 'update' : 'create'} your category type.",
              style: const TextStyle(
                fontFamily: 'Outfit',
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 32),
            TextField(
              controller: nameController,
              focusNode: nameFocus,
              textInputAction: TextInputAction.next,
              onChanged: (value) {
                if (_debounce?.isActive ?? false) _debounce!.cancel();
                _debounce = Timer(const Duration(milliseconds: 400), () async {
                  String name = capitalize(value.trim());
                  if (name.isEmpty) {
                    if (!mounted) return;
                    setState(() => nameExists = false);
                    return;
                  }
                  bool exists = await controller.typeExists(
                    name,
                    excludeId: widget.type?.id,
                  );
                  if (!mounted) return;
                  setState(() => nameExists = exists);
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
                setState(() => selectedBehaviour = value);
              },
            ),
            const SizedBox(height: 20),
            SwitchListTile(
              title: const Text(
                "My Account",
                style: TextStyle(fontFamily: 'Outfit'),
              ),
              subtitle: const Text(
                "Enable this if this type represents your own accounts (e.g. Bank, Cash)",
                style: TextStyle(fontSize: 12),
              ),
              value: isMyAccount,
              onChanged: (value) => setState(() => isMyAccount = value),
            ),
            SwitchListTile(
              title: const Text(
                "Show QR",
                style: TextStyle(fontFamily: 'Outfit'),
              ),
              subtitle: const Text(
                "Show QR scanning feature for categories of this type",
                style: TextStyle(fontSize: 12),
              ),
              value: showQR,
              onChanged: (value) => setState(() => showQR = value),
            ),
            SwitchListTile(
              title: const Text(
                "Show UPI",
                style: TextStyle(fontFamily: 'Outfit'),
              ),
              subtitle: const Text(
                "Show UPI ID field for categories of this type",
                style: TextStyle(fontSize: 12),
              ),
              value: showUPI,
              onChanged: (value) => setState(() => showUPI = value),
            ),
            if (isEditing)
              SwitchListTile(
                title: const Text(
                  "Is Active",
                  style: TextStyle(fontFamily: 'Outfit'),
                ),
                value: isActive,
                onChanged: (value) => setState(() => isActive = value),
              ),
            const SizedBox(height: 40),
            ElevatedButton(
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
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    nameFocus.dispose();
    super.dispose();
  }
}
