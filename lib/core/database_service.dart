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
      version: 1,
      onCreate: _onCreate,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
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

    await db.execute('''
      CREATE TABLE category (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE,
        typeId INTEGER,
        description TEXT,
        upiId TEXT,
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
  }
}
