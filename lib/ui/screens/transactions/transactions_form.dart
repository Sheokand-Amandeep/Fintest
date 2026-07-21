import 'package:flutter/material.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:fintracker/models/transactions_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/ui/screens/category/category_form.dart';
import 'package:fintracker/ui/widgets/common/searchable_selector.dart';
import 'package:fintracker/ui/widgets/transaction/selector_card.dart';
import 'package:fintracker/ui/widgets/transaction/category_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fintracker/ui/utils/transaction_utils.dart';
import 'package:fintracker/ui/widgets/transaction/calculator_keyboard.dart';

class TransactionForm extends StatefulWidget {
  final TransactionModel? transaction;
  final int? initialFromCategoryId;
  final int? initialToCategoryId;
  final double? initialAmount;
  final String? initialDescription;

  const TransactionForm({
    super.key,
    this.transaction,
    this.initialFromCategoryId,
    this.initialToCategoryId,
    this.initialAmount,
    this.initialDescription,
  });

  static Future<bool?> show(
    BuildContext context, {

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
  String? _amountExpression;
  late final ValueNotifier<int> _uiRefresh;

  bool get isEditing => widget.transaction != null;

  CategoryModel? _findCategory(int id) {
    for (final c in fromCategories) {
      if (c.id == id) return c;
    }
    for (final c in toCategories) {
      if (c.id == id) return c;
    }
    return null;
  }

  bool get isFormValid {
    final amountText = amountController.text.replaceAll(',', '');
    final parsedDouble =
        double.tryParse(amountText) ?? evaluateMathExpression(amountText);
    final amount = parsedDouble ?? 0.0;

    bool isValid =
        amount > 0.005 &&
        selectedFromCategoryId != null &&
        selectedToCategoryId != null &&
        selectedFromCategoryId != selectedToCategoryId;

    if (isValid) {
      final fromCat = _findCategory(selectedFromCategoryId!);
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
    amountFocus.addListener(_onAmountFocusChanged);
    _focusAmountField();
    _uiRefresh = ValueNotifier<int>(0);
  }

  void _onAmountFocusChanged() {
    _uiRefresh.value++;
    if (amountFocus.hasFocus) {
      if (_amountExpression != null && _amountExpression!.isNotEmpty) {
        amountController.text = _amountExpression!;
      }
    } else {
      final currentText = amountController.text.trim();
      if (currentText.isEmpty) {
        _amountExpression = null;
      } else {
        _amountExpression = currentText;
        final evaluated = evaluateMathExpression(currentText);
        if (evaluated != null) {
          if (evaluated == evaluated.toInt()) {
            amountController.text = evaluated.toInt().toString();
          } else {
            amountController.text = evaluated.toString();
          }
        }
      }
    }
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

  Future<double?> _calculateBalance(int? categoryId, bool isFrom) async {
    if (categoryId == null) return null;
    try {
      final cat =
          _findCategory(categoryId) ??
          await categoryController.getCategoryById(categoryId);

      double bal;
      final bhv = cat?.type?.behaviour;
      if (bhv == TypeBehaviour.creditor || bhv == TypeBehaviour.debtor) {
        bal = await categoryController.getBalanceByMonthUpToDate(
          categoryId,
          selectedDate,
        );
      } else {
        bal = await categoryController.getBalanceByDate(
          categoryId,
          selectedDate,
        );
      }

      if (isEditing) {
        final t = widget.transaction!;
        final sameMonth =
            t.date!.year == selectedDate.year &&
            t.date!.month == selectedDate.month;

        final matchesCategory = isFrom
            ? t.fromCategoryId == categoryId
            : t.toCategoryId == categoryId;

        if (matchesCategory) {
          final isSpecialBhv =
              bhv == TypeBehaviour.creditor || bhv == TypeBehaviour.debtor;
          final matchesDate = isSpecialBhv
              ? sameMonth &&
                    (t.date!.isBefore(selectedDate) ||
                        DateUtils.isSameDay(t.date!, selectedDate))
              : (t.date!.isBefore(selectedDate) ||
                    DateUtils.isSameDay(t.date!, selectedDate));

          if (matchesDate) {
            if (isFrom) {
              bal += t.amount!;
            } else {
              bal -= t.amount!;
            }
          }
        }
      }
      return bal;
    } catch (_) {
      return null;
    }
  }

  Future<void> _updateBalances() async {
    final results = await Future.wait([
      _calculateBalance(selectedFromCategoryId, true),
      _calculateBalance(selectedToCategoryId, false),
    ]);

    if (mounted) {
      _currentFromBalance = results[0];
      _currentToBalance = results[1];
      _uiRefresh.value++;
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
    final results = await Future.wait([
      categoryController.getCategories(
        getActiveOnly: true,
        behaviours: [TypeBehaviour.general, TypeBehaviour.creditor],
      ),
      categoryController.getCategories(
        getActiveOnly: true,
        behaviours: [TypeBehaviour.general, TypeBehaviour.debtor],
      ),
    ]);

    fromCategories = results[0];
    toCategories = results[1];
    _uiRefresh.value++;
  }

  Future<void> pickDate() async {
    final colorScheme = Theme.of(context).colorScheme;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2050),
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

      final accountCategoryIds = available
          .where((cat) => cat.type?.isMyAccount == true && cat.id != null)
          .map((cat) => cat.id!)
          .toList();
      final balances = await categoryController.getBalancesForCategories(
        accountCategoryIds,
        date: selectedDate,
      );

      available = available.where((cat) {
        if (cat.type?.isMyAccount == true) {
          double bal = balances[cat.id] ?? 0.0;
          if (isEditing &&
              widget.transaction!.fromCategoryId == cat.id &&
              (widget.transaction!.date!.isBefore(selectedDate) ||
                  DateUtils.isSameDay(
                    widget.transaction!.date!,
                    selectedDate,
                  ))) {
            bal += widget.transaction!.amount!;
          }
          return bal >= amount - 0.005;
        }
        return true;
      }).toList();
    }

    // Reorder: Suggestions first, then others alphabetically
    final List<CategoryModel> sorted = [];
    final availableById = {
      for (final category in available)
        if (category.id != null) category.id: category,
    };

    // Add suggestions first
    for (var s in suggestions) {
      final category = availableById[s.id];
      if (category != null) {
        sorted.add(category);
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
        _updateBalances();
        _jumpToNextEmptyField();
      },
      addNewLabel: "Add New Category",
      onAddNew: () async {
        final result = await Navigator.push<dynamic>(
          context,
          MaterialPageRoute(builder: (context) => CategoryForm()),
        );

        if (result != null) {
          await loadCategories();
          if (result is CategoryModel) {
            if (isTo) {
              selectedToCategoryId = result.id;
            } else {
              selectedFromCategoryId = result.id;
            }
          }
          await _updateBalances();
          if (!mounted) return;
          _jumpToNextEmptyField();
        }
      },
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
    final evaluated =
        double.tryParse(amountText) ?? evaluateMathExpression(amountText);
    final amountStr = evaluated != null ? evaluated.toString() : amountText;

    try {
      await transactionController.prepareAndSave(
        isEditing: isEditing,
        oldTransaction: widget.transaction,
        amountStr: amountStr,
        description: descriptionController.text,
        fromCategoryId: selectedFromCategoryId,
        toCategoryId: selectedToCategoryId,
        date: selectedDate,
        isActive: isActive,
      );
      _amountExpression = null;

      if (!mounted) return;
      Navigator.pop(context, true);
    } on FormatException catch (e) {
      // Validation failure — show the controller's message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      // Unexpected DB or system error
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 24, top: 20, right: 24),
                child: _buildHeader(context),
              ),
              const SizedBox(height: 24),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildAmountAndDateRow(context),
                      const SizedBox(height: 12),
                      _buildCategorySelection(context),
                      const SizedBox(height: 24),
                      _buildDescriptionField(context),
                      const SizedBox(height: 32),
                      _buildSaveButton(context),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
              if (amountFocus.hasFocus) ...[
                CalculatorKeyboard(
                  onKeyPressed: (key) {
                    final text = amountController.text;
                    final selection = amountController.selection;

                    int start = selection.start;
                    int end = selection.end;
                    if (start < 0) {
                      start = text.length;
                      end = text.length;
                    }

                    final newText = text.replaceRange(start, end, key);
                    amountController.text = newText;

                    amountController.selection = TextSelection.collapsed(
                      offset: start + key.length,
                    );
                  },
                  onClear: () {
                    amountController.clear();
                  },
                  onBackspace: () {
                    final text = amountController.text;
                    final selection = amountController.selection;
                    if (text.isEmpty) return;

                    int start = selection.start;
                    int end = selection.end;
                    if (start < 0) {
                      start = text.length;
                      end = text.length;
                    }

                    if (start == end) {
                      if (start > 0) {
                        final newText = text.replaceRange(start - 1, start, '');
                        amountController.text = newText;
                        amountController.selection = TextSelection.collapsed(
                          offset: start - 1,
                        );
                      }
                    } else {
                      final newText = text.replaceRange(start, end, '');
                      amountController.text = newText;
                      amountController.selection = TextSelection.collapsed(
                        offset: start,
                      );
                    }
                  },
                  onDone: () {
                    amountFocus.unfocus();
                    _jumpToNextEmptyField();
                    // FocusScope.of(context).requestFocus(fromFocus);
                  },
                ),
              ],
            ],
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
            keyboardType: TextInputType.none,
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
          child: SelectorCard(
            label: "Date",
            value: "${selectedDate.day} ${_getMonth(selectedDate.month)}",
            icon: Icons.calendar_today_rounded,
            onTap: pickDate,
            showChevron: false,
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
        borderRadius: BorderRadius.circular(16),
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
              final fromCat = selectedFromCategoryId != null
                  ? _findCategory(selectedFromCategoryId!)
                  : null;
              final toCat = selectedToCategoryId != null
                  ? _findCategory(selectedToCategoryId!)
                  : null;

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

  Widget _buildCategoryItem(
    BuildContext context, {
    required bool isTo,
    double? currentBalance,
  }) {
    final selectedId = isTo ? selectedToCategoryId : selectedFromCategoryId;
    final cat = selectedId != null ? _findCategory(selectedId) : null;

    final amountText = amountController.text.replaceAll(',', '');
    final amount =
        double.tryParse(amountText) ??
        evaluateMathExpression(amountText) ??
        0.0;

    return CategoryItem(
      category: cat,
      isTo: isTo,
      currentBalance: currentBalance,
      amount: amount,
      onTap: () => _showCategorySelector(isTo: isTo),
    );
  }

  String _getMonth(int month) {
    return TransactionUtils.getMonthName(month);
  }

  @override
  void dispose() {
    amountFocus.removeListener(_onAmountFocusChanged);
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

double? evaluateMathExpression(String input) {
  final clean = input.replaceAll(' ', '').replaceAll(',', '');
  if (clean.isEmpty) return null;

  int pos = 0;

  late final double Function() parseExpression;
  late final double Function() parseTerm;
  late final double Function() parseFactor;

  parseExpression = () {
    double result = parseTerm();
    while (pos < clean.length) {
      final op = clean[pos];
      if (op == '+' || op == '-') {
        pos++;
        final nextTerm = parseTerm();
        if (op == '+') {
          result += nextTerm;
        } else {
          result -= nextTerm;
        }
      } else {
        break;
      }
    }
    return result;
  };

  parseTerm = () {
    double result = parseFactor();
    while (pos < clean.length) {
      final op = clean[pos];
      if (op == '*' || op == '/') {
        pos++;
        final nextFactor = parseFactor();
        if (op == '*') {
          result *= nextFactor;
        } else {
          if (nextFactor == 0) throw Exception("Division by zero");
          result /= nextFactor;
        }
      } else {
        break;
      }
    }
    return result;
  };

  parseFactor = () {
    double val;
    if (pos < clean.length && clean[pos] == '(') {
      pos++; // consume '('
      val = parseExpression();
      if (pos < clean.length && clean[pos] == ')') {
        pos++; // consume ')'
      }
    } else {
      final start = pos;
      if (pos < clean.length && (clean[pos] == '-' || clean[pos] == '+')) {
        pos++;
      }
      while (pos < clean.length &&
          ((clean[pos].codeUnitAt(0) >= 48 && clean[pos].codeUnitAt(0) <= 57) ||
              clean[pos] == '.')) {
        pos++;
      }
      if (start == pos) {
        throw Exception("Expected number");
      }
      final numStr = clean.substring(start, pos);
      final parsed = double.tryParse(numStr);
      if (parsed == null) throw Exception("Invalid number: $numStr");
      val = parsed;
    }

    while (pos < clean.length && clean[pos] == '%') {
      pos++;
      val = val / 100.0;
    }
    return val;
  };

  try {
    final result = parseExpression();
    if (pos < clean.length) {
      throw Exception("Unexpected characters");
    }
    return result;
  } catch (_) {
    return null;
  }
}
