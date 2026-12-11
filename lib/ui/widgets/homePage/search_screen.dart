import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:fintracker/controllers/settings_controller.dart';
import 'package:fintracker/ui/utils/utils.dart';
import 'package:fintracker/controllers/category_controller.dart';
import 'package:fintracker/models/category_model.dart';
import 'package:fintracker/ui/screens/category/category_detail.dart';
import 'package:fintracker/controllers/transactions_controller.dart';
import 'package:fintracker/ui/screens/transactions/transaction_detail.dart';

class SearchScreen extends StatefulWidget {
  final SettingsController settingsController;
  final String initialSearchContext;

  const SearchScreen({
    super.key,
    required this.settingsController,
    required this.initialSearchContext,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final CategoryController _categoryController = CategoryController();
  final TransactionController _transactionController = TransactionController();

  List<CategoryModel> _categoryResults = [];
  List<Map<String, dynamic>> _transactionResults = [];
  bool _isLoading = false;
  String? _errorMessage;
  Timer? _debounceTimer;
  late final ValueNotifier<int> _uiRefresh;

  @override
  void initState() {
    super.initState();
    _uiRefresh = ValueNotifier<int>(0);
  }

  bool get _isTransactionSearch =>
      widget.initialSearchContext.toLowerCase() == 'transactions';

  void _refreshUi() {
    if (mounted) {
      _uiRefresh.value++;
    }
  }

  Future<void> _performSearch(String query) async {
    final trimmedQuery = query.trim();

    if (trimmedQuery.isEmpty) {
      if (mounted) {
        _categoryResults = [];
        _transactionResults = [];
        _isLoading = false;
        _errorMessage = null;
        _refreshUi();
      }
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _refreshUi();

    try {
      List<CategoryModel> categories = [];
      List<Map<String, dynamic>> transactions = [];

      if (_isTransactionSearch) {
        transactions = await _transactionController.searchTransactions(
          trimmedQuery,
          getActiveOnly: !widget.settingsController.showHiddenItems,
        );
      } else {
        categories = await _categoryController.searchCategories(
          trimmedQuery,
          getActiveOnly: !widget.settingsController.showHiddenItems,
        );
      }

      if (mounted) {
        _categoryResults = categories;
        _transactionResults = transactions;
        _isLoading = false;
        _refreshUi();
      }
    } catch (e) {
      if (mounted) {
        _isLoading = false;
        _categoryResults = [];
        _transactionResults = [];
        _errorMessage = 'Search failed: $e';
        _refreshUi();
      }
    }
  }

  void _onSearchChanged(String query) {
    _refreshUi();
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _performSearch(query);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _debounceTimer?.cancel();
    _uiRefresh.dispose();
    super.dispose();
  }

  Widget _buildCategoryResults() {
    if (_categoryResults.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            "Categories (${_categoryResults.length})",
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              color: Colors.grey[600],
            ),
          ),
        ),
        ..._categoryResults.map(
          (category) => ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.1),
              child: Icon(
                Icons.category,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: Text(
              category.name ?? '',
              style: const TextStyle(
                fontFamily: 'Outfit',
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: category.description?.isNotEmpty == true
                ? Text(
                    category.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Text(
                    category.type?.name ?? '',
                    style: const TextStyle(color: Colors.grey),
                  ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CategoryDetail(
                    category: category,
                    settingsController: widget.settingsController,
                  ),
                ),
              ).then((_) {
                _performSearch(_searchController.text);
              });
            },
          ),
        ),
        const Divider(),
      ],
    );
  }

  Widget _buildTransactionResults() {
    if (_transactionResults.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._transactionResults.map((tx) {
          final amount = (tx['amount'] as num).toDouble();
          final fromName = tx['fromCategoryName'] ?? 'N/A';
          final toName = tx['toCategoryName'] ?? 'N/A';
          final description = tx['description'] as String?;
          final date = tx['date'] != null
              ? DateTime.tryParse(tx['date'])
              : null;

          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.teal.withValues(alpha: 0.1),
                child: Text(
                  date != null ? date.day.toString() : '?',
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontWeight: FontWeight.bold,
                    color: Colors.teal,
                  ),
                ),
              ),
              title: Text(
                description?.isNotEmpty == true
                    ? description!
                    : '$fromName → $toName',
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '$fromName → $toName',
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              trailing: Text(
                CurrencyFormatter.format(amount),
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => TransactionDetailDialog(
                    tx: tx,
                    settingsController: widget.settingsController,

                    onRefresh: () => _performSearch(_searchController.text),
                  ),
                );
              },
            ),
          );
        }),
      ],
    );
  }

  AppBar _buildAppBar(BuildContext context, String contextLabel) {
    return AppBar(
      title: TextField(
        controller: _searchController,
        autofocus: true,
        decoration: InputDecoration(
          hintText: 'Search $contextLabel',
          border: InputBorder.none,
          hintStyle: const TextStyle(color: Colors.grey),
        ),
        style: const TextStyle(fontFamily: 'Outfit', fontSize: 16),
        textInputAction: TextInputAction.search,
        onChanged: _onSearchChanged,
        onSubmitted: (query) {
          _debounceTimer?.cancel();
          _performSearch(query);
        },
      ),
      actions: [
        if (_searchController.text.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              _searchController.clear();
              _onSearchChanged("");
            },
          ),
      ],
    );
  }

  Widget _buildStatusMessage(BuildContext context, String message) {
    return Center(
      child: Text(
        message,
        style: const TextStyle(color: Colors.grey, fontSize: 16),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    bool hasResults,
    String contextLabel,
  ) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return _buildStatusMessage(context, _errorMessage!);
    }

    final query = _searchController.text.trim();
    if (query.isEmpty) {
      return _buildStatusMessage(context, 'Search $contextLabel');
    }

    if (!hasResults) {
      return _buildStatusMessage(context, "No results for '$query'");
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          _buildCategoryResults(),
          _buildTransactionResults(),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasResults =
        _categoryResults.isNotEmpty || _transactionResults.isNotEmpty;
    final String contextLabel = _isTransactionSearch
        ? 'transactions...'
        : 'categories...';

    return ValueListenableBuilder<int>(
      valueListenable: _uiRefresh,
      builder: (context, _, _) => Scaffold(
        appBar: _buildAppBar(context, contextLabel),
        body: _buildBody(context, hasResults, contextLabel),
      ),
    );
  }
}
