import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/melitherm_flow.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Der Melitherm-Lauf – anhängen und abschließen, gegen eine Datenbank im
/// Speicher.
///
/// Was hier echt läuft: der Dienst für Eimer und Uhren, die Tabelle
/// `bucket_timers`, der Verlauf. Was hier **nicht** läuft: die Kotlin-Seite
/// der Weckzeiten – das ist ein Methodenkanal, der nur mitschreibt. Einen
/// Stecker hat das Melitherm nicht, also fragt hier auch keiner einen.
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

  final jetzt = DateTime(2026, 12, 4, 9);

  Future<MelithermFlow> ablauf() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 25),
    );
    final datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return MelithermFlow(
      honey: HoneyService(datenbank),
      alarms: WarmerAlarms(),
    );
  }

  HoneyService dienst() => HoneyService(DatabaseService());

  Future<HoneyBucketModel> anlegen({
    String id = 'b1',
    String code = 'SO-042',
    int nummer = 42,
    double? groesse = 25,
    String state = HoneyStates.readyToBottle,
    String? crystallization = HoneyCrystallization.coarse,
    String? location,
    String? position,
  }) async {
    final bucket = HoneyBucketModel(
      id: id,
      code: code,
      number: nummer,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: groesse,
      filledKg: 25,
      waterContent: 17.2,
      state: state,
      crystallization: crystallization,
      location: location,
      position: position,
      createdAt: DateTime(2026, 7, 14, 18),
    );
    await DatabaseService().insertHoneyBucket(bucket);
    return bucket;
  }

  Future<List<BucketTimerModel>> uhrenIn(String bucketId) =>
      DatabaseService().getBucketTimers(bucketId);

  Future<HoneyBucketModel?> gelesen(String id) =>
      DatabaseService().getHoneyBucket(id);

  group('Anhängen', () {
    test('legt eine Uhr mit dem Melitherm-Namen, Takt und Anzahl an',
        () async {
      final flow = await ablauf();
      final eimer = await anlegen();

      final lauf = await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt);

      expect(lauf, isNotNull);
      expect(lauf!.timer.label, BucketTimerModel.melithermLabel);
      expect(lauf.timer.intervalMinutes, 30);
      expect(lauf.timer.repeats, 7);
      expect(lauf.timer.startedAt, jetzt);
      expect(lauf.timer.isRunning, isTrue);

      final zeilen = await uhrenIn(eimer.id);
      expect(zeilen, hasLength(1));
      expect(zeilen.single.id, lauf.timer.id);
    });

    test('der Eimer zieht an den Ort des Melitherms um', () async {
      final flow = await ablauf();
      final eimer = await anlegen(location: 'Keller', position: 'Regal 1');

      final lauf = await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt);

      expect(lauf!.bucket.location, 'Melitherm 1');
      // Der Platz geht mit dem Ort: „Regal 1" am Melitherm wäre falsch.
      expect(lauf.bucket.position, isNull);
      expect((await gelesen(eimer.id))!.location, 'Melitherm 1');
    });

    test('ohne Ort bleibt der Eimer, wo er stand', () async {
      final flow = await ablauf();
      final eimer = await anlegen(location: 'Keller', position: 'Regal 1');

      final lauf =
          await flow.start(eimer, minutes: 30, repeats: 7, now: jetzt);

      expect(lauf!.bucket.location, 'Keller');
      expect(lauf.bucket.position, 'Regal 1');
    });

    test('ein Takt unter einer Minute ergibt keine Uhr', () async {
      final flow = await ablauf();
      final eimer = await anlegen();

      expect(await flow.start(eimer, minutes: 0, repeats: 7, now: jetzt),
          isNull);
      expect(await uhrenIn(eimer.id), isEmpty);
    });

    test('eine Anzahl unter eins ergibt keine Uhr', () async {
      final flow = await ablauf();
      final eimer = await anlegen();

      expect(await flow.start(eimer, minutes: 30, repeats: 0, now: jetzt),
          isNull);
      expect(await uhrenIn(eimer.id), isEmpty);
    });

    test('jeder Schritt bekommt seine eigene Weckzeit', () async {
      final flow = await ablauf();
      final eimer = await anlegen();

      final lauf = await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt);

      expect(lauf!.scheduled, 7);
      final arten = gerufen
          .where((r) => r.method == 'schedule')
          .map((r) => (r.arguments as Map)['kind'])
          .toList();
      expect(arten, lauf.timer.alarmKinds);
    });

    test('ohne Erlaubnis läuft die Uhr trotzdem, nur ohne Meldung', () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      // Kein Android: der Weckerdienst hält sich zurück und sagt nein.
      WarmerAlarms().available = false;

      final lauf = await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt);

      expect(lauf!.scheduled, 0);
      expect(lauf.timer.isRunning, isTrue);
      expect(await uhrenIn(eimer.id), hasLength(1));
    });

    test('wird die Erlaubnis verweigert, wird keine Weckzeit gestellt',
        () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      // Anders als im Test darüber: Android **ist** da, sagt aber nein. Dann
      // darf auch nichts gestellt werden – eine Weckzeit ohne Erlaubnis ist
      // eine zugesagte Meldung, die nie kommt.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
        gerufen.add(ruf);
        return ruf.method != 'canNotify' && ruf.method != 'requestPermission';
      });

      final lauf = await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt);

      expect(lauf!.scheduled, 0);
      expect(gerufen.where((r) => r.method == 'schedule'), isEmpty,
          reason: 'ohne Erlaubnis wird nicht einmal gefragt');
      expect(lauf.timer.isRunning, isTrue);
    });
  });

  group('Abschließen', () {
    test('schließt die Uhr und nimmt ihre Weckzeiten ab', () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      final lauf = (await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt))!;
      gerufen.clear();

      final zu = await flow.finish(lauf.bucket, lauf.timer,
          location: 'Keller',
          position: 'Regal 1',
          now: jetzt.add(const Duration(hours: 4)));

      expect(zu.timer.id, lauf.timer.id);
      final zeilen = await uhrenIn(eimer.id);
      expect(zeilen.single.isRunning, isFalse);
      expect(zeilen.single.doneAt, jetzt.add(const Duration(hours: 4)));

      final abgenommen = gerufen.where((r) => r.method == 'cancel').toList();
      expect(abgenommen, hasLength(1));
      expect((abgenommen.single.arguments as Map)['kinds'],
          lauf.timer.alarmKinds);
    });

    test('durch das Melitherm: erster Haken, Markierung weg, Platz gesetzt',
        () async {
      final flow = await ablauf();
      final eimer = await anlegen(
          state: HoneyStates.readyToBottle,
          crystallization: HoneyCrystallization.solid);
      final lauf = (await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt))!;

      final zu = await flow.finish(lauf.bucket, lauf.timer,
          location: 'Keller', position: 'Regal 1');

      expect(zu.wentThrough, isTrue);
      expect(zu.bucket.state, HoneyStates.stateForTicks(1));
      expect(zu.bucket.crystallization, isNull);
      expect(zu.place, PlaceName.join('Keller', 'Regal 1'));
      final frisch = await gelesen(eimer.id);
      expect(frisch!.location, 'Keller');
      expect(frisch.position, 'Regal 1');
      expect(frisch.state, HoneyStates.stateForTicks(1));
    });

    test('ein Ort ohne Platz zieht den Eimer trotzdem um', () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      final lauf = (await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt))!;

      // Nur „Keller", kein Regal – der häufige Fall, wenn der Eimer erst
      // einmal abgestellt wird. Auch dann muss er vom Melitherm weg.
      final zu = await flow.finish(lauf.bucket, lauf.timer,
          location: 'Keller');

      expect(zu.bucket.location, 'Keller');
      expect(zu.bucket.position, isNull);
      expect(zu.place, 'Keller');
      expect((await gelesen(eimer.id))!.location, 'Keller');
    });

    test('ein Platz ohne Ort lässt den Eimer stehen, wo er stand', () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      final lauf = (await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt))!;

      // „Regal 1" ohne Ort ist kein Platz – das Modell kann ihn gar nicht
      // halten. Früher wurde hier trotzdem umgezogen: der Eimer stand danach
      // nirgends, und der Satz behauptete „Steht jetzt: Regal 1".
      final zu = await flow.finish(lauf.bucket, lauf.timer,
          position: 'Regal 1');

      expect(zu.bucket.location, 'Melitherm 1');
      expect(zu.place, isEmpty);
      expect(zu.sentence, isNot(contains('Steht jetzt')));
      expect((await gelesen(eimer.id))!.location, 'Melitherm 1');
    });

    test('abgebrochen lässt Honig und Markierung, wie sie waren', () async {
      final flow = await ablauf();
      final eimer = await anlegen(
          state: HoneyStates.readyToBottle,
          crystallization: HoneyCrystallization.solid);
      final lauf = (await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt))!;

      final zu = await flow.finish(lauf.bucket, lauf.timer,
          throughMelitherm: false);

      expect(zu.wentThrough, isFalse);
      expect(zu.bucket.state, HoneyStates.readyToBottle);
      expect(zu.bucket.crystallization, HoneyCrystallization.solid);
      // Die Uhr ist dennoch zu – darum ging es beim Abbrechen.
      expect((await uhrenIn(eimer.id)).single.isRunning, isFalse);
    });

    test('schließt nur die eine Uhr, eine zweite läuft weiter', () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      final erster = (await flow.start(eimer,
          minutes: 30, repeats: 7, place: 'Melitherm 1', now: jetzt))!;
      final zweiter = await dienst().startTimer(eimer,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt);

      await flow.finish(erster.bucket, erster.timer,
          throughMelitherm: false);

      final zeilen = await uhrenIn(eimer.id);
      expect(zeilen, hasLength(2));
      final andere = zeilen.where((u) => u.id == zweiter!.id).single;
      expect(andere.isRunning, isTrue);
    });
  });

  group('Welche Läufe laufen, und was war das letzte Mal', () {
    test('melithermRuns nimmt nur die Uhren mit dem Melitherm-Namen',
        () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      await flow.start(eimer, minutes: 30, repeats: 7, now: jetzt);
      await dienst().startTimer(eimer,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt);

      final laeufe = await dienst().melithermRuns();

      expect(laeufe, hasLength(1));
      expect(laeufe.single.timer.label, BucketTimerModel.melithermLabel);
      expect(laeufe.single.bucket.id, eimer.id);
    });

    test('ein abgeschlossener Lauf läuft nicht mehr mit', () async {
      final flow = await ablauf();
      final eimer = await anlegen();
      final lauf =
          (await flow.start(eimer, minutes: 30, repeats: 7, now: jetzt))!;

      await flow.finish(lauf.bucket, lauf.timer, throughMelitherm: false);

      expect(await dienst().melithermRuns(), isEmpty);
    });

    test('lastMelitherm findet den letzten Lauf derselben Größe', () async {
      final flow = await ablauf();
      final zwanzigFuenf = await anlegen(id: 'b1', code: 'SO-001', nummer: 1);
      final spaeter = await anlegen(id: 'b2', code: 'SO-002', nummer: 2);

      await flow.start(zwanzigFuenf, minutes: 30, repeats: 7, now: jetzt);
      await flow.start(spaeter,
          minutes: 45, repeats: 9, now: jetzt.add(const Duration(days: 1)));

      final vorschlag = await dienst().lastMelitherm(zwanzigFuenf);

      expect(vorschlag, isNotNull);
      expect(vorschlag!.intervalMinutes, 45);
      expect(vorschlag.repeats, 9);
    });

    test('eine andere Größe hat ihren eigenen Vorschlag', () async {
      final flow = await ablauf();
      final grosser = await anlegen(id: 'b1', code: 'SO-001', nummer: 1);
      final kleiner = await anlegen(
          id: 'b2', code: 'SO-002', nummer: 2, groesse: 12.5);

      await flow.start(grosser, minutes: 45, repeats: 9, now: jetzt);

      expect(await dienst().lastMelitherm(kleiner), isNull,
          reason: 'ein 12,5er erbt den Takt des 25ers nicht');
      expect((await dienst().lastMelitherm(grosser))!.intervalMinutes, 45);
    });

    test('Eimer ohne Größenangabe bilden ihre eigene Gruppe', () async {
      final flow = await ablauf();
      final ohne = await anlegen(id: 'b1', code: 'SO-001', nummer: 1,
          groesse: null);
      final mit = await anlegen(id: 'b2', code: 'SO-002', nummer: 2);

      await flow.start(ohne, minutes: 20, repeats: 3, now: jetzt);

      expect((await dienst().lastMelitherm(ohne))!.intervalMinutes, 20);
      expect(await dienst().lastMelitherm(mit), isNull);
    });

    test('ein Eimer ohne Größenangabe erbt nichts von den 25ern', () async {
      // Die Gegenrichtung zum Test darüber: der Lauf steht an einem 25er,
      // gefragt wird für einen Eimer ohne Angabe. „Keine Angabe" heißt nicht
      // „beliebig" – ein Takt von einer anderen Menge ist geraten.
      final flow = await ablauf();
      final mit = await anlegen(id: 'b1', code: 'SO-001', nummer: 1);
      final ohne = await anlegen(id: 'b2', code: 'SO-002', nummer: 2,
          groesse: null);

      await flow.start(mit, minutes: 20, repeats: 3, now: jetzt);

      expect((await dienst().lastMelitherm(mit))!.intervalMinutes, 20);
      expect(await dienst().lastMelitherm(ohne), isNull);
    });

    test('ohne jeden Lauf gibt es keinen Vorschlag', () async {
      await ablauf();
      final eimer = await anlegen();

      expect(await dienst().lastMelitherm(eimer), isNull);
    });

    test('eine Maßnahme mit anderem Namen ist kein Vorschlag', () async {
      await ablauf();
      final eimer = await anlegen();
      await dienst().startTimer(eimer,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt);

      expect(await dienst().lastMelitherm(eimer), isNull);
    });
  });

  group('Die Sätze', () {
    BucketTimerModel uhr({int minutes = 30, int repeats = 7}) =>
        BucketTimerModel(
          id: 'u1',
          bucketId: 'b1',
          label: BucketTimerModel.melithermLabel,
          startedAt: DateTime(2026, 12, 4, 9),
          intervalMinutes: minutes,
          repeats: repeats,
          createdAt: DateTime(2026, 12, 4, 9),
        );

    HoneyBucketModel eimer({String state = HoneyStates.extracted}) =>
        HoneyBucketModel(
          id: 'b1',
          code: 'SO-042',
          number: 42,
          variety: HoneyVarieties.summer,
          harvestDate: DateTime(2026, 7, 14),
          filledKg: 25,
          waterContent: 17.2,
          state: state,
          createdAt: DateTime(2026, 7, 14, 18),
        );

    test('beim Anhängen stehen Takt, Ende und die Zahl der Meldungen', () {
      final satz = MelithermStart(
        bucket: eimer(),
        timer: uhr(),
        scheduled: 7,
      ).sentence;

      // 9:00 plus 7 × 30 min = 12:30, und der 4.12.2026 ist ein Freitag.
      expect(satz,
          'Hängt am Melitherm – alle 30 min, 7 ×, durch Fr 12:30. '
          'Ich melde mich 7 ×.');
    });

    test('eine einzige Meldung wird nicht gezählt', () {
      final satz = MelithermStart(
        bucket: eimer(),
        timer: uhr(minutes: 90, repeats: 1),
        scheduled: 1,
      ).sentence;

      expect(satz, contains('nach 1 h 30 min'));
      expect(satz, endsWith('Ich melde mich einmal.'));
    });

    test('ohne Weckzeit sagt der Satz, dass keine Meldung kommt', () {
      final satz = MelithermStart(
        bucket: eimer(),
        timer: uhr(),
        scheduled: 0,
      ).sentence;

      expect(satz, endsWith('Ohne Meldung: schau am Eimer nach.'));
    });

    test('durch das Melitherm nennt den Haken danach', () {
      final satz = MelithermDone(
        bucket: eimer(state: HoneyStates.extracted),
        timer: uhr(),
        wentThrough: true,
        place: 'Keller · Regal 1',
      ).sentence;

      expect(
        satz,
        'Melitherm-Lauf ist zu. Steht jetzt: Keller · Regal 1. '
        'Durch das Melitherm – wieder '
        '${HoneyStates.labelOf(HoneyStates.extracted)}.',
      );
    });

    test('abgebrochen sagt ausdrücklich, dass am Honig nichts geschah', () {
      final satz = MelithermDone(
        bucket: eimer(state: HoneyStates.readyToBottle),
        timer: uhr(),
        wentThrough: false,
      ).sentence;

      expect(satz,
          'Melitherm-Lauf ist zu. Abgebrochen – am Honig ändert sich nichts.');
    });

    test('ohne Platz steht kein Platz da', () {
      final satz = MelithermDone(
        bucket: eimer(),
        timer: uhr(),
        wentThrough: true,
      ).sentence;

      expect(satz, isNot(contains('Steht jetzt')));
    });
  });
}
