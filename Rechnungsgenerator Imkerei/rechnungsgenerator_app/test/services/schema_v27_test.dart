import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/app_settings_keys.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_migration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v27 — aus Freitexten werden Orte.
///
/// Bis v26 stand der Lagerplatz als zwei Freitexte am Eimer („Keller" +
/// „Regal 1") und der Ablauf am Aufkleber (`scan_codes.role`). Danach ist
/// der Ort eine Zeile in `places`, die Nummer eine Zahl am Eimer und der
/// Ablauf steht am Ort.
///
/// Geprüft wird an der Datenbank, die am Gerät liegt: Schreibweisen, die
/// zusammengehören, eine Zahl, die am Ende steht, und eine, die es nicht
/// tut. Was sich nicht eindeutig lesen ließ, muss hinterher im Bericht
/// stehen und nicht geraten worden sein.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 12, 4, 9);

  /// Eine Datenbank im Stand v26: Freitexte am Eimer, Rolle am Schild.
  Future<Database> v26() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 26));
    addTearDown(db.close);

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
        price_total REAL,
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
        state TEXT,
        removed_kg REAL,
        jar_item_id TEXT,
        jar_count INTEGER,
        location TEXT,
        note TEXT,
        photo TEXT,
        created_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE scan_codes (
        id TEXT PRIMARY KEY,
        value TEXT NOT NULL UNIQUE,
        source TEXT NOT NULL,
        kind TEXT NOT NULL,
        target TEXT NOT NULL,
        role TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE app_settings (
        name TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    return db;
  }

  Future<void> eimer(Database db, String id, int nummer,
      {String? ort, String? platz}) async {
    await db.insert('honey_buckets', {
      'id': id,
      'code': 'HB-$id',
      'number': nummer,
      'variety': 'raps',
      'harvest_date': jetzt.toIso8601String(),
      'filled_kg': 25.0,
      'state': 'voll',
      'location': ort,
      'position': platz,
      'created_at': jetzt.toIso8601String(),
    });
  }

  Future<void> schild(Database db, String wert, String ziel,
      {String? rolle, int tag = 1}) async {
    await db.insert('scan_codes', {
      'id': 'c-$wert',
      'value': wert,
      'source': ScanSources.qr,
      'kind': ScanKinds.place,
      'target': ziel,
      'role': rolle,
      'created_at': jetzt.add(Duration(days: tag)).toIso8601String(),
    });
  }

  Future<void> verlauf(Database db, String id, String text) async {
    await db.insert('honey_bucket_events', {
      'id': id,
      'bucket_id': 'b1',
      'date': jetzt.toIso8601String(),
      'kind': HoneyEventKinds.location,
      'location': text,
      'created_at': jetzt.toIso8601String(),
    });
  }

  Future<void> hoch(Database db) =>
      DatabaseService().upgradeForTests(db, 26);

  Future<List<Map<String, Object?>>> orte(Database db) =>
      db.query('places', orderBy: 'sort_order');

  group('Die Wanderung auf v27', () {
    test('aus Ort und Platz werden Ortsname und Nummer', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller', platz: 'Regal 1');
      await hoch(db);

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['location'], 'Keller Regal');
      expect(reihe['place_number'], 1);
      expect((await orte(db)).single['name'], 'Keller Regal');
    });

    test('steht die Zahl nicht am Ende, wird nichts geraten', () async {
      // „Regal 1 oben" ist keine Nummer, sondern ein Name. Lieber ein Ort,
      // der komisch heißt und sich umbenennen lässt, als eine Nummer, die
      // jemand erfunden hat.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller', platz: 'Regal 1 oben');
      await hoch(db);

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['location'], 'Keller Regal 1 oben');
      expect(reihe['place_number'], isNull);
    });

    test('ein Eimer ohne Platz bekommt keinen', () async {
      final db = await v26();
      await eimer(db, 'b1', 1);
      await hoch(db);

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['location'], isNull);
      expect(reihe['place_number'], isNull);
      expect(await orte(db), isEmpty);
    });

    test('Schreibweisen desselben Ortes werden zusammengelegt', () async {
      // „Keller", „keller" und „Keller " waren immer derselbe Ort, nur
      // nicht für ein `WHERE location = ?`.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'keller');
      await eimer(db, 'b2', 2, ort: 'Keller');
      await eimer(db, 'b3', 3, ort: 'Keller ');
      await hoch(db);

      expect((await orte(db)).length, 1);
      final namen = await db.rawQuery(
          'SELECT DISTINCT location FROM honey_buckets');
      expect(namen.length, 1, reason: 'alle Eimer zeigen auf einen Namen');
    });

    test('es gewinnt die häufigste Schreibweise', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'keller');
      await eimer(db, 'b2', 2, ort: 'Keller');
      await eimer(db, 'b3', 3, ort: 'Keller');
      await hoch(db);

      expect((await orte(db)).single['name'], 'Keller');
    });

    test('der Ablauf wandert vom Schild an den Ort', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Wärmeschrank');
      await schild(db, 'ort-w1', 'Wärmeschrank', rolle: 'waermeschrank');
      await hoch(db);

      final ort = (await orte(db)).single;
      expect(ort['name'], 'Wärmeschrank');
      expect(ort['flow'], PlaceFlows.warmer);
      expect(ort['stores'], 1, reason: 'was darin steht, steht darin');
    });

    test('am Abfüllplatz liegt hinterher nichts', () async {
      final db = await v26();
      await schild(db, 'ort-a1', 'Abfüllplatz', rolle: 'abfuellen');
      await hoch(db);

      final ort = (await orte(db)).single;
      expect(ort['flow'], PlaceFlows.bottling);
      expect(ort['stores'], 0);
    });

    test('ein Ort, der nur Lager war, trägt den Haken', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller');
      await hoch(db);

      final ort = (await orte(db)).single;
      expect(ort['stores'], 1);
      expect(ort['flow'], isNull);
    });

    test('ein Schild wird auf die kanonische Schreibweise gezogen', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller');
      await eimer(db, 'b2', 2, ort: 'Keller');
      await schild(db, 'ort-k1', 'keller');
      await hoch(db);

      final reihe = (await db.query('scan_codes')).single;
      expect(reihe['target'], 'Keller');
    });

    test('ein Schild auf einen Bienenstand bleibt, wie es ist', () async {
      // Stände kommen in einem eigenen Build. Ein Schild, dessen Ziel kein
      // Lagerort ist, darf hier nicht stumm umgeschrieben werden – und aus
      // einem Schild allein wird auch kein Lagerort erfunden.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller');
      await schild(db, 'ort-s1', 'Reihe 2');
      await hoch(db);

      final reihe = (await db.query('scan_codes')).single;
      expect(reihe['target'], 'Reihe 2');
      expect((await orte(db)).any((o) => o['name'] == 'Reihe 2'), isFalse);
    });

    test('eine unbekannte Rolle wird kein Ablauf', () async {
      // Ein Wert aus einer Fassung, die diese nicht kennt, darf den Scan
      // nicht ins Leere führen: Dann ist es ein Ort, an dem etwas liegt.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Kühlraum');
      await schild(db, 'ort-x1', 'Kühlraum', rolle: 'kuehlraum');
      await hoch(db);

      final ort = (await orte(db)).single;
      expect(ort['name'], 'Kühlraum');
      expect(ort['flow'], isNull);
      expect(ort['stores'], 1, reason: 'ohne Ablauf ist es ein Lagerort');
    });

    test('zwei Schilder mit verschiedenen Abläufen geben eine Berichtzeile',
        () async {
      // Das ist der Fall, den der Umbau unmöglich macht. Für die Daten, die
      // schon so daliegen, gewinnt das erste Schild — und der Imker liest
      // auf dem Ortsbildschirm, dass er nachsehen soll.
      final db = await v26();
      await schild(db, 'ort-1', 'Keller', rolle: 'waermeschrank', tag: 1);
      await schild(db, 'ort-2', 'Keller', rolle: 'melitherm', tag: 2);
      await hoch(db);

      expect((await orte(db)).single['flow'], PlaceFlows.warmer);
      final bericht = (await db.query('app_settings',
              where: 'name = ?', whereArgs: [AppTexts.placeMigration]))
          .single['value'] as String;
      expect(bericht, contains('ort-2'));
      expect(bericht, contains('Nachsehen'));
    });

    test('die Verlaufszeile wird in Ort und Nummer getrennt', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller', platz: 'Regal 1');
      await verlauf(db, 'e1', PlaceName.join('Keller', 'Regal 1'));
      await hoch(db);

      final reihe = (await db.query('honey_bucket_events')).single;
      expect(reihe['location'], 'Keller Regal');
      expect(reihe['place_number'], 1);
    });

    test('ein Ort, den es nur im Verlauf gab, wird kein Lagerort', () async {
      // Geschehenes ist kein Lagerort: Dass ein Eimer 2024 in der Scheune
      // stand, bleibt wahr und soll die Auswahl nicht füllen.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller');
      await verlauf(db, 'e1', 'Scheune');
      await hoch(db);

      expect((await orte(db)).any((o) => o['name'] == 'Scheune'), isFalse);
      final reihe = (await db.query('honey_bucket_events')).single;
      expect(reihe['location'], 'Scheune', reason: 'der Verlauf bleibt lesbar');
    });

    test('die alten Spalten sind weg', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller', platz: 'Regal 1');
      await schild(db, 'ort-k1', 'Keller');
      await hoch(db);

      Future<Set<String>> spalten(String tabelle) async => {
            for (final s in await db.rawQuery('PRAGMA table_info($tabelle)'))
              s['name'] as String
          };

      expect(await spalten('honey_buckets'), isNot(contains('position')));
      expect(await spalten('honey_buckets'), contains('place_number'));
      expect(await spalten('scan_codes'), isNot(contains('role')));
      expect(await spalten('scan_codes'), contains('target_number'));
    });

    test('die Eimer überleben den Neubau der Tabelle', () async {
      // Ohne `DROP COLUMN` wird die Tabelle neu gebaut und hinüberkopiert.
      // Geht dabei eine Spalte verloren, ist der Eimer kaputt.
      final db = await v26();
      await eimer(db, 'b1', 7, ort: 'Keller', platz: 'Regal 2');
      await hoch(db);

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['id'], 'b1');
      expect(reihe['code'], 'HB-b1');
      expect(reihe['number'], 7);
      expect(reihe['variety'], 'raps');
      expect(reihe['filled_kg'], 25.0);
      expect(reihe['state'], 'voll');
    });

    test('die Schilder überleben den Neubau der Tabelle', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller');
      await schild(db, 'ort-k1', 'Keller', rolle: 'regal');
      await hoch(db);

      final reihe = (await db.query('scan_codes')).single;
      expect(reihe['value'], 'ort-k1');
      expect(reihe['kind'], ScanKinds.place);
      expect(reihe['target'], 'Keller');
      expect(reihe['source'], ScanSources.qr);
    });

    test('der Bericht sagt, wie viele Orte geworden sind', () async {
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller', platz: 'Regal 1');
      await eimer(db, 'b2', 2, ort: 'Scheune');
      await hoch(db);

      final bericht = (await db.query('app_settings',
              where: 'name = ?', whereArgs: [AppTexts.placeMigration]))
          .single['value'] as String;
      expect(bericht, contains('2 Orte'));
      expect(bericht, contains('Keller Regal'));
    });

    test('ohne alte Plätze gibt es keinen Bericht', () async {
      // Ein leeres Blatt oben auf dem Ortsbildschirm wäre ein Hinweis auf
      // nichts — und müsste trotzdem weggeklickt werden.
      final db = await v26();
      await hoch(db);

      expect(
          await db.query('app_settings',
              where: 'name = ?', whereArgs: [AppTexts.placeMigration]),
          isEmpty);
    });

    test('zwanzig Eimer im Keller geben eine Berichtzeile, nicht zwanzig',
        () async {
      final db = await v26();
      for (var i = 1; i <= 20; i++) {
        await eimer(db, 'b$i', i, ort: 'Keller', platz: 'Regal 1');
      }
      await hoch(db);

      final bericht = (await db.query('app_settings',
              where: 'name = ?', whereArgs: [AppTexts.placeMigration]))
          .single['value'] as String;
      expect(bericht, contains('(20 Eimer)'));
      expect(bericht.split('\n').where((z) => z.contains('Keller')).length, 1,
          reason: 'eine Zeile für die Kombination, nicht je Eimer eine');
    });

    test('bei Gleichstand gewinnt die erste Schreibweise', () async {
      // `_eimerLesen` liest in der Einfügereihenfolge, und bei Gleichstand
      // bleibt es bei der ersten. Sonst hinge der Name daran, welche Zeile
      // zuletzt gelesen wurde.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller');
      await eimer(db, 'b2', 2, ort: 'keller');
      await hoch(db);

      expect((await orte(db)).single['name'], 'Keller');
      final reihen = await db.query('honey_buckets', orderBy: 'number');
      expect(reihen.length, 2);
      for (final r in reihen) {
        expect(r['location'], 'Keller', reason: 'auch der zweite Eimer');
      }
    });

    test('ein zweiter Lauf wirft die Platznummer nicht weg', () async {
      // Der Schritt auf v23 legt `position` wieder an, wenn eine alte
      // Datenbank noch einmal durch die Treppe läuft. Der leere `position`-
      // Text lässt sich zu keiner Nummer herleiten, also darf er die
      // vorhandene auch nicht überschreiben.
      final db = await v26();
      await eimer(db, 'b1', 1, ort: 'Keller', platz: 'Regal 1');
      await hoch(db);

      await DatabaseService.addColumnIfMissing(
          db, 'honey_buckets', 'position', 'TEXT');
      await PlaceMigration.run(db,
          bucketsSql: DatabaseService.honeyBucketsTableSql,
          scanCodesSql: DatabaseService.scanCodesTableSql);

      final reihe = (await db.query('honey_buckets')).single;
      expect(reihe['location'], 'Keller Regal');
      expect(reihe['place_number'], 1);
    });

    test('fehlt die Spalte role, läuft die Wanderung trotzdem durch',
        () async {
      // Ohne den Spaltenwächter in `_schilderLesen` bräche das `SELECT auf
      // role` ab und nähme die ganze Wanderung mit. Der Code bleibt, wie er
      // war: Die Spalte `role` wird nicht neu gebaut, weil sie nicht da ist.
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 26));
      addTearDown(db.close);

      await db.execute(DatabaseService.placesTableSql);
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
          place_number INTEGER,
          price_total REAL,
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
          state TEXT,
          removed_kg REAL,
          jar_item_id TEXT,
          jar_count INTEGER,
          location TEXT,
          place_number INTEGER,
          note TEXT,
          photo TEXT,
          created_at TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE scan_codes (
          id TEXT PRIMARY KEY,
          value TEXT NOT NULL UNIQUE,
          source TEXT NOT NULL,
          kind TEXT NOT NULL,
          target TEXT NOT NULL,
          target_number INTEGER,
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE app_settings (
          name TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');
      await eimer(db, 'b1', 1, ort: 'Keller');
      await db.insert('scan_codes', {
        'id': 'c-ort-k1',
        'value': 'ort-k1',
        'source': ScanSources.qr,
        'kind': ScanKinds.place,
        'target': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });
      final vorher = (await db.query('scan_codes')).single;

      await expectLater(
          PlaceMigration.run(db,
              bucketsSql: DatabaseService.honeyBucketsTableSql,
              scanCodesSql: DatabaseService.scanCodesTableSql),
          completes);

      expect((await orte(db)).single['name'], 'Keller');
      expect((await db.query('scan_codes')).single, equals(vorher),
          reason: 'der Code steht unverändert da');
    });

    test('fehlt die Tabelle honey_buckets, läuft die Wanderung trotzdem durch',
        () async {
      // In diesem Projekt sind Tabellen schon unvollständig angekommen. Eine
      // fehlende darf nicht die ganze Wanderung mitnehmen. Auch der Neubau am
      // Ende bleibt ohne Wirkung: `_neuBauen` findet keine Spalte `position`
      // in einer nicht vorhandenen Tabelle und kehrt zurück.
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 26));
      addTearDown(db.close);

      await db.execute(DatabaseService.placesTableSql);
      await db.execute('''
        CREATE TABLE app_settings (
          name TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');

      await expectLater(
          PlaceMigration.run(db,
              bucketsSql: DatabaseService.honeyBucketsTableSql,
              scanCodesSql: DatabaseService.scanCodesTableSql),
          completes);

      expect(await orte(db), isEmpty);
      expect(
          await db.query('app_settings',
              where: 'name = ?', whereArgs: [AppTexts.placeMigration]),
          isEmpty);
    });
  });
}
