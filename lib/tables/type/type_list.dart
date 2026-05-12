import 'package:flutter/material.dart';
import 'type_controller.dart';
import 'type_model.dart';
import 'type_form.dart';
import 'type_detail.dart';
import '../../core/settings_controller.dart';
import '../../core/utils.dart';

class TypeCard extends StatelessWidget {
  final TypeModel type;
  final double balance;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const TypeCard({
    super.key,
    required this.type,
    required this.balance,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.1), width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.style_outlined, color: Theme.of(context).colorScheme.primary),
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
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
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
                    "₹${CurrencyFormatter.format(balance)}",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: balance >= -0.005 ? AppColors.green : AppColors.red,
                        ),
                  ),
                  if (type.isActive == false)
                    const Icon(Icons.visibility_off_outlined,
                        color: Colors.orange, size: 16),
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
  const TypeList({super.key, required this.settingsController});

  @override
  State<TypeList> createState() => _TypeListState();
}

class _TypeListState extends State<TypeList> {
  final TypeController controller = TypeController();

  @override
  void initState() {
    super.initState();
    widget.settingsController.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  void showDeleteDialog(TypeModel type) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Type"),
          content: const Text("Are you sure? This cannot be undone if categories exist for this type."),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                await controller.deleteType(type.id!);
                if (!context.mounted) return;
                Navigator.pop(context);
                setState(() {});
              },
              child: const Text("Delete"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Category Types',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                )),
      ),
      body: FutureBuilder<List<TypeModel>>(

        future: controller.getTypes(
          getActiveOnly: !widget.settingsController.showHiddenItems,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text("No Types Found"));
          }
          final types = snapshot.data!;

          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 100, top: 10),
            itemCount: types.length,
            itemBuilder: (context, index) {
              final type = types[index];
              return Dismissible(
                key: ValueKey(type.id),
                background: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 20),
                  child: const Icon(Icons.edit, color: Colors.green),
                ),
                secondaryBackground: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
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
                    if (result != null) setState(() {});
                    return false;
                  }
                  if (direction == DismissDirection.endToStart) {
                    type.isActive = !(type.isActive ?? true);
                    await controller.updateType(type);
                    setState(() {});
                    return true;
                  }
                  return false;
                },
                child: FutureBuilder<double>(
                  future: controller.getBalanceByTypeId(type.id!),
                  builder: (context, snapshot) {
                    return TypeCard(
                      type: type,
                      balance: snapshot.data ?? 0.0,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TypeDetail(
                              type: type,
                              settingsController: widget.settingsController,
                            ),
                          ),
                        );
                        setState(() {});
                      },
                      onLongPress: () => showDeleteDialog(type),
                    );
                  },
                ),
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
          if (result != null) setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
