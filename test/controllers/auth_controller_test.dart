import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'dart:convert';

void main() {
  group('AuthController Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Initial role is user and default permissions are set', () {
      final controller = AuthController();
      expect(controller.currentRole, equals(UserRole.user));
      expect(controller.can(AppPermission.pageHomeBalance), isTrue); 
      expect(controller.can(AppPermission.pageTypeForm), isFalse); // User cannot by default
    });

    test('Admin role has all permissions', () {
      final controller = AuthController();
      expect(controller.roleHasPermission(UserRole.admin, AppPermission.dbTypeDeleteWithCategories), isTrue);
    });

    test('loadAuthData parses optimized json correctly', () async {
      final controller = AuthController();
      SharedPreferences.setMockInitialValues({
        'role_permissions': jsonEncode({
          'guest': [AppPermission.pageHomeBalance.name, AppPermission.pageHomePnl.name]
        }),
      });
      await controller.loadAuthData();
      
      expect(controller.currentRole, equals(UserRole.user));
      expect(controller.roleHasPermission(UserRole.guest, AppPermission.pageHomeBalance), isTrue);
      expect(controller.roleHasPermission(UserRole.guest, AppPermission.pageHomePnl), isTrue);
      expect(controller.roleHasPermission(UserRole.guest, AppPermission.pageHomeTransactions), isFalse);
    });

    test('UserRole extension formats names correctly', () {
      expect(UserRole.admin.displayName, equals('Admin'));
      expect(UserRole.powerUser.displayName, equals('Power User'));
      expect(UserRole.user.displayName, equals('User'));
      expect(UserRole.guest.displayName, equals('Guest'));
    });
  });
}
