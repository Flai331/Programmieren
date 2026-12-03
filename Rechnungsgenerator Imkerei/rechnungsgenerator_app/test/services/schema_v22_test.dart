import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v22 — auf einer Datenbank, die schon Völker trägt.
///
/// Dazu kommt eine Spalte: `hives.kind`, die Art des Volkes. Die
/// bestehenden Völker behalten alles und haben vorerst keine Art — genau
/// wie damals beim Aufstellungsort (v4).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 5, 2, 9);

  /// Eine Datenbank im Stand v21 — mit einem Volk, das bleiben muss.
  Future<Database> v21() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 21));
    addTearDown(db.close);
    // Die Tabelle, wie sie vor dem Schritt aussah: ohne `kind`.
    await db.execute('''
      CREATE TABLE hives (
        id TEXT PRIMARY KEY,
        number INTEGER,
        name TEXT,
        qr_id TEXT UNIQUE,
        queen_year INTEGER,
        queen_origin TEXT,
        location TEXT,
        position TEXT,
        status TEXT DEFAULT 'aktiv',
        notes TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.insert('hives', {
      'id': 'v1',
      'number': 7,
      'name': null,
      'qr_id': 'hive-abc',
      'queen_year': 2025,
      'queen_origin': 'eigene Nachzucht',
      'location': 'Hausstand',
      'position': 'Reihe 2',
      'status': 'aktiv',
      'notes': 'sanft',
      'created_at': jetzt.toIso8601String(),
    });
    return db;
  }

  Future<Set<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return reihen.map((r) => r['name'] as String).toSet();
  }

  test('vorher fehlt die Spalte – sonst prüft der Test nichts', () async {
    final db = await v21();
    expect(await spalten(db, 'hives'), isNot(contains('kind')));
  });

  test('kind entsteht, und das Volk behält alles andere', () async {
    final db = await v21();

    await DatabaseService().upgradeForTests(db, 21);

    expect(await spalten(db, 'hives'), contains('kind'));
    final volk = HiveModel.fromMap((await db.query('hives')).single);
    expect(volk.kind, isNull, reason: 'noch hat niemand eine Art gesagt');
    expect(volk.number, 1,
        reason: 'der Schritt auf v24 zählt je Stand neu, und am Hausstand '
            'steht nur dieses eine Volk');
    expect(volk.location, 'Hausstand');
    expect(volk.position, 'Reihe 2');
    expect(volk.queenYear, 2025);
    expect(volk.notes, 'sanft');
  });

  test('eine Art lässt sich danach schreiben und lesen', () async {
    final db = await v21();
    await DatabaseService().upgradeForTests(db, 21);

    await db.update('hives', {'kind': HiveKinds.nucleus},
        where: 'id = ?', whereArgs: ['v1']);

    final volk = HiveModel.fromMap((await db.query('hives')).single);
    expect(volk.kind, 'Ableger');
  });

  test('zweimal heraufziehen tut nichts', () async {
    // Ein zweites ALTER TABLE auf dieselbe Spalte bricht ab – das stünde
    // auf seinem Gerät mitten im Start.
    final db = await v21();

    await DatabaseService().upgradeForTests(db, 21);
    await db.update('hives', {'kind': HiveKinds.production},
        where: 'id = ?', whereArgs: ['v1']);
    await DatabaseService().upgradeForTests(db, 21);

    final volk = HiveModel.fromMap((await db.query('hives')).single);
    expect(volk.kind, 'Wirtschaftsvolk',
        reason: 'der zweite Durchlauf hat die Art nicht weggeworfen');
  });

  test('ohne Völker-Tabelle läuft der Schritt durch', () async {
    // Nicht jede Datenbank, die heraufzieht, trägt schon alle Tabellen –
    // die Migrationstests bauen absichtlich nur das, was sie prüfen. Ein
    // Schritt darf daran nicht abbrechen, sonst steht der Imker beim Start
    // vor einem Fehler statt vor seiner App.
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 21));
    addTearDown(db.close);

    await DatabaseService().upgradeForTests(db, 21);

    expect(await spalten(db, 'hives'), isEmpty, reason: 'die gibt es nicht');
  });

  test('ein frisch angelegtes Schema hat die Spalte gleich', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(db.close);

    await DatabaseService().createSchemaForTests(db);

    expect(await spalten(db, 'hives'), contains('kind'));
  });
}
