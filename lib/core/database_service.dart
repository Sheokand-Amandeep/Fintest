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
    String path = join(dbPath, 'app_database.db');

    return await openDatabase(
      path,
      version: 7,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE category ADD COLUMN startvalue REAL DEFAULT 0');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE category ADD COLUMN upiId TEXT');
      await db.execute('ALTER TABLE category ADD COLUMN defaultToCategoryId INTEGER');
      await db.execute('ALTER TABLE category ADD COLUMN defaultFromCategoryId INTEGER');
    }
    if (oldVersion < 4) {
      // Create type table
      await db.execute('''
        CREATE TABLE type (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT,
          behaviour TEXT,
          isMyAccount INTEGER DEFAULT 0,
          showQR INTEGER DEFAULT 0,
          showUPI INTEGER DEFAULT 0
        )
      ''');

      // Insert default types
      await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, showQR, showUPI) VALUES (1, 'Real Account', 'General', 1, 1, 1)");
      await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, showQR, showUPI) VALUES (2, 'Expense', 'Debtor', 0, 0, 0)");
      await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, showQR, showUPI) VALUES (3, 'Income', 'Creditor', 0, 0, 0)");
      await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, showQR, showUPI) VALUES (4, 'Person', 'General', 0, 1, 1)");

      // Add typeId column to category
      await db.execute('ALTER TABLE category ADD COLUMN typeId INTEGER REFERENCES type(id)');

      // Migrate existing data
      // CategoryType enum names were: real, expense, income, person
      await db.execute("UPDATE category SET typeId = 1 WHERE type = 'real'");
      await db.execute("UPDATE category SET typeId = 2 WHERE type = 'expense'");
      await db.execute("UPDATE category SET typeId = 3 WHERE type = 'income'");
      await db.execute("UPDATE category SET typeId = 4 WHERE type = 'person'");
    }
    if (oldVersion < 5) {
      await db.execute('ALTER TABLE type ADD COLUMN isActive INTEGER DEFAULT 1');
    }
    if (oldVersion < 6) {
      await db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_type_name ON type(name)');
    }
    if (oldVersion < 7) {
      // Add new upi column
      await db.execute('ALTER TABLE type ADD COLUMN upi INTEGER DEFAULT 0');
      // Merge showQR and showUPI logic: if either was enabled, enable upi.
      await db.execute('UPDATE type SET upi = 1 WHERE showQR = 1 OR showUPI = 1');
    }
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE type (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE,
        behaviour TEXT,
        isMyAccount INTEGER DEFAULT 0,
        upi INTEGER DEFAULT 0,
        isActive INTEGER DEFAULT 1
      )
    ''');

    // Insert default types for fresh install
    await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, upi) VALUES (1, 'Real Account', 'General', 1, 1)");
    await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, upi) VALUES (2, 'Expense', 'Debtor', 0, 0)");
    await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, upi) VALUES (3, 'Income', 'Creditor', 0, 0)");
    await db.execute("INSERT INTO type (id, name, behaviour, isMyAccount, upi) VALUES (4, 'Person', 'General', 0, 1)");

    await db.execute('''
      CREATE TABLE category (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE,
        typeId INTEGER,
        type TEXT, -- Keeping for backward compatibility or migration if needed
        startvalue REAL DEFAULT 0,
        description TEXT,
        upiId TEXT,
        defaultToCategoryId INTEGER,
        defaultFromCategoryId INTEGER,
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
        type TEXT,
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
  }
}
