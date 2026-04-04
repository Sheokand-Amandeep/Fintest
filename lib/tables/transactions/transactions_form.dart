import 'package:flutter/material.dart';
import 'transactions_controller.dart';
import 'transactions_model.dart';
import '../type/type_model.dart';
import '../category/category_controller.dart';
import '../category/category_model.dart';
import '../category/category_form.dart';
import '../../core/widgets/searchable_selector.dart';
import '../../screens/upi_scanner_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils.dart';

class TransactionForm extends StatefulWidget {
  final TransactionModel? transaction;
  final int? initialFromCategoryId;
  final int? initialToCategoryId;

  const TransactionForm({
    super.key,
    this.transaction,
    this.initialFromCategoryId,
    this.initialToCategoryId,
  });

  static Future<bool?> show(
    BuildContext context, {
    TransactionModel? transaction,
    int? initialFromCategoryId,
    int? initialToCategoryId,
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

  bool get isEditing => widget.transaction != null;

  bool get isFormValid {
    final amountText = amountController.text.replaceAll(',', '');
    final amount = double.tryParse(amountText) ?? 0.0;
    
    bool isValid = amount > 0.005 &&
        selectedFromCategoryId != null &&
        selectedToCategoryId != null &&
        selectedFromCategoryId != selectedToCategoryId;

    if (isValid) {
      CategoryModel? fromCat;
      try {
        fromCat = fromCategories.firstWhere((c) => c.id == selectedFromCategoryId);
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
  }

  void _onAmountChanged() {
    _updateBalances();
    setState(() {});
  }

  Future<void> _updateBalances() async {
    // 1. Fetch From Balance
    if (selectedFromCategoryId == null) {
      if (mounted) setState(() => _currentFromBalance = null);
    } else {
      try {
        double bal = await categoryController.getBalanceByDate(
          selectedFromCategoryId!,
          selectedDate,
        );

        if (isEditing) {
          final t = widget.transaction!;
          if (t.fromCategoryId == selectedFromCategoryId &&
              (t.date!.isBefore(selectedDate) ||
                  DateUtils.isSameDay(t.date!, selectedDate))) {
            bal += t.amount!;
          }
        }
        if (mounted) setState(() => _currentFromBalance = bal);
      } catch (_) {
        if (mounted) setState(() => _currentFromBalance = null);
      }
    }

    // 2. Fetch To Balance
    if (selectedToCategoryId == null) {
      if (mounted) setState(() => _currentToBalance = null);
    } else {
      try {
        double bal = await categoryController.getBalanceByDate(
          selectedToCategoryId!,
          selectedDate,
        );

        if (isEditing) {
          final t = widget.transaction!;
          if (t.toCategoryId == selectedToCategoryId &&
              (t.date!.isBefore(selectedDate) ||
                  DateUtils.isSameDay(t.date!, selectedDate))) {
            bal -= t.amount!;
          }
        }
        if (mounted) setState(() => _currentToBalance = bal);
      } catch (_) {
        if (mounted) setState(() => _currentToBalance = null);
      }
    }
  }

  void _initializeData() {
    selectedFromCategoryId = widget.initialFromCategoryId;
    selectedToCategoryId = widget.initialToCategoryId;

    loadFieldOrder();
    loadCategories();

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

    setState(() {
      fromCategories = fromList;
      toCategories = toList;
    });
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
      setState(() => selectedDate = picked);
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
    List<CategoryModel> available = categories.where((c) => c.id != otherSelectedId).toList();

    final amountText = amountController.text.replaceAll(',', '');
    final amount = double.tryParse(amountText) ?? 0.0;

    if (!isTo && amount > 0.005) {
      if (!mounted) return;
      // Show a temporary loading indicator if needed, but for now we'll just await
      List<CategoryModel> filtered = [];
      for (var cat in available) {
        if (cat.type?.isMyAccount == true) {
          double bal = await categoryController.getBalanceByDate(cat.id!, selectedDate);
          if (isEditing && widget.transaction!.fromCategoryId == cat.id && 
              (widget.transaction!.date!.isBefore(selectedDate) || DateUtils.isSameDay(widget.transaction!.date!, selectedDate))) {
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
        setState(() {
          if (isTo) {
            selectedToCategoryId = cat.id;
          } else {
            selectedFromCategoryId = cat.id;
          }
        });
        _updateBalances();
        _jumpToNextEmptyField();
      },
      addNewLabel: "Add New Category",
      onAddNew: () async {
        final result = await Navigator.push<dynamic>(
          context,
          MaterialPageRoute(builder: (context) => const CategoryForm()),
        );

        if (result != null) {
          await loadCategories();
          if (result is CategoryModel) {
            setState(() {
              if (isTo) {
                selectedToCategoryId = result.id;
              } else {
                selectedFromCategoryId = result.id;
              }
            });
          }
          if (!mounted) return;
          _jumpToNextEmptyField();
        }
      },
    );
  }

  Future<void> loadFieldOrder() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isFromOnLeft = prefs.getBool("is_from_on_left") ?? true;
    });
  }

  Future<void> saveFieldOrder(bool fromOnLeft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("is_from_on_left", fromOnLeft);
  }

  void _swapFields() {
    setState(() => isFromOnLeft = !isFromOnLeft);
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

  String? _extractUpiId(String qrData) {
    if (qrData.toLowerCase().startsWith('upi://')) {
      final uri = Uri.tryParse(qrData);
      if (uri != null && uri.queryParameters.containsKey('pa')) {
        return uri.queryParameters['pa'];
      }
      final paMatch = RegExp(r'[?&]pa=([^&]+)').firstMatch(qrData);
      if (paMatch != null) {
        return paMatch.group(1);
      }
    }
    if (qrData.contains('@')) {
      final parts = qrData.split(RegExp(r'\s+'));
      for (var part in parts) {
        if (part.contains('@')) return part;
      }
    }
    return null;
  }

  Future<void> _handleExtraAction() async {
    if (!isFormValid) return;

    final amountText = amountController.text.replaceAll(',', '');
    final description = descriptionController.text.trim();

    CategoryModel? toCategory;
    try {
      toCategory = toCategories.firstWhere((c) => c.id == selectedToCategoryId);
    } catch (_) {}
    if (toCategory == null) return;

    final bool isGeneral = toCategory.type?.behaviour == TypeBehaviour.general;
    final bool isDebtor = toCategory.type?.behaviour == TypeBehaviour.debtor;
    final String categoryName = toCategory.name ?? 'Payment';

    if (isGeneral) {
      final bool hasUpi =
          toCategory.upiId != null && toCategory.upiId!.isNotEmpty;

      if (hasUpi) {
        // ── General + stored UPI ID: save → launch ──
        // await transactionController.saveUpiTransaction(
        //   isEditing: isEditing,
        //   oldTransaction: widget.transaction,
        //   amountStr: amountText,
        //   description: description,
        //   fromCategoryId: selectedFromCategoryId!,
        //   toCategory: toCategory,
        //   date: selectedDate,
        //   isActive: isActive,
        // );
        // if (!mounted) return;
        // Navigator.pop(context, true);
        await transactionController.launchUpiUrl(
          upiId: toCategory.upiId!,
          amountStr: amountText,
          description: description,
          categoryName: categoryName,
        );
      } else {
        // ── General + no UPI ID: scan → save ID to category → save → launch ──
        final result = await Navigator.push<String>(
          context,
          MaterialPageRoute(builder: (context) => const UpiScannerScreen()),
        );
        if (!mounted) return;
        if (result == null || result.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Invalid QR CODE !!!")),
          ); //Payment cancelled
          return;
        }
        final scannedId = _extractUpiId(result) ?? result;

        await transactionController.saveUpiTransaction(
          isEditing: isEditing,
          oldTransaction: widget.transaction,
          amountStr: amountText,
          description: description,
          fromCategoryId: selectedFromCategoryId!,
          toCategory: toCategory,
          date: selectedDate,
          isActive: isActive,
          upiIdToSave: scannedId,
        );
        if (!mounted) return;
        Navigator.pop(context, true);
        await transactionController.launchUpiUrl(
          upiId: scannedId,
          amountStr: amountText,
          description: description,
          categoryName: categoryName,
        );
      }
    } else if (isDebtor) {
      // // ── Debtor: save first → scan → launch (don't store UPI ID) ──
      // await transactionController.saveUpiTransaction(
      //   isEditing: isEditing,
      //   oldTransaction: widget.transaction,
      //   amountStr: amountText,
      //   description: description,
      //   fromCategoryId: selectedFromCategoryId!,
      //   toCategory: toCategory,
      //   date: selectedDate,
      //   isActive: isActive,
      // );
      // if (!mounted) return;
      // Navigator.pop(context, true);

      final result = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (context) => const UpiScannerScreen()),
      );
      if (result == null || result.isEmpty) return;
      final scannedId = _extractUpiId(result) ?? result;

      await transactionController.launchUpiUrl(
        upiId: scannedId,
        amountStr: amountText,
        description: description,
        categoryName: categoryName,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("UPI payment not supported for this category type."),
        ),
      );
    }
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                  style: IconButton.styleFrom(
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Amount & Date in a Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: amountController,
                    focusNode: amountFocus,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _jumpToNextEmptyField(),
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                    textAlign: TextAlign.start,
                    decoration: InputDecoration(
                      hintText: "0.00",
                      prefixText: "₹ ",
                      prefixStyle: TextStyle(
                        color: colorScheme.primary,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintStyle: TextStyle(
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.3,
                        ),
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
                    value:
                        "${selectedDate.day} ${_getMonth(selectedDate.month)}",
                    icon: Icons.calendar_today_rounded,
                    onTap: pickDate,
                    showChevron: false, // Hide chevron to save space
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // From & To Selection
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(
                  alpha: isDark ? 0.15 : 0.4,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildCategoryItem(
                      context,
                      isTo: !isFromOnLeft,
                      currentBalance: isFromOnLeft ? _currentFromBalance : _currentToBalance,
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
                        setState(() {
                          selectedFromCategoryId = selectedToCategoryId;
                          selectedToCategoryId = temp;
                        });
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
                      currentBalance: isFromOnLeft ? _currentToBalance : _currentFromBalance,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Description
            TextField(
              controller: descriptionController,
              focusNode: descFocus,
              style: TextStyle(
                fontFamily: 'Outfit',
                color: colorScheme.onSurface,
              ),
              decoration: InputDecoration(
                labelText: "Description",
                hintText: "What was this for?",
                prefixIcon: Icon(
                  Icons.notes_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.3,
                ),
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
            ),
            const SizedBox(height: 32),

            // Save Button & Extra Action Button
            Builder(
              builder: (context) {
                CategoryModel? fromCat;
                try {
                  fromCat = fromCategories.firstWhere(
                    (c) => c.id == selectedFromCategoryId,
                  );
                } catch (_) {}
                final bool showQrButton = fromCat?.type?.isMyAccount == true;

                return Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: ElevatedButton(
                          onPressed: isFormValid ? saveTransaction : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colorScheme.primary,
                            foregroundColor: colorScheme.onPrimary,
                            disabledBackgroundColor: colorScheme.onSurface
                                .withValues(alpha: 0.12),
                            disabledForegroundColor: colorScheme.onSurface
                                .withValues(alpha: 0.38),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            isEditing
                                ? "Update Transaction"
                                : "Save Transaction",
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (showQrButton) ...[
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: isFormValid ? _handleExtraAction : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colorScheme.secondaryContainer,
                            foregroundColor: colorScheme.onSecondaryContainer,
                            disabledBackgroundColor: colorScheme.onSurface
                                .withValues(alpha: 0.12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: EdgeInsets.zero,
                            elevation: 0,
                          ),
                          child: const Icon(Icons.qr_code_scanner_rounded),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
          ],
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
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 10,
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 14,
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
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 11,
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
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: cat == null
                  ? colorScheme.onSurfaceVariant.withValues(alpha: 0.5)
                  : colorScheme.onSurface,
            ),
          ),
          if (cat != null) ...[
            const SizedBox(height: 4),
            Text(
              "₹${CurrencyFormatter.format(currentBalance ?? 0.0)}",
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: shouldShowRed ? colorScheme.error : colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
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
    super.dispose();
  }
}
