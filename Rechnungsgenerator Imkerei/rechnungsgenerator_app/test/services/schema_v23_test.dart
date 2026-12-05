import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v23 — auf einer Datenbank, die schon Eimer trägt, und von
/// dort hinauf bis v27.
///
/// Zum Schritt v23 gehören `honey_buckets.position` (der Platz am Ort, seit
/// v27 weg) und `honey_buckets.price_total`, der Kaufpreis. Die bestehenden
/// Eimer behalten alles; ein Preis steht erst da, wenn er eingetragen wird.
/// Seit v27 hat der Eimer eine Platznummer ([HoneyBucketModel.placeNumber]),
/// und der Ort steht in der Ortsliste.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 7, 14, 18);

  /// Eine Datenbank im Stand v22 — mit einem Eimer, der bleiben muss, dazu
  /// die Tabellen, die die Wanderung auf v27 ebenfalls braucht.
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
    // Leer, aber da: die Wanderung liest beide Tabellen, auch wenn nichts
    // darin steht.
    await db.execute('''
      CREATE TABLE scan_codes (
        id TEXT PRIMARY KEY,
        value TEXT NOT NULL UNIQUE,
        source TEXT NOT NULL,
        kind TEXT NOT NULL,
        target TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE honey_bucket_events (
        id TEXT PRIMARY KEY,
        bucket_id TEXT NOT NULL,
        date TEXT NOT NULL,
        kind TEXT NOT NULL,
        location TEXT
      )
    ''');
    // Der Bericht der Wanderung landet hier; die Tabelle gibt es immer.
    await db.execute('''
      CREATE TABLE app_settings (
        name TEXT PRIMARY KEY,
        value TEXT NOT NULL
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
    expect(vorher, isNot(contains('place_number')));
  });

  test('Preis entsteht, der Eimer behält alles andere, der Platz wird Nummer',
      () async {
    final db = await v22();

    await DatabaseService().upgradeForTests(db, 22);

    final nachher = await spalten(db, 'honey_buckets');
    expect(nachher, contains('price_total'));
    expect(nachher, contains('place_number'));
    expect(nachher, isNot(contains('position')),
        reason: 'der Freitext Platz ist mit v27 weg');

    final eimer =
        HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.placeNumber, isNull, reason: 'noch hat niemand eine Nummer');
    expect(eimer.priceTotal, isNull, reason: 'und keinen Preis');
    expect(eimer.code, 'SO-26-042');
    expect(eimer.location, 'Keller');
    expect(eimer.beekeeper, 'Imkerei Degen');
    expect(eimer.filledKg, 24.5);
    expect(eimer.note, 'erster Schleudergang');
  });

  test('der Ort des Eimers steht danach in der Ortsliste', () async {
    final db = await v22();

    await DatabaseService().upgradeForTests(db, 22);

    final datenbank = DatabaseService()..databaseForTests = db;
    final orte = await PlaceService(datenbank).all();
    expect(orte.map((o) => o.name), ['Keller']);
  });

  test('Nummer und Preis lassen sich danach schreiben und lesen', () async {
    final db = await v22();
    await DatabaseService().upgradeForTests(db, 22);

    await db.update('honey_buckets', {'place_number': 2, 'price_total': 171.5},
        where: 'id = ?', whereArgs: ['b1']);

    final eimer =
        HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.placeNumber, 2);
    expect(eimer.placeLabel, 'Keller · 2');
    expect(eimer.priceTotal, 171.5);
    expect(eimer.pricePerKg, closeTo(7.0, 0.001),
        reason: '171,50 € auf 24,5 kg');
  });

  test('zweimal heraufziehen geht ohne Fehler und ohne Doppelspalte',
      () async {
    // Ein zweites ALTER TABLE auf dieselbe Spalte bricht ab – das stünde
    // auf seinem Gerät mitten im Start.
    final db = await v22();

    await DatabaseService().upgradeForTests(db, 22);
    await expectLater(DatabaseService().upgradeForTests(db, 22), completes);

    final preise = (await spalten(db, 'honey_buckets'))
        .where((s) => s == 'price_total')
        .length;
    expect(preise, 1);
    expect(await db.query('honey_buckets'), hasLength(1));
  });

  test('ein zweiter Durchlauf nimmt die Platznummer nicht weg', () async {
    final db = await v22();
    await DatabaseService().upgradeForTests(db, 22);
    await db.update('honey_buckets', {'place_number': 2},
        where: 'id = ?', whereArgs: ['b1']);

    await DatabaseService().upgradeForTests(db, 22);

    final eimer =
        HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.placeNumber, 2,
        reason: 'der zweite Durchlauf hat die Nummer nicht weggeworfen');
  });

  test('ohne Eimer-Tabelle läuft der Schritt durch', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 22));
    addTearDown(db.close);

    await expectLater(DatabaseService().upgradeForTests(db, 22), completes);

    expect(await spalten(db, 'honey_buckets'), isEmpty,
        reason: 'die gibt es nicht');
  });

  test('ein frisch angelegtes Schema hat die Spalten gleich', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(db.close);

    await DatabaseService().createSchemaForTests(db);

    final spalte = await spalten(db, 'honey_buckets');
    expect(spalte, contains('place_number'));
    expect(spalte, contains('price_total'));
    expect(spalte, isNot(contains('position')));
  });
}
