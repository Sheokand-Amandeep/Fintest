import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:fintracker/controllers/type_controller.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/ui/utils/utils.dart';

class TypeForm extends StatefulWidget {
  final TypeModel? type;

  const TypeForm({super.key, this.type});

  @override
  State<TypeForm> createState() => _TypeFormState();
}

class _TypeFormState extends State<TypeForm> {
  static const EdgeInsets _pagePadding = EdgeInsets.fromLTRB(24, 24, 24, 120);

  late final TextEditingController nameController;
  late final TypeController controller;

  TypeBehaviour? selectedBehaviour;
  bool isActive = true;
  bool nameExists = false;
  bool isMyAccount = false;
  Timer? _debounce;

  final FocusNode nameFocus = FocusNode();

  bool get isEditing => widget.type != null;

  @override
  void initState() {
    super.initState();

    controller = TypeController();
    nameController = TextEditingController(text: widget.type?.name ?? '');

    selectedBehaviour = widget.type?.behaviour ?? TypeBehaviour.general;
    isMyAccount = widget.type?.isMyAccount ?? false;
    isActive = widget.type?.isActive ?? true;

    nameController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<void> saveType() async {
    final String name = capitalize(nameController.text.trim());

    if (name.isEmpty || selectedBehaviour == null || nameExists) return;

    try {
      if (isEditing) {
        widget.type!
          ..name = name
          ..behaviour = selectedBehaviour
          ..isMyAccount = isMyAccount
          ..isActive = isActive;

        await controller.updateType(widget.type!);

        if (!mounted) return;
        Navigator.pop(context, widget.type!);
      } else {
        final type = TypeModel(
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
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  bool _isDirty() {
    return nameController.text.trim() != (widget.type?.name ?? '') ||
        selectedBehaviour !=
            (widget.type?.behaviour ?? TypeBehaviour.general) ||
        isMyAccount != (widget.type?.isMyAccount ?? false) ||
        isActive != (widget.type?.isActive ?? true);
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
      await saveType();
      return false;
    }

    return result == 'discard';
  }

  Widget _buildSaveButton() {
    final bool canSave =
        selectedBehaviour != null &&
        nameController.text.trim().isNotEmpty &&
        !nameExists;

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
          onPressed: canSave ? saveType : null,
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
          ),
          child: Text(
            isEditing ? 'Update Type' : 'Create Type',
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
            isEditing ? 'Edit Type' : 'Add Type',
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

                        setState(() => nameExists = false);
                        return;
                      }

                      final exists = await controller.typeExists(
                        name,
                        excludeId: widget.type?.id,
                      );

                      if (!mounted) return;

                      setState(() => nameExists = exists);
                    },
                  );
                },
                decoration: InputDecoration(
                  labelText: 'Type Name',
                  hintText: 'e.g. Real Account, Expense',
                  errorText: nameExists ? 'Type name already exists' : null,
                  prefixIcon: const Icon(Icons.label_outline),
                ),
                style: const TextStyle(fontFamily: 'Outfit'),
              ),
              const SizedBox(height: 20),
              const Text(
                'Behaviour',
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
                  return DropdownMenuItem<TypeBehaviour>(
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
                  'My Account',
                  style: TextStyle(fontFamily: 'Outfit'),
                ),
                subtitle: Text(
                  'Enable this if this type represents your own accounts (e.g. Bank, Cash)',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                value: isMyAccount,
                onChanged: (value) {
                  setState(() => isMyAccount = value);
                },
              ),
              if (isEditing)
                SwitchListTile(
                  title: const Text(
                    'Is Active',
                    style: TextStyle(fontFamily: 'Outfit'),
                  ),
                  value: isActive,
                  onChanged: (value) {
                    setState(() => isActive = value);
                  },
                ),
            ],
          ),
        ),
        bottomNavigationBar: _buildSaveButton(),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    nameFocus.dispose();
    _debounce?.cancel();
    super.dispose();
  }
}
