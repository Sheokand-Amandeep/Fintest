mixin MultiSelectMixin<T> {
  late Set<dynamic> _selectedIds;
  void initMultiSelect() {
    _selectedIds = {};
  }

  Set<dynamic> get selectedIds => _selectedIds;
  bool get isSelectionActive => _selectedIds.isNotEmpty;

  void toggleSelection(dynamic id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
  }

  void addToSelection(dynamic id) {
    _selectedIds.add(id);
  }

  void removeFromSelection(dynamic id) {
    _selectedIds.remove(id);
  }

  void clearSelection() {
    _selectedIds.clear();
  }

  bool isSelected(dynamic id) => _selectedIds.contains(id);

  List<T> getSelectedItems(List<T> allItems, dynamic Function(T) idExtractor) {
    return allItems.where((item) => _selectedIds.contains(idExtractor(item))).toList();
  }
}
