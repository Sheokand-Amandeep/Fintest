import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:fintracker/shared/services/database_service.dart';
import 'package:fintracker/section_settings/category/category_controller.dart';

void main() {
  sqfliteFfiInit();

  late dynamic db;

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
        isActive INTEGER,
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
        isActive INTEGER,
        createdAt TEXT,
        updatedAt TEXT
      )
    ''');
        },
      ),
    );

    await DatabaseService.setTestDatabase(db);
  });

  tearDownAll(() async {
    await db.close();
  });

  test('getCategories returns empty when DB has no categories', () async {
    final controller = CategoryController();
    final categories = await controller.getCategories();
    expect(categories, isEmpty);
  });
}

