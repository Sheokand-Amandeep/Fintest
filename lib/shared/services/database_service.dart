import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// A service class that handles SQLite database initialization and management.
///
/// This class follows the singleton pattern to ensure only one database instance exists
/// throughout the application lifecycle.
class DatabaseService {
  static const String _databaseName = 'app_database_v2.db';
  static const int _databaseVersion = 2;

  static Database? _database;

  /// Returns the singleton database instance.
  ///
  /// If the database is not initialized, it triggers the initialization process.
  static Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  /// Testing helper: allow tests to inject an in-memory database.
  ///
  /// This is useful for unit testing database-dependent logic without affecting the actual file.
  static Future<void> setTestDatabase(Database db) async {
    _database = db;
  }

  /// Initializes the SQLite database.
  ///
  /// Sets the database path, version, and configures foreign keys.
  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _databaseName);

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        // Enforce foreign key constraints.
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  /// Creates indexes on frequently queried columns to improve performance.
  ///
  /// Indexes are created for active status, dates, and category references to speed up
  /// balance calculations and transaction filtering.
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
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_active_date ON transactions(isActive, date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_to_active_date ON transactions(toCategoryId, isActive, date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_tx_from_active_date ON transactions(fromCategoryId, isActive, date)',
    );
    // Category: indexed for type and active filtering
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cat_typeId ON category(typeId)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cat_active ON category(isActive)',
    );
  }

  /// Callback function triggered when the database is created for the first time.
  ///
  /// Defines the schema for 'type', 'category', and 'transactions' tables.
  static Future<void> _onCreate(Database db, int version) async {
    // Table for transaction types (e.g., Asset, Liability, Income, Expense).
    await db.execute('''
      CREATE TABLE type (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE,
        behaviour TEXT,
        isMyAccount INTEGER DEFAULT 0,
        isActive INTEGER DEFAULT 1
      )
    ''');

    // Table for categories (e.g., Groceries, Salary, Savings).
    await db.execute('''
      CREATE TABLE category (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE,
        typeId INTEGER,
        description TEXT,
        upiId TEXT,
        defaultToCategoryId INTEGER,
        defaultFromCategoryId INTEGER,
        isActive INTEGER,
        createdAt TEXT,
        updatedAt TEXT,
        FOREIGN KEY(typeId) REFERENCES type(id),
        FOREIGN KEY(defaultToCategoryId) REFERENCES category(id),
        FOREIGN KEY(defaultFromCategoryId) REFERENCES category(id)
      )
    ''');

    // Table for individual financial transactions.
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

  /// Callback function triggered when the database version is upgraded.
  ///
  /// Handles migrations and schema changes between versions.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _addColumnIfMissing(db, 'category', 'upiId', 'TEXT');
      await _addColumnIfMissing(
        db,
        'category',
        'defaultToCategoryId',
        'INTEGER',
      );
      await _addColumnIfMissing(
        db,
        'category',
        'defaultFromCategoryId',
        'INTEGER',
      );
    }

    await _createIndexes(db);
  }

  static Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }
}
