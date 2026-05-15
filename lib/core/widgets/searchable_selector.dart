import 'package:flutter/material.dart';

class SearchableSelector<T> extends StatefulWidget {
  final List<T> items;
  final String title;
  final String hintText;
  final String Function(T) itemTitle;
  final Widget? Function(T)? itemSubtitle;
  final Widget? Function(T)? itemLeading;
  final bool isSelected;
  final bool Function(T) isItemSelected;
  final ValueChanged<T> onItemSelected;
  final String? addNewLabel;
  final VoidCallback? onAddNew;

  const SearchableSelector({
    super.key,
    required this.items,
    required this.title,
    this.hintText = "Search...",
    required this.itemTitle,
    this.itemSubtitle,
    this.itemLeading,
    required this.isItemSelected,
    required this.onItemSelected,
    this.addNewLabel,
    this.onAddNew,
    this.isSelected = false,
  });

  @override
  State<SearchableSelector<T>> createState() => _SearchableSelectorState<T>();

  static Future<void> show<T>({
    required BuildContext context,
    required List<T> items,
    required String title,
    String hintText = "Search...",
    required String Function(T) itemTitle,
    Widget? Function(T)? itemSubtitle,
    Widget? Function(T)? itemLeading,
    required bool Function(T) isItemSelected,
    required ValueChanged<T> onItemSelected,
    String? addNewLabel,
    VoidCallback? onAddNew,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => SearchableSelector<T>(
          items: items,
          title: title,
          hintText: hintText,
          itemTitle: itemTitle,
          itemSubtitle: itemSubtitle,
          itemLeading: itemLeading,
          isItemSelected: isItemSelected,
          onItemSelected: (item) {
            onItemSelected(item);
            Navigator.pop(context);
          },
          addNewLabel: addNewLabel,
          onAddNew: () {
            Navigator.pop(context);
            onAddNew?.call();
          },
        ),
      ),
    );
  }
}

class _SearchableSelectorState<T> extends State<SearchableSelector<T>> {
  late TextEditingController _searchController;
  late ValueNotifier<List<T>> _filteredNotifier;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _filteredNotifier = ValueNotifier<List<T>>(widget.items);
    _searchController.addListener(_filterItems);
  }

  void _filterItems() {
    final query = _searchController.text.toLowerCase();
    _filteredNotifier.value = widget.items.where((item) {
      return widget.itemTitle(item).toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: widget.hintText,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () => _searchController.clear(),
                      )
                    : null,
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.3,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(fontFamily: 'Outfit'),
            ),
          ),

          // List
          Expanded(
            child: ValueListenableBuilder<List<T>>(
              valueListenable: _filteredNotifier,
              builder: (context, filteredItems, _) {
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredItems.length + 1,
                  itemBuilder: (context, index) {
                    if (index == filteredItems.length) {
                      if (widget.onAddNew == null || widget.addNewLabel == null) {
                        return const SizedBox.shrink();
                      }
                      // "Add New" item
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 8,
                        ),
                        child: ElevatedButton.icon(
                          onPressed: widget.onAddNew,
                          icon: const Icon(Icons.add_rounded),
                          label: Text(
                            widget.addNewLabel!,
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: colorScheme.primaryContainer,
                            foregroundColor: colorScheme.onPrimaryContainer,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      );
                    }

                    final item = filteredItems[index];
                    final isSelected = widget.isItemSelected(item);

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading:
                          widget.itemLeading?.call(item) ??
                          CircleAvatar(
                            backgroundColor: isSelected
                                ? colorScheme.primary
                                : colorScheme.primary.withValues(alpha: 0.1),
                            child: Icon(
                              isSelected
                                  ? Icons.check_rounded
                                  : Icons.circle_outlined,
                              color: isSelected
                                  ? Colors.white
                                  : colorScheme.primary,
                              size: 20,
                            ),
                          ),
                      title: Text(
                        widget.itemTitle(item),
                        style: TextStyle(
                          fontFamily: 'Outfit',
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      subtitle: widget.itemSubtitle?.call(item),
                      selected: isSelected,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      onTap: () => widget.onItemSelected(item),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filteredNotifier.dispose();
    super.dispose();
  }
}
