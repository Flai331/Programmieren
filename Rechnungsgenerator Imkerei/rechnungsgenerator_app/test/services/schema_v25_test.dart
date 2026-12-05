import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v25 — auf einer Datenbank im Stand v24, und von dort
/// hinauf bis v27.
///
/// Zum Schritt v25 gehören `scan_codes.role` (die Rolle am gelernten Code,
/// seit v27 weg) und die Tabelle `bucket_timers` für die Uhren am Eimer.
/// Die Codes, die schon da sind, bleiben stehen; ein Schild ohne Ablauf
/// macht keinen Ort. Der Schritt auf v27 wandert zugleich den Platz des
/// Eimers in einen Ort mit Nummer ([PlaceMigration]).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 11, 24, 9);

  /// Eine Datenbank im Stand v24: `scan_codes` ohne Rolle, ein Eimer am
  /// Regal im Keller und ein gelernter Ort, der schon am Wärmeschrank klebt.
  Future<Database> v24() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 24));
    addTearDown(db.close);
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
    // Die Eimer-Tabelle wie im Stand v24: mit Platz (Freitext), ohne Nummer.
    await db.execute('''
      CREATE TABLE honey_buckets (
        id TEXT PRIMARY KEY,
        code TEXT UNIQUE NOT NULL,
        number INTEGER NOT NULL,
        variety TEXT NOT NULL,
        variety_name TEXT,
        origin TEXT,
        origin_name TEXT,
        beekeeper TEXT,
        harvest_date TEXT NOT NULL,
        bucket_size_kg REAL,
        filled_kg REAL NOT NULL,
        water_content REAL,
        state TEXT NOT NULL,
        crystallization TEXT,
        location TEXT,
        position TEXT,
        label_photo TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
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
    await db.insert('scan_codes', {
      'id': 'c1',
      'value': 'WS-QR-7',
      'source': ScanSources.qr,
      'kind': ScanKinds.place,
      'target': 'Wärmeschrank 1',
      'created_at': jetzt.toIso8601String(),
    });
    await db.insert('honey_buckets', {
      'id': 'b1',
      'code': 'SO-26-042',
      'number': 42,
      'variety': HoneyVarieties.summer,
      'harvest_date': jetzt.toIso8601String(),
      'filled_kg': 24.5,
      'state': HoneyStates.readyToBottle,
      'location': 'Keller',
      'position': 'Regal 1',
      'created_at': jetzt.toIso8601String(),
    });
    return db;
  }

  /// Die Spaltennamen einer Tabelle.
  Future<List<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return reihen.map((r) => r['name'] as String).toList();
  }

  Future<bool> tabelleDa(Database db, String name) async {
    final reihen = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [name]);
    return reihen.isNotEmpty;
  }

  /// Die Datenbank für den Dienst – und nach dem Test wieder abgegeben.
  DatabaseService datenbankFuer(Database db) {
    final datenbank = DatabaseService();
    datenbank.databaseForTests = db;
    addTearDown(() => datenbank.databaseForTests = null);
    return datenbank;
  }

  group('Von v24 heraufziehen', () {
    test('vorher gibt es weder Rolle noch Zielnummer – sonst prüft der Test '
        'nichts', () async {
      final db = await v24();
      expect(await spalten(db, 'scan_codes'), isNot(contains('role')));
      expect(await spalten(db, 'scan_codes'), isNot(contains('target_number')));
      expect(await tabelleDa(db, 'bucket_timers'), isFalse);
      expect(await spalten(db, 'honey_buckets'), contains('position'));
    });

    test('scan_codes hat danach keine Rolle mehr, dafür die Zielnummer',
        () async {
      final db = await v24();

      await DatabaseService().upgradeForTests(db, 24);

      expect(await spalten(db, 'scan_codes'), isNot(contains('role')),
          reason: 'die Rolle ist mit v27 an den Ort gewandert');
      expect(await spalten(db, 'scan_codes'), contains('target_number'));
    });

    test('der vorhandene Code bleibt stehen, ohne Fach', () async {
      final db = await v24();
      await DatabaseService().upgradeForTests(db, 24);
      final datenbank = datenbankFuer(db);

      final code = await datenbank.getScanCode('WS-QR-7');

      expect(code, isNotNull);
      expect(code!.target, 'Wärmeschrank 1');
      expect(code.targetNumber, isNull);
      expect(await PlaceService(datenbank).flowOf('Wärmeschrank 1'), isNull,
          reason: 'ohne Ablauf am Schild entsteht kein Ort');
      final namen = (await db.query('places')).map((o) => o['name']);
      expect(namen, isNot(contains('Wärmeschrank 1')),
          reason: 'das Schild legt keinen Ort an – nur der Eimer tut es');
    });

    test('der Eimer wandert: Ort und Platz werden Ort mit Nummer', () async {
      final db = await v24();

      await DatabaseService().upgradeForTests(db, 24);

      final eimer = (await db.query('honey_buckets')).single;
      expect(eimer['location'], 'Keller Regal');
      expect(eimer['place_number'], 1);
      expect(await spalten(db, 'honey_buckets'), isNot(contains('position')),
          reason: 'der Freitext Platz ist weg');
      final orte = await db.query('places');
      expect(orte.map((o) => o['name']), ['Keller Regal']);
    });

    test('bucket_timers ist angelegt und leer', () async {
      final db = await v24();

      await DatabaseService().upgradeForTests(db, 24);

      expect(await tabelleDa(db, 'bucket_timers'), isTrue);
      expect(await db.query('bucket_timers'), isEmpty);
    });

    test('zweimal heraufziehen geht ohne Fehler und ohne Doppelspalte',
        () async {
      final db = await v24();

      await DatabaseService().upgradeForTests(db, 24);
      await expectLater(
          DatabaseService().upgradeForTests(db, 24), completes);

      final zielnummern = (await spalten(db, 'scan_codes'))
          .where((s) => s == 'target_number')
          .length;
      expect(zielnummern, 1);
      expect(await tabelleDa(db, 'bucket_timers'), isTrue);
      expect(await db.query('scan_codes'), hasLength(1));
    });

    test('ein Code mit Zielnummer kommt durch upsert und get unverändert '
        'zurück', () async {
      final db = await v24();
      await DatabaseService().upgradeForTests(db, 24);
      final datenbank = datenbankFuer(db);

      await datenbank.upsertScanCode(ScanCodeModel(
        id: 'c2',
        value: 'WS-QR-8',
        source: ScanSources.nfc,
        kind: ScanKinds.place,
        target: 'Wärmeschrank 2',
        targetNumber: 2,
        createdAt: jetzt,
      ));

      final zurueck = await datenbank.getScanCode('WS-QR-8');
      expect(zurueck, isNotNull);
      expect(zurueck!.id, 'c2');
      expect(zurueck.source, ScanSources.nfc);
      expect(zurueck.kind, ScanKinds.place);
      expect(zurueck.target, 'Wärmeschrank 2');
      expect(zurueck.targetNumber, 2);
      expect(zurueck.createdAt, jetzt);
    });
  });

  group('Der Ablauf steht am Ort, nicht am Aufkleber', () {
    test('leer und Unbekanntes ist kein Ablauf', () {
      expect(PlaceFlows.normalize(null), isNull);
      expect(PlaceFlows.normalize(''), isNull);
      expect(PlaceFlows.normalize('quatsch'), isNull);
    });

    test('die bekannten Abläufe bleiben, wie sie sind', () {
      expect(PlaceFlows.normalize('waermeschrank'), 'waermeschrank');
      for (final ablauf in PlaceFlows.all) {
        expect(PlaceFlows.normalize(ablauf), ablauf);
      }
    });
  });

  group('Ein frisches Schema', () {
    test('hat Zielnummer und Uhren schon von Anfang an, ohne Rolle', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
      addTearDown(db.close);

      await DatabaseService().createSchemaForTests(db);

      expect(await spalten(db, 'scan_codes'), contains('target_number'));
      expect(await spalten(db, 'scan_codes'), isNot(contains('role')));
      expect(await spalten(db, 'honey_buckets'), contains('place_number'));
      expect(await spalten(db, 'honey_buckets'), isNot(contains('position')));
      expect(await tabelleDa(db, 'bucket_timers'), isTrue);
      expect(await tabelleDa(db, 'places'), isTrue);
    });
  });
}
