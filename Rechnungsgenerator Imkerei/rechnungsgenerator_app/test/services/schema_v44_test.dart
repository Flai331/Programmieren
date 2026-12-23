import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v44 — die Adressvorlagen werden weggeräumt.
///
/// `address_templates` wurde seit Build 1 angelegt und nie beschrieben: Es
/// gab nie eine Oberfläche dazu, das Modell fiel in Build 93 weg. Geprüft
/// wird: Die Tabelle ist nach dem Hochziehen weg, **alles andere steht
/// noch**, ein zweiter Lauf stolpert nicht, und eine frisch angelegte
/// Datenbank bringt sie gar nicht erst mit.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 12, 23, 9);

  Future<List<String>> tabellen(Database db) async {
    final reihen = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
    );
    return [for (final r in reihen) r['name'] as String];
  }

  /// Eine Datenbank im Stand v43: die Tabelle steht noch, mit einer Zeile
  /// darin — so, wie sie auf einem Gerät stünde, das die App seit Build 1
  /// hat.
  Future<Database> v43() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 43),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    // Die Tabelle entsteht oben nicht mehr — hier steht sie so da, wie das
    // alte Schema sie anlegte.
    await db.execute('''
      CREATE TABLE address_templates (
        id TEXT PRIMARY KEY,
        company_id TEXT,
        name TEXT,
        street TEXT,
        city TEXT,
        zipcode TEXT,
        phone TEXT,
        email TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''');
    await db.insert('address_templates', {
      'id': 'v-1',
      'company_id': 'firma-1',
      'name': 'Hofladen',
      'created_at': jetzt.toIso8601String(),
    });
    return db;
  }

  /// Eine Firma mit Briefkopf und einer Rechnung — das, was **bleiben** muss.
  Future<void> betrieb(Database db) async {
    await db.insert('companies', {
      'id': 'firma-1',
      'name': 'Imkerei zur Probe',
      'created_at': jetzt.toIso8601String(),
    });
    await db.insert('design_settings', {
      'id': 'design-1',
      'company_id': 'firma-1',
      'created_at': jetzt.toIso8601String(),
    });
    await db.insert('invoices', {
      'id': 're-1',
      'company_id': 'firma-1',
      'invoice_number': 'RE-2026-001',
      'created_at': jetzt.toIso8601String(),
    });
  }

  group('Die Adressvorlagen', () {
    test('stehen im Stand v43 noch da', () async {
      final db = await v43();
      expect(await tabellen(db), contains('address_templates'));
    });

    test('sind nach dem Hochziehen weg', () async {
      final db = await v43();

      await DatabaseService().upgradeForTests(db, 43);

      expect(await tabellen(db), isNot(contains('address_templates')));
    });

    test('nehmen nichts anderes mit', () async {
      final db = await v43();
      await betrieb(db);

      await DatabaseService().upgradeForTests(db, 43);

      expect((await db.query('companies')).single['name'], 'Imkerei zur Probe');
      expect((await db.query('design_settings')).single['id'], 'design-1');
      expect(
        (await db.query('invoices')).single['invoice_number'],
        'RE-2026-001',
        reason: 'die Rechnung zeigte auf dieselbe Firma wie die Vorlage',
      );
    });

    test('ein zweiter Lauf stolpert nicht', () async {
      final db = await v43();
      await DatabaseService().upgradeForTests(db, 43);

      await DatabaseService.dropAddressTemplates(db);

      expect(await tabellen(db), isNot(contains('address_templates')));
    });

    test('kommen in einer frischen Datenbank gar nicht erst mit', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion),
      );
      addTearDown(db.close);
      await DatabaseService().createSchemaForTests(db);

      expect(await tabellen(db), isNot(contains('address_templates')));
    });

    test('stehen nicht mehr in der Liste der Firmentabellen', () async {
      // Sonst suchte das Zusammenlegen beim nächsten Mal eine Tabelle, die
      // es nicht mehr gibt.
      expect(
        DatabaseService.companyReferencingTables,
        isNot(contains('address_templates')),
      );
      expect(DatabaseService.companyReferencingTables, hasLength(3));
    });

    test('gehen auch beim echten Öffnen weg, nicht nur im Test', () async {
      // Der Schritt oben läuft nur, wenn sqflite ihn überhaupt aufruft — und
      // das tut es nur, wenn die Schemaversion gestiegen ist. Bliebe sie auf
      // 43, stünde die Tabelle auf jedem Gerät weiter da, obwohl die
      // Migrationsstufe geschrieben ist. Darum hier einmal über eine echte
      // Datei: anlegen im Stand 43, zumachen, wieder aufmachen mit der
      // Version, die die App mitbringt.
      final ordner = await Directory.systemTemp.createTemp('beebrain-v44');
      addTearDown(() => ordner.delete(recursive: true));
      final pfad = '${ordner.path}/betrieb.db';

      final alt = await databaseFactory.openDatabase(
        pfad,
        options: OpenDatabaseOptions(version: 43),
      );
      await DatabaseService().createSchemaForTests(alt);
      await alt.execute('CREATE TABLE address_templates (id TEXT PRIMARY KEY)');
      await alt.close();

      final neu = await databaseFactory.openDatabase(
        pfad,
        options: OpenDatabaseOptions(
          version: DatabaseService.schemaVersion,
          onUpgrade: (db, von, _) => DatabaseService().upgradeForTests(db, von),
        ),
      );
      addTearDown(neu.close);

      expect(
        await tabellen(neu),
        isNot(contains('address_templates')),
        reason: 'die Schemaversion muss über 43 liegen, sonst wird nichts '
            'hochgezogen',
      );
    });

    test('alles löschen läuft ohne sie durch', () async {
      final db = await v43();
      await betrieb(db);
      await DatabaseService().upgradeForTests(db, 43);

      final dienst = DatabaseService();
      dienst.databaseForTests = db;
      addTearDown(() => dienst.databaseForTests = null);

      await dienst.clearAllData();

      expect(await db.query('companies'), isEmpty);
      expect(await db.query('invoices'), isEmpty);
    });
  });
}
