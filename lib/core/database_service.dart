import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseService {
  static Database? _database;

  static Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    String dbPath = await getDatabasesPath();
    String path = join(dbPath, 'app_database_v2.db');

    return await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  static Future<void> _createIndexes(Database db) async {
    // Transactions: indexed for active + date filtering (used in every balance/PNL query)
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_active ON transactions(isActive)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_date ON transactions(date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_from ON transactions(fromCategoryId)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_to ON transactions(toCategoryId)',
    );
    // Category: indexed for type and active filtering
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cat_typeId ON category(typeId)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cat_active ON category(isActive)',
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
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
        updatedAt TEXT,
        FOREIGN KEY(typeId) REFERENCES type(id)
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
        updatedAt TEXT,
        FOREIGN KEY(fromCategoryId) REFERENCES category(id),
        FOREIGN KEY(toCategoryId) REFERENCES category(id)
      )
    ''');

    // Create performance indexes on first install
    await _createIndexes(db);
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {}
}
