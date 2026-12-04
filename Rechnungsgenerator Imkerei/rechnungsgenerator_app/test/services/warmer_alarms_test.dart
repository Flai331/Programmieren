import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Die Meldung zur Wärmeschrank-Uhr, soweit sie ohne Handy prüfbar ist.
///
/// Was hier steht: dass Dart die richtigen Aufrufe mit den richtigen Namen
/// abschickt, dass eine abgelaufene Uhr keine Meldung mehr auslöst, und dass
/// die offenen Uhren beim Start aus dem Verlauf wiederkommen.
///
/// Was hier NICHT steht und nur auf dem Gerät zu sehen ist: ob Android die
/// Weckzeit hält, ob die Berechtigungsabfrage erscheint und ob die Meldung
/// tatsächlich kommt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final alarme = WarmerAlarms();
  final gerufen = <MethodCall>[];

  /// Die Kotlin-Seite gibt es im Test nicht – also einer, der mitschreibt.
  void kanalErsatz({Object? antwort = true, bool wirft = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      if (wirft) throw PlatformException(code: 'kaputt');
      return antwort;
    });
  }

  setUp(() {
    gerufen.clear();
    // Im Test läuft kein Android; der Dienst hält sich sonst zurück.
    alarme.available = true;
    kanalErsatz();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, null);
    alarme.available = false;
  });

  HoneyBucketModel eimer({String id = 'b1', String code = 'SO-042'}) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        filledKg: 25,
        waterContent: 17.2,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  group('Die Weckzeit setzen', () {
    test('schickt Eimer, Zeitpunkt und Text hinüber', () async {
      final uhr = HoneyWarmer(
          startedAt: DateTime(2026, 11, 24, 9), requiredHours: 48);

      final ok = await alarme.schedule(
          bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 24, 10));

      expect(ok, isTrue);
      expect(gerufen, hasLength(1));
      expect(gerufen.first.method, 'schedule');
      final args = gerufen.first.arguments as Map;
      expect(args['bucketId'], 'b1');
      expect(args['dueAtMillis'], DateTime(2026, 11, 26, 9)
          .millisecondsSinceEpoch);
      expect(args['title'], contains('SO-042'));
      expect(args['text'], contains('48 h'));
    });

    test('eine abgelaufene Uhr meldet sich nicht mehr', () async {
      // Eine Meldung, die sofort kommt, sagt nichts, was nicht schon am
      // Eimer steht.
      final uhr = HoneyWarmer(
          startedAt: DateTime(2026, 11, 24, 9), requiredHours: 48);

      final ok = await alarme.schedule(
          bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 27, 9));

      expect(ok, isFalse);
      expect(gerufen, isEmpty, reason: 'kein Aufruf, nicht nur kein Erfolg');
    });

    test('ein Fehler der Gegenseite bleibt ein Nein', () async {
      kanalErsatz(wirft: true);
      final uhr = HoneyWarmer(
          startedAt: DateTime(2026, 11, 24, 9), requiredHours: 24);

      expect(
        await alarme.schedule(
            bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 24, 10)),
        isFalse,
      );
    });

    test('ohne Android wird gar nicht gerufen', () async {
      alarme.available = false;
      final uhr = HoneyWarmer(
          startedAt: DateTime(2026, 11, 24, 9), requiredHours: 24);

      expect(await alarme.canNotify(), isFalse);
      expect(
        await alarme.schedule(
            bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 24, 10)),
        isFalse,
      );
      await alarme.cancel('b1');
      expect(gerufen, isEmpty);
    });

    test('abnehmen nennt den Eimer', () async {
      await alarme.cancel('b7');
      expect(gerufen.single.method, 'cancel');
      expect((gerufen.single.arguments as Map)['bucketId'], 'b7');
      expect((gerufen.single.arguments as Map).containsKey('kind'), isFalse,
          reason: 'ein Aufruf nimmt beide Arten ab – siehe ARTEN in Kotlin');
    });
  });

  group('Zwei Meldungen je Eimer', () {
    tearDown(HoneyWarmer.useDefaults);

    final uhr = HoneyWarmer(
        startedAt: DateTime(2026, 11, 24, 9), requiredHours: 48);

    test('„fertig" und „zu lange" sind verschiedene Zeitpunkte', () {
      // Der ganze Grund für die zweite Meldung: 48 h fertig, 72 h zu lange.
      expect(WarmerAlarms.dueAtOf(uhr, WarmerAlarmKind.fertig),
          DateTime(2026, 11, 26, 9));
      expect(WarmerAlarms.dueAtOf(uhr, WarmerAlarmKind.zuLang),
          DateTime(2026, 11, 27, 9));
    });

    test('beide gehen mit ihrer Art hinüber', () async {
      final stehen = await alarme.scheduleAll(
          bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 24, 10));

      expect(stehen, 2);
      expect(gerufen, hasLength(2));

      final erst = gerufen.first.arguments as Map;
      final zweit = gerufen.last.arguments as Map;
      expect(erst['kind'], 'fertig');
      expect(zweit['kind'], 'zuLang');
      expect(erst['dueAtMillis'],
          DateTime(2026, 11, 26, 9).millisecondsSinceEpoch);
      expect(zweit['dueAtMillis'],
          DateTime(2026, 11, 27, 9).millisecondsSinceEpoch);
      expect(erst['dueAtMillis'], isNot(zweit['dueAtMillis']));
      expect(erst['title'], isNot(zweit['title']),
          reason: 'zwei Meldungen, zwei Nachrichten');
    });

    test('die Warnung wird nicht gesetzt, wenn sie schon vorbei ist',
        () async {
      // Vier Tage drin: „fertig" ist durch, und eine Warnung von vorgestern
      // sagt nichts, was nicht schon am Eimer steht.
      final stehen = await alarme.scheduleAll(
          bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 28, 9));

      expect(stehen, 0);
      expect(gerufen, isEmpty, reason: 'kein Aufruf, nicht nur kein Erfolg');
    });

    test('nur die Warnung, wenn „fertig" schon durch ist', () async {
      final stehen = await alarme.scheduleAll(
          bucket: eimer(), warmer: uhr, now: DateTime(2026, 11, 26, 10));

      expect(stehen, 1);
      expect(gerufen, hasLength(1));
      expect((gerufen.single.arguments as Map)['kind'], 'zuLang');
    });

    test('die eingestellte Höchstdauer verschiebt die Warnung', () async {
      HoneyWarmer.apply(maxHours: 60);

      await alarme.schedule(
          bucket: eimer(),
          warmer: uhr,
          kind: WarmerAlarmKind.zuLang,
          now: DateTime(2026, 11, 24, 10));

      expect((gerufen.single.arguments as Map)['dueAtMillis'],
          DateTime(2026, 11, 26, 21).millisecondsSinceEpoch);
    });
  });

  // Das Gerüst für die beiden Gruppen, die echte Eimer mit Uhren brauchen:
  // das Wiederanmelden beim Start und das Abnehmen davor.
  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 7),
    );
    await DatabaseService.createStockTables(db);
    // Die Uhren am Eimer stehen in einer eigenen Tabelle, und der Dienst
    // sieht beim Herausnehmen dort nach.
    await DatabaseService.createBucketTimers(db);
    final datenbank = DatabaseService();
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  Future<HoneyBucketModel> anlegen(String id, String code) async {
    final bucket = eimer(id: id, code: code);
    await DatabaseService().insertHoneyBucket(bucket);
    return bucket;
  }

  group('Beim Start wiederanmelden', () {
    test('nur die Eimer mit laufender Uhr', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001');
      final b = await anlegen('b2', 'SO-002');
      await anlegen('b3', 'SO-003'); // war nie im Schrank

      await service.startWarmer(a, at: DateTime(2026, 11, 24, 9));
      await service.startWarmer(b, at: DateTime(2026, 11, 24, 9));
      await service.stopWarmer(b, at: DateTime(2026, 11, 25, 9));

      final offen = await service.runningWarmers();
      expect(offen.map((u) => u.bucket.id), ['b1']);

      gerufen.clear();
      final gesetzt = await alarme.reregister(
          honey: service, now: DateTime(2026, 11, 25, 10));

      expect(gesetzt, 1, reason: 'eine Uhr, nicht zwei Weckzeiten');
      // Zwei Weckzeiten für diese eine Uhr: fertig und zu lange.
      expect(gerufen, hasLength(2));
      expect(gerufen.map((r) => (r.arguments as Map)['bucketId']),
          ['b1', 'b1']);
      expect(gerufen.map((r) => (r.arguments as Map)['kind']),
          ['fertig', 'zuLang']);
    });

    test('abgelaufene Uhren werden nicht neu angemeldet', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001');
      await service.startWarmer(a, at: DateTime(2026, 11, 24, 9));

      gerufen.clear();
      // Zwei Wochen später: die Uhr ist längst durch.
      final gesetzt = await alarme.reregister(
          honey: service, now: DateTime(2026, 12, 8, 9));

      expect(gesetzt, 0);
      expect(gerufen, isEmpty);
      // Die Uhr steht trotzdem noch im Verlauf – am Eimer ist sie zu sehen.
      expect(await service.runningWarmers(), hasLength(1));
    });

    test('ohne Eimer passiert nichts', () async {
      final service = await dienst();
      expect(await alarme.reregister(honey: service), 0);
      expect(gerufen, isEmpty);
    });
  });

  group('Alle Weckzeiten abnehmen', () {
    // Das Gegenstück zum Wiederanmelden: vor dem Zurücklesen einer
    // Sicherung und vor dem Zurücksetzen der Test-App. Was danach noch
    // steht, meldet sich für einen Eimer, den die App nicht mehr kennt.

    test('nur die Eimer mit laufender Uhr, jeder einmal', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001');
      final b = await anlegen('b2', 'SO-002');
      await anlegen('b3', 'SO-003'); // war nie im Schrank

      await service.startWarmer(a, at: DateTime(2026, 11, 24, 9));
      await service.startWarmer(b, at: DateTime(2026, 11, 24, 9));
      await service.stopWarmer(b, at: DateTime(2026, 11, 25, 9));
      // Derselbe Eimer hat zusätzlich eine Maßnahmen-Uhr. Abgenommen wird
      // er trotzdem nur einmal: ein Aufruf nimmt alle Arten mit.
      await service.startTimer(a, label: 'Rühren', intervalMinutes: 30);

      gerufen.clear();
      final abgenommen = await alarme.cancelAll(honey: service);

      expect(abgenommen, 1);
      expect(gerufen.map((r) => r.method), ['cancel']);
      expect((gerufen.single.arguments as Map)['bucketId'], 'b1');
    });

    test('ohne laufende Uhr wird nichts gerufen', () async {
      final service = await dienst();
      await anlegen('b1', 'SO-001');

      expect(await alarme.cancelAll(honey: service), 0);
      expect(gerufen, isEmpty,
          reason: 'kein Aufruf ins Leere – sonst stünde im Protokoll, es '
              'seien Weckzeiten abgenommen worden, die es nie gab');
    });

    test('ohne Android wird gar nicht gerufen', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001');
      await service.startWarmer(a, at: DateTime(2026, 11, 24, 9));

      alarme.available = false;
      gerufen.clear();

      expect(await alarme.cancelAll(honey: service), 0);
      expect(gerufen, isEmpty);
    });
  });

  group('Die Zeile am Start-Bildschirm', () {
    WarmerTimer uhr(String code, DateTime hinein, {int stunden = 24}) =>
        WarmerTimer(
          bucket: eimer(id: code, code: code),
          warmer: HoneyWarmer(startedAt: hinein, requiredHours: stunden),
        );

    final jetzt = DateTime(2026, 11, 24, 9);

    test('ohne laufende Uhr steht da nichts', () {
      expect(HoneyService.warmerLine(const [], now: jetzt), isEmpty);
    });

    test('einer drin: wann er durch ist', () {
      final zeile = HoneyService.warmerLine(
          [uhr('SO-042', DateTime(2026, 11, 23, 14, 30))],
          now: jetzt);

      expect(zeile, '1 Eimer drin, um 14:30 durch');
    });

    test('mehrere: der nächste gibt die Zeit', () {
      final zeile = HoneyService.warmerLine([
        uhr('SO-042', DateTime(2026, 11, 23, 18)),
        uhr('RA-041', DateTime(2026, 11, 23, 14, 30)),
      ], now: jetzt);

      expect(zeile, '2 Eimer drin, der nächste um 14:30 durch');
    });

    test('über Nacht steht der Tag dabei', () {
      // „um 14:30" allein läse sich wie heute – bei einer 48-Stunden-Uhr
      // ist das die Falle.
      final zeile = HoneyService.warmerLine(
          [uhr('SO-042', DateTime(2026, 11, 23, 14, 30), stunden: 48)],
          now: jetzt);

      expect(zeile, '1 Eimer drin, morgen um 14:30 durch');
    });

    test('weiter weg steht das Datum', () {
      final zeile = HoneyService.warmerLine(
          [uhr('SO-042', DateTime(2026, 11, 23, 14, 30), stunden: 72)],
          now: jetzt);

      expect(zeile, '1 Eimer drin, am 26.11.2026 um 14:30 durch');
    });

    test('ist einer durch, steht sein Code da – keine alte Uhrzeit', () {
      final zeile = HoneyService.warmerLine([
        uhr('SO-042', DateTime(2026, 11, 22, 8)),
        uhr('RA-041', DateTime(2026, 11, 24, 8)),
      ], now: jetzt);

      expect(zeile, '2 Eimer drin, SO-042 ist durch');
    });
  });

  group('Die Texte', () {
    tearDown(HoneyWarmer.useDefaults);

    final uhr = HoneyWarmer(
        startedAt: DateTime(2026, 11, 24, 9), requiredHours: 24);

    test('nennen Code, Sorte und Stunden', () {
      expect(WarmerAlarms.titleFor(eimer()), 'Eimer SO-042 ist durchgewärmt');
      expect(WarmerAlarms.textFor(eimer(), uhr),
          'Sommerblüte stand 24 h im Wärmeschrank und kann heraus.');
    });

    test('die Warnung sagt, wie lange – und warum', () {
      expect(
          WarmerAlarms.titleFor(eimer(), kind: WarmerAlarmKind.zuLang),
          'Eimer SO-042 steht seit 3 Tagen im Wärmeschrank');
      expect(
          WarmerAlarms.textFor(eimer(), uhr, kind: WarmerAlarmKind.zuLang),
          'Bei 40 °C über Tage steigt der HMF – er sollte heraus.');
    });

    test('die Höchstdauer steht im Titel, nicht die Fertigzeit', () {
      HoneyWarmer.apply(maxHours: 36);
      expect(WarmerAlarms.titleFor(eimer(), kind: WarmerAlarmKind.zuLang),
          contains('36 Stunden'));
      expect(WarmerAlarms.titleFor(eimer(), kind: WarmerAlarmKind.zuLang),
          isNot(contains('24')));
    });
  });
}
