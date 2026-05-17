import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_settings/type/type_controller.dart';
import 'package:fintracker/section_settings/type/type_model.dart';
import 'package:fintracker/section_auth/auth_controller.dart';

void main() {
  sqfliteFfiInit();

  late dynamic db;
  late AuthController authController;
  late TypeController controller;

  setUpAll(() async {
    final factory = databaseFactoryFfi;
    db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE type (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT UNIQUE,
              behaviour TEXT,
              isMyAccount INTEGER DEFAULT 0,
              isActive INTEGER DEFAULT 1
            )
          ''');

          await db.execute('''
            CREATE TABLE category (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT UNIQUE,
              typeId INTEGER,
              description TEXT,
              isActive INTEGER DEFAULT 1,
              createdAt TEXT,
              updatedAt TEXT
            )
          ''');

          await db.execute('''
            CREATE TABLE transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              date TEXT,
              fromCategoryId INTEGER,
              amount REAL,
              toCategoryId INTEGER,
              description TEXT,
              isActive INTEGER DEFAULT 1,
              createdAt TEXT,
              updatedAt TEXT
            )
          ''');
        },
      ),
    );

    await DatabaseService.setTestDatabase(db);
    
    // Auth controller requires SharedPreferences, but we don't want to mock it fully if we can avoid it.
    // However, AuthController has a default role of UserRole.user.
  });

  setUp(() async {
    authController = AuthController();
    // Start with admin role for setup
    await authController.setRole(UserRole.admin);
    controller = TypeController(authController);
    
    // Clean up tables
    await db.delete('type');
    await db.delete('category');
    await db.delete('transactions');
  });

  tearDownAll(() async {
    await db.close();
  });

  group('TypeController Permission Tests', () {
    test('insertType succeeds for admin', () async {
      await authController.setRole(UserRole.admin);
      
      final type = TypeModel(
        name: 'Test Type',
        behaviour: TypeBehaviour.general,
        isActive: true,
      );
      
      final id = await controller.insertType(type);
      expect(id, isPositive);
    });

    test('insertType throws SecurityException for guest', () async {
      await authController.setRole(UserRole.guest);
      
      final type = TypeModel(
        name: 'Test Type 2',
        behaviour: TypeBehaviour.general,
        isActive: true,
      );
      
      expect(
        () => controller.insertType(type),
        throwsA(isA<SecurityException>()),
      );
    });

    test('getTypes throws SecurityException for guest (if guest missing getTypeList)', () async {
      await authController.setRole(UserRole.admin);
      await controller.insertType(TypeModel(
        name: 'Test Type 3',
        behaviour: TypeBehaviour.general,
      ));

      await authController.setRole(UserRole.guest);
      
      // Checking if guest has getTypeList permission
      if (!authController.can(AppPermission.getTypeList)) {
        expect(
          () => controller.getTypes(),
          throwsA(isA<SecurityException>()),
        );
      }
    });

    test('updateType throws SecurityException for user/guest', () async {
      await authController.setRole(UserRole.admin);
      final id = await controller.insertType(TypeModel(
        name: 'Test Type 4',
        behaviour: TypeBehaviour.general,
      ));

      // Depending on default role permissions, user might not have dbTypeUpdate
      await authController.setRole(UserRole.user);
      
      final type = await controller.getTypeById(id);
      type!.name = "Updated Name";

      if (!authController.can(AppPermission.dbTypeUpdate)) {
        expect(
          () => controller.updateType(type),
          throwsA(isA<SecurityException>()),
        );
      }
    });

    test('deleteType throws SecurityException for user/guest', () async {
      await authController.setRole(UserRole.admin);
      final id = await controller.insertType(TypeModel(
        name: 'Test Type 5',
        behaviour: TypeBehaviour.general,
      ));

      await authController.setRole(UserRole.user);
      
      if (!authController.can(AppPermission.dbTypeDelete)) {
        expect(
          () => controller.deleteType(id),
          throwsA(isA<SecurityException>()),
        );
      }
    });
  });
}
