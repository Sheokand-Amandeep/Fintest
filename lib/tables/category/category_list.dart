import 'package:flutter/material.dart';
import 'category_controller.dart';
import 'category_model.dart';
import 'category_form.dart';
import '../transactions/transactions_controller.dart';
import '../../tables/type/type_model.dart';
import '../../core/utils.dart';
import '../../core/settings_controller.dart';
import 'category_list_view.dart';
import 'category_balance_scope.dart';
import '../type/type_controller.dart';
import '../type/type_form.dart';
import '../type/type_detail.dart';

class CategoryList extends StatefulWidget {
  final SettingsController settingsController;
  final List<TypeBehaviour>? allowedBehaviours;
  const CategoryList({
    super.key,
    required this.settingsController,
    this.allowedBehaviours,
  });

  @override
  State<CategoryList> createState() => _CategoryListState();
}

class _TypeHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  const _TypeHeaderDelegate({required this.child});

  static const double _height = 43;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: overlapsContent ? 2 : 0,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _TypeHeaderDelegate oldDelegate) {
    return child != oldDelegate.child;
  }
}

class _CategoryListState extends State<CategoryList> {
  CategoryController controller = CategoryController();
  final TypeController typeController = TypeController();
  final GlobalKey _fabKey = GlobalKey();

  void _showTypeDeleteDialog(TypeModel type) {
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
                await typeController.deleteType(type.id!);
                if (!context.mounted) return;
                Navigator.pop(context);
                _refreshData();
              },
              child: const Text("Delete"),
            ),
          ],
        );
      },
    );
  }

  Future<void> _toggleTypeActive(TypeModel type) async {
    type.isActive = !(type.isActive ?? true);
    await typeController.updateType(type);
    _refreshData();
  }

  bool get _isPnlView =>
      widget.allowedBehaviours?.contains(TypeBehaviour.debtor) == true &&
      widget.allowedBehaviours?.contains(TypeBehaviour.creditor) == true;

  late Future<({List<CategoryModel> categories, Map<int, double> balances})>
  _dataFuture;

  @override
  void initState() {
    super.initState();
    _loadData();
    widget.settingsController.addListener(_onSettingsChanged);
  }

  void _loadData() {
    _dataFuture = _fetchAndFilterData();
  }

  Future<({List<CategoryModel> categories, Map<int, double> balances})>
  _fetchAndFilterData() async {
    final cats = await controller.getCategories(
      getActiveOnly: !widget.settingsController.showHiddenItems,
      behaviours: widget.allowedBehaviours,
    );

    final catIds = cats.map((c) => c.id!).toList();
    final balances = await controller.getBalancesForCategories(
      catIds,
      date: _isPnlView ? null : widget.settingsController.balanceDate,
      month: _isPnlView ? widget.settingsController.pnlMonth : null,
    );

    List<CategoryModel> filtered = cats.where((cat) {
      final balance = balances[cat.id!] ?? 0.0;
      return balance.abs() >= 0.005;
    }).toList();

    return (categories: filtered, balances: balances);
  }

  @override
  void didUpdateWidget(covariant CategoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.allowedBehaviours != widget.allowedBehaviours) {
      _loadData();
    }
  }

  @override
  void dispose() {
    widget.settingsController.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) {
      setState(() {
        _loadData();
      });
    }
  }

  Future<void> _refreshData() async {
    setState(() {
      _loadData();
    });
  }

  Future<void> _selectMonthPopup() async {
    final months = await TransactionController().getActiveTransactionMonths();

    final currentYear = DateTime.now().year;
    final bool multipleYears = months.any((d) => d.year != currentYear);
    final monthNames = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];

    if (!mounted) return;

    // Get FAB position
    final RenderBox? renderBox =
        _fabKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final size = renderBox.size;
    final position = renderBox.localToGlobal(Offset.zero);

    final result = await showMenu<DateTime>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy - (months.length * 50).clamp(50, 300),
        position.dx + size.width,
        position.dy,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 8,
      items: months.map((date) {
        final String label = multipleYears
            ? "${monthNames[date.month - 1]} ${date.year}"
            : monthNames[date.month - 1];

        return PopupMenuItem<DateTime>(
          value: date,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Outfit',
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );

    if (result != null) {
      widget.settingsController.setPnlMonth(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body:
          FutureBuilder<
            ({List<CategoryModel> categories, Map<int, double> balances})
          >(
            future: _dataFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text("Error: ${snapshot.error}"));
              }
              if (!snapshot.hasData || (snapshot.data!.categories.isEmpty)) {
                return const Center(child: Text("No Categories Found"));
              }
              final categories = snapshot.data!.categories;
              final balances = snapshot.data!.balances;
              final grouped = controller.groupCategories(
                categories,
                isPnlView: _isPnlView,
              );

              return CustomScrollView(
                slivers: [
                  ...grouped.entries.map((entry) {
                    final type = entry.key;
                    final items = entry.value;

                    return SliverMainAxisGroup(
                      slivers: [
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _TypeHeaderDelegate(
                            child: Dismissible(
                              key: ValueKey('type_header_${type.id}'),
                              background: Container(
                                margin: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.green.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.only(left: 20),
                                child: const Icon(
                                  Icons.edit,
                                  color: AppColors.green,
                                ),
                              ),
                              secondaryBackground: Container(
                                margin: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: Icon(
                                  type.isActive == false
                                      ? Icons.visibility
                                      : Icons.block,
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
                                  if (result != null) _refreshData();
                                  return false;
                                } else {
                                  await _toggleTypeActive(type);
                                  return true;
                                }
                              },
                              child: InkWell(
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TypeDetail(
                                        type: type,
                                        settingsController:
                                            widget.settingsController,
                                      ),
                                    ),
                                  );
                                  _refreshData();
                                },
                                onLongPress: () => _showTypeDeleteDialog(type),
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  margin: const EdgeInsets.only(
                                    top: 4,
                                    bottom: 1,
                                    left: 1,
                                    right: 1,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.grey.withValues(
                                      alpha: 0.05,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border(
                                      left: BorderSide(
                                        color: AppStyles.getTypeColor(
                                          type.behaviour,
                                          isMyAccount: type.isMyAccount == true,
                                        ),
                                        width: 4,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            AppStyles.getTypeIcon(
                                              type.behaviour,
                                              isMyAccount:
                                                  type.isMyAccount == true,
                                            ),
                                            size: 16,
                                            color: AppStyles.getTypeColor(
                                              type.behaviour,
                                              isMyAccount:
                                                  type.isMyAccount == true,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            (type.name ?? "UNKNOWN")
                                                .toUpperCase(),
                                            style: TextStyle(
                                              fontFamily: 'Outfit',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1.5,
                                              color: Colors.grey[700],
                                            ),
                                          ),
                                          if (type.isActive == false) ...[
                                            const SizedBox(width: 8),
                                            const Icon(
                                              Icons.visibility_off_outlined,
                                              color: Colors.orange,
                                              size: 14,
                                            ),
                                          ],
                                        ],
                                      ),
                                      FutureBuilder<double>(
                                        future: type.id != null
                                            ? controller.getBalanceByType(
                                                type.id!,
                                                month: _isPnlView
                                                    ? widget
                                                          .settingsController
                                                          .pnlMonth
                                                    : null,
                                                date: _isPnlView
                                                    ? null
                                                    : widget
                                                          .settingsController
                                                          .balanceDate,
                                              )
                                            : Future.value(0.0),
                                        builder: (context, snapshot) {
                                          if (!snapshot.hasData) {
                                            return const SizedBox();
                                          }
                                          final displayBalance = snapshot.data!;
                                          final behaviorColor =
                                              AppStyles.getTypeColor(
                                                type.behaviour,
                                                isMyAccount:
                                                    type.isMyAccount == true,
                                              );
                                          return Text(
                                            "TOTAL: ₹${CurrencyFormatter.format(displayBalance)}",
                                            style: TextStyle(
                                              fontFamily: 'Outfit',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              color: behaviorColor,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: CategoryListView(
                            categories: items,
                            balances: balances,
                            settingsController: widget.settingsController,
                            onRefresh: _refreshData,
                            isPnlView: _isPnlView,
                            detailBalanceScope: _isPnlView
                                ? CategoryBalanceScope.month(
                                    widget.settingsController.pnlMonth,
                                  )
                                : CategoryBalanceScope.upToDate(
                                    widget.settingsController.balanceDate,
                                  ),
                            hideZeroBalance: true,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                          ),
                        ),
                      ],
                    );
                  }),
                  if (_isPnlView)
                    SliverToBoxAdapter(
                      child: FutureBuilder<double>(
                        future: () async {
                          double net = 0;
                          final behaviours = [
                            TypeBehaviour.creditor,
                            TypeBehaviour.debtor,
                          ];
                          for (var b in behaviours) {
                            final val = await controller.getBalanceByBehaviour(
                              b,
                              month: widget.settingsController.pnlMonth,
                            );
                            // In our logic:
                            // creditor (Income) is positive
                            // debtor (Expense) is positive
                            // So Net = Income - Expense
                            if (b == TypeBehaviour.creditor) net += val;
                            if (b == TypeBehaviour.debtor) net -= val;
                          }
                          return net;
                        }(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) return const SizedBox();
                          final net = snapshot.data!;
                          return Container(
                            margin: const EdgeInsets.only(
                              left: 16,
                              right: 16,
                              top: 24,
                              bottom: 8,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (net >= 0 ? AppColors.green : AppColors.red)
                                      .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                    (net >= 0 ? AppColors.green : AppColors.red)
                                        .withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "MONTH NET",
                                  style: TextStyle(
                                    fontFamily: 'Outfit',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                Text(
                                  "₹${CurrencyFormatter.format(net)}",
                                  style: TextStyle(
                                    fontFamily: 'Outfit',
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: net >= 0
                                        ? AppColors.green
                                        : AppColors.red,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 48)),
                ],
              );
            },
          ),
      floatingActionButton: _isPnlView
          ? FloatingActionButton(
              key: _fabKey,
              onPressed: () => _selectMonthPopup(),
              child: const Icon(Icons.calendar_month),
            )
          : FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CategoryForm()),
                );
                if (result != null) _refreshData();
              },
              child: const Icon(Icons.add),
            ),
    );
  }
}
