import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/honey_bucket_model.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/factory_reset_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';
import 'package:beebrain/utils/feedback_report.dart';
import 'package:beebrain/utils/file_storage.dart';
import 'package:beebrain/utils/photo_storage.dart';
import 'package:beebrain/utils/report_store.dart';

/// „Alles löschen und von vorn anfangen" in der Test-App.
///
/// Der Knopf ist nur etwas wert, wenn danach wirklich nichts übrig ist. Das
/// Entscheidende steht nicht in der Datenbank: Bilder, Belege und Berichte
/// liegen als Dateien auf der Platte. Bliebe eines davon liegen, wäre die
/// Test-App nach dem Zurücksetzen nicht „wie frisch installiert", sondern
/// ein Gerät mit Daten, die kein Bildschirm mehr zeigt.
void main() {
  // Für den gefälschten Weckzeit-Kanal: Ohne Binding gibt es keinen
  // `messenger`.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  late Directory bilder;
  late Directory dateien;
  late Directory berichte;

  Future<Database> frischeDb() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 10));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return db;
  }

  setUp(() async {
    bilder = await Directory.systemTemp.createTemp('beebrain_fotos_');
    dateien = await Directory.systemTemp.createTemp('beebrain_dateien_');
    berichte = await Directory.systemTemp.createTemp('beebrain_berichte_');
    PhotoStorage.baseForTests = bilder;
    FileStorage.baseForTests = dateien;
    ReportStore.overrideDirectoryForTest(berichte);
  });

  tearDown(() async {
    PhotoStorage.baseForTests = null;
    FileStorage.baseForTests = null;
    ReportStore.overrideDirectoryForTest(null);
    for (final dir in [bilder, dateien, berichte]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  /// Ein Gerät, auf dem schon ein Jahr gearbeitet wurde – in jeder Ecke
  /// etwas: Stammdaten, Bewegungen, Einstellungen, Dateien.
  Future<void> fuellen(Database db) async {
    await db.insert('hives', {
      'id': 'v-1',
      'number': 1,
      'name': 'Am Apfelbaum',
      'status': 'aktiv',
    });
    await db.insert('hive_actions', {
      'id': 'm-1',
      'hive_id': 'v-1',
      'date': '2026-05-01T10:00:00.000',
      'type': 'durchsicht',
    });
    await db.insert('honey_buckets', {
      'id': 'e-1',
      'code': 'E-2026-001',
      'number': 1,
      'variety': 'bluete',
      'harvest_date': '2026-06-20T00:00:00.000',
      'filled_kg': 25.0,
      'state': 'ready',
      // Ohne das liest die App diese Zeile nicht: `created_at` ist beim
      // Eimer Pflicht. Eine Zeile, die kein Bildschirm zeigt, wäre keine
      // Prüfung.
      'created_at': '2026-06-20T18:00:00.000',
    });
    await db.insert('customers', {'id': 'k-1', 'name': 'Hofladen Meier'});
    await db.insert('purchases', {
      'id': 'ek-1',
      'supplier': 'Glashandel Nord',
      'date': '2026-03-02T00:00:00.000',
      'total_gross': 119.0,
    });
    await db.insert('stock_items', {
      'id': 'glas',
      'name': 'Glas 500 g',
      'category': 'glas',
      'unit': 'Stk',
    });
    await db.insert('stock_movements', {
      'id': 'b-1',
      'item_id': 'glas',
      'quantity': 500.0,
      'reason': 'einkauf',
      'date': '2026-03-02T00:00:00.000',
    });
    await db.insert('scan_codes', {
      'id': 'c-1',
      'value': 'abc',
      'source': 'qr',
      'kind': 'bucket',
      'target': 'e-1',
      'created_at': '2026-03-02T00:00:00.000',
    });
    await db.insert('app_settings',
        {'name': 'invoice_number_pattern', 'value': 'RE-{jahr}-{nr}'});
    // Die eigenen Schritte an einem Gang und ein Haken dazu: selbst
    // eingetragen, also Daten und nicht Katalog.
    await db.insert('bundle_chores', {
      'id': 's-1',
      'bundle_id': 'fruehjahr',
      'title': 'Beuten reinigen',
      'hint': '',
      'position': 0,
      'created_at': '2026-02-01T00:00:00.000',
    });
    await db.insert('bundle_chore_marks', {
      'id': 'h-1',
      'chore_id': 's-1',
      'season_year': 2026,
      'done_at': '2026-04-02T00:00:00.000',
    });
    // Blühkalender: ein eingetragener Zeitraum und eine Beobachtung.
    await db.insert('bloom_spans', {
      'id': 'b-1',
      'plant': 'Raps',
      'location': 'Hausstand',
      'from_day': '4-28',
      'to_day': '5-20',
      'note': '',
      'created_at': '2026-02-01T00:00:00.000',
    });
    await db.insert('bloom_sightings', {
      'id': 'bs-1',
      'plant': 'Raps',
      'location': 'Hausstand',
      'kind': 'beginn',
      'seen_on': '2026-04-30T00:00:00.000',
      'note': '',
      'created_at': '2026-04-30T00:00:00.000',
    });
    await db.insert('catalog_entries', {
      'catalog': 'hive_action',
      'entry_key': 'eigene',
      'label': 'Eigene Maßnahme',
      'sort_order': 99,
    });

    await File('${bilder.path}/hive_photos/v-1.jpg')
        .create(recursive: true)
        .then((f) => f.writeAsString('bild'));
    // Der Pr\u00fcfstand am Ger\u00e4tetest: ein Haken mit Bild. Beides muss das
    // Zur\u00fccksetzen \u00fcberstehen \u2014 Klaas pr\u00fcft das Zur\u00fccksetzen
    // selbst, und ein Durchgang, der sich dabei selbst ausl\u00f6scht, w\u00e4re
    // keiner.
    await db.insert('device_test_marks', {
      'line': '1646',
      'checked': 1,
      'note': 'Zur\u00fccksetzen gepr\u00fcft',
      'photos': '["p-1.jpg"]',
      'changed_at': '2026-05-02T00:00:00.000',
    });
    await File('${bilder.path}/${PhotoStorage.deviceTestFolder}/p-1.jpg')
        .create(recursive: true)
        .then((f) => f.writeAsString('pruefbild'));
    await File('${dateien.path}/${FileStorage.folder}/beleg.pdf')
        .create(recursive: true)
        .then((f) => f.writeAsString('beleg'));
    await ReportStore.save(FeedbackReport(
      id: 'r-1',
      createdAt: DateTime(2026, 5, 1),
      title: 'Fehlerbericht',
      log: '',
      appVersion: '44',
      os: 'android 13',
      screen: 'Völker',
    ));
  }

  Future<int> zeilen(Database db, String tabelle) async {
    final da = await db.rawQuery('SELECT COUNT(*) AS n FROM $tabelle');
    return (da.first['n'] as int?) ?? 0;
  }

  test('nach dem Zurücksetzen ist keine Zeile mehr da', () async {
    final db = await frischeDb();
    await fuellen(db);

    await FactoryReset(db: datenbank, vorgaben: PersonalizationService()).run();

    for (final tabelle in [
      'hives',
      'hive_actions',
      'honey_buckets',
      'customers',
      'invoices',
      'purchases',
      'stock_items',
      'stock_movements',
      'scan_codes',
      'app_settings',
      'bundle_chores',
      'bundle_chore_marks',
      'bloom_spans',
      'bloom_sightings',
    ]) {
      expect(await zeilen(db, tabelle), 0, reason: tabelle);
    }
  });

  test('die Verzeichnisse stehen wieder auf Werkseinstellung', () async {
    // `catalog_entries` wird nicht leer zurückgelassen, sondern neu gesät:
    // Sorten, Maßnahmen und Einheiten sind Vorgaben, ohne die kein
    // Bildschirm etwas anzubieten hätte. Weg muss, was der Imker
    // dazugeschrieben hat.
    final db = await frischeDb();
    await fuellen(db);

    await FactoryReset(db: datenbank, vorgaben: PersonalizationService()).run();

    final eigene = await db
        .query('catalog_entries', where: 'built_in = 0 OR built_in IS NULL');
    expect(eigene, isEmpty, reason: 'selbst angelegte Einträge');
    expect(await zeilen(db, 'catalog_entries'), greaterThan(0),
        reason: 'die Werkseinstellung steht wieder da');
  });

  test('die Dateien auf der Platte gehen mit', () async {
    final db = await frischeDb();
    await fuellen(db);

    await FactoryReset(db: datenbank, vorgaben: PersonalizationService()).run();

    expect(Directory('${bilder.path}/hive_photos').existsSync(), isFalse,
        reason: 'Völkerbilder und Belegfotos');
    expect(await ReportStore.list(), isEmpty, reason: 'Fehlerberichte');
    final uebrig = dateien
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.pdf'))
        .toList();
    expect(uebrig, isEmpty, reason: 'abgelegte Rechnungen und Belege');
  });

  test('der Pr\u00fcfstand am Ger\u00e4tetest bleibt stehen', () async {
    final db = await frischeDb();
    await fuellen(db);

    await FactoryReset(db: datenbank, vorgaben: PersonalizationService()).run();

    expect(await zeilen(db, 'device_test_marks'), 1,
        reason: 'Der Haken an Pr\u00fcfzeile 1646 ist genau der, den Klaas '
            'gerade setzt, w\u00e4hrend er das Zur\u00fccksetzen pr\u00fcft. Ginge er '
            'mit, st\u00fcnde er nach dem Pr\u00fcfen vor einer leeren Liste und '
            'm\u00fcsste 504 Zeilen von vorn abhaken.');
    expect(
        File('${bilder.path}/${PhotoStorage.deviceTestFolder}/p-1.jpg')
            .existsSync(),
        isTrue,
        reason: 'Und ohne das Bild w\u00e4re der Haken nur halb da: Die '
            'Vorschau an der Zeile zeigte ins Leere.');
  });

  test('die Buchungsregel für das Abfüllen steht wieder da', () async {
    // Ein frisches Gerät hat diese eine Regel. Ohne sie wäre „alles
    // löschen" strenger als eine Neuinstallation: Abfüllen ginge nicht
    // mehr, bis der Imker die Regel von Hand anlegt.
    final db = await frischeDb();
    await fuellen(db);

    await FactoryReset(db: datenbank, vorgaben: PersonalizationService()).run();

    final regeln = await db.query('booking_rules', where: 'is_target = 1');
    expect(regeln, hasLength(1));
  });

  test('die Weckzeiten des Wärmeschranks gehen mit', () async {
    // Weckzeiten liegen bei Android, nicht in der Datenbank. Werden sie
    // nicht abgenommen, meldet sich der Wärmeschrank nach dem
    // Zurücksetzen für einen Eimer, von dem keine Zeile mehr dasteht —
    // und am Aufkleber in der Meldung hängt nichts mehr.
    final db = await frischeDb();
    await fuellen(db);

    final alarme = WarmerAlarms()..available = true;
    final gerufen = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      return true;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(WarmerAlarms.channel, null);
      alarme.available = false;
    });

    final eimer = HoneyBucketModel(
      id: 'e-1',
      code: 'E-2026-001',
      number: 1,
      variety: HoneyVarieties.spring,
      harvestDate: DateTime(2026, 6, 20),
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 6, 20, 18),
    );
    await HoneyService(datenbank).startWarmer(eimer, at: DateTime.now());
    gerufen.clear();

    await FactoryReset(db: datenbank, vorgaben: PersonalizationService()).run();

    expect(gerufen.map((r) => r.method), contains('cancel'));
    expect((gerufen.first.arguments as Map)['bucketId'], 'e-1');
  });

  test('zweimal zurücksetzen geht genauso gut', () async {
    // Der Knopf steht danach immer noch da. Ein zweiter Druck auf einer
    // leeren App darf nicht in einen Fehler laufen.
    final db = await frischeDb();
    await fuellen(db);

    final zuruecksetzen =
        FactoryReset(db: datenbank, vorgaben: PersonalizationService());
    await zuruecksetzen.run();
    await zuruecksetzen.run();

    expect(await zeilen(db, 'hives'), 0);
    expect(await zeilen(db, 'booking_rules'), 1);
  });
}
