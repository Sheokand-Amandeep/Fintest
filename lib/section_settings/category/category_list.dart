import 'package:flutter/material.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/category/category_form.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/shared/settings/settings_controller.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_settings/category/category_list_view.dart';
import 'package:fintracker/section_settings/category/category_balance_scope.dart';
import 'package:fintracker/section_settings/type/type_controller.dart';
import 'package:fintracker/section_settings/type/type_form.dart';
import 'package:fintracker/section_settings/type/type_detail.dart';
import 'package:fintracker/shared/mixins/multi_select_mixin.dart';

class CategoryList extends StatefulWidget {
  final SettingsController settingsController;
  final AuthController authController;
  final List<TypeBehaviour>? allowedBehaviours;
  const CategoryList({
    super.key,
    required this.settingsController,
    required this.authController,
    this.allowedBehaviours,
  });

  @override
  State<CategoryList> createState() => _CategoryListState();
}

class _TypeHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;

  const _TypeHeaderDelegate({required this.child});

  static const double _height = 36;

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

class _CategoryListState extends State<CategoryList> with MultiSelectMixin<CategoryModel> {
  CategoryController controller = CategoryController();
  late final TypeController typeController;
  final GlobalKey _fabKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  late final ValueNotifier<
    Future<({List<CategoryModel> categories, Map<int, double> balances})>
  >
  _dataFutureNotifier;
  late final ValueNotifier<Future<double>?> _netFutureNotifier;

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
                try {
                  await typeController.deleteType(type.id!);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  _refreshData();
                } catch (e) {
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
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

  Future<void> _toggleTypeActive(TypeModel type) async {
    try {
      type.isActive = !(type.isActive ?? true);
      await typeController.updateType(type);
      _refreshData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  bool get _isPnlView =>
      widget.allowedBehaviours?.contains(TypeBehaviour.debtor) == true &&
      widget.allowedBehaviours?.contains(TypeBehaviour.creditor) == true;

  @override
  void initState() {
    super.initState();
    typeController = TypeController(widget.authController);
    initMultiSelect();
    _dataFutureNotifier = ValueNotifier(_fetchAndFilterData());
    _netFutureNotifier = ValueNotifier(_isPnlView ? _fetchNet() : null);
    widget.settingsController.addListener(_onSettingsChanged);
  }

  bool _canDeleteSelection = false;

  void _onSelectionChanged(int id) async {
    setState(() {
      toggleSelection(id);
    });
    
    // Update delete button visibility
    bool anyDeletable = false;
    final hasCascade = widget.authController.can(AppPermission.dbCategoryDeleteWithTransactions);
    
    for (var sid in selectedIds) {
      final canDelete = await controller.canDeleteCategory(sid);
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

  void _showBulkDeleteDialog(List<int> ids) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Categories"),
        content: Text("Are you sure you want to delete ${ids.length} selected categories?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              int deleted = 0;
              int failed = 0;
              final hasCascade = widget.authController
                  .can(AppPermission.dbCategoryDeleteWithTransactions);

              for (var id in ids) {
                final canDelete = await controller.canDeleteCategory(id);
                if (canDelete) {
                  await controller.deleteCategory(id);
                  deleted++;
                } else if (hasCascade) {
                  await controller.deleteCategoryWithTransactions(id);
                  deleted++;
                } else {
                  failed++;
                }
              }

              if (!context.mounted) return;
              Navigator.pop(context);
              clearSelection();
              _refreshData();

              if (failed > 0) {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text("Bulk Delete Result"),
                    content: Text(
                      "Successfully deleted $deleted categories.\nFailed to delete $failed categories because they have transactions and you don't have cascade delete permission.",
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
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
      ),
    );
  }

  void _showBulkToggleActiveDialog(List<int> ids, bool targetState) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(targetState ? "Show Categories" : "Hide Categories"),
        content: Text("Are you sure you want to ${targetState ? 'show' : 'hide'} ${ids.length} categories?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await controller.toggleActive(ids, targetState);
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              clearSelection();
              _refreshData();
            },
            child: Text(targetState ? "Show" : "Hide"),
          ),
        ],
      ),
    );
  }

  void _loadData() {
    _dataFutureNotifier.value = _fetchAndFilterData();
    _netFutureNotifier.value = _isPnlView ? _fetchNet() : null;
  }

  Future<double> _fetchNet() async {
    double net = 0;
    final behaviours = [TypeBehaviour.creditor, TypeBehaviour.debtor];
    for (var b in behaviours) {
      final val = await controller.getBalanceByBehaviour(
        b,
        month: widget.settingsController.pnlMonth,
      );
      if (b == TypeBehaviour.creditor) net += val;
      if (b == TypeBehaviour.debtor) net -= val;
    }
    return net;
  }

  Future<({List<CategoryModel> categories, Map<int, double> balances})>
  _fetchAndFilterData() async {
    final cats = await controller.getCategories(
      getActiveOnly: !widget.settingsController.showHiddenItems,
      behaviours: widget.allowedBehaviours,
    );

    final catIds = cats.map((c) => c.id).whereType<int>().toList();
    final balances = await controller.getBalancesForCategories(
      catIds,
      date: _isPnlView ? null : widget.settingsController.balanceDate,
      month: _isPnlView ? widget.settingsController.pnlMonth : null,
    );

    List<CategoryModel> filtered = cats.where((cat) {
      if (cat.id == null) return false;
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
    _scrollController.dispose();
    _dataFutureNotifier.dispose();
    _netFutureNotifier.dispose();
    super.dispose();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    _loadData();
  }

  Future<void> _refreshData() async {
    _loadData();
  }

  double _totalVisibleBalance(
    List<CategoryModel> categories,
    Map<int, double> balances,
  ) {
    return categories.fold<double>(
      0.0,
      (total, category) => total + (balances[category.id] ?? 0.0),
    );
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
      appBar: isSelectionActive
          ? AppBar(
              title: Text("${selectedIds.length} selected"),
              actions: [
                if (widget.authController.can(AppPermission.dbCategoryToggleActive)) ...[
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
                if (widget.authController.can(AppPermission.dbCategoryDelete) && _canDeleteSelection)
                  IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => _showBulkDeleteDialog(
                      selectedIds.cast<int>().toList(),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    clearSelection();
                    _canDeleteSelection = false;
                  }),
                ),
              ],
            )
          : null,
      body:
          ValueListenableBuilder<
            Future<
              ({List<CategoryModel> categories, Map<int, double> balances})
            >
          >(
            valueListenable: _dataFutureNotifier,
            builder: (context, future, _) {
              return FutureBuilder<
                ({List<CategoryModel> categories, Map<int, double> balances})
              >(
                future: future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return Center(child: Text("Error: ${snapshot.error}"));
                  }
                  if (!snapshot.hasData ||
                      (snapshot.data!.categories.isEmpty)) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 64,
                            color: Colors.grey[300],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _isPnlView
                                ? "No transactions found for this month"
                                : "No active categories with balance found",
                            style: TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 16,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (!_isPnlView) ...[
                            const SizedBox(height: 8),
                            Text(
                              "Add transactions or check your hidden items",
                              style: TextStyle(
                                fontFamily: 'Outfit',
                                fontSize: 14,
                                color: Colors.grey[400],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }
                  final categories = snapshot.data!.categories;
                  final balances = snapshot.data!.balances;
                  final grouped = controller.groupCategories(
                    categories,
                    isPnlView: _isPnlView,
                  );

                  return ListView(
                    controller: _scrollController,
                    primary: false,
                    padding: EdgeInsets.zero,
                    children: [
                      if (grouped.isEmpty)
                        CategoryListView(
                          categories: categories,
                          balances: balances,
                          settingsController: widget.settingsController,
                          authController: widget.authController,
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
                        )
                      else
                        ...grouped.entries.expand((entry) {
                          final type = entry.key;
                          final items = entry.value;
                          final visibleTotal = _totalVisibleBalance(
                            items,
                            balances,
                          );

                          final canEditType = widget.authController.can(
                            AppPermission.dbTypeUpdate,
                          );
                          final canToggleType = widget.authController.can(
                            AppPermission.dbTypeToggleActive,
                          );

                          return [
                            SizedBox(
                              height: _TypeHeaderDelegate._height,
                              child: Dismissible(
                                key: ValueKey('type_header_${type.id}'),
                                direction: (canEditType && canToggleType)
                                    ? DismissDirection.horizontal
                                    : canEditType
                                    ? DismissDirection.startToEnd
                                    : canToggleType
                                    ? DismissDirection.endToStart
                                    : DismissDirection.none,
                                background: Container(
                                  margin: const EdgeInsets.only(
                                    top: 4,
                                    bottom: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.green.withValues(
                                      alpha: 0.1,
                                    ),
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
                                  if (direction ==
                                      DismissDirection.startToEnd) {
                                    final result = await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => TypeForm(
                                          type: type,
                                          authController: widget.authController,
                                        ),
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
                                    if (!widget.authController.can(
                                      AppPermission.pageTypeDetail,
                                    )) {
                                      return;
                                    }
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => TypeDetail(
                                          type: type,
                                          settingsController:
                                              widget.settingsController,
                                          authController: widget.authController,
                                        ),
                                      ),
                                    );
                                    _refreshData();
                                  },
                                  onLongPress:
                                      widget.authController.can(
                                        AppPermission.dbTypeDelete,
                                      )
                                      ? () => _showTypeDeleteDialog(type)
                                      : null,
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
                                            isMyAccount:
                                                type.isMyAccount == true,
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
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelLarge
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 1.5,
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSurface
                                                        .withValues(alpha: 0.6),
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
                                        if (widget.authController.can(
                                          AppPermission.getTypeList,
                                        ))
                                          Builder(
                                            builder: (context) {
                                              final behaviorColor =
                                                  AppStyles.getTypeColor(
                                                    type.behaviour,
                                                    isMyAccount:
                                                        type.isMyAccount ==
                                                        true,
                                                  );
                                              return Text(
                                                "TOTAL: ${CurrencyFormatter.format(visibleTotal)}",
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelLarge
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w900,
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
                             CategoryListView(
                                categories: items,
                                balances: balances,
                                settingsController: widget.settingsController,
                                authController: widget.authController,
                                onRefresh: _refreshData,
                                isPnlView: _isPnlView,
                                selectedIds: selectedIds.cast<int>().toSet(),
                                onSelectionChanged: _onSelectionChanged,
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
                          ];
                        }),
                      if (_isPnlView)
                        ValueListenableBuilder<Future<double>?>(
                          valueListenable: _netFutureNotifier,
                          builder: (context, netFuture, _) {
                            if (netFuture == null) return const SizedBox();
                            return FutureBuilder<double>(
                              future: netFuture,
                              builder: (context, snapshot) {
                                if (snapshot.connectionState ==
                                    ConnectionState.waiting) {
                                  return const SizedBox();
                                }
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
                                        (net >= 0
                                                ? AppColors.green
                                                : AppColors.red)
                                            .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color:
                                          (net >= 0
                                                  ? AppColors.green
                                                  : AppColors.red)
                                              .withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        "MONTH NET",
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.5),
                                            ),
                                      ),
                                      Text(
                                        CurrencyFormatter.format(net),
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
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
                            );
                          },
                        ),
                      const SizedBox(height: 48),
                    ],
                  );
                },
              );
            },
          ),
      floatingActionButton: _isPnlView
          ? FloatingActionButton(
              key: _fabKey,
              onPressed: () => _selectMonthPopup(),
              child: const Icon(Icons.calendar_month),
            )
          : widget.authController.can(AppPermission.dbCategoryInsert)
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        CategoryForm(authController: widget.authController),
                  ),
                );
                if (result != null) _refreshData();
              },
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

