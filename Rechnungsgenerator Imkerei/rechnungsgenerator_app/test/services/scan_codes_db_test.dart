import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf Schema v19: die Tabelle der gelernten Codes.
///
/// Geprüft wird gegen ein **eingefrorenes** Schema ohne `scan_codes` — so
/// sieht die Datenbank auf einem Gerät aus, das noch Build 36 hat. Der
/// Schritt darf nichts anfassen außer seiner eigenen Tabelle: Was der Imker
/// an Eimern und Völkern drin hat, war vor dem Update da und muss danach
/// unverändert da sein.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Genau so viel vom alten Schema, wie dieser Schritt berührt — also die
  /// Eimer, deren Daten überleben müssen, und sonst nichts.
  const alteEimer = '''
      CREATE TABLE honey_buckets (
        id TEXT PRIMARY KEY,
        code TEXT,
        number INTEGER,
        variety TEXT,
        harvest_date TEXT,
        bucket_size_kg REAL,
        filled_kg REAL,
        state TEXT,
        location TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

  Future<Database> altesGeraet() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 18));
    addTearDown(db.close);
    await db.execute(alteEimer);
    return db;
  }

  Future<List<String>> tabellen(Database db) async {
    final reihen = await db
        .rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'");
    return reihen.map((r) => r['name'] as String).toList();
  }

  test('vorher fehlt die Tabelle, danach ist sie da', () async {
    final db = await altesGeraet();
    expect(await tabellen(db), isNot(contains('scan_codes')));

    await DatabaseService.createScanCodes(db);

    expect(await tabellen(db), contains('scan_codes'));
  });

  test('der Schritt läuft auch über upgradeForTests', () async {
    final db = await altesGeraet();

    await DatabaseService().upgradeForTests(db, 18);

    expect(await tabellen(db), contains('scan_codes'));
  });

  test('sie kommt leer — geraten wird nicht', () async {
    final db = await altesGeraet();
    await db.insert('honey_buckets', {
      'id': 'b1',
      'code': 'SO-26-042',
      'number': 42,
      // Die Pflichtfelder gehören dazu, auch wenn dieser Test sie nicht
      // ansieht: Auf dem Gerät waren sie nie leer, und der Umbau der
      // Tabelle in v27 legt sie wieder als NOT NULL an.
      'variety': HoneyVarieties.summer,
      'harvest_date': DateTime(2026, 7, 14).toIso8601String(),
      'filled_kg': 25.0,
      'state': HoneyStates.extracted,
      'created_at': DateTime(2026, 7, 14).toIso8601String(),
    });

    await DatabaseService().upgradeForTests(db, 18);

    // Der Eimer trägt seinen Code selbst. Eine Zeile dafür zu erfinden
    // hieße, eine zweite Wahrheit anzulegen.
    expect(await db.query('scan_codes'), isEmpty);
  });

  test('bestehende Eimer bleiben unangetastet', () async {
    final db = await altesGeraet();
    await db.insert('honey_buckets', {
      'id': 'b1',
      'code': 'SO-26-042',
      'number': 42,
      'variety': HoneyVarieties.summer,
      'harvest_date': DateTime(2026, 7, 14).toIso8601String(),
      'bucket_size_kg': 25.0,
      'filled_kg': 25.0,
      'state': HoneyStates.readyToBottle,
      'location': 'Keller Regal B3',
      'created_at': DateTime(2026, 7, 14).toIso8601String(),
    });

    await DatabaseService().upgradeForTests(db, 18);

    final eimer = HoneyBucketModel.fromMap((await db.query('honey_buckets')).single);
    expect(eimer.code, 'SO-26-042');
    expect(eimer.filledKg, 25);
    expect(eimer.location, 'Keller Regal B3');
  });

  test('ist mehrfach ausführbar', () async {
    final db = await altesGeraet();

    for (var i = 0; i < 3; i++) {
      await DatabaseService.createScanCodes(db);
    }

    expect((await tabellen(db)).where((t) => t == 'scan_codes'), hasLength(1));
  });

  test('ein Wert gibt es nur einmal — die Tabelle lässt nichts anderes zu',
      () async {
    final db = await altesGeraet();
    await DatabaseService.createScanCodes(db);

    Map<String, Object?> zeile(String id, String ziel) => {
          'id': id,
          'value': 'aufkleber-1',
          'source': ScanSources.qr,
          'kind': ScanKinds.bucket,
          'target': ziel,
          'created_at': DateTime(2026, 12, 2).toIso8601String(),
        };

    await db.insert('scan_codes', zeile('s1', 'b1'));
    // Ohne `UNIQUE` auf `value` lägen danach zwei Zeilen da, und welche
    // gilt, entschiede die Reihenfolge der Abfrage.
    await db.insert('scan_codes', zeile('s2', 'b2'),
        conflictAlgorithm: ConflictAlgorithm.replace);

    final alle = await db.query('scan_codes');
    expect(alle, hasLength(1));
    expect(alle.single['target'], 'b2');
  });

  test('ein frisches Schema hat die Tabelle gleich', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 19));
    addTearDown(db.close);

    await DatabaseService().createSchemaForTests(db);

    expect(await tabellen(db), contains('scan_codes'));
  });
}
