import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/type/type_controller.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/type/type_form.dart';
import 'package:fintracker/section_settings/type/type_detail.dart';
// category imports removed; balances are fetched via controller batching
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class TypeCard extends StatelessWidget {
  final TypeModel type;
  final double balance;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool isSelected;

  const TypeCard({
    super.key,
    required this.type,
    required this.balance,
    required this.onTap,
    required this.onLongPress,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isSelected
              ? Theme.of(context).primaryColor
              : Colors.grey.withValues(alpha: 0.1),
          width: isSelected ? 2 : 1,
        ),
      ),
      color: isSelected
          ? Theme.of(context).primaryColor.withValues(alpha: 0.05)
          : null,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              if (isSelected)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(
                    Icons.check_circle,
                    color: Theme.of(context).primaryColor,
                    size: 20,
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.style_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.name ?? "UNKNOWN",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      (type.behaviour?.name ?? "general").toUpperCase(),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.5),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    CurrencyFormatter.format(balance),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: balance >= -0.005
                          ? AppColors.green
                          : AppColors.red,
                    ),
                  ),
                  if (type.isActive == false)
                    const Icon(
                      Icons.visibility_off_outlined,
                      color: Colors.orange,
                      size: 16,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
    final hasCascadePermission =
        widget.authController.can(AppPermission.dbTypeDeleteWithCategories);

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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
                  );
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
    final hasCascade =
        widget.authController.can(AppPermission.dbTypeDeleteWithCategories);

    for (var sid in selectedIds) {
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
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(targetState ? "Show Types" : "Hide Types"),
        content: Text("Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} types?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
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
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.toString())),
                );
              }
            },
            child: Text(targetState ? "Show" : "Hide"),
          ),
        ],
      ),
    );
  }

  void _showBulkDeleteDialog(List<int> typeIds) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Bulk Delete Types"),
          content: Text(
            "Are you sure you want to delete ${typeIds.length} selected types?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                int deleted = 0;
                int failed = 0;
                final hasCascade =
                    widget.authController.can(AppPermission.dbTypeDeleteWithCategories);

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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
                  );
                  return;
                }

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                clearSelection();
                _dataFutureNotifier.value = _fetchTypesAndBalances();

                if (failed > 0) {
                  if (!mounted) return;
                  showDialog(
                    context: context,
                    builder: (innerContext) => AlertDialog(
                      title: const Text("Bulk Delete Result"),
                      content: Text(
                        "Successfully deleted $deleted types.\nFailed to delete $failed types because they have categories and you don't have cascade delete permission.",
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(innerContext),
                          child: const Text("OK"),
                        ),
                      ],
                    ),
                  );
                }
              },
              child: const Text("Delete"),
            ),
          ],
        );
      },
    );
  }

  Future<Map<String, dynamic>> _fetchTypesAndBalances() async {
    final types = await controller.getTypes(
      getActiveOnly: !widget.settingsController.showHiddenItems,
    );

    final balancesFutures = types
        .map((t) => controller.getBalanceByTypeId(t.id!))
        .toList();
    final balancesList = await Future.wait(balancesFutures);

    final Map<int, double> balances = {};
    for (var i = 0; i < types.length; i++) {
      final id = types[i].id!;
      balances[id] = balancesList[i];
    }

    return {'types': types, 'balances': balances};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: isSelectionActive
            ? Text(
                "${selectedIds.length} selected",
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              )
            : Text(
                'Category Types',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
        actions: isSelectionActive
            ? [
                if (widget.authController.can(AppPermission.dbTypeToggleActive)) ...[
                  IconButton(
                    icon: const Icon(Icons.visibility_off_outlined),
                    tooltip: "Hide",
                    onPressed: () => _showBulkToggleActiveDialog(selectedIds.cast<int>().toList(), false),
                  ),
                  IconButton(
                    icon: const Icon(Icons.visibility_outlined),
                    tooltip: "Show",
                    onPressed: () => _showBulkToggleActiveDialog(selectedIds.cast<int>().toList(), true),
                  ),
                ],
                if (widget.authController.can(AppPermission.dbTypeDelete) && _canDeleteSelection)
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
                  final canMultiSelect =
                      widget.authController.can(AppPermission.dbTypeToggleActive);
                  final isSelected = selectedIds.contains(type.id);
                  final canEdit =
                      widget.authController.can(AppPermission.dbTypeUpdate);
                  final canToggleActive =
                      widget.authController.can(AppPermission.dbTypeToggleActive);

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
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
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
              builder: (context) => TypeForm(
                authController: widget.authController,
              ),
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

