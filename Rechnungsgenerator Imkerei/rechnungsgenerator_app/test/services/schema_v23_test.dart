import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v23 — auf einer Datenbank, die schon Eimer trägt.
///
/// Zwei Spalten kommen dazu: `honey_buckets.position`, der Platz am Ort,
/// und `honey_buckets.price_total`, der Kaufpreis. Die bestehenden Eimer
/// behalten alles; ein Platz und ein Preis stehen erst da, wenn sie
/// eingetragen werden.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 7, 14, 18);

  /// Eine Datenbank im Stand v22 — mit einem Eimer, der bleiben muss.
  Future<Database> v22() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 22));
    addTearDown(db.close);
    // Die Tabelle, wie sie vor dem Schritt aussah: ohne Platz und Preis.
    await db.execute('''
      CREATE TABLE honey_buckets (
        id TEXT PRIMARY KEY,
        code TEXT UNIQUE,
        number INTEGER,
        variety TEXT,
        variety_name TEXT,
        origin TEXT,
        origin_name TEXT,
        beekeeper TEXT,
        harvest_date TEXT,
        bucket_size_kg REAL,
        filled_kg REAL,
        water_content REAL,
        state TEXT,
        crystallization TEXT,
        location TEXT,
        label_photo TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.insert('honey_buckets', {
      'id': 'b1',
      'code': 'SO-26-042',
      'number': 42,
      'variety': HoneyVarieties.summer,
      'origin': HoneyOrigins.bought,
      'beekeeper': 'Imkerei Degen',
      'harvest_date': jetzt.toIso8601String(),
      'bucket_size_kg': 25.0,
      'filled_kg': 24.5,
      'water_content': 16.8,
      'state': HoneyStates.readyToBottle,
      'location': 'Keller',
      'note': 'erster Schleudergang',
      'created_at': jetzt.toIso8601String(),
    });
    return db;
  }

  Future<Set<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return reihen.map((r) => r['name'] as String).toSet();
  }

  test('vorher fehlen die Spalten – sonst prüft der Test nichts', () async {
    final db = await v22();
    final vorher = await spalten(db, 'honey_buckets');
    expect(vorher, isNot(contains('position')));
    expect(vorher, isNot(contains('price_total')));
  });

  test('Platz und Preis entstehen, der Eimer behält alles andere',
      () async {
    final db = await v22();

    await DatabaseService().upgradeForTests(db, 22);

    final nachher = await spalten(db, 'honey_buckets');
    expect(nachher, contains('position'));
    expect(nachher, contains('price_total'));

    final eimer =
        HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.position, isNull, reason: 'noch hat niemand den Platz gesagt');
    expect(eimer.priceTotal, isNull, reason: 'und keinen Preis');
    expect(eimer.code, 'SO-26-042');
    expect(eimer.location, 'Keller');
    expect(eimer.beekeeper, 'Imkerei Degen');
    expect(eimer.filledKg, 24.5);
    expect(eimer.note, 'erster Schleudergang');
  });

  test('Platz und Preis lassen sich danach schreiben und lesen', () async {
    final db = await v22();
    await DatabaseService().upgradeForTests(db, 22);

    await db.update('honey_buckets', {'position': 'Regal 1', 'price_total': 171.5},
        where: 'id = ?', whereArgs: ['b1']);

    final eimer =
        HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.position, 'Regal 1');
    expect(eimer.placeLabel, 'Keller · Regal 1');
    expect(eimer.priceTotal, 171.5);
    expect(eimer.pricePerKg, closeTo(7.0, 0.001),
        reason: '171,50 € auf 24,5 kg');
  });

  test('zweimal heraufziehen tut nichts', () async {
    // Ein zweites ALTER TABLE auf dieselbe Spalte bricht ab – das stünde
    // auf seinem Gerät mitten im Start.
    final db = await v22();

    await DatabaseService().upgradeForTests(db, 22);
    await db.update('honey_buckets', {'position': 'Regal 1'},
        where: 'id = ?', whereArgs: ['b1']);
    await DatabaseService().upgradeForTests(db, 22);

    final eimer =
        HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.position, 'Regal 1',
        reason: 'der zweite Durchlauf hat den Platz nicht weggeworfen');
  });

  test('ohne Eimer-Tabelle läuft der Schritt durch', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 22));
    addTearDown(db.close);

    await DatabaseService().upgradeForTests(db, 22);

    expect(await spalten(db, 'honey_buckets'), isEmpty,
        reason: 'die gibt es nicht');
  });

  test('ein frisch angelegtes Schema hat die Spalten gleich', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(db.close);

    await DatabaseService().createSchemaForTests(db);

    final spalte = await spalten(db, 'honey_buckets');
    expect(spalte, contains('position'));
    expect(spalte, contains('price_total'));
  });
}
