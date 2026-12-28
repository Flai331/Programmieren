import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v47 — die Prüfzeile bekommt ihr eigenes Ziel.
///
/// Geprüft wird nicht der Schritt für sich (das tut
/// `bar_to_six_migration_test.dart`), sondern dass er beim Hochziehen
/// **auch gerufen wird**: Ein Schritt, der in `_onUpgrade` fehlt, lässt
/// bestehende Geräte mit der alten Tabelle zurück, und das fällt erst auf,
/// wenn jemand am Gerät ein Ziel setzt und die App abstürzt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<List<String>> spalten(Database db) async {
    final reihen = await db.rawQuery("PRAGMA table_info('device_test_marks')");
    return [for (final r in reihen) r['name'] as String];
  }

  /// Eine Datenbank im Stand v46: die Tabelle ohne `screen`, mit einem
  /// Haken darin — so, wie sie auf einem Gerät mit Build 136 steht.
  Future<Database> v46() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 46),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    await db.execute('DROP TABLE device_test_marks');
    await db.execute('''
      CREATE TABLE device_test_marks (
        line TEXT PRIMARY KEY,
        checked INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        photos TEXT,
        changed_at TEXT
      )
    ''');
    await db.insert('device_test_marks', {
      'line': '42',
      'checked': 1,
      'note': 'Lief durch',
      'photos': '[]',
      'changed_at': '2026-12-20T10:00:00.000',
    });
    return db;
  }

  test('das Hochziehen auf v47 ergänzt die Spalte', () async {
    final db = await v46();
    expect(await spalten(db), isNot(contains('screen')),
        reason: 'Vorher hat die Tabelle die Spalte nicht');

    await DatabaseService().upgradeForTests(db, 46);

    expect(await spalten(db), contains('screen'),
        reason: 'Der Schritt für v47 muss in _onUpgrade stehen');
  });

  test('der Haken von vorher steht noch da', () async {
    final db = await v46();
    await DatabaseService().upgradeForTests(db, 46);

    final reihen = await db.query('device_test_marks');
    expect(reihen.length, 1, reason: 'Nichts wird dabei weggeworfen');
    expect(reihen.first['note'], 'Lief durch',
        reason: 'Die Notiz übersteht das Hochziehen');
    expect(reihen.first['screen'], isNull,
        reason: 'Ohne eigenes Ziel bleibt die neue Spalte leer');
  });

  test('frisch angelegt bringt die Spalte schon mit', () async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: DatabaseService.schemaVersion),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);

    expect(await spalten(db), contains('screen'),
        reason: 'Wer neu installiert, braucht keinen Wanderungsschritt');
  });
}
