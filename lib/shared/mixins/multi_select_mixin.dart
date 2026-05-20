mixin MultiSelectMixin<T> {
  final Set<Object?> _selectedIds = <Object?>{};

  void initMultiSelect() {
    _selectedIds.clear();
  }

  Set<Object?> get selectedIds => _selectedIds;
  bool get isSelectionActive => _selectedIds.isNotEmpty;

  void toggleSelection(Object? id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
  }

  void addToSelection(Object? id) {
    _selectedIds.add(id);
  }

  void removeFromSelection(Object? id) {
    _selectedIds.remove(id);
  }

  void clearSelection() {
    _selectedIds.clear();
  }

  bool isSelected(Object? id) => _selectedIds.contains(id);

  List<T> getSelectedItems(List<T> allItems, Object? Function(T) idExtractor) {
    return allItems
        .where((item) => _selectedIds.contains(idExtractor(item)))
        .toList();
  }
}
