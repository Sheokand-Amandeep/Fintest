import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:local_auth/local_auth.dart';

/// Defines the available user classes in the application.
enum UserRole {
  admin,
  powerUser,
  user,
  guest,
}

/// A comprehensive, structured list of all delegatable rights within the app.
///
/// Permissions are divided into three groups:
///   • **Pages**      — Controls whether a user can navigate to a given screen.
///   • **DBChanges**  — Controls write/mutate operations via controller functions.
///   • **GetData**    — Controls read/query operations via controller functions.
enum AppPermission {
  // ─────────────────────────────────────────────────────────────────────────
  // GROUP 1 · PAGES
  // Controls visibility / navigation access to every screen in the app.
  // (User Profile is always visible to all roles and therefore has no entry.)
  // ─────────────────────────────────────────────────────────────────────────

  // -- Home tabs --
  /// View the Balance tab on the Home screen.
  pageHomeBalance,

  /// View the P&L (Profit & Loss) tab on the Home screen.
  pageHomePnl,

  /// View the Transactions list tab on the Home screen.
  pageHomeTransactions,

  // -- Transaction screens --
  /// Open the Add / Edit Transaction form.
  pageTransactionForm,

  /// Open the Transaction Detail dialog / page.
  pageTransactionDetail,

  /// Open the "All Related Transactions" page for a category.
  pageCategoryTransactions,

  /// Open the global Search screen.
  pageSearch,

  // -- Category screens --
  /// View the Category List page.
  pageCategoryList,

  /// View the Category Detail page.
  pageCategoryDetail,

  /// Open the Add / Edit Category form.
  pageCategoryForm,

  // -- Type screens --
  /// View the Type List page (Manage Types).
  pageTypeList,

  /// View the Type Detail page.
  pageTypeDetail,

  /// Open the Add / Edit Type form.
  pageTypeForm,

  // -- Menu / Sidebar pages --
  /// View and edit App Notes.
  pageAppNotes,

  // ─────────────────────────────────────────────────────────────────────────
  // GROUP 2 · DB CHANGES
  // Controls whether a user may call controller functions that mutate the DB.
  // ─────────────────────────────────────────────────────────────────────────

  // -- Transaction DB changes --
  /// Create or update a transaction via TransactionController.prepareAndSave.
  dbTransactionSave,

  /// Insert a raw transaction record via TransactionController.insertTransaction.
  dbTransactionInsert,

  /// Update a raw transaction record via TransactionController.updateTransaction.
  dbTransactionUpdate,

  /// Delete a transaction via TransactionController.deleteTransaction.
  dbTransactionDelete,

  /// Toggle active/inactive status for one or more transactions (bulk-capable).
  dbTransactionToggleActive,

  /// Re-activate all transactions belonging to a specific category.
  dbTransactionActivateAllForCategory,

  // -- Category DB changes --
  /// Insert a new category via CategoryController.insertCategory.
  dbCategoryInsert,

  /// Update an existing category via CategoryController.updateCategory.
  dbCategoryUpdate,

  /// Delete a category via CategoryController.deleteCategory.
  dbCategoryDelete,

  /// Delete a category and all its linked transactions atomically.
  dbCategoryDeleteWithTransactions,

  /// Toggle active/inactive status for one or more categories (bulk-capable).
  dbCategoryToggleActive,

  /// Re-activate all categories belonging to a specific type.
  dbCategoryActivateAllForType,

  /// Update the UPI ID field of a category.
  dbCategoryUpdateUpiId,

  /// Update the default "To" category link of a category.
  dbCategoryUpdateDefaultTo,

  /// Update the default "From" category link of a category.
  dbCategoryUpdateDefaultFrom,

  // -- Type DB changes --
  /// Insert a new type via TypeController.insertType.
  dbTypeInsert,

  /// Update an existing type via TypeController.updateType.
  dbTypeUpdate,

  /// Delete a type via TypeController.deleteType.
  dbTypeDelete,

  /// Delete a type along with all its categories and transactions atomically.
  dbTypeDeleteWithCategories,

  /// Toggle active/inactive status for one or more types (bulk-capable).
  dbTypeToggleActive,

  // ─────────────────────────────────────────────────────────────────────────
  // GROUP 3 · GET DATA
  // Controls whether a user may call controller functions that read from the DB.
  // ─────────────────────────────────────────────────────────────────────────

  // -- Transaction read operations --
  /// Fetch a filtered list of transactions via TransactionController.getTransactions.
  getTransactionList,

  /// Search transactions by keyword/amount via TransactionController.searchTransactions.
  getTransactionSearch,

  /// Retrieve distinct active transaction months for date navigation.
  getTransactionActiveMonths,

  /// Get AI-style category suggestions based on past transaction history.
  getTransactionSuggestedCategories,

  // -- Category read operations --
  /// Fetch a list of categories with optional filters.
  getCategoryList,

  /// Fetch a single category by its ID.
  getCategoryById,

  /// Search categories by name or description keyword.
  getCategorySearch,

  /// Calculate balances for a batch of categories (used in list views).
  getCategoryBalances,

  /// Get the lifetime (all-time) balance for a single category.
  getCategoryBalanceById,

  /// Get the balance of a category as of a specific date.
  getCategoryBalanceByDate,

  /// Get the balance of a category for a specific month.
  getCategoryBalanceByMonth,

  /// Get the balance of a category for the current month up to a specific date.
  getCategoryBalanceByMonthUpToDate,

  /// Get the aggregate balance across all categories with a given behaviour.
  getCategoryBalanceByBehaviour,

  /// Get the aggregate balance of all categories under a specific type.
  getCategoryBalanceByType,

  /// Check whether a category name already exists (duplicate validation).
  getCategoryExists,

  /// Group a list of categories by their type (used in list/detail views).
  getCategoryGrouped,

  // -- Type read operations --
  /// Fetch all types from the database.
  getTypeList,

  /// Fetch a single type by its ID.
  getTypeById,

  /// Get the aggregate balance of all active categories under a type.
  getTypeBalance,

  /// Check whether a type can be safely deleted (no linked categories).
  getTypeCanDelete,

  /// Check whether a type name already exists (duplicate validation).
  getTypeExists,

  // -- Settings / Display preferences --
  /// Toggle showing inactive (hidden) records in all lists.
  getShowInactiveRecords,

  /// Export the entire database to an Excel file.
  getExportToExcel,

  /// Import data from an Excel file into the database.
  getImportFromExcel,

  /// Reorder the home screen tabs.
  getChangeTabOrder,

  /// Change the app-wide visual theme.
  getChangeTheme,
}

/// A controller that manages user roles and permissions (RBAC).
///
/// It handles role switching, permission checking, and persistence.
class AuthController extends ChangeNotifier {
  UserRole _currentRole = UserRole.user;
  final Map<UserRole, Set<AppPermission>> _rolePermissions = {};
  final Map<UserRole, String> _rolePasswords = {
    UserRole.admin: 'admin123',
    UserRole.powerUser: 'power123',
  };

  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _isAppLocked = false;
  bool _appLockEnabled = false;

  UserRole get currentRole => _currentRole;
  bool get isAppLocked => _isAppLocked;
  bool get appLockEnabled => _appLockEnabled;

  AuthController() {
    _initializeDefaultPermissions();
  }

  /// Sets up the initial hardcoded permissions for each role.
  void _initializeDefaultPermissions() {
    _rolePermissions.clear();
    _rolePermissions.addAll({
      // Admin gets everything
      UserRole.admin: Set.from(AppPermission.values),

      // Power User: full access except destructive cascade deletes and raw inserts
      UserRole.powerUser: {
        // Pages — all
        AppPermission.pageHomeBalance,
        AppPermission.pageHomePnl,
        AppPermission.pageHomeTransactions,
        AppPermission.pageTransactionForm,
        AppPermission.pageTransactionDetail,
        AppPermission.pageCategoryTransactions,
        AppPermission.pageSearch,
        AppPermission.pageCategoryList,
        AppPermission.pageCategoryDetail,
        AppPermission.pageCategoryForm,
        AppPermission.pageTypeList,
        AppPermission.pageTypeDetail,
        AppPermission.pageTypeForm,
        AppPermission.pageAppNotes,

        // DB Changes — transactions
        AppPermission.dbTransactionSave,
        AppPermission.dbTransactionUpdate,
        AppPermission.dbTransactionDelete,
        AppPermission.dbTransactionToggleActive,
        AppPermission.dbTransactionActivateAllForCategory,

        // DB Changes — categories
        AppPermission.dbCategoryInsert,
        AppPermission.dbCategoryUpdate,
        AppPermission.dbCategoryDelete,
        AppPermission.dbCategoryToggleActive,
        AppPermission.dbCategoryActivateAllForType,
        AppPermission.dbCategoryUpdateUpiId,
        AppPermission.dbCategoryUpdateDefaultTo,
        AppPermission.dbCategoryUpdateDefaultFrom,

        // DB Changes — types
        AppPermission.dbTypeInsert,
        AppPermission.dbTypeUpdate,
        AppPermission.dbTypeDelete,
        AppPermission.dbTypeToggleActive,

        // Get Data — transactions
        AppPermission.getTransactionList,
        AppPermission.getTransactionSearch,
        AppPermission.getTransactionActiveMonths,
        AppPermission.getTransactionSuggestedCategories,

        // Get Data — categories
        AppPermission.getCategoryList,
        AppPermission.getCategoryById,
        AppPermission.getCategorySearch,
        AppPermission.getCategoryBalances,
        AppPermission.getCategoryBalanceById,
        AppPermission.getCategoryBalanceByDate,
        AppPermission.getCategoryBalanceByMonth,
        AppPermission.getCategoryBalanceByMonthUpToDate,
        AppPermission.getCategoryBalanceByBehaviour,
        AppPermission.getCategoryBalanceByType,
        AppPermission.getCategoryExists,
        AppPermission.getCategoryGrouped,

        // Get Data — types
        AppPermission.getTypeList,
        AppPermission.getTypeById,
        AppPermission.getTypeBalance,
        AppPermission.getTypeCanDelete,
        AppPermission.getTypeExists,

        // Settings
        AppPermission.getShowInactiveRecords,
        AppPermission.getExportToExcel,
        AppPermission.getChangeTheme,
      },

      // User: can add transactions, view everything they're shown, and search
      UserRole.user: {
        // Pages
        AppPermission.pageHomeBalance,
        AppPermission.pageHomePnl,
        AppPermission.pageHomeTransactions,
        AppPermission.pageTransactionForm,
        AppPermission.pageTransactionDetail,
        AppPermission.pageCategoryTransactions,
        AppPermission.pageSearch,
        AppPermission.pageCategoryList,
        AppPermission.pageCategoryDetail,
        AppPermission.pageTypeList,
        AppPermission.pageTypeDetail,
        AppPermission.pageAppNotes,

        // DB Changes — transactions (can add only)
        AppPermission.dbTransactionSave,

        // Get Data — all read access
        AppPermission.getTransactionList,
        AppPermission.getTransactionSearch,
        AppPermission.getTransactionActiveMonths,
        AppPermission.getTransactionSuggestedCategories,
        AppPermission.getCategoryList,
        AppPermission.getCategoryById,
        AppPermission.getCategorySearch,
        AppPermission.getCategoryBalances,
        AppPermission.getCategoryBalanceById,
        AppPermission.getCategoryBalanceByDate,
        AppPermission.getCategoryBalanceByMonth,
        AppPermission.getCategoryBalanceByMonthUpToDate,
        AppPermission.getCategoryBalanceByBehaviour,
        AppPermission.getCategoryBalanceByType,
        AppPermission.getCategoryGrouped,
        AppPermission.getTypeList,
        AppPermission.getTypeById,
        AppPermission.getTypeBalance,

        // Settings
        AppPermission.getChangeTheme,
      },

      // Guest: read-only — can view balances and search but cannot add anything
      UserRole.guest: {
        // Pages
        AppPermission.pageHomeBalance,
        AppPermission.pageHomePnl,
        AppPermission.pageHomeTransactions,
        AppPermission.pageSearch,
        AppPermission.pageCategoryList,
        AppPermission.pageCategoryDetail,
        AppPermission.pageTypeList,
        AppPermission.pageTypeDetail,

        // Get Data — balances and lists only
        AppPermission.getTransactionList,
        AppPermission.getTransactionSearch,
        AppPermission.getTransactionActiveMonths,
        AppPermission.getCategoryList,
        AppPermission.getCategoryById,
        AppPermission.getCategorySearch,
        AppPermission.getCategoryBalances,
        AppPermission.getCategoryBalanceById,
        AppPermission.getCategoryBalanceByDate,
        AppPermission.getCategoryBalanceByMonth,
        AppPermission.getCategoryBalanceByMonthUpToDate,
        AppPermission.getCategoryBalanceByBehaviour,
        AppPermission.getCategoryBalanceByType,
        AppPermission.getCategoryGrouped,
        AppPermission.getTypeList,
        AppPermission.getTypeById,
        AppPermission.getTypeBalance,
      },
    });
  }

  /// Checks if the current user has a specific permission.
  bool can(AppPermission permission) {
    return _rolePermissions[_currentRole]?.contains(permission) ?? false;
  }

  /// Verifies if the password for a given role is correct.
  bool verifyPassword(UserRole role, String password) {
    if (role != UserRole.admin && role != UserRole.powerUser) return true;
    return _rolePasswords[role] == password;
  }

  /// Updates the password for a given role and persists it.
  Future<void> updatePassword(UserRole role, String newPassword) async {
    if (role != UserRole.admin && role != UserRole.powerUser) return;
    _rolePasswords[role] = newPassword;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('password_${role.name}', newPassword);
    notifyListeners();
  }

  /// Checks if a specific role has a specific permission.
  bool roleHasPermission(UserRole role, AppPermission permission) {
    return _rolePermissions[role]?.contains(permission) ?? false;
  }

  /// Switches the current user role.
  Future<void> setRole(UserRole role) async {
    _currentRole = role;
    notifyListeners();
  }

  /// Attempts to authenticate with biometrics.
  Future<bool> authenticateWithBiometrics({String reason = 'Authenticate to continue'}) async {
    try {
      final canAuthenticateWithBiometrics = await _localAuth.canCheckBiometrics;
      final canAuthenticate = canAuthenticateWithBiometrics || await _localAuth.isDeviceSupported();

      if (!canAuthenticate) return false;

      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException catch (e) {
      debugPrint("Error using biometrics: $e");
      return false;
    }
  }

  /// Toggles the app-wide lock setting.
  Future<void> setAppLockEnabled(bool enabled) async {
    _appLockEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('app_lock_enabled', enabled);
    notifyListeners();
  }

  /// Locks the app if app lock is enabled.
  void lockApp() {
    if (_appLockEnabled && !_isAppLocked) {
      _isAppLocked = true;
      notifyListeners();
    }
  }

  /// Unlocks the app.
  void unlockApp() {
    if (_isAppLocked) {
      _isAppLocked = false;
      notifyListeners();
    }
  }

  /// Toggles a permission for a specific role (Admin only action).
  Future<void> togglePermission(UserRole role, AppPermission permission) async {
    if (role == UserRole.admin) return; // Admin permissions are immutable

    final permissions = _rolePermissions[role] ?? {};
    if (permissions.contains(permission)) {
      permissions.remove(permission);
    } else {
      permissions.add(permission);
    }
    _rolePermissions[role] = permissions;

    await _savePermissions();
    notifyListeners();
  }

  /// Persists custom permissions to local storage.
  Future<void> _savePermissions() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, List<String>> serialized = {};

    _rolePermissions.forEach((role, permissions) {
      if (role != UserRole.admin) {
        serialized[role.name] = permissions.map((p) => p.name).toList();
      }
    });

    await prefs.setString('role_permissions', jsonEncode(serialized));
  }

  /// Loads persisted role and permissions.
  Future<void> loadAuthData() async {
    final prefs = await SharedPreferences.getInstance();

    // Always start with the 'user' role for security reasons.
    _currentRole = UserRole.user;

    // Load custom permissions (stored names are matched against the current enum).
    final permissionsJson = prefs.getString('role_permissions');
    if (permissionsJson != null) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(permissionsJson);
        decoded.forEach((roleName, permissionNames) {
          final role = UserRole.values.firstWhere((e) => e.name == roleName);
          final Set<AppPermission> permissions = (permissionNames as List)
              .map((name) {
                try {
                  return AppPermission.values.firstWhere((p) => p.name == name);
                } catch (_) {
                  return null; // Ignore obsolete permission names gracefully
                }
              })
              .whereType<AppPermission>()
              .toSet();
          _rolePermissions[role] = permissions;
        });
      } catch (e) {
        debugPrint("Error loading permissions: $e");
        // Fallback to defaults already initialized in the constructor
      }
    }

    // Load custom passwords
    for (final role in [UserRole.admin, UserRole.powerUser]) {
      final savedPassword = prefs.getString('password_${role.name}');
      if (savedPassword != null) {
        _rolePasswords[role] = savedPassword;
      }
    }

    // Load app lock settings
    _appLockEnabled = prefs.getBool('app_lock_enabled') ?? false;
    if (_appLockEnabled) {
      _isAppLocked = true;
    }

    notifyListeners();
  }
}

/// An exception thrown when a user attempts an action without the required permission.
class SecurityException implements Exception {
  final String message;
  final AppPermission? permission;

  SecurityException(this.message, {this.permission});

  @override
  String toString() {
    if (permission != null) {
      return "SecurityException: $message (Required permission: ${permission!.name})";
    }
    return "SecurityException: $message";
  }
}
