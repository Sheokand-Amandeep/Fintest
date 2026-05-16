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

/// A comprehensive list of all delegatable rights within the app.
enum AppPermission {
  // Transactions
  viewTransactionDescription,
  addTransaction,
  updateTransaction,
  deleteTransaction,
  changeTransactionActiveStatus,
  searchTransaction,
  bulkActivateTransactions,
  multiSelectTransaction,

  // Category
  viewCategoryBalancePnl,
  viewCategoryBalanceView,
  viewCategoryBalanceDetail,
  viewCategoryDescription,
  createCategory,
  updateCategory,
  deleteCategory,
  changeCategoryActiveStatus,
  setRelatedTransactionsActive,
  bulkActivateCategories,
  multiSelectCategory,

  // Type
  createType,
  updateType,
  deleteType,
  changeTypeActiveStatus,
  viewTypeBalanceDetail,
  viewTypeBalanceList,
  multiSelectType,

  // Menu
  showInactiveRecords,
  changeTheme,
  viewAppNotes,
  changeAppNotes,
  exportToExcel,
  importFromExcel,

  // General
  changeTabOrder,

  // Advanced Deletions
  deleteCategoryWithTransactions,
  deleteTypeWithCategories,
  toggleCategoryActive,
  toggleTypeActive,
  toggleTransactionActive,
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
      UserRole.admin: Set.from(AppPermission.values),
      UserRole.powerUser: {
        AppPermission.viewTransactionDescription,
        AppPermission.addTransaction,
        AppPermission.updateTransaction,
        AppPermission.deleteTransaction,
        AppPermission.changeTransactionActiveStatus,
        AppPermission.searchTransaction,
        AppPermission.multiSelectTransaction,
        AppPermission.viewCategoryBalancePnl,
        AppPermission.viewCategoryBalanceView,
        AppPermission.viewCategoryBalanceDetail,
        AppPermission.viewCategoryDescription,
        AppPermission.createCategory,
        AppPermission.updateCategory,
        AppPermission.changeCategoryActiveStatus,
        AppPermission.multiSelectCategory,
        AppPermission.viewTypeBalanceDetail,
        AppPermission.viewTypeBalanceList,
        AppPermission.multiSelectType,
        AppPermission.showInactiveRecords,
        AppPermission.changeTheme,
        AppPermission.viewAppNotes,
        AppPermission.exportToExcel,
        AppPermission.bulkActivateTransactions,
        AppPermission.bulkActivateCategories,
      },
      UserRole.user: {
        AppPermission.addTransaction,
        AppPermission.viewCategoryBalanceView,
        AppPermission.viewTypeBalanceList,
        AppPermission.searchTransaction,
        AppPermission.changeTheme,
        AppPermission.viewAppNotes,
        AppPermission.multiSelectTransaction,
        AppPermission.multiSelectCategory,
        AppPermission.multiSelectType,
      },
      UserRole.guest: {
        AppPermission.viewCategoryBalanceView,
        AppPermission.viewTypeBalanceList,
        AppPermission.searchTransaction,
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

  /// Switches the current user role and persists it.
  Future<void> setRole(UserRole role) async {
    _currentRole = role;
    notifyListeners();
  }

  /// Attempts to authenticate with biometrics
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

  /// Toggles the app-wide lock setting
  Future<void> setAppLockEnabled(bool enabled) async {
    _appLockEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('app_lock_enabled', enabled);
    notifyListeners();
  }

  /// Locks the app if app lock is enabled
  void lockApp() {
    if (_appLockEnabled && !_isAppLocked) {
      _isAppLocked = true;
      notifyListeners();
    }
  }

  /// Unlocks the app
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
      if (role != UserRole.admin) { // Don't bother saving admin's full set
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

    // Load custom permissions
    final permissionsJson = prefs.getString('role_permissions');
    if (permissionsJson != null) {
      try {
        final Map<String, dynamic> decoded = jsonDecode(permissionsJson);
        decoded.forEach((roleName, permissionNames) {
          final role = UserRole.values.firstWhere((e) => e.name == roleName);
          final Set<AppPermission> permissions = (permissionNames as List)
              .map((name) => AppPermission.values.firstWhere((p) => p.name == name))
              .toSet();
          _rolePermissions[role] = permissions;
        });
      } catch (e) {
        debugPrint("Error loading permissions: $e");
        // Fallback to defaults already initialized in constructor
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
