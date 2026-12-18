import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v37 — aus den Standnamen an den Völkern werden Zeilen.
///
/// Geprüft wird an einer Datenbank im Stand v36: Die Tabelle `apiaries`
/// fehlt, Völker und Blühkalender tragen die Namen. Nach dem Hochziehen
/// muss jeder Name genau einmal als Stand dastehen — und an den Völkern
/// darf nichts geändert sein.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 12, 4, 9);

  /// Eine Datenbank im Stand v36: alle Tabellen da, nur `apiaries` nicht.
  Future<Database> v36() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 36),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    await db.execute('DROP TABLE apiaries');
    return db;
  }

  Future<void> volk(Database db, String? standort) async {
    final id = const Uuid().v4();
    await db.insert('hives', {
      'id': id,
      'number': null,
      'qr_id': 'QR-$id',
      'location': standort,
      'status': 'aktiv',
      'created_at': jetzt.toIso8601String(),
    });
  }

  Future<List<String>> standNamen(Database db) async {
    final reihen = await db.query('apiaries', orderBy: 'name');
    return [for (final r in reihen) r['name'] as String];
  }

  group('Aus den Völkern werden Stände', () {
    test('jeder Standname an einem Volk wird eine Zeile in apiaries',
        () async {
      final db = await v36();
      await volk(db, 'Hausstand');
      await volk(db, 'Waldstand');

      await DatabaseService().upgradeForTests(db, 36);

      expect(await standNamen(db), ['Hausstand', 'Waldstand']);
    });

    test('die häufigste Schreibweise gewinnt', () async {
      final db = await v36();
      await volk(db, 'Zuhause');
      await volk(db, 'Zuhause');
      await volk(db, 'Zuhause');
      await volk(db, 'zuhause');

      await DatabaseService().upgradeForTests(db, 36);

      expect(await standNamen(db), ['Zuhause']);
    });

    test('ein zweiter Lauf legt nichts doppelt an', () async {
      final db = await v36();
      await volk(db, 'Hausstand');
      await volk(db, 'Waldstand');
      await DatabaseService().upgradeForTests(db, 36);

      await DatabaseService.fillApiariesFromHives(db);

      expect(await standNamen(db), ['Hausstand', 'Waldstand']);
    });

    test('ein Stand, der nur im Blühkalender steht, kommt mit', () async {
      final db = await v36();
      await volk(db, 'Hausstand');
      await db.insert('bloom_spans', {
        'id': 'b1',
        'plant': 'Linde',
        'location': 'Waldrand',
        'created_at': jetzt.toIso8601String(),
      });
      await db.insert('bloom_sightings', {
        'id': 'b2',
        'plant': 'Raps',
        'location': 'Teich',
        'kind': 'beginn',
        'seen_on': jetzt.toIso8601String(),
        'created_at': jetzt.toIso8601String(),
      });

      await DatabaseService().upgradeForTests(db, 36);

      expect(await standNamen(db), ['Hausstand', 'Teich', 'Waldrand']);
    });

    test('an den Völkern wird nichts geändert', () async {
      final db = await v36();
      await volk(db, 'Zuhause');
      await volk(db, 'zuhause');
      await volk(db, null);
      final vorher = await db.query('hives', orderBy: 'qr_id');

      await DatabaseService().upgradeForTests(db, 36);

      final nachher = await db.query('hives', orderBy: 'qr_id');
      expect(nachher, vorher,
          reason: 'der Name an den Völkern bleibt der Verweis — ganze Zeilen '
              'vorher und nachher gleich');
    });
  });
}
