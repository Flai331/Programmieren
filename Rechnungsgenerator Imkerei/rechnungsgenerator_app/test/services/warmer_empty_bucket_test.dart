import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Ein leerer Eimer steht nicht mehr im Wärmeschrank.
///
/// Gemeldet wurde: Auf dem Start-Bildschirm stand „1 Eimer drin, FR-26-005
/// ist durch" für einen Eimer, der längst abgefüllt war. Die Uhr lief weiter,
/// weil nur das Herausnehmen von Hand sie beendete.
///
/// Geprüft wird gegen eine Datenbank im Speicher: der Dienst, der Verlauf und
/// die Tabelle `bucket_timers` laufen echt. Die Kotlin-Seite der Weckzeiten
/// ist ein Methodenkanal, der nur mitschreibt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final gerufen = <MethodCall>[];

  setUp(() {
    gerufen.clear();
    WarmerAlarms().available = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      return true;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, null);
    WarmerAlarms().available = false;
  });

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 26),
    );
    final datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  HoneyBucketModel eimer({
    String id = 'b1',
    String code = 'FR-26-005',
    String state = HoneyStates.readyToBottle,
    double filledKg = 25,
  }) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: 5,
        variety: HoneyVarieties.spring,
        harvestDate: DateTime(2026, 5, 20),
        bucketSizeKg: 25,
        filledKg: filledKg,
        waterContent: 17.0,
        state: state,
        createdAt: DateTime(2026, 5, 20, 18),
      );

  Future<HoneyBucketModel> anlegen({
    String id = 'b1',
    String code = 'FR-26-005',
    String state = HoneyStates.readyToBottle,
    double filledKg = 25,
  }) async {
    final bucket = eimer(id: id, code: code, state: state, filledKg: filledKg);
    await DatabaseService().insertHoneyBucket(bucket);
    return bucket;
  }

  Future<List<HoneyBucketEventModel>> verlauf(String bucketId, String kind) =>
      DatabaseService().getHoneyEvents(bucketId).then(
          (zeilen) => zeilen.where((e) => e.kind == kind).toList());

  /// Eine Einstell-Zeile von Hand – so sieht der Altfall aus: der Eimer ist
  /// leer, die Uhr blieb offen, weil es die Regel noch nicht gab.
  Future<void> hineinVonHand(String bucketId, DateTime wann,
      {int stunden = 48}) async {
    await DatabaseService().insertHoneyEvent(HoneyBucketEventModel(
      id: const Uuid().v4(),
      bucketId: bucketId,
      date: wann,
      kind: HoneyEventKinds.warmerIn,
      note: '$stunden h',
      createdAt: wann,
    ));
  }

  final hinein = DateTime(2026, 11, 20, 8);
  final jetzt = DateTime(2026, 12, 4, 9);

  group('leer werden beendet die Wärmeschrank-Uhr', () {
    test('von Hand auf leer gesetzt: die Uhr ist zu', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);
      expect(await honig.runningWarmers(), hasLength(1));

      await honig.setState(bucket, HoneyStates.empty, date: jetzt);

      expect(await honig.runningWarmers(), isEmpty);
      final raus = await verlauf('b1', HoneyEventKinds.warmerOut);
      expect(raus, hasLength(1));
      expect(raus.single.note, 'Eimer ist leer');
      expect(raus.single.date, jetzt);
    });

    test('entnommen bis auf null: die Uhr ist zu', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);

      await honig.withdraw(bucket: bucket, kg: 25, date: jetzt);

      expect(await honig.runningWarmers(), isEmpty);
      expect(await verlauf('b1', HoneyEventKinds.warmerOut), hasLength(1));
    });

    test('Rest gebucht: die Uhr ist zu', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);

      await honig.bookRemainder(bucket, date: jetzt);

      expect(await honig.runningWarmers(), isEmpty);
      expect(await verlauf('b1', HoneyEventKinds.warmerOut), hasLength(1));
    });

    test('zweimal leer schreibt die Zeile nicht zweimal', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);

      final leer = await honig.setState(bucket, HoneyStates.empty, date: jetzt);
      await honig.setState(leer, HoneyStates.empty,
          date: jetzt.add(const Duration(hours: 1)));

      expect(await verlauf('b1', HoneyEventKinds.warmerOut), hasLength(1));
    });

    test('ein Datum vor dem Hineinstellen lässt die Uhr nicht offen',
        () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);

      // Eine Buchung mit altem Datum – vor dem Hineinstellen kann der Eimer
      // nicht leer gewesen sein. Stünde die Zeile davor, wäre die Uhr nach
      // `HoneyWarmer.fromEvents` weiter offen.
      await honig.setState(bucket, HoneyStates.empty,
          date: DateTime(2026, 11, 1));

      expect(await honig.runningWarmers(), isEmpty);
      final raus = await verlauf('b1', HoneyEventKinds.warmerOut);
      expect(raus.single.date, hinein);
    });

    test('nicht leer: die Uhr läuft weiter', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);

      await honig.withdraw(bucket: bucket, kg: 5, date: jetzt);
      await honig.setState(bucket, HoneyStates.readyToBottle, date: jetzt);

      expect(await honig.runningWarmers(), hasLength(1));
      expect(await verlauf('b1', HoneyEventKinds.warmerOut), isEmpty);
    });

    test('Rückgängig öffnet die Uhr nicht wieder', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);
      await honig.withdraw(bucket: bucket, kg: 25, date: jetzt);
      expect(await honig.runningWarmers(), isEmpty);

      final entnahme =
          (await verlauf('b1', HoneyEventKinds.withdrawal)).single;
      await honig.undo(entnahme);

      // Wieder Honig im Eimer, und der Zustand ist nicht mehr „leer" – aber
      // wo der Eimer steht, weiß niemand. Also bleibt die Uhr zu.
      final frisch = await honig.bucketById('b1');
      expect(frisch!.isEmpty, isFalse);
      expect(await honig.runningWarmers(), isEmpty);
    });
  });

  group('Maßnahmen-Uhren am leeren Eimer', () {
    test('leer werden schließt die laufende Uhr', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      final uhr = await honig.startTimer(bucket,
          label: 'umrühren', intervalMinutes: 360, at: hinein);

      final geschlossen =
          await honig.closeClocksOfEmptied(bucket, at: jetzt);

      expect(geschlossen.map((u) => u.id), [uhr!.id]);
      final danach = await DatabaseService().getBucketTimers('b1');
      expect(danach.single.doneAt, jetzt);
    });

    test('runningTimers zählt den leeren Eimer nicht mit', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startTimer(bucket,
          label: 'umrühren', intervalMinutes: 360, at: hinein);
      expect(await honig.runningTimers(), hasLength(1));

      // Von Hand auf leer, ohne die Uhren zu schließen – so stehen die
      // Daten aus älteren Fassungen da.
      await DatabaseService().updateHoneyBucket(
          bucket.copyWith(state: HoneyStates.empty, updatedAt: jetzt));

      expect(await honig.runningTimers(), isEmpty);
    });
  });

  group('Altfälle aus früheren Fassungen', () {
    test('ein leerer Eimer mit offener Uhr steht nicht im Streifen', () async {
      final honig = await dienst();
      await anlegen(state: HoneyStates.empty);
      await hineinVonHand('b1', hinein);

      expect(await honig.runningWarmers(), isEmpty);
      expect(HoneyService.warmerLine(await honig.runningWarmers(), now: jetzt),
          '');
    });

    test('zum Abnehmen zählt der Altfall mit', () async {
      final honig = await dienst();
      await anlegen(state: HoneyStates.empty);
      await hineinVonHand('b1', hinein);

      // `bucketIdsWithClocks` ist die weitere Liste: Eine Weckzeit, die aus
      // einer älteren Fassung noch steht, muss abzunehmen sein.
      expect(await honig.bucketIdsWithClocks(), {'b1'});
    });

    test('ein voller Eimer mit offener Uhr steht weiter im Streifen',
        () async {
      final honig = await dienst();
      await anlegen();
      await hineinVonHand('b1', hinein);

      final offen = await honig.runningWarmers();
      expect(offen, hasLength(1));
      expect(offen.single.bucket.code, 'FR-26-005');
    });
  });

  group('die Weckzeiten abnehmen', () {
    test('leer: abgenommen werden Schrank und Uhren', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);
      final uhr = await honig.startTimer(bucket,
          label: 'umrühren', intervalMinutes: 360, repeats: 2, at: hinein);
      await honig.setState(bucket, HoneyStates.empty, date: jetzt);
      gerufen.clear();

      expect(await WarmerAlarms().cancelIfEmptied('b1', honey: honig), isTrue);

      expect(gerufen.single.method, 'cancel');
      final arten =
          (gerufen.single.arguments as Map)['kinds'] as List<Object?>;
      for (final art in WarmerAlarmKind.values) {
        expect(arten, contains(art.name));
      }
      for (final art in uhr!.alarmKinds) {
        expect(arten, contains(art));
      }
    });

    test('nicht leer: es wird nichts abgenommen', () async {
      final honig = await dienst();
      final bucket = await anlegen();
      await honig.startWarmer(bucket, hours: 48, at: hinein);
      gerufen.clear();

      expect(await WarmerAlarms().cancelIfEmptied('b1', honey: honig), isFalse);
      expect(gerufen, isEmpty);
    });

    test('alle abnehmen nimmt den leeren Altfall mit', () async {
      final honig = await dienst();
      await anlegen(state: HoneyStates.empty);
      await hineinVonHand('b1', hinein);
      gerufen.clear();

      // Vor dem Löschen oder Zurücklesen muss alles weg, was auf dem Gerät
      // steht – gerade die Weckzeit für einen leeren Eimer. Zählte
      // `cancelAll` nur die laufenden Uhren, bliebe sie stehen und niemand
      // käme je wieder an sie heran.
      expect(await WarmerAlarms().cancelAll(honey: honig), 1);
      expect(
          gerufen
              .where((r) => r.method == 'cancel')
              .map((r) => (r.arguments as Map)['bucketId']),
          ['b1']);
    });

    test('einen Eimer, den es nicht gibt, gibt es nicht', () async {
      final honig = await dienst();
      expect(
          await WarmerAlarms().cancelIfEmptied('weg', honey: honig), isFalse);
      expect(gerufen, isEmpty);
    });
  });
}
