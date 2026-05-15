import 'package:flutter/material.dart';
import 'type_controller.dart';
import 'type_model.dart';
import 'type_form.dart';
import 'type_detail.dart';
// category imports removed; balances are fetched via controller batching
import '../../core/settings_controller.dart';
import 'package:fintracker/core/auth_controller.dart';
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
                    "₹${CurrencyFormatter.format(balance)}",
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

class _TypeListState extends State<TypeList> {
  final TypeController controller = TypeController();
  late final ValueNotifier<Future<Map<String, dynamic>>> _dataFutureNotifier;

  @override
  void initState() {
    super.initState();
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

  void showDeleteDialog(TypeModel type) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Type"),
          content: const Text(
            "Are you sure? This cannot be undone if categories exist for this type.",
          ),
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
                _dataFutureNotifier.value = _fetchTypesAndBalances();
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
                itemBuilder: (context, index) {
                  final type = types[index];
                  final balance = balances[type.id] ?? 0.0;
                  return Dismissible(
                    key: ValueKey(type.id),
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
                        type.isActive = !(type.isActive ?? true);
                        await controller.updateType(type);
                        _dataFutureNotifier.value = _fetchTypesAndBalances();
                        return true;
                      }
                      return false;
                    },
                    child: TypeCard(
                      type: type,
                      balance: balance,
                      onTap: () async {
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
                      },
                      onLongPress: () => showDeleteDialog(type),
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
