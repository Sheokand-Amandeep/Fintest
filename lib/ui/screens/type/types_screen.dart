import 'package:material_ui/material_ui.dart';
import 'package:fintracker/controllers/type_controller.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/ui/screens/type/type_form.dart';
import 'package:fintracker/ui/screens/type/type_detail.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/widgets/bulk_actions/show_bulk_op_dialog.dart';
import 'package:fintracker/ui/utils/multi_select_mixin.dart';
import 'package:fintracker/ui/widgets/bulk_actions/bulk_selection_actions.dart';
import 'package:fintracker/ui/utils/utils.dart';

class TypesScreen extends StatefulWidget {
  final SettingsController settingsController;

  const TypesScreen({super.key, required this.settingsController});

  @override
  State<TypesScreen> createState() => _TypesScreenState();
}

class _TypesScreenState extends State<TypesScreen>
    with MultiSelectMixin<TypeModel> {
  late final TypeController controller;
  late final ValueNotifier<Future<Map<String, dynamic>>> _dataFutureNotifier;

  @override
  void initState() {
    super.initState();
    controller = TypeController();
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
    if (!mounted) return;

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

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text("Cascade Delete Type"),
          content: const Text(
            "Warning: This type has categories and transactions. Deleting it will delete ALL categories and transactions associated with it. This cannot be undone. Are you sure?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                try {
                  await controller.deleteTypeWithCategories(type.id!);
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
              child: const Text(
                "DELETE EVERYTHING",
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  void _onTypeSelectionChanged(int typeId) async {
    setState(() {
      toggleSelection(typeId);
    });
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

        try {
          for (var id in typeIds) {
            await controller.deleteTypeWithCategories(id);
            deleted++;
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
      appBar: isSelectionActive
          ? BulkSelectionActions.buildAppBar(
              selectedCount: selectedIds.length,
              onHide: () => _showBulkToggleActiveDialog(
                selectedIds.cast<int>().toList(),
                false,
              ),
              onShow: () => _showBulkToggleActiveDialog(
                selectedIds.cast<int>().toList(),
                true,
              ),
              onDelete: () =>
                  _showBulkDeleteDialog(selectedIds.cast<int>().toList()),
              onClose: () => setState(() {
                clearSelection();
              }),
            )
          : AppBar(
              title: Text(
                'Category Types',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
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
                  final isSelected = selectedIds.contains(type.id);

                  return Dismissible(
                    key: ValueKey(type.id),
                    direction: DismissDirection.horizontal,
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
                            builder: (_) => TypeForm(type: type),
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
                    child: _TypeCard(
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
                              ),
                            ),
                          );
                          _dataFutureNotifier.value = _fetchTypesAndBalances();
                        }
                      },
                      onLongPress: () => _onTypeSelectionChanged(type.id!),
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
            MaterialPageRoute(builder: (context) => const TypeForm()),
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

// Merged from type_card.dart (Made private as it's only used here)
class _TypeCard extends StatelessWidget {
  final TypeModel type;
  final double balance;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool isSelected;

  const _TypeCard({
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
