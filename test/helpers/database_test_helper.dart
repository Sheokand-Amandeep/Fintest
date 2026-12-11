import 'package:fintracker/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool _sqfliteFfiInitialized = false;

Future<Database> openTestDatabase() async {
  if (!_sqfliteFfiInitialized) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    _sqfliteFfiInitialized = true;
  }

  final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
  await DatabaseService.createSchemaForTesting(db);
  await DatabaseService.setTestDatabase(db);
  return db;
}

Future<void> closeTestDatabase(Database db) async {
  await db.close();
  DatabaseService.clearDatabaseForTesting();
}

Future<void> seedBasicFinanceData(Database db) async {
  await db.insert('type', {
    'id': 1,
    'name': 'Assets',
    'behaviour': 'general',
    'isMyAccount': 1,
    'isActive': 1,
  });
  await db.insert('type', {
    'id': 2,
    'name': 'Expenses',
    'behaviour': 'debtor',
    'isMyAccount': 0,
    'isActive': 1,
  });
  await db.insert('type', {
    'id': 3,
    'name': 'Credit Cards',
    'behaviour': 'creditor',
    'isMyAccount': 0,
    'isActive': 1,
  });

  await db.insert('category', {
    'id': 1,
    'name': 'Cash',
    'typeId': 1,
    'description': 'Wallet cash',
    'isActive': 1,
    'createdAt': '2026-01-01T00:00:00.000',
    'updatedAt': null,
  });
  await db.insert('category', {
    'id': 2,
    'name': 'Groceries',
    'typeId': 2,
    'description': 'Food expenses',
    'isActive': 1,
    'createdAt': '2026-01-01T00:00:00.000',
    'updatedAt': null,
  });
  await db.insert('category', {
    'id': 3,
    'name': 'Visa Card',
    'typeId': 3,
    'description': 'Credit card',
    'isActive': 1,
    'createdAt': '2026-01-01T00:00:00.000',
    'updatedAt': null,
  });
}
