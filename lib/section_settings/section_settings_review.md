# Fintracker: Code Review & Action Plan (`section_settings`)

This document contains a comprehensive review and prioritized action plan for all files within the `lib/section_settings` directory. The goal of this review is to eliminate redundant code, identify dead/unused lines, optimize performance (database queries & widget rebuilds), and improve overall project maintainability and modularity.

---

## 1. Executive Summary

The `section_settings` module contains core features of Fintracker: managing **Categories** (e.g. Groceries, Rent) and **Types** (e.g. Assets, Income, Expenses). The current implementation is highly functional and cleanly handles row dismissals, multi-selection, and database transactions.

However, several critical issues were identified during this review:
1. **Critical Performance Bottlenecks**: `TypeList` suffers from a classic **N+1 query issue** where loading the types list runs up to 21 database queries for just 5 types.
2. **Redundant Database Overhead**: Multiple screens run heavy SQL aggregate queries to compute balances and net totals when the necessary data is **already loaded in memory**.
3. **Severe Code Redundancy**: Massive duplicate logic exists for month names lists, a global `capitalize` helper, and identical Alert Dialog boilerplate for bulk operations (`delete` and `toggleActive`).
4. **Data Inconsistency Risks**: Inconsistencies exist between database total calculations (which include hidden categories/types) and memory/UI calculations (which filter them out), resulting in mismatched numbers.

---

## 2. File-by-File Observations

### `category/` (Category Management)

#### 1. `category_balance_scope.dart`
- **Observations**: 
  - An immutable helper that handles date-range limits and UI labels for calculations.
  - **Redundancy**: The `months` list (lines 39-52) is declared inside the `label` getter. This list is recreated in memory every single time the getter is accessed.
  - **Action**: Move `months` to a `static const List<String>` at the class level, or centralize it in `utils.dart`.

#### 2. `category_card.dart`
- **Observations**: 
  - A clean, stateless card representing category items with conditional coloration.
  - **UX/Code Sync**: A `Hero` widget is declared with tag `category_row_${category.id}`, but there is **no matching Hero widget** on the receiving side in `CategoryDetail`. This results in visual mismatches or dead transitions.
  - **Action**: Implement matching `Hero` logic in `CategoryDetail` or remove the tag.

#### 3. `category_controller.dart`
- **Observations**: 
  - Contains database queries for category actions and calculations.
  - **Dead Code**: `getBalanceByMonthUpToDate(int categoryId, DateTime date)` (lines 347-408) is completely unused in the application.
  - **Massive Query Redundancy**: The four methods `getBalanceById`, `getBalanceByDate`, `getBalanceByMonth`, and `getBalanceByMonthUpToDate` contain hundreds of lines of identical SQL queries and accounting adjustment logic.
  - **Helper Redundancy**: Contains a duplicate `capitalize` helper (lines 6-8), which is already declared globally in `utils.dart`.
  - **Action**: 
    - Remove `getBalanceByMonthUpToDate`.
    - Delete duplicate `capitalize` and import `package:fintracker/shared/utils/utils.dart`.
    - Consolidate the duplicate balance queries into a single private helper: `_getBalanceHelper(int categoryId, {DateTime? startDate, DateTime? endDate})` or reuse `getBalancesForCategories`.

#### 4. `category_detail.dart`
- **Observations**: 
  - Shows statistics, balances, and recent activities for a category.
  - **Waterfall Rebuild Performance**: Uses nested `FutureBuilder`s. A `FutureBuilder<double>` for `_getBalance()` wraps the entire page, and a nested `FutureBuilder<List<Map<String, dynamic>>>` wraps the transaction list. This creates a cascade delay (waterfall loading).
  - **Dialog Duplication**: Defines custom, verbose bulk dialogs `_showBulkDeleteDialog` and `_showBulkToggleActiveDialog` which are identical to other screens.
  - **Action**:
    - Combine the futures using `Future.wait` to load both the balance and transactions in parallel.
    - Extract bulk dialogs to a shared utility class.

#### 5. `category_form.dart`
- **Observations**: 
  - Form widget for creating or updating categories.
  - **Unused Variables**: `valueFocus` (lines 42, 326) is declared, initialized, and disposed, but **never used**. `typeFocus` is requested but never assigned to any form field.
  - **Action**: Clean up unused FocusNodes.

#### 6. `category_list.dart`
- **Observations**: 
  - List displaying categories grouped by Type headers.
  - **Redundant Month List**: Defines `monthNames` list inline (lines 335-348).
  - **Redundant Database Queries**: `_fetchNet()` makes **4 heavy database queries** (2 per behavior: Creditor and Debtor) to calculate the net income/expenses for the month, ignoring active/inactive category filters.
  - **High Coupling**: Swiping or long-pressing section headers (Types) triggers type edits/deletions. This is counter-intuitive for users expecting a category screen and heavily couples type controller logic here.
  - **Action**:
    - Centralize month names.
    - Compute Monthly Net in memory using the already loaded `balances` and `categories` maps.

#### 7. `category_list_view.dart`
- **Observations**: 
  - Standard list builder for categories.
  - **Unused Parameter**: The constructor defines `onDeleteSelected` (line 24), but this callback is **never referenced or used** in the class body.
  - **Action**: Remove the unused parameter.

---

### `type/` (Transaction Classification)

#### 8. `type_controller.dart`
- **Observations**: 
  - Business logic for transaction types.
  - No major functional bugs; standard implementation of CRUD operations.

#### 9. `type_detail.dart`
- **Observations**: 
  - Details screen for a category type showing its categories.
  - **Redundant Database Queries**: Calls `categoryController.getBalanceByType()` (line 48) which performs an additional set of SQL queries, even though all associated category models and category balances are already loaded in memory.
  - **Action**: Compute the type balance in memory by summing the loaded category balances.

#### 10. `type_form.dart`
- **Observations**: 
  - Form widget for creating/editing type metadata.
  - Uses `ValueListenableBuilder<int>` to trigger a full rebuild on text edits. Standard `setState` would be cleaner and less complex.

#### 11. `type_list.dart`
- **Observations**: 
  - Screen for displaying and deleting types.
  - **N+1 Query Issue**: `_fetchTypesAndBalances()` fetches all types and then performs N asynchronous calls to `getBalanceByTypeId` (which subsequently fetches categories and category balances). For 5 types, this runs **21 queries**.
  - **Modularity Issue**: `TypeCard` (lines 12-122) is defined inline inside `type_list.dart`.
  - **Action**:
    - Extract `TypeCard` into its own file `type_card.dart` to match `CategoryCard` structure.
    - Implement a single batch database query in `TypeController` or `CategoryController` that returns balances grouped by type.

---

## 3. Prioritized Action Plan

To systematically improve Fintracker settings architecture, we categorize the changes by priority (impact on performance and stability).

```mermaid
graph TD
    A[Priority 1: Performance & Consistency] --> B[Fix TypeList N+1 Query]
    A --> C[Optimize Memory Calculations Net & Type Balance]
    A --> D[Fix Nested Future Waterfall in CategoryDetail]
    
    E[Priority 2: Code Cleanup & Modularity] --> F[Extract TypeCard to separate file]
    E --> G[Eliminate Redundant capitalize and Month Names]
    E --> H[Remove Unused Fields & Dead Code]
    
    I[Priority 3: DRY UI Dialogs] --> J[Consolidate Bulk Operation Dialogs]
```

### Priority 1: Critical Performance & Data Consistency

#### Task 1: Resolve the N+1 Database Query in TypeList
- **Problem**: 21 queries are run for 5 types.
- **Solution**: 
  1. Add a single batch balance calculation method in `TypeController` or `CategoryController` that executes one combined query:
     ```sql
     SELECT c.typeId, 
            SUM(CASE WHEN t.toCategoryId = c.id THEN t.amount ELSE 0 END) - 
            SUM(CASE WHEN t.fromCategoryId = c.id THEN t.amount ELSE 0 END) as rawBalance,
            ty.behaviour
     FROM category c
     JOIN type ty ON c.typeId = ty.id
     LEFT JOIN transactions t ON (t.toCategoryId = c.id OR t.fromCategoryId = c.id) AND COALESCE(t.isActive, 1) = 1
     WHERE COALESCE(c.isActive, 1) = 1 AND COALESCE(ty.isActive, 1) = 1
     GROUP BY c.typeId
     ```
  2. Map these results in memory, reducing queries from $1+4N$ to **1 or 2 total**.

#### Task 2: Implement Memory-Based Aggregate Calculations
- **Problem**: Monthly Net and Type Balances query the database again despite having the values in memory. They also cause bugs because they ignore `isActive` flags of active items.
- **Solution**:
  1. In `CategoryList._fetchNet()`, calculate the net balance using the `categories` list and `balances` map already present:
     ```dart
     double net = 0.0;
     for (var cat in categories) {
       final bal = balances[cat.id!] ?? 0.0;
       if (cat.type?.behaviour == TypeBehaviour.creditor) {
         net += bal;
       } else if (cat.type?.behaviour == TypeBehaviour.debtor) {
         net -= bal;
       }
     }
     return net;
     ```
  2. In `TypeDetail._fetchCategoriesAndBalances()`, calculate the `typeBalance` in memory:
     ```dart
     final double typeBalance = categories.fold(0.0, (sum, cat) => sum + (balances[cat.id!] ?? 0.0));
     ```

#### Task 3: Fix nested Future Waterfall in `CategoryDetail`
- **Problem**: Nested future builders delay screen loading.
- **Solution**: Combine the future calls in `CategoryDetail` build using `Future.wait`:
  ```dart
  Future<({double balance, List<Map<String, dynamic>> transactions})> _loadDetailData() async {
    final results = await Future.wait([
      _getBalance(),
      _getScopedTransactions(),
    ]);
    return (
      balance: results[0] as double,
      transactions: results[1] as List<Map<String, dynamic>>,
    );
  }
  ```

---

### Priority 2: Code Cleanup, Modularity & Dead Code

#### Task 4: Extract `TypeCard`
- **Problem**: `TypeCard` is declared inline in `type_list.dart`.
- **Solution**: Move `TypeCard` to a new standalone file `lib/section_settings/type/type_card.dart` for structural consistency.

#### Task 5: Eliminate duplicate `capitalize` and month names
- **Problem**: Duplicate copies of string manipulation and static lists.
- **Solution**:
  1. Remove `capitalize` from `category_controller.dart` and use `import 'package:fintracker/shared/utils/utils.dart';`.
  2. Define `const List<String> monthNames = [...]` inside `utils.dart` and share it across `category_balance_scope.dart` and `category_list.dart`.

#### Task 6: Remove Unused Fields, Variables, and Dead Code
- **Problem**: Dead variables clutter codebase.
- **Solution**:
  1. Delete `getBalanceByMonthUpToDate` in `category_controller.dart`.
  2. Remove `onDeleteSelected` in `CategoryListView`.
  3. Remove `valueFocus` and unused code from `CategoryForm`.

---

### Priority 3: Maintainability & DRY UI

#### Task 7: Consolidate Bulk Operation Dialogs
- **Problem**: Code for bulk dialogs (`delete` and `toggleActive`) is repeated across multiple screens.
- **Solution**: Create a shared UI utility in `lib/shared/utils/dialogs.dart` or a mixin that takes dialog titles, descriptions, and action callbacks. This will dry up over 250 lines of duplicate UI code!
