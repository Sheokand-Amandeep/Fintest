// import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// import 'package:path/path.dart';
// import 'dart:io';

// void main() async {
//   sqfliteFfiInit();
//   var db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  
//   await db.execute('''
//     CREATE TABLE type (
//       id INTEGER PRIMARY KEY AUTOINCREMENT,
//       name TEXT UNIQUE,
//       behaviour TEXT,
//       isMyAccount INTEGER DEFAULT 0,
//       isActive INTEGER DEFAULT 1
//     )
//   ''');
  
//   await db.execute('''
//     CREATE TABLE category (
//       id INTEGER PRIMARY KEY AUTOINCREMENT,
//       name TEXT UNIQUE,
//       typeId INTEGER,
//       description TEXT,
//       isActive INTEGER,
//       createdAt TEXT,
//       updatedAt TEXT,
//       FOREIGN KEY(typeId) REFERENCES type(id)
//     )
//   ''');

//   print("Tables created successfully");
  
//   try {
//     await db.rawQuery('SELECT t.upi FROM category t');
//     print("UPI query succeeded (unexpected)");
//   } catch (e) {
//     print("UPI query failed as expected: $e");
//   }

//   await db.close();
// }