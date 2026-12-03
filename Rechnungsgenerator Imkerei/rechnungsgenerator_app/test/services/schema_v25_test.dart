import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v25 — auf einer Datenbank im Stand v24.
///
/// Zwei Dinge kommen dazu: `scan_codes.role`, die Rolle am gelernten
/// Code, und die Tabelle `bucket_timers` für die Uhren am Eimer. Die Codes,
/// die schon da sind, bleiben stehen und lesen sich als gewöhnliche Orte.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 11, 24, 9);

  /// Eine Datenbank im Stand v24: `scan_codes` ohne Rolle, dazu ein Eimer
  /// und ein gelernter Ort, der schon am Wärmeschrank klebt.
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
    await db.execute('''
      CREATE TABLE honey_buckets (
        id TEXT PRIMARY KEY,
        code TEXT UNIQUE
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
    test('vorher gibt es die Rolle nicht – sonst prüft der Test nichts',
        () async {
      final db = await v24();
      expect(await spalten(db, 'scan_codes'), isNot(contains('role')));
      expect(await tabelleDa(db, 'bucket_timers'), isFalse);
    });

    test('scan_codes hat danach die Spalte role', () async {
      final db = await v24();

      await DatabaseService().upgradeForTests(db, 24);

      expect(await spalten(db, 'scan_codes'), contains('role'));
    });

    test('der vorhandene Code bleibt stehen und hat keine Rolle', () async {
      final db = await v24();
      await DatabaseService().upgradeForTests(db, 24);
      final datenbank = datenbankFuer(db);

      final code = await datenbank.getScanCode('WS-QR-7');

      expect(code, isNotNull);
      expect(code!.target, 'Wärmeschrank 1');
      expect(code.role, isNull);
      expect(ScanRoles.normalize(code.role), isNull,
          reason: 'liest sich als gewöhnlicher Ort');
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

      final rollen = (await spalten(db, 'scan_codes'))
          .where((s) => s == 'role')
          .length;
      expect(rollen, 1);
      expect(await tabelleDa(db, 'bucket_timers'), isTrue);
      expect(await db.query('scan_codes'), hasLength(1));
    });

    test('ein Code mit Rolle kommt durch upsert und get unverändert zurück',
        () async {
      final db = await v24();
      await DatabaseService().upgradeForTests(db, 24);
      final datenbank = datenbankFuer(db);

      await datenbank.upsertScanCode(ScanCodeModel(
        id: 'c2',
        value: 'WS-QR-8',
        source: ScanSources.nfc,
        kind: ScanKinds.place,
        target: 'Wärmeschrank 2',
        role: ScanRoles.warmer,
        createdAt: jetzt,
      ));

      final zurueck = await datenbank.getScanCode('WS-QR-8');
      expect(zurueck, isNotNull);
      expect(zurueck!.id, 'c2');
      expect(zurueck.source, ScanSources.nfc);
      expect(zurueck.kind, ScanKinds.place);
      expect(zurueck.target, 'Wärmeschrank 2');
      expect(zurueck.role, ScanRoles.warmer);
      expect(zurueck.createdAt, jetzt);
    });
  });

  group('Die Rolle selbst', () {
    test('leer und Unbekanntes ist keine Rolle', () {
      expect(ScanRoles.normalize(null), isNull);
      expect(ScanRoles.normalize(''), isNull);
      expect(ScanRoles.normalize('quatsch'), isNull);
    });

    test('die bekannten Rollen bleiben, wie sie sind', () {
      expect(ScanRoles.normalize('waermeschrank'), 'waermeschrank');
      for (final rolle in ScanRoles.all) {
        expect(ScanRoles.normalize(rolle), rolle);
      }
    });
  });

  group('Ein frisches Schema', () {
    test('hat Rolle und Uhren schon von Anfang an', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
      addTearDown(db.close);

      await DatabaseService().createSchemaForTests(db);

      expect(await spalten(db, 'scan_codes'), contains('role'));
      expect(await tabelleDa(db, 'bucket_timers'), isTrue);
    });
  });
}
