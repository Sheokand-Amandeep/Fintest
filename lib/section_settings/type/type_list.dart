import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/type/type_controller.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/type/type_form.dart';
import 'package:fintracker/section_settings/type/type_detail.dart';
import 'package:fintracker/section_settings/type/type_card.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/utils/dialogs.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class TypeList extends StatefulWidget {
  final SettingsController settingsController;
  final AuthController authController;

  const TypeList({
    super.key,
    required this.settingsController,
    required this.authController,
  });

  @override
  State<TypeList> createState() => _TypeListState();
}

class _TypeListState extends State<TypeList> with MultiSelectMixin<TypeModel> {
  late final TypeController controller;
  late final ValueNotifier<Future<Map<String, dynamic>>> _dataFutureNotifier;

  @override
  void initState() {
    super.initState();
    controller = TypeController(widget.authController);
    initMultiSelect();
    _dataFutureNotifier = ValueNotifier(_fetchTypesAndBalances());
    widget.settingsController.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onSettingsChanged);
    _dataFutureNotifier.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    _dataFutureNotifier.value = _fetchTypesAndBalances();
  }

  void showDeleteDialog(TypeModel type) async {
    final canDelete = await controller.canDeleteType(type.id!);
    final hasCascadePermission = widget.authController.can(
      AppPermission.dbTypeDeleteWithCategories,
    );

    if (!mounted) return;

    if (!canDelete && !hasCascadePermission) {
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text("Cannot Delete"),
          content: const Text(
            "This type has categories associated with it and cannot be deleted.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("OK"),
            ),
          ],
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(canDelete ? "Delete Type" : "Cascade Delete Type"),
          content: Text(
            canDelete
                ? "Are you sure you want to delete this type?"
                : "Warning: This type has categories and transactions. Deleting it will delete ALL categories and transactions associated with it. This cannot be undone. Are you sure?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                try {
                  if (canDelete) {
                    await controller.deleteType(type.id!);
                  } else {
                    await controller.deleteTypeWithCategories(type.id!);
                  }
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                  _dataFutureNotifier.value = _fetchTypesAndBalances();
                } catch (e) {
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                  if (!mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              },
              child: Text(
                canDelete ? "Delete" : "DELETE EVERYTHING",
                style: TextStyle(color: canDelete ? null : Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _canDeleteSelection = false;

  void _onTypeSelectionChanged(int typeId) async {
    setState(() {
      toggleSelection(typeId);
    });

    // Update delete button visibility
    bool anyDeletable = false;
    final hasCascade = widget.authController.can(
      AppPermission.dbTypeDeleteWithCategories,
    );

    for (final sid in selectedIds.cast<int>()) {
      final canDelete = await controller.canDeleteType(sid);
      if (canDelete || hasCascade) {
        anyDeletable = true;
        break;
      }
    }

    if (mounted) {
      setState(() {
        _canDeleteSelection = anyDeletable;
      });
    }
  }

  void _showBulkToggleActiveDialog(List<int> ids, bool targetState) {
    showBulkOperationDialog(
      context: context,
      title: targetState ? "Show Types" : "Hide Types",
      message:
          "Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} types?",
      confirmLabel: targetState ? "Show" : "Hide",
      onConfirm: (dialogContext) async {
        try {
          await controller.toggleActive(ids, targetState);
          if (dialogContext.mounted) {
            Navigator.pop(dialogContext);
          }
          clearSelection();
          _dataFutureNotifier.value = _fetchTypesAndBalances();
        } catch (e) {
          if (dialogContext.mounted) {
            Navigator.pop(dialogContext);
          }
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      },
    );
  }

  void _showBulkDeleteDialog(List<int> typeIds) {
    showBulkOperationDialog(
      context: context,
      title: "Bulk Delete Types",
      message:
          "Are you sure you want to delete ${typeIds.length} selected types?",
      confirmLabel: "Delete",
      destructive: true,
      onConfirm: (dialogContext) async {
        int deleted = 0;
        int failed = 0;
        final hasCascade = widget.authController.can(
          AppPermission.dbTypeDeleteWithCategories,
        );

        try {
          for (var id in typeIds) {
            final canDelete = await controller.canDeleteType(id);
            if (canDelete) {
              await controller.deleteType(id);
              deleted++;
            } else if (hasCascade) {
              await controller.deleteTypeWithCategories(id);
              deleted++;
            } else {
              failed++;
            }
          }
        } catch (e) {
          if (dialogContext.mounted) {
            Navigator.pop(dialogContext);
          }
          clearSelection();
          _dataFutureNotifier.value = _fetchTypesAndBalances();
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(e.toString())));
          return;
        }

        if (dialogContext.mounted) {
          Navigator.pop(dialogContext);
        }
        clearSelection();
        _dataFutureNotifier.value = _fetchTypesAndBalances();

        if (failed > 0 && mounted) {
          showInfoDialog(
            context: context,
            title: "Bulk Delete Result",
            message:
                "Successfully deleted $deleted types.\nFailed to delete $failed types because they have categories and you don't have cascade delete permission.",
          );
        }
      },
    );
  }

  Future<Map<String, dynamic>> _fetchTypesAndBalances() async {
    final types = await controller.getTypes(
      getActiveOnly: !widget.settingsController.showHiddenItems,
    );

    final typeIds = types.map((t) => t.id!).toList();
    final balances = await controller.getBalancesForTypes(typeIds);

    return {'types': types, 'balances': balances};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: isSelectionActive
            ? Text(
                "${selectedIds.length} selected",
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              )
            : Text(
                'Category Types',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
        actions: isSelectionActive
            ? [
                if (widget.authController.can(
                  AppPermission.dbTypeToggleActive,
                )) ...[
                  IconButton(
                    icon: const Icon(Icons.visibility_off_outlined),
                    tooltip: "Hide",
                    onPressed: () => _showBulkToggleActiveDialog(
                      selectedIds.cast<int>().toList(),
                      false,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.visibility_outlined),
                    tooltip: "Show",
                    onPressed: () => _showBulkToggleActiveDialog(
                      selectedIds.cast<int>().toList(),
                      true,
                    ),
                  ),
                ],
                if (widget.authController.can(AppPermission.dbTypeDelete) &&
                    _canDeleteSelection)
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () =>
                        _showBulkDeleteDialog(selectedIds.cast<int>().toList()),
                  ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    clearSelection();
                    _canDeleteSelection = false;
                  }),
                ),
              ]
            : null,
      ),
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
                return Center(child: Text("Error: ${snapshot.error}"));
              }

              final types = (snapshot.data?['types'] as List<TypeModel>?) ?? [];
              final balances =
                  (snapshot.data?['balances'] as Map<int, double>?) ?? {};

              if (types.isEmpty) {
                return const Center(child: Text("No Types Found"));
              }

              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 100, top: 10),
                itemCount: types.length,
                itemBuilder: (itemContext, index) {
                  final type = types[index];
                  final balance = balances[type.id] ?? 0.0;
                  final canMultiSelect = widget.authController.can(
                    AppPermission.dbTypeToggleActive,
                  );
                  final isSelected = selectedIds.contains(type.id);
                  final canEdit = widget.authController.can(
                    AppPermission.dbTypeUpdate,
                  );
                  final canToggleActive = widget.authController.can(
                    AppPermission.dbTypeToggleActive,
                  );

                  return Dismissible(
                    key: ValueKey(type.id),
                    direction: (canEdit && canToggleActive)
                        ? DismissDirection.horizontal
                        : canEdit
                        ? DismissDirection.startToEnd
                        : canToggleActive
                        ? DismissDirection.endToStart
                        : DismissDirection.none,
                    background: Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.only(left: 20),
                      child: const Icon(Icons.edit, color: Colors.green),
                    ),
                    secondaryBackground: Container(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      child: Icon(
                        type.isActive == false ? Icons.visibility : Icons.block,
                        color: Colors.orange,
                      ),
                    ),
                    confirmDismiss: (direction) async {
                      if (direction == DismissDirection.startToEnd) {
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TypeForm(
                              type: type,
                              authController: widget.authController,
                            ),
                          ),
                        );
                        if (result != null) {
                          _dataFutureNotifier.value = _fetchTypesAndBalances();
                        }
                        return false;
                      }
                      if (direction == DismissDirection.endToStart) {
                        try {
                          type.isActive = !(type.isActive ?? true);
                          await controller.updateType(type);
                          _dataFutureNotifier.value = _fetchTypesAndBalances();
                          return true;
                        } catch (e) {
                          if (!context.mounted) return false;
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(e.toString())));
                          return false;
                        }
                      }
                      return false;
                    },
                    child: TypeCard(
                      type: type,
                      balance: balance,
                      isSelected: isSelected,
                      onTap: () async {
                        if (selectedIds.isNotEmpty) {
                          _onTypeSelectionChanged(type.id!);
                        } else {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TypeDetail(
                                type: type,
                                settingsController: widget.settingsController,
                                authController: widget.authController,
                              ),
                            ),
                          );
                          _dataFutureNotifier.value = _fetchTypesAndBalances();
                        }
                      },
                      onLongPress: canMultiSelect
                          ? () => _onTypeSelectionChanged(type.id!)
                          : () => showDeleteDialog(type),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
                  TypeForm(authController: widget.authController),
            ),
          );
          if (result != null) {
            _dataFutureNotifier.value = _fetchTypesAndBalances();
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
