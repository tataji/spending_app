import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';
import '../domain/transaction.dart' as domain;

class Ledger {
  final Database db;
  Ledger._(this.db);
  static Future<Ledger> open() async {
    const secure = FlutterSecureStorage();
    var key = await secure.read(key: 'ledger-key-v1');
    final file = p.join(await getDatabasesPath(), 'spendmind.db');
    if (key == null) {
      if (await databaseExists(file)) throw StateError('Encrypted ledger key unavailable');
      final random = Random.secure();
      key = base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
      await secure.write(key: 'ledger-key-v1', value: key);
    }
    final db = await openDatabase(file, password: key, version: 1,
      onCreate: (d, version) async {
        await d.execute('CREATE TABLE transactions(id TEXT PRIMARY KEY, source_key TEXT UNIQUE NOT NULL, merchant TEXT NOT NULL, category TEXT NOT NULL, source TEXT NOT NULL, account TEXT NOT NULL, date TEXT NOT NULL, paise INTEGER NOT NULL CHECK(paise>0), direction TEXT NOT NULL CHECK(direction IN ("debit","credit")))');
        await d.execute('CREATE INDEX idx_dates ON transactions(date)');
        await d.execute('CREATE TABLE budgets(category TEXT PRIMARY KEY, paise INTEGER NOT NULL CHECK(paise>0))');
        await d.execute('CREATE TABLE merchant_rules(merchant TEXT PRIMARY KEY, category TEXT NOT NULL)');
      });
    final cipher = await db.rawQuery('PRAGMA cipher_version');
    if (cipher.isEmpty || cipher.first.values.first.toString().isEmpty) {
      await db.close(); throw StateError('SQLCipher unavailable');
    }
    return Ledger._(db);
  }
  Future<List<domain.Transaction>> all() async =>
    (await db.query('transactions', orderBy: 'date DESC, id')).map(domain.Transaction.fromMap).toList();
  Future<Map<String, int>> budgets() async =>
    {for (final r in await db.query('budgets')) r['category'] as String: r['paise'] as int};
  Future<Map<String, String>> rules() async =>
    {for (final r in await db.query('merchant_rules')) r['merchant'] as String: r['category'] as String};
  Future<void> add(List<domain.Transaction> rows) async {
    final learned = await rules();
    await db.transaction((tx) async {
      final batch = tx.batch();
      for (final row in rows) {
        final c = row.category == 'Other' ? learned[row.merchant.toLowerCase()] : null;
        batch.insert('transactions', (c == null ? row : row.withCategory(c)).toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);
    });
  }
  Future<void> recategorize(domain.Transaction t, String category) async {
    if (!domain.categories.contains(category)) throw ArgumentError('Unknown category');
    await db.transaction((tx) async {
      await tx.update('transactions', {'category': category}, where: 'id=?', whereArgs: [t.id]);
      if (t.source != 'demo') {
        await tx.insert('merchant_rules', {'merchant': t.merchant.toLowerCase(), 'category': category},
          conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
  Future<void> remove(String id) async {
    await db.delete('transactions', where: 'id=?', whereArgs: [id]);
  }
  Future<void> budget(String category, int paise) async {
    if (!domain.categories.contains(category)) throw ArgumentError('Unknown category');
    if (paise <= 0) { await db.delete('budgets', where:'category=?', whereArgs:[category]); return; }
    await db.insert('budgets', {'category': category, 'paise': paise}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  Future<void> clear() async {
    await db.transaction((tx) async {
      await tx.delete('transactions'); await tx.delete('budgets'); await tx.delete('merchant_rules');
    });
    await db.execute('VACUUM');
  }
}
