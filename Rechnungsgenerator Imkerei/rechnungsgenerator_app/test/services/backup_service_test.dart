import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/honey_bucket_model.dart';
import 'package:beebrain/models/place_short.dart';
import 'package:beebrain/services/backup_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/place_short_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Die Sicherung: eine Datei wegschreiben und wieder einspielen.
///
/// Was hier geprüft wird, ist das, worauf sich ein Betrieb verlässt, wenn
/// das Handy im Schleuderraum herunterfällt. Deshalb steht neben „alles
/// kommt wieder" vor allem das Gegenteil: Eine Datei, die halb stimmt,
/// darf **nicht** eingespielt werden, und was schiefgeht, darf den
/// Bestand nicht anrühren.
void main() {
  // Für den gefälschten Weckzeit-Kanal: Ohne Binding gibt es keinen
  // `messenger`.
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  const dienst = BackupService();
  late Database db;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: DatabaseService.schemaVersion),
    );
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  });

  tearDown(() async {
    datenbank.databaseForTests = null;
    await db.close();
  });

  /// Ein kleiner Betrieb: ein Kürzel, eine Kasseneinnahme, eine
  /// Einstellung.
  Future<void> saeen() async {
    await db.insert('place_shorts', {'name': 'Keller 3', 'short': 'K3'});
    await db.insert('cash_entries', {
      'id': 'kasse-1',
      'date': '2026-08-14',
      'amount': 24.5,
      'source': 'Hofverkauf',
      'note': '3 Gläser 500 g',
      'created_at': '2026-08-14T10:00:00.000',
    });
    await db.insert(
        'app_settings', {'name': AppNumbers.warmerFirstHours, 'value': '48'});
  }

  /// Eine Sicherungsdatei von Hand – damit auch die Fälle prüfbar sind,
  /// die diese Fassung der App selbst nie schreiben würde.
  String datei({
    required Map<String, List<Map<String, Object?>>> tabellen,
    String app = BackupService.appMarker,
    int format = BackupService.formatVersion,
    int? schema,
    String? pruefsumme,
  }) =>
      jsonEncode({
        'app': app,
        'format': format,
        'schema': schema ?? DatabaseService.schemaVersion,
        'build': 54,
        'created': '2026-12-04T11:30:00.000',
        'checksum': pruefsumme ?? BackupService.checksumOf(tabellen),
        'tables': tabellen,
      });

  Future<Object?> wert(String tabelle, String spalte) async {
    final zeilen = await db.query(tabelle);
    return zeilen.isEmpty ? null : zeilen.first[spalte];
  }

  group('sichern', () {
    test('jede Tabelle der Datenbank steht in der Datei', () async {
      final inhalt = jsonDecode(await dienst.export()) as Map<String, Object?>;
      final geschrieben = (inhalt['tables'] as Map).keys.toList()..sort();

      expect(geschrieben, await BackupService.tableNames(db),
          reason: 'Welche Tabellen gesichert werden, wird aus der Datenbank '
              'gelesen und nicht als Liste geführt. Fehlt hier eine, dann '
              'überspringt `export` sie – und das fällt erst auf, wenn '
              'jemand die Sicherung braucht.');
      // Stichprobe, dass es wirklich die Tabellen dieser App sind.
      expect(geschrieben, containsAll(['app_settings', 'honey_buckets']));
    });

    test('die Zugangswerte des Steckers bleiben draußen', () async {
      await db.insert(
          'app_settings', {'name': AppTexts.tapoHost, 'value': '192.168.1.42'});
      await db.insert(
          'app_settings', {'name': AppTexts.tapoAuthV1, 'value': 'abc123'});
      await db.insert(
          'app_settings', {'name': AppTexts.tapoAuthV2, 'value': 'def456'});

      final text = await dienst.export();

      expect(text.contains('abc123'), isFalse,
          reason: 'Eine Sicherung geht per Mail oder in eine Wolke. Der '
              'abgeleitete Zugang zum Stecker am Wärmeschrank gehört nicht '
              'dorthin.');
      expect(text.contains('def456'), isFalse);
      // Die Adresse dagegen ist kein Geheimnis und erspart Tipparbeit.
      expect(text.contains('192.168.1.42'), isTrue);
    });

    test('der Dateiname trägt das Datum', () {
      expect(BackupService.fileNameFor(DateTime(2026, 12, 4)),
          'BeeBrain-Sicherung-2026-12-04.json');
      expect(BackupService.fileNameFor(DateTime(2027, 3, 9)),
          'BeeBrain-Sicherung-2027-03-09.json');
    });
  });

  group('zurücklesen', () {
    test('alles kommt wieder', () async {
      await saeen();
      final text = await dienst.export();

      await db.delete('place_shorts');
      await db.delete('cash_entries');

      final gelesen = dienst.read(text);
      final ergebnis = await dienst.restore(gelesen);

      expect(await wert('place_shorts', 'short'), 'K3');
      expect(await wert('cash_entries', 'amount'), 24.5);
      expect(await wert('cash_entries', 'note'), '3 Gläser 500 g');
      expect(ergebnis.rows, gelesen.rowCount);
      expect(ergebnis.unknownTables, isEmpty);
      expect(ergebnis.droppedColumns, isEmpty);
    });

    test('was nicht in der Sicherung steht, ist hinterher weg', () async {
      final text = await dienst.export();
      await saeen();

      await dienst.restore(dienst.read(text));

      expect(await db.query('place_shorts'), isEmpty,
          reason: 'Zurücklesen ersetzt den Bestand. Bliebe daneben stehen, '
              'was vorher da war, entstünden Zeilen, die auf Dinge zeigen, '
              'die es nicht mehr gibt.');
      expect(await db.query('cash_entries'), isEmpty);
    });

    test('der Stecker-Zugang auf dem Gerät bleibt stehen', () async {
      final text = await dienst.export();
      await db.insert(
          'app_settings', {'name': AppTexts.tapoAuthV2, 'value': 'def456'});

      await dienst.restore(dienst.read(text));

      final zeilen = await db.query('app_settings',
          where: 'name = ?', whereArgs: [AppTexts.tapoAuthV2]);
      expect(zeilen.single['value'], 'def456',
          reason: 'Die Sicherung trägt den Zugang mit Absicht nicht. Würden '
              'die Einstellungen geleert, wäre er beim Zurücklesen auf '
              'demselben Gerät verloren – ohne dass die Datei daran schuld '
              'wäre.');
    });

    test('eine Einstellung aus der Sicherung ersetzt die auf dem Gerät',
        () async {
      await db.insert(
          'app_settings', {'name': AppNumbers.warmerFirstHours, 'value': '48'});
      final text = await dienst.export();
      await db.update('app_settings', {'value': '72'},
          where: 'name = ?', whereArgs: [AppNumbers.warmerFirstHours]);

      await dienst.restore(dienst.read(text));

      final zeilen = await db.query('app_settings',
          where: 'name = ?', whereArgs: [AppNumbers.warmerFirstHours]);
      expect(zeilen.single['value'], '48');
    });

    test('eine ältere Fassung wird eingespielt, fehlende Felder bleiben leer',
        () async {
      final text = datei(
        schema: 20,
        tabellen: {
          'cash_entries': [
            {
              'id': 'alt-1',
              'date': '2020-07-01',
              'amount': 12.0,
              'source': 'Markt',
              'created_at': '2020-07-01T09:00:00.000',
            },
          ],
        },
      );

      final gelesen = dienst.read(text);
      expect(gelesen.isOlder, isTrue);
      await dienst.restore(gelesen);

      expect(await wert('cash_entries', 'amount'), 12.0);
      expect(await wert('cash_entries', 'note'), isNull);
    });

    test('ein Feld, das es nicht mehr gibt, wird gemeldet statt eingespielt',
        () async {
      final ergebnis = await dienst.restore(dienst.read(datei(
        schema: 20,
        tabellen: {
          'place_shorts': [
            {'name': 'Garten', 'short': 'G', 'farbe': 'gelb'},
          ],
        },
      )));

      expect(ergebnis.droppedColumns, ['place_shorts.farbe']);
      expect(await wert('place_shorts', 'short'), 'G');
    });

    test('eine Tabelle, die es nicht mehr gibt, wird gemeldet', () async {
      final ergebnis = await dienst.restore(dienst.read(datei(tabellen: {
        'alte_zettel': [
          {'id': '1'}
        ],
      })));

      expect(ergebnis.unknownTables, ['alte_zettel']);
      expect(ergebnis.rows, 0);
    });

    test('geht das Einspielen schief, steht der alte Bestand noch da',
        () async {
      await saeen();

      // `amount` ist NOT NULL: Diese Zeile kann nicht eingefügt werden.
      // `place_shorts` steht davor und wäre schon drin – bis die
      // Transaktion zurückrollt.
      final text = datei(tabellen: {
        'place_shorts': [
          {'name': 'Garten', 'short': 'G'}
        ],
        'cash_entries': [
          {'id': 'kaputt', 'date': '2026-01-01', 'source': 'x'}
        ],
      });

      await expectLater(
        () => dienst.restore(dienst.read(text)),
        throwsA(isA<BackupException>()),
      );

      expect(await wert('place_shorts', 'short'), 'K3',
          reason: 'Ein halb ersetzter Bestand ist das Schlimmste, was eine '
              'Sicherung anrichten kann.');
      expect(await wert('cash_entries', 'amount'), 24.5);
    });
  });

  group('abgewiesen wird', () {
    test('eine Sicherung aus einer neueren Fassung der App', () {
      expect(
        () => dienst.read(datei(
            schema: DatabaseService.schemaVersion + 1, tabellen: const {})),
        throwsA(isA<BackupException>().having((f) => f.message, 'Satz',
            allOf(contains('neueren Fassung'), contains('aktualisieren')))),
      );
    });

    test('ein neuerer Dateiaufbau', () {
      expect(
        () => dienst.read(
            datei(format: BackupService.formatVersion + 1, tabellen: const {})),
        throwsA(isA<BackupException>()),
      );
    });

    test('eine unterwegs beschädigte Datei', () {
      expect(
        () => dienst.read(datei(
            tabellen: {
              'place_shorts': [
                {'name': 'Garten', 'short': 'G'}
              ]
            },
            pruefsumme: 'c0ffee')),
        throwsA(isA<BackupException>()
            .having((f) => f.message, 'Satz', contains('beschädigt'))),
      );
    });

    test('eine Datei ohne Prüfsumme — mit dem richtigen Satz', () {
      // Der Satz zählt: „beschädigt" schickt den Imker los, eine zweite
      // Kopie derselben Datei zu suchen. Eine Datei ohne Prüfsumme hat
      // BeeBrain aber nie geschrieben — er hat die falsche Datei erwischt,
      // und das muss dastehen.
      expect(
        () => dienst.read(datei(tabellen: const {}, pruefsumme: '')),
        throwsA(isA<BackupException>().having(
            (f) => f.message, 'Satz', contains('keine BeeBrain-Sicherung'))),
      );
    });

    test('eine fremde Datei', () {
      expect(() => dienst.read('das ist kein JSON'),
          throwsA(isA<BackupException>()));
      expect(() => dienst.read('{"app":"Etwas anderes"}'),
          throwsA(isA<BackupException>()));
      expect(() => dienst.read(datei(tabellen: const {}, app: 'Fremd')),
          throwsA(isA<BackupException>()));
    });
  });

  group('die Nachsorge nach dem Zurücklesen', () {
    // Nach dem Ersetzen steht die App da wie frisch gestartet. Was in
    // Diensten im Speicher liegt, muss deshalb neu gelesen werden —
    // sonst rechnet die laufende App bis zum nächsten Start mit Werten,
    // die in keiner Tabelle mehr stehen.
    tearDown(() {
      PersonalizationService().resetForTests();
      PlaceShorts.use(const {});
    });

    test('die Wärmeschrank-Stunden sind die aus der Sicherung', () async {
      await db.insert('app_settings',
          {'name': AppNumbers.warmerFirstHours, 'value': '36'});
      final text = await dienst.export();

      await db.update('app_settings', {'value': '60'},
          where: 'name = ?', whereArgs: [AppNumbers.warmerFirstHours]);
      await PersonalizationService().load();
      expect(HoneyWarmer.firstHours, 60, reason: 'Vorbedingung');

      await dienst.restore(dienst.read(text));

      expect(HoneyWarmer.firstHours, 36,
          reason: 'Ohne das Nachladen rechnete der Wärmeschrank bis zum '
              'nächsten Start der App mit den Stunden von vorher — und die '
              'Uhr am Eimer wäre falsch, ohne dass man es sieht.');
    });

    test('die Ortskürzel sind die aus der Sicherung', () async {
      await db.insert('place_shorts', {'name': 'Keller 3', 'short': 'K3'});
      final text = await dienst.export();

      await db.update('place_shorts', {'short': 'XX'},
          where: 'name = ?', whereArgs: ['Keller 3']);
      await PlaceShortService().load();
      expect(PlaceShorts.of('Keller 3'), 'XX', reason: 'Vorbedingung');

      await dienst.restore(dienst.read(text));

      expect(PlaceShorts.of('Keller 3'), 'K3',
          reason: 'Das Kürzel steht in jedem Volknamen. Bliebe das alte im '
              'Speicher, hieße jedes Volk anders als es heißt.');
    });

    test('die Weckzeiten der alten Eimer werden abgenommen', () async {
      // Im Test läuft kein Android; der Dienst hält sich sonst zurück.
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

      final honig = HoneyService(datenbank);
      final eimer = HoneyBucketModel(
        id: 'b1',
        code: 'SO-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14, 18),
      );
      await datenbank.insertHoneyBucket(eimer);

      // Die Sicherung ist von vorher: in ihr steht der Eimer **ohne**
      // laufende Uhr.
      final text = await dienst.export();
      await honig.startWarmer(eimer, at: DateTime.now());
      gerufen.clear();

      await dienst.restore(dienst.read(text));

      expect(gerufen.map((r) => r.method), contains('cancel'),
          reason: 'Nach dem Zurücklesen gibt es diese Uhr nicht mehr. Stünde '
              'die Weckzeit weiter, meldete sich der Wärmeschrank für einen '
              'Lauf, von dem in keiner Tabelle mehr etwas steht.');
      expect((gerufen.first.arguments as Map)['bucketId'], 'b1');
      expect(gerufen.map((r) => r.method), isNot(contains('schedule')),
          reason: 'In der Sicherung läuft keine Uhr, also darf danach auch '
              'keine neue Weckzeit stehen.');
      expect(await honig.runningWarmers(), isEmpty, reason: 'Vorbedingung '
          'dafür, dass das Abnehmen überhaupt nötig war');
    });

    test('die Uhr aus der Sicherung meldet sich wieder', () async {
      // Die Gegenrichtung: Läuft in der Sicherung eine Uhr, muss die
      // Meldung danach stehen. Weckzeiten liegen bei Android und nicht in
      // der Datenbank — ohne das Wiederanmelden käme sie nie, und am
      // Eimer stünde trotzdem „im Wärmeschrank".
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

      final honig = HoneyService(datenbank);
      final eimer = HoneyBucketModel(
        id: 'b1',
        code: 'SO-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14, 18),
      );
      await datenbank.insertHoneyBucket(eimer);
      await honig.startWarmer(eimer, at: DateTime.now());

      final text = await dienst.export();
      await honig.stopWarmer(eimer, at: DateTime.now());
      gerufen.clear();

      await dienst.restore(dienst.read(text));

      expect(gerufen.map((r) => r.method), contains('schedule'));
      expect(await honig.runningWarmers(), hasLength(1),
          reason: 'die Uhr steht wieder im Verlauf');
    });
  });

  group('die Prüfsumme', () {
    test('hängt nicht daran, in welcher Reihenfolge die Felder stehen', () {
      final eine = BackupService.checksumOf({
        'place_shorts': [
          {'name': 'Garten', 'short': 'G'}
        ],
        'cash_entries': [
          {'id': '1', 'amount': 5.0}
        ],
      });
      final andere = BackupService.checksumOf({
        'cash_entries': [
          {'amount': 5.0, 'id': '1'}
        ],
        'place_shorts': [
          {'short': 'G', 'name': 'Garten'}
        ],
      });

      expect(andere, eine,
          reason: 'Sonst sähe eine Datei, die unterwegs nur neu formatiert '
              'wurde, beschädigt aus.');
    });

    test('ändert sich, wenn ein Wert sich ändert', () {
      final eine = BackupService.checksumOf({
        'place_shorts': [
          {'name': 'Garten', 'short': 'G'}
        ],
      });
      final andere = BackupService.checksumOf({
        'place_shorts': [
          {'name': 'Garten', 'short': 'GA'}
        ],
      });

      expect(andere, isNot(eine));
    });
  });

  group('das Kennzeichen (Build 141)', () {
    test('trägt der Text das Kennzeichen, ist es true', () {
      expect(BackupService.hasMarker('{"app":"BeeBrain"}'), isTrue);
    });

    test('ein anderes Kennzeichen ist false', () {
      expect(BackupService.hasMarker('{"app":"Anderes"}'), isFalse);
    });

    test('kaputtes JSON ist false und wirft nicht', () {
      expect(BackupService.hasMarker('{"app":"BeeBrain"'), isFalse);
    });

    test('eine JSON-Liste ist false', () {
      expect(BackupService.hasMarker('["BeeBrain"]'), isFalse);
    });
  });
}
