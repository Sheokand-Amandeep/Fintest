import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/models/transactions_model.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/models/type_model.dart';
import 'package:fintracker/ui/utils/transaction_utils.dart';
import 'package:fintracker/ui/widgets/common/searchable_selector.dart';

enum TransactionType { expense, income, transfer }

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
  final TransactionController _txController = TransactionController();
  final CategoryController _catController = CategoryController();

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final FocusNode _amountFocus = FocusNode();

  TransactionType _type = TransactionType.expense;
  DateTime _selectedDate = DateTime.now();

  List<CategoryModel> _accounts = [];
  List<CategoryModel> _expenseCategories = [];
  List<CategoryModel> _incomeCategories = [];
  Map<int, double> _accountBalances = {};

  CategoryModel? _selectedAccount;
  CategoryModel? _selectedCategory;
  CategoryModel? _selectedToAccount;

  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isEditing => widget.transaction != null;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        _catController.getCategories(
          getActiveOnly: true,
          behaviours: [TypeBehaviour.general],
        ),
        _catController.getCategories(
          getActiveOnly: true,
          behaviours: [TypeBehaviour.debtor, TypeBehaviour.general],
        ),
        _catController.getCategories(
          getActiveOnly: true,
          behaviours: [TypeBehaviour.creditor, TypeBehaviour.general],
        ),
      ]);

      _accounts = results[0];
      _expenseCategories = results[1];
      _incomeCategories = results[2];

      // Fetch balances for accounts
      final accountIds = _accounts.map((a) => a.id).whereType<int>().toList();
      _accountBalances = await _catController.getBalancesForCategories(accountIds);

      // Pre-populate if editing or with initials
      if (_isEditing) {
        final tx = widget.transaction!;
        _selectedDate = tx.date ?? DateTime.now();
        _descController.text = tx.description ?? '';
        if (tx.amount != null && tx.amount! > 0) {
          _amountController.text = tx.amount == tx.amount!.toInt()
              ? tx.amount!.toInt().toString()
              : tx.amount!.toString();
        }

        final fromCat = await _catController.getCategoryById(tx.fromCategoryId ?? 0);
        final toCat = await _catController.getCategoryById(tx.toCategoryId ?? 0);

        final fromIsAcc = fromCat?.type?.behaviour == TypeBehaviour.general;
        final toIsAcc = toCat?.type?.behaviour == TypeBehaviour.general;

        if (fromIsAcc && toIsAcc) {
          _type = TransactionType.transfer;
          _selectedAccount = fromCat;
          _selectedToAccount = toCat;
        } else if (fromCat?.type?.behaviour == TypeBehaviour.creditor || (toIsAcc && !fromIsAcc)) {
          _type = TransactionType.income;
          _selectedAccount = toCat;
          _selectedCategory = fromCat;
        } else {
          _type = TransactionType.expense;
          _selectedAccount = fromCat;
          _selectedCategory = toCat;
        }
      } else {
        if (widget.initialAmount != null && widget.initialAmount! > 0) {
          _amountController.text = widget.initialAmount!.toString();
        }
        if (widget.initialDescription != null) {
          _descController.text = widget.initialDescription!;
        }

        // Default account: first available account
        if (_accounts.isNotEmpty) {
          _selectedAccount = _accounts.first;
        }

        if (widget.initialFromCategoryId != null) {
          final found = _accounts.where((a) => a.id == widget.initialFromCategoryId);
          if (found.isNotEmpty) _selectedAccount = found.first;
        }

        if (widget.initialToCategoryId != null) {
          final found = _expenseCategories.where((c) => c.id == widget.initialToCategoryId);
          if (found.isNotEmpty) _selectedCategory = found.first;
        }
      }
    } catch (e) {
      debugPrint('Error loading form data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onTypeChanged(TransactionType type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      _selectedCategory = null;
      _selectedToAccount = null;

      // Auto-pick secondary account for transfer if possible
      if (_type == TransactionType.transfer && _accounts.length > 1) {
        _selectedToAccount = _accounts.firstWhere(
          (a) => a.id != _selectedAccount?.id,
          orElse: () => _accounts.last,
        );
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2050),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _showAccountPicker({required bool isDestination}) {
    final available = isDestination
        ? _accounts.where((a) => a.id != _selectedAccount?.id).toList()
        : _accounts;

    SearchableSelector.show<CategoryModel>(
      context: context,
      items: available,
      title: isDestination ? "Transfer To Account" : "Select Account",
      itemTitle: (cat) => cat.name ?? "Account",
      itemSubtitle: (cat) {
        final bal = _accountBalances[cat.id] ?? 0.0;
        return Text(
          "Balance: ₹${bal.toStringAsFixed(2)}",
          style: TextStyle(
            fontSize: 12,
            color: bal >= 0 ? Colors.green[700] : Colors.red[700],
          ),
        );
      },
      itemLeading: (cat) => CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          Icons.account_balance_wallet_outlined,
          color: Theme.of(context).colorScheme.primary,
          size: 20,
        ),
      ),
      isItemSelected: (cat) =>
          (isDestination ? _selectedToAccount?.id : _selectedAccount?.id) == cat.id,
      onItemSelected: (cat) {
        setState(() {
          if (isDestination) {
            _selectedToAccount = cat;
          } else {
            _selectedAccount = cat;
          }
        });
      },
    );
  }

  void _showCategoryPicker() {
    final items = _type == TransactionType.income ? _incomeCategories : _expenseCategories;
    final title = _type == TransactionType.income ? "Income Source" : "Expense Category";

    SearchableSelector.show<CategoryModel>(
      context: context,
      items: items,
      title: title,
      itemTitle: (cat) => cat.name ?? "",
      itemLeading: (cat) => CircleAvatar(
        backgroundColor: (_type == TransactionType.income ? Colors.green : Colors.red)
            .withValues(alpha: 0.1),
        child: Icon(
          _type == TransactionType.income ? Icons.arrow_downward_rounded : Icons.shopping_bag_outlined,
          color: _type == TransactionType.income ? Colors.green : Colors.red,
          size: 20,
        ),
      ),
      isItemSelected: (cat) => _selectedCategory?.id == cat.id,
      onItemSelected: (cat) {
        setState(() => _selectedCategory = cat);
      },
    );
  }

  Future<void> _save() async {
    final colorScheme = Theme.of(context).colorScheme;
    final text = _amountController.text.trim();
    final amount = double.tryParse(text) ?? TransactionUtils.evaluateMathExpression(text);

    if (amount == null || amount <= 0.005) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Please enter a valid amount"),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    int? fromId;
    int? toId;

    switch (_type) {
      case TransactionType.expense:
        fromId = _selectedAccount?.id;
        toId = _selectedCategory?.id;
        break;
      case TransactionType.income:
        fromId = _selectedCategory?.id;
        toId = _selectedAccount?.id;
        break;
      case TransactionType.transfer:
        fromId = _selectedAccount?.id;
        toId = _selectedToAccount?.id;
        break;
    }

    if (fromId == null || toId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_type == TransactionType.transfer
              ? "Please select both source and destination accounts"
              : "Please select both account and category"),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (fromId == toId) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text("Source and destination cannot be identical"),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _txController.prepareAndSave(
        isEditing: _isEditing,
        oldTransaction: widget.transaction,
        amountStr: amount.toString(),
        description: _descController.text,
        fromCategoryId: fromId,
        toCategoryId: toId,
        date: _selectedDate,
        isActive: widget.transaction?.isActive ?? true,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _delete() async {
    if (!_isEditing || widget.transaction?.id == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Transaction"),
        content: const Text("Are you sure you want to delete this transaction?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _txController.deleteTransaction(widget.transaction!.id!);
      if (!mounted) return;
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final Color typeColor = switch (_type) {
      TransactionType.expense => const Color(0xFFE53935),
      TransactionType.income => const Color(0xFF2E7D32),
      TransactionType.transfer => const Color(0xFF1E88E5),
    };

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: _isLoading
          ? const SizedBox(height: 300, child: Center(child: CircularProgressIndicator()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _isEditing ? "Edit Transaction" : "New Transaction",
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontFamily: 'Outfit',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          if (_isEditing)
                            IconButton(
                              onPressed: _delete,
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              tooltip: "Delete",
                            ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Top Segmented Type Bar (Expense / Income / Transfer)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? colorScheme.surfaceContainerHighest : Colors.grey[200],
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        _buildTypeTab(
                          label: "Expense",
                          type: TransactionType.expense,
                          activeColor: const Color(0xFFE53935),
                        ),
                        _buildTypeTab(
                          label: "Income",
                          type: TransactionType.income,
                          activeColor: const Color(0xFF2E7D32),
                        ),
                        _buildTypeTab(
                          label: "Transfer",
                          type: TransactionType.transfer,
                          activeColor: const Color(0xFF1E88E5),
                        ),
                      ],
                    ),
                  ),
                ),

                // Scrollable Form Body
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),

                        // Amount Input Display
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? colorScheme.surfaceContainerLow
                                : Colors.grey[50],
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: typeColor.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Text(
                                "₹ ",
                                style: TextStyle(
                                  fontFamily: 'Outfit',
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: typeColor,
                                ),
                              ),
                              Expanded(
                                child: TextField(
                                  controller: _amountController,
                                  focusNode: _amountFocus,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  style: TextStyle(
                                    fontFamily: 'Outfit',
                                    fontSize: 32,
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: "0.00",
                                    hintStyle: TextStyle(
                                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Account Selection Card
                        if (_type != TransactionType.transfer) ...[
                          Row(
                            children: [
                              Expanded(
                                child: _buildSelectorTile(
                                  label: _type == TransactionType.income ? "Deposit To" : "Pay From",
                                  value: _selectedAccount?.name ?? "Select Account",
                                  icon: Icons.account_balance_wallet_outlined,
                                  color: colorScheme.primary,
                                  onTap: () => _showAccountPicker(isDestination: false),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildSelectorTile(
                                  label: "Date",
                                  value: DateFormat('d MMM yyyy').format(_selectedDate),
                                  icon: Icons.calendar_today_outlined,
                                  color: colorScheme.secondary,
                                  onTap: _pickDate,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),

                          // Quick Category Picker
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _type == TransactionType.income ? "Income Category" : "Expense Category",
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontFamily: 'Outfit',
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _showCategoryPicker,
                                icon: const Icon(Icons.search, size: 16),
                                label: const Text("All Categories"),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          _buildCategoryChips(),
                        ] else ...[
                          // Transfer Layout: From Account -> To Account
                          Row(
                            children: [
                              Expanded(
                                child: _buildSelectorTile(
                                  label: "From Account",
                                  value: _selectedAccount?.name ?? "Select",
                                  icon: Icons.upload_rounded,
                                  color: Colors.red[700]!,
                                  onTap: () => _showAccountPicker(isDestination: false),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: Icon(Icons.arrow_forward_rounded, color: colorScheme.primary),
                              ),
                              Expanded(
                                child: _buildSelectorTile(
                                  label: "To Account",
                                  value: _selectedToAccount?.name ?? "Select",
                                  icon: Icons.download_rounded,
                                  color: Colors.green[700]!,
                                  onTap: () => _showAccountPicker(isDestination: true),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildSelectorTile(
                            label: "Date",
                            value: DateFormat('d MMM yyyy').format(_selectedDate),
                            icon: Icons.calendar_today_outlined,
                            color: colorScheme.secondary,
                            onTap: _pickDate,
                          ),
                        ],

                        const SizedBox(height: 16),

                        // Note / Description
                        TextField(
                          controller: _descController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: "Add note / description (optional)",
                            prefixIcon: const Icon(Icons.edit_note_rounded, size: 22),
                            filled: true,
                            fillColor: isDark ? colorScheme.surfaceContainerLow : Colors.grey[100],
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Save Button
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: typeColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: _isSaving ? null : _save,
                            child: _isSaving
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : Text(
                                    _isEditing
                                        ? "Update Transaction"
                                        : "Save ${_type.name[0].toUpperCase()}${_type.name.substring(1)}",
                                    style: const TextStyle(
                                      fontFamily: 'Outfit',
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildTypeTab({
    required String label,
    required TransactionType type,
    required Color activeColor,
  }) {
    final isSelected = _type == type;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Expanded(
      child: GestureDetector(
        onTap: () => _onTypeChanged(type),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? activeColor.withValues(alpha: 0.3) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected && !isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? (isDark ? Colors.white : activeColor)
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectorTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? colorScheme.surfaceContainerLow : Colors.grey[100],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Outfit',
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            Icon(Icons.arrow_drop_down, color: colorScheme.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChips() {
    final list = _type == TransactionType.income ? _incomeCategories : _expenseCategories;
    final displayList = list.take(6).toList();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...displayList.map((cat) {
          final isSelected = _selectedCategory?.id == cat.id;
          return ChoiceChip(
            label: Text(cat.name ?? ""),
            labelStyle: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
            selected: isSelected,
            onSelected: (val) {
              if (val) setState(() => _selectedCategory = cat);
            },
          );
        }),
        ActionChip(
          avatar: const Icon(Icons.add, size: 16),
          label: const Text("More"),
          labelStyle: const TextStyle(fontFamily: 'Outfit', fontSize: 13),
          onPressed: _showCategoryPicker,
        ),
      ],
    );
  }
}
