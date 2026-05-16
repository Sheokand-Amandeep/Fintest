import 'package:flutter/material.dart';
import 'package:fintracker/section_transactions/logic/transactions_controller.dart';
import 'package:fintracker/section_transactions/models/transactions_model.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';
import 'package:fintracker/section_settings/category/category_model.dart';
import 'package:fintracker/section_settings/category/category_form.dart';
import 'package:fintracker/shared/widgets/searchable_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fintracker/shared/utils/utils.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

class TransactionForm extends StatefulWidget {
  final TransactionModel? transaction;
  final int? initialFromCategoryId;
  final int? initialToCategoryId;
  final double? initialAmount;
  final String? initialDescription;
  final AuthController authController;

  const TransactionForm({
    super.key,
    this.transaction,
    this.initialFromCategoryId,
    this.initialToCategoryId,
    this.initialAmount,
    this.initialDescription,
    required this.authController,
  });

  static Future<bool?> show(
    BuildContext context, {
    required AuthController authController,
    TransactionModel? transaction,
    int? initialFromCategoryId,
    int? initialToCategoryId,
    double? initialAmount,
    String? initialDescription,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: TransactionForm(
          authController: authController,
          transaction: transaction,
          initialFromCategoryId: initialFromCategoryId,
          initialToCategoryId: initialToCategoryId,
          initialAmount: initialAmount,
          initialDescription: initialDescription,
        ),
      ),
    );
  }

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  final TransactionController transactionController = TransactionController();
  final CategoryController categoryController = CategoryController();
  final TextEditingController amountController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  final FocusNode amountFocus = FocusNode();
  final FocusNode fromFocus = FocusNode();
  final FocusNode toFocus = FocusNode();
  final FocusNode descFocus = FocusNode();

  double? _currentFromBalance;
  double? _currentToBalance;

  List<CategoryModel> toCategories = [];
  List<CategoryModel> fromCategories = [];

  int? selectedFromCategoryId;
  int? selectedToCategoryId;

  DateTime selectedDate = DateTime.now();
  bool isActive = true;
  bool isFromOnLeft = true;
  late final ValueNotifier<int> _uiRefresh;

  bool get isEditing => widget.transaction != null;

  bool get isFormValid {
    final amountText = amountController.text.replaceAll(',', '');
    final amount = double.tryParse(amountText) ?? 0.0;

    bool isValid =
        amount > 0.005 &&
        selectedFromCategoryId != null &&
        selectedToCategoryId != null &&
        selectedFromCategoryId != selectedToCategoryId;

    if (isValid) {
      CategoryModel? fromCat;
      try {
        fromCat = fromCategories.firstWhere(
          (c) => c.id == selectedFromCategoryId,
        );
      } catch (_) {}

      if (fromCat?.type?.isMyAccount == true && _currentFromBalance != null) {
        if (amount > _currentFromBalance! + 0.005) {
          isValid = false;
        }
      }
    }

    return isValid;
  }

  @override
  void initState() {
    super.initState();
    _initializeData();
    amountController.addListener(_onAmountChanged);
    _focusAmountField();
    _uiRefresh = ValueNotifier<int>(0);
  }

  void _focusAmountField() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FocusScope.of(context).requestFocus(amountFocus);
    });
  }

  void _onAmountChanged() {
    _updateBalances();
    _uiRefresh.value++;
  }

  Future<void> _updateBalances() async {
    // 1. Fetch From Balance
    if (selectedFromCategoryId == null) {
      if (mounted) {
        _currentFromBalance = null;
        _uiRefresh.value++;
      }
    } else {
      try {
        // Determine behaviour for selected category: prefer loaded list, fallback to DB
        CategoryModel? fromCat;
        try {
          fromCat = fromCategories.firstWhere(
            (c) => c.id == selectedFromCategoryId,
          );
        } catch (_) {
          fromCat = await categoryController.getCategoryById(
            selectedFromCategoryId!,
          );
        }

        double bal;
        final bhv = fromCat?.type?.behaviour;
        if (bhv == TypeBehaviour.creditor || bhv == TypeBehaviour.debtor) {
          // For creditor/debtor types show monthly balance up to selected date
          bal = await categoryController.getBalanceByMonthUpToDate(
            selectedFromCategoryId!,
            selectedDate,
          );
        } else {
          bal = await categoryController.getBalanceByDate(
            selectedFromCategoryId!,
            selectedDate,
          );
        }

        if (isEditing) {
          final t = widget.transaction!;
          // Only adjust when the original transaction falls within the same month
          // and on-or-before the selected date for month-up-to-date balances
          final sameMonth =
              t.date!.year == selectedDate.year &&
              t.date!.month == selectedDate.month;
          if (t.fromCategoryId == selectedFromCategoryId &&
              (bhv == TypeBehaviour.creditor || bhv == TypeBehaviour.debtor
                  ? sameMonth &&
                        (t.date!.isBefore(selectedDate) ||
                            DateUtils.isSameDay(t.date!, selectedDate))
                  : (t.date!.isBefore(selectedDate) ||
                        DateUtils.isSameDay(t.date!, selectedDate)))) {
            bal += t.amount!;
          }
        }
        if (mounted) {
          _currentFromBalance = bal;
          _uiRefresh.value++;
        }
      } catch (_) {
        if (mounted) {
          _currentFromBalance = null;
          _uiRefresh.value++;
        }
      }
    }

    // 2. Fetch To Balance
    if (selectedToCategoryId == null) {
      if (mounted) {
        _currentToBalance = null;
        _uiRefresh.value++;
      }
    } else {
      try {
        // Determine behaviour for selected To category
        CategoryModel? toCat;
        try {
          toCat = toCategories.firstWhere((c) => c.id == selectedToCategoryId);
        } catch (_) {
          toCat = await categoryController.getCategoryById(
            selectedToCategoryId!,
          );
        }

        double bal;
        final toBhv = toCat?.type?.behaviour;
        if (toBhv == TypeBehaviour.creditor || toBhv == TypeBehaviour.debtor) {
          bal = await categoryController.getBalanceByMonthUpToDate(
            selectedToCategoryId!,
            selectedDate,
          );
        } else {
          bal = await categoryController.getBalanceByDate(
            selectedToCategoryId!,
            selectedDate,
          );
        }

        if (isEditing) {
          final t = widget.transaction!;
          final sameMonth =
              t.date!.year == selectedDate.year &&
              t.date!.month == selectedDate.month;
          if (t.toCategoryId == selectedToCategoryId &&
              (toBhv == TypeBehaviour.creditor || toBhv == TypeBehaviour.debtor
                  ? sameMonth &&
                        (t.date!.isBefore(selectedDate) ||
                            DateUtils.isSameDay(t.date!, selectedDate))
                  : (t.date!.isBefore(selectedDate) ||
                        DateUtils.isSameDay(t.date!, selectedDate)))) {
            bal -= t.amount!;
          }
        }
        if (mounted) {
          _currentToBalance = bal;
          _uiRefresh.value++;
        }
      } catch (_) {
        if (mounted) {
          _currentToBalance = null;
          _uiRefresh.value++;
        }
      }
    }
  }

  void _initializeData() {
    selectedFromCategoryId = widget.initialFromCategoryId;
    selectedToCategoryId = widget.initialToCategoryId;

    loadFieldOrder();
    loadCategories();

    if (widget.initialAmount != null) {
      amountController.text = widget.initialAmount!.toString();
    }
    if (widget.initialDescription != null) {
      descriptionController.text = widget.initialDescription!;
    }

    if (isEditing) {
      final t = widget.transaction!;
      selectedDate = t.date ?? DateTime.now();
      amountController.text = (t.amount != null && t.amount! > 0)
          ? t.amount!.toString()
          : "";
      descriptionController.text = t.description ?? "";
      selectedFromCategoryId = t.fromCategoryId;
      selectedToCategoryId = t.toCategoryId;
      isActive = t.isActive ?? true;
      _updateBalances();
    }
  }

  Future<void> loadCategories() async {
    final fromList = await categoryController.getCategories(
      getActiveOnly: true,
      behaviours: [TypeBehaviour.general, TypeBehaviour.creditor],
    );
    final toList = await categoryController.getCategories(
      getActiveOnly: true,
      behaviours: [TypeBehaviour.general, TypeBehaviour.debtor],
    );

    fromCategories = fromList;
    toCategories = toList;
    _uiRefresh.value++;
  }

  Future<void> pickDate() async {
    final colorScheme = Theme.of(context).colorScheme;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: colorScheme.brightness == Brightness.light
                ? ColorScheme.light(primary: colorScheme.primary)
                : ColorScheme.dark(
                    primary: colorScheme.primary,
                    surface: colorScheme.surface,
                  ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != selectedDate) {
      selectedDate = picked;
      _uiRefresh.value++;
      _updateBalances();
      _jumpToNextEmptyField();
    }
  }

  Future<void> _showCategorySelector({required bool isTo}) async {
    final colorScheme = Theme.of(context).colorScheme;
    final otherSelectedId = isTo
        ? selectedFromCategoryId
        : selectedToCategoryId;

    final List<TypeBehaviour> allowedBehaviours = isTo
        ? [TypeBehaviour.general, TypeBehaviour.debtor]
        : [TypeBehaviour.general, TypeBehaviour.creditor];

    // Fetch smart suggestions based on the other side's selection
    final suggestions = await transactionController.getSuggestedCategories(
      baseCategoryId: otherSelectedId,
      suggestsTo: isTo,
      allowedBehaviours: allowedBehaviours,
    );
    final suggestionIds = suggestions.map((c) => c.id).toSet();

    final categories = isTo ? toCategories : fromCategories;
    List<CategoryModel> available = categories
        .where((c) => c.id != otherSelectedId)
        .toList();

    final amountText = amountController.text.replaceAll(',', '');
    final amount = double.tryParse(amountText) ?? 0.0;

    if (!isTo && amount > 0.005) {
      if (!mounted) return;
      // Show a temporary loading indicator if needed, but for now we'll just await
      List<CategoryModel> filtered = [];
      for (var cat in available) {
        if (cat.type?.isMyAccount == true) {
          double bal = await categoryController.getBalanceByDate(
            cat.id!,
            selectedDate,
          );
          if (isEditing &&
              widget.transaction!.fromCategoryId == cat.id &&
              (widget.transaction!.date!.isBefore(selectedDate) ||
                  DateUtils.isSameDay(
                    widget.transaction!.date!,
                    selectedDate,
                  ))) {
            bal += widget.transaction!.amount!;
          }
          if (bal >= amount - 0.005) {
            filtered.add(cat);
          }
        } else {
          filtered.add(cat);
        }
      }
      available = filtered;
    }

    // Reorder: Suggestions first, then others alphabetically
    final List<CategoryModel> sorted = [];

    // Add suggestions first
    for (var s in suggestions) {
      if (available.any((c) => c.id == s.id)) {
        sorted.add(available.firstWhere((c) => c.id == s.id));
      }
    }

    // Add remaining categories alphabetically
    final remaining = available
        .where((c) => !suggestionIds.contains(c.id))
        .toList();
    remaining.sort((a, b) => (a.name ?? "").compareTo(b.name ?? ""));
    sorted.addAll(remaining);

    if (!mounted) return;

    SearchableSelector.show<CategoryModel>(
      context: context,
      items: sorted,
      title: "Select ${isTo ? 'To' : 'From'}",
      itemTitle: (cat) => cat.name ?? "",
      itemSubtitle: (cat) {
        if (suggestionIds.contains(cat.id)) {
          return Text(
            "Suggested",
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: colorScheme.secondary,
            ),
          );
        }
        return null;
      },
      itemLeading: (cat) {
        final isSuggested = suggestionIds.contains(cat.id);
        return CircleAvatar(
          backgroundColor: isSuggested
              ? colorScheme.secondaryContainer
              : colorScheme.primary.withValues(alpha: 0.1),
          child: Icon(
            isSuggested ? Icons.auto_awesome : Icons.category_outlined,
            color: isSuggested ? colorScheme.secondary : colorScheme.primary,
            size: 20,
          ),
        );
      },
      isItemSelected: (cat) =>
          (isTo ? selectedToCategoryId : selectedFromCategoryId) == cat.id,
      onItemSelected: (cat) {
        if (isTo) {
          selectedToCategoryId = cat.id;
        } else {
          selectedFromCategoryId = cat.id;
        }
        _uiRefresh.value++;
        _updateBalances();
        _jumpToNextEmptyField();
      },
      addNewLabel: widget.authController.can(AppPermission.createCategory)
          ? "Add New Category"
          : null,
      onAddNew: widget.authController.can(AppPermission.createCategory)
          ? () async {
              final result = await Navigator.push<dynamic>(
                context,
                MaterialPageRoute(
                  builder: (context) => CategoryForm(
                    authController: widget.authController,
                  ),
                ),
              );

              if (result != null) {
                await loadCategories();
                if (result is CategoryModel) {
                  if (isTo) {
                    selectedToCategoryId = result.id;
                  } else {
                    selectedFromCategoryId = result.id;
                  }
                  _uiRefresh.value++;
                }
                if (!mounted) return;
                _jumpToNextEmptyField();
              }
            }
          : null,
    );
  }

  Future<void> loadFieldOrder() async {
    final prefs = await SharedPreferences.getInstance();
    isFromOnLeft = prefs.getBool("is_from_on_left") ?? true;
    _uiRefresh.value++;
  }

  Future<void> saveFieldOrder(bool fromOnLeft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("is_from_on_left", fromOnLeft);
  }

  void _swapFields() {
    isFromOnLeft = !isFromOnLeft;
    _uiRefresh.value++;
    saveFieldOrder(isFromOnLeft);
  }

  void _jumpToNextEmptyField() {
    if (amountController.text.isEmpty ||
        amountController.text == "0" ||
        amountController.text == "0.0") {
      FocusScope.of(context).requestFocus(amountFocus);
      return;
    }

    if (isFromOnLeft) {
      if (selectedFromCategoryId == null) {
        _showCategorySelector(isTo: false);
        return;
      }
      if (selectedToCategoryId == null) {
        _showCategorySelector(isTo: true);
        return;
      }
    } else {
      if (selectedToCategoryId == null) {
        _showCategorySelector(isTo: true);
        return;
      }
      if (selectedFromCategoryId == null) {
        _showCategorySelector(isTo: false);
        return;
      }
    }

    FocusScope.of(context).requestFocus(descFocus);
  }

  Future<void> saveTransaction() async {
    final colorScheme = Theme.of(context).colorScheme;
    final amountText = amountController.text.replaceAll(',', '');
    final error = transactionController.validateTransaction(
      amountStr: amountText,
      fromCategoryId: selectedFromCategoryId,
      toCategoryId: selectedToCategoryId,
    );

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    try {
      TransactionModel transaction = TransactionModel(
        id: isEditing ? widget.transaction!.id : null,
        date: selectedDate,
        amount: double.parse(amountText).abs(),
        description: descriptionController.text.trim(),
        fromCategoryId: selectedFromCategoryId,
        toCategoryId: selectedToCategoryId,
        isActive: isActive,
        createdAt: isEditing ? widget.transaction!.createdAt : DateTime.now(),
        updatedAt: isEditing ? DateTime.now() : null,
      );

      await transactionController.saveTransaction(
        isEditing: isEditing,
        transaction: transaction,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Error saving transaction")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<int>(
      valueListenable: _uiRefresh,
      builder: (context, _, _) {
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 24),
                _buildAmountAndDateRow(context),
                const SizedBox(height: 12),
                _buildCategorySelection(context),
                const SizedBox(height: 24),
                _buildDescriptionField(context),
                const SizedBox(height: 32),
                _buildSaveButton(context),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isEditing ? "Edit Transaction" : "New Transaction",
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
            ),
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close_rounded),
              style: IconButton.styleFrom(
                backgroundColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                foregroundColor: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAmountAndDateRow(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: amountController,
            focusNode: amountFocus,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _jumpToNextEmptyField(),
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
            ),
            textAlign: TextAlign.start,
            decoration: InputDecoration(
              hintText: "0.00",
              prefixText: "₹ ",
              prefixStyle: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintStyle: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: _buildSelectorCard(
            context,
            label: "Date",
            value: "${selectedDate.day} ${_getMonth(selectedDate.month)}",
            icon: Icons.calendar_today_rounded,
            onTap: pickDate,
            showChevron: false, // Hide chevron to save space
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySelection(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(
          alpha: isDark ? 0.15 : 0.4,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildCategoryItem(
              context,
              isTo: !isFromOnLeft,
              currentBalance: isFromOnLeft
                  ? _currentFromBalance
                  : _currentToBalance,
            ),
          ),
          GestureDetector(
            onTap: () {
              CategoryModel? fromCat;
              CategoryModel? toCat;
              try {
                fromCat = fromCategories.firstWhere(
                  (c) => c.id == selectedFromCategoryId,
                );
              } catch (_) {}
              try {
                toCat = toCategories.firstWhere(
                  (c) => c.id == selectedToCategoryId,
                );
              } catch (_) {}

              bool fromIsGeneral =
                  fromCat != null &&
                  fromCat.type?.behaviour != TypeBehaviour.creditor &&
                  fromCat.type?.behaviour != TypeBehaviour.debtor;
              bool toIsGeneral =
                  toCat != null &&
                  toCat.type?.behaviour != TypeBehaviour.creditor &&
                  toCat.type?.behaviour != TypeBehaviour.debtor;

              if (fromIsGeneral && toIsGeneral) {
                final temp = selectedFromCategoryId;
                selectedFromCategoryId = selectedToCategoryId;
                selectedToCategoryId = temp;
                _uiRefresh.value++;
                _updateBalances();
              } else {
                _swapFields();
              }
            },
            onDoubleTap: _swapFields,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Icon(
                Icons.swap_horiz_rounded,
                color: colorScheme.primary,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: _buildCategoryItem(
              context,
              isTo: isFromOnLeft,
              currentBalance: isFromOnLeft
                  ? _currentToBalance
                  : _currentFromBalance,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionField(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return TextField(
      controller: descriptionController,
      focusNode: descFocus,
      style: TextStyle(fontFamily: 'Outfit', color: colorScheme.onSurface),
      decoration: InputDecoration(
        labelText: "Description",
        hintText: "What was this for?",
        prefixIcon: Icon(
          Icons.notes_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        labelStyle: TextStyle(color: colorScheme.onSurfaceVariant),
        hintStyle: TextStyle(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      ),
      textInputAction: TextInputAction.done,
      onSubmitted: (_) {
        if (isFormValid) {
          saveTransaction();
        }
      },
    );
  }

  Widget _buildSaveButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isFormValid ? saveTransaction : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          disabledBackgroundColor: colorScheme.onSurface.withValues(
            alpha: 0.12,
          ),
          disabledForegroundColor: colorScheme.onSurface.withValues(
            alpha: 0.38,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
        child: Text(
          isEditing ? "Update Transaction" : "Save Transaction",
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.onPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectorCard(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    bool showChevron = true,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
                    ),
                  ),
                  Text(
                    value,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            if (showChevron)
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryItem(
    BuildContext context, {
    required bool isTo,
    double? currentBalance,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedId = isTo ? selectedToCategoryId : selectedFromCategoryId;
    final categories = isTo ? toCategories : fromCategories;
    final cat = categories.any((c) => c.id == selectedId)
        ? categories.firstWhere((c) => c.id == selectedId)
        : null;

    final amountText = amountController.text.replaceAll(',', '');
    final amount = double.tryParse(amountText) ?? 0.0;

    bool shouldShowRed = false;
    if (!isTo && cat?.type?.isMyAccount == true && currentBalance != null) {
      if (amount > currentBalance + 0.005) {
        shouldShowRed = true;
      }
    }

    return InkWell(
      onTap: () => _showCategorySelector(isTo: isTo),
      child: Column(
        children: [
          Text(
            isTo ? "To" : "From",
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            cat?.name ?? (isTo ? "Select To" : "Select From"),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: cat == null
                  ? colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                  : colorScheme.onSurface,
            ),
          ),
          if (cat != null &&
              widget.authController.can(AppPermission.viewCategoryBalanceDetail)) ...[
            const SizedBox(height: 4),
            Text(
              CurrencyFormatter.format(currentBalance ?? 0.0),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: shouldShowRed
                    ? colorScheme.error
                    : colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _getMonth(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  @override
  void dispose() {
    amountController.dispose();
    descriptionController.dispose();
    amountFocus.dispose();
    fromFocus.dispose();
    toFocus.dispose();
    descFocus.dispose();
    _uiRefresh.dispose();
    super.dispose();
  }
}

