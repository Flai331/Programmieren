import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/tapo_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';
import 'package:beebrain/services/warmer_flow.dart';
import 'package:beebrain/utils/app_utils.dart';

/// Der Ablauf Hineinstellen und Herausnehmen – gegen eine Datenbank im
/// Speicher.
///
/// Was hier echt läuft: der Dienst für Eimer und Uhren, die Tabelle
/// `bucket_timers`, der Verlauf. Was hier **nicht** läuft: die Kotlin-Seite
/// der Weckzeiten (ein Methodenkanal, der nur mitschreibt) und der Stecker.
/// Der Stecker ist im Test nicht eingerichtet – `TapoService.isConfigured`
/// ist dann von sich aus falsch, und damit wird nichts gefragt. Ob das
/// Schalten selbst stimmt, prüft dieser Test nicht.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final gerufen = <MethodCall>[];

  setUp(() {
    gerufen.clear();
    // Im Test läuft kein Android; der Dienst hält sich sonst zurück. Wie in
    // warmer_alarms_test: ein Kanal, der alles annimmt und mitschreibt.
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
    HoneyWarmer.useDefaults();
  });

  /// Ein Ablauf auf einer frischen Datenbank. Das Schema kommt komplett aus
  /// `createSchemaForTests`, also inklusive `bucket_timers`.
  Future<WarmerFlow> ablauf() async {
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
    return WarmerFlow(
      honey: HoneyService(datenbank),
      alarms: WarmerAlarms(),
      tapo: TapoService(),
    );
  }

  /// Der Dienst auf derselben Datenbank, um Uhren und Vorschläge zu lesen.
  HoneyService dienst() => HoneyService(DatabaseService());

  HoneyBucketModel eimer({
    String id = 'b1',
    String state = HoneyStates.readyToBottle,
    String? location,
  }) =>
      HoneyBucketModel(
        id: id,
        code: 'SO-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        waterContent: 17.2,
        state: state,
        location: location,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  Future<HoneyBucketModel> anlegen({
    String state = HoneyStates.readyToBottle,
    String? location,
  }) async {
    final bucket = eimer(state: state, location: location);
    await DatabaseService().insertHoneyBucket(bucket);
    return bucket;
  }

  /// Die Uhren eines Eimers aus der Tabelle, auch die abgeschlossenen.
  Future<List<BucketTimerModel>> uhrenIn(String bucketId) =>
      DatabaseService().getBucketTimers(bucketId);

  /// Die Verlaufszeilen einer Art.
  Future<List<HoneyBucketEventModel>> verlauf(
    String bucketId,
    String kind,
  ) async =>
      (await DatabaseService().getHoneyEvents(bucketId))
          .where((e) => e.kind == kind)
          .toList();

  final jetzt = DateTime(2026, 12, 3, 9);

  group('Hineinstellen', () {
    test('schreibt die Verlaufszeile, und die Uhr läuft', () async {
      final flow = await ablauf();
      final bucket = await anlegen();

      final ergebnis = await flow.putIn(bucket, hours: 36, now: jetzt);

      expect(ergebnis.warmer.requiredHours, 36);
      expect(ergebnis.warmer.startedAt, jetzt);

      final eingang = await verlauf('b1', HoneyEventKinds.warmerIn);
      expect(eingang, hasLength(1));
      expect(eingang.single.note, '36 h');

      final offen = await dienst().runningWarmers();
      expect(offen.map((u) => u.bucket.id), ['b1']);
    });

    test('ohne Stunden gilt der Vorschlag des Dienstes', () async {
      final flow = await ablauf();
      final bucket = await anlegen();
      final vorschlag = await dienst().suggestedWarmerHours(bucket);

      // Erstes Mal im Schrank: die Vorgabe von 48 Stunden.
      final erstmals = await flow.putIn(bucket, now: jetzt);
      expect(vorschlag, 48);
      expect(erstmals.warmer.requiredHours, vorschlag);

      // Zweites Mal: der Vorschlag wird kürzer, und der Eimer nimmt ihn.
      await flow.takeOut(bucket, now: jetzt.add(const Duration(hours: 50)));
      final zweitVorschlag = await dienst().suggestedWarmerHours(bucket);
      final zweitmals = await flow.putIn(bucket,
          now: jetzt.add(const Duration(days: 4)));
      expect(zweitVorschlag, 24);
      expect(zweitmals.warmer.requiredHours, 24);
    });

    test('jeder brauchbare Wunsch wird eine Uhr in der Tabelle', () async {
      final flow = await ablauf();
      final bucket = await anlegen();

      final ergebnis = await flow.putIn(
        bucket,
        hours: 48,
        now: jetzt,
        wishes: const [
          TimerWish(label: 'Eimer drehen', minutes: 360),
          TimerWish(label: 'Melitherm', minutes: 30, repeats: 7),
        ],
      );

      expect(ergebnis.timers, hasLength(2));
      final zeilen = await uhrenIn('b1');
      expect(zeilen, hasLength(2));
      expect(zeilen.map((u) => u.label),
          containsAll(['Eimer drehen', 'Melitherm']));
      final melitherm =
          zeilen.firstWhere((u) => u.label == 'Melitherm');
      expect(melitherm.repeats, 7);
      expect(melitherm.intervalMinutes, 30);
      expect(melitherm.isRunning, isTrue);
    });

    test('jeder Schritt einer Uhr wird einzeln angemeldet', () async {
      final flow = await ablauf();
      final bucket = await anlegen();

      final ergebnis = await flow.putIn(
        bucket,
        hours: 48,
        now: jetzt,
        wishes: const [
          TimerWish(label: 'Melitherm', minutes: 30, repeats: 7),
        ],
      );

      // Sieben Schritte, sieben verschiedene Kennungen – nicht einer, der
      // sieben Mal angemeldet wird.
      final uhr = ergebnis.timers.single;
      final arten = [for (var i = 1; i <= 7; i++) uhr.alarmKindOf(i)];
      final angemeldet = gerufen
          .where((r) => r.method == 'schedule')
          .map((r) => (r.arguments as Map)['kind'])
          .where((art) => arten.contains(art))
          .toList();
      expect(angemeldet, hasLength(7),
          reason: 'jeder der sieben Schritte braucht seine Weckzeit');
      expect(angemeldet.toSet(), hasLength(7),
          reason: 'die Kennungen der Schritte sind verschieden');
      expect(angemeldet.toSet(), arten.toSet());
    });

    test('ein unbrauchbarer Wunsch legt keine Zeile an und hindert die '
        'anderen nicht', () async {
      final flow = await ablauf();
      final bucket = await anlegen();

      final ergebnis = await flow.putIn(
        bucket,
        hours: 48,
        now: jetzt,
        wishes: const [
          TimerWish(label: '   ', minutes: 60), // leer
          TimerWish(label: 'Eimer drehen', minutes: 0), // keine Zeit
          TimerWish(label: 'Melitherm', minutes: 360), // brauchbar
        ],
      );

      expect(ergebnis.timers, hasLength(1));
      expect(ergebnis.timers.single.label, 'Melitherm');
      final zeilen = await uhrenIn('b1');
      expect(zeilen, hasLength(1), reason: 'nur der brauchbare Wunsch');
      expect(zeilen.single.label, 'Melitherm');
    });

    test('ein Ort setzt den Platz des Eimers', () async {
      final flow = await ablauf();
      final bucket = await anlegen(location: 'Keller');

      await flow.putIn(bucket,
          hours: 48, now: jetzt, place: 'Wärmeschrank 1');

      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.location, 'Wärmeschrank 1');
    });

    test('ohne Ort bleibt der bisherige Platz', () async {
      final flow = await ablauf();
      final bucket = await anlegen(location: 'Keller');

      await flow.putIn(bucket, hours: 48, now: jetzt);

      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.location, 'Keller');
    });

    test('ohne eingerichteten Stecker gibt es kein Stecker-Ergebnis',
        () async {
      final flow = await ablauf();
      final bucket = await anlegen();

      final ergebnis = await flow.putIn(bucket, hours: 48, now: jetzt);

      expect(ergebnis.plug, isNull,
          reason: 'ohne Adresse und Zugang wird der Stecker nicht gefragt');
    });
  });

  group('Herausnehmen', () {
    test('beendet die Uhr, schreibt die Verlaufszeile und nimmt die Meldung '
        'ab', () async {
      final flow = await ablauf();
      final bucket = await anlegen();
      await flow.putIn(bucket, hours: 48, now: jetzt);

      final spaeter = jetzt.add(const Duration(hours: 30));
      await flow.takeOut(bucket, now: spaeter);

      final aus = await verlauf('b1', HoneyEventKinds.warmerOut);
      expect(aus, hasLength(1));
      expect(aus.single.date, spaeter);
      expect(await dienst().runningWarmers(), isEmpty);
      expect(gerufen.map((r) => r.method), contains('cancel'));
    });

    test('setzt done_at auf allen laufenden Uhren des Eimers', () async {
      final flow = await ablauf();
      final bucket = await anlegen();
      await flow.putIn(
        bucket,
        hours: 48,
        now: jetzt,
        wishes: const [
          TimerWish(label: 'Eimer drehen', minutes: 360),
          TimerWish(label: 'Melitherm', minutes: 30, repeats: 7),
        ],
      );

      final spaeter = jetzt.add(const Duration(hours: 10));
      await flow.takeOut(bucket, now: spaeter);

      final zeilen = await uhrenIn('b1');
      expect(zeilen, hasLength(2));
      for (final uhr in zeilen) {
        expect(uhr.doneAt, spaeter, reason: uhr.label);
        expect(uhr.isRunning, isFalse);
      }
    });

    test('gibt die geschlossenen Uhren in closedTimers zurück', () async {
      final flow = await ablauf();
      final bucket = await anlegen();
      await flow.putIn(
        bucket,
        hours: 48,
        now: jetzt,
        wishes: const [
          TimerWish(label: 'Eimer drehen', minutes: 360),
        ],
      );

      final ergebnis =
          await flow.takeOut(bucket, now: jetzt.add(const Duration(hours: 5)));

      expect(ergebnis.closedTimers, hasLength(1));
      expect(ergebnis.closedTimers.single.label, 'Eimer drehen');
    });

    test('nimmt die Weckzeiten der geschlossenen Maßnahme ab', () async {
      final flow = await ablauf();
      final bucket = await anlegen();
      await flow.putIn(
        bucket,
        hours: 48,
        now: jetzt,
        wishes: const [
          TimerWish(label: 'Eimer drehen', minutes: 360),
        ],
      );

      final ergebnis =
          await flow.takeOut(bucket, now: jetzt.add(const Duration(hours: 5)));

      // Der Abnehmen-Aufruf der Maßnahme trägt ihre Kennungen. Der Aufruf
      // für die Wärmeschrank-Meldungen allein genügt nicht.
      final uhr = ergebnis.closedTimers.single;
      final abgenommen = gerufen
          .where((r) => r.method == 'cancel')
          .map((r) => ((r.arguments as Map)['kinds'] as List).cast<String>())
          .where((kinds) => kinds.toSet().containsAll(uhr.alarmKinds))
          .toList();
      expect(abgenommen, isNotEmpty,
          reason: 'die Weckzeit der Maßnahme muss beim Herausnehmen fallen');
    });

    test('melitherm führt in den Zustand, den throughMelitherm setzt',
        () async {
      final flow = await ablauf();
      final bucket = await anlegen(state: HoneyStates.readyToBottle);
      await flow.putIn(bucket, hours: 48, now: jetzt);

      final ergebnis = await flow.takeOut(bucket,
          melitherm: true, now: jetzt.add(const Duration(hours: 50)));

      expect(ergebnis.melitherm, isTrue);
      expect(ergebnis.bucket.state, HoneyStates.stateForTicks(1));
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.state, HoneyStates.stateForTicks(1));
      final zustaende = await verlauf('b1', HoneyEventKinds.state);
      expect(zustaende.single.note, 'durch das Melitherm');
    });

    test('mit state wird der angegebene Zustand gesetzt', () async {
      final flow = await ablauf();
      final bucket = await anlegen(state: HoneyStates.readyToBottle);
      await flow.putIn(bucket, hours: 48, now: jetzt);

      final ergebnis = await flow.takeOut(bucket,
          state: HoneyStates.seeded, now: jetzt.add(const Duration(hours: 50)));

      expect(ergebnis.bucket.state, HoneyStates.seeded);
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.state, HoneyStates.seeded);
      expect(ergebnis.melitherm, isFalse);
    });

    test('derselbe Zustand schreibt keine zusätzliche Zustandszeile',
        () async {
      final flow = await ablauf();
      final bucket = await anlegen(state: HoneyStates.readyToBottle);
      await flow.putIn(bucket, hours: 48, now: jetzt);

      await flow.takeOut(bucket,
          state: HoneyStates.readyToBottle,
          now: jetzt.add(const Duration(hours: 50)));

      final zustaende = await verlauf('b1', HoneyEventKinds.state);
      expect(zustaende, isEmpty,
          reason: 'der Eimer hat den Zustand schon – keine Maßnahme');
    });

    test('Ort und Platz gehen in den Verlauf und an den Eimer', () async {
      final flow = await ablauf();
      final bucket = await anlegen();
      await flow.putIn(bucket, hours: 48, now: jetzt);

      final ergebnis = await flow.takeOut(bucket,
          location: 'Keller',
          position: 'Regal 1',
          now: jetzt.add(const Duration(hours: 50)));

      expect(ergebnis.place, 'Keller · Regal 1');
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.location, 'Keller');
      expect(gelesen.position, 'Regal 1');
    });

    test('ein Platz ohne Ort lässt den Eimer stehen, wo er stand', () async {
      // „Regal 1" ohne Ort ist kein Platz – der Eimer kann ihn gar nicht
      // halten. Würde hier trotzdem umgezogen, stünde er danach nirgends,
      // und der Satz behauptete trotzdem einen Platz.
      final flow = await ablauf();
      final bucket = await anlegen(location: 'Wärmeschrank 1');
      await flow.putIn(bucket, hours: 48, now: jetzt);

      final ergebnis = await flow.takeOut(bucket,
          position: 'Regal 1', now: jetzt.add(const Duration(hours: 50)));

      expect(ergebnis.place, isEmpty);
      expect(ergebnis.sentence, isNot(contains('Regal 1')));
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.location, 'Wärmeschrank 1');
    });
  });

  group('Die Sätze', () {
    // Donnerstag, 3. Dezember 2026. Plus 48 Stunden: Samstag, 09:00.
    final warmer = HoneyWarmer(startedAt: jetzt, requiredHours: 48);

    test('WarmerPutIn nennt Stunden und Fertigzeitpunkt', () {
      final satz = WarmerPutIn(
        warmer: warmer,
        notifies: true,
        timers: const [],
      ).sentence;

      expect(satz, 'Uhr läuft – 48 h, fertig Sa 09:00. Ich melde mich.');
    });

    test('WarmerPutIn ohne Weckzeit sagt, dass keine Meldung kommt', () {
      final satz = WarmerPutIn(
        warmer: warmer,
        notifies: false,
        timers: const [],
      ).sentence;

      expect(satz, contains('Ohne Meldung: schau am Eimer nach.'));
      expect(satz, isNot(contains('Ich melde mich')));
    });

    test('WarmerPutIn mit einer Maßnahme nennt sie', () {
      final uhr = BucketTimerModel(
        id: 'u1',
        bucketId: 'b1',
        label: 'Eimer drehen',
        startedAt: jetzt,
        intervalMinutes: 360,
        repeats: 1,
        createdAt: jetzt,
      );

      final satz = WarmerPutIn(
        warmer: warmer,
        notifies: true,
        timers: [uhr],
      ).sentence;

      expect(satz,
          'Uhr läuft – 48 h, fertig Sa 09:00. Ich melde mich. '
          'Eine Maßnahme dazu: Eimer drehen nach 6 h.');
    });

    test('WarmerPutIn mit mehreren Maßnahmen zählt und nennt jede', () {
      final drehen = BucketTimerModel(
        id: 'u1',
        bucketId: 'b1',
        label: 'Eimer drehen',
        startedAt: jetzt,
        intervalMinutes: 360,
        repeats: 1,
        createdAt: jetzt,
      );
      final melitherm = BucketTimerModel(
        id: 'u2',
        bucketId: 'b1',
        label: 'Melitherm',
        startedAt: jetzt,
        intervalMinutes: 30,
        repeats: 7,
        createdAt: jetzt,
      );

      final satz = WarmerPutIn(
        warmer: warmer,
        notifies: true,
        timers: [drehen, melitherm],
      ).sentence;

      expect(satz, contains('2 Maßnahmen dazu: '));
      expect(satz,
          contains('Eimer drehen nach 6 h, Melitherm alle 30 min, 7 ×.'));
    });

    test('WarmerTakeOut nennt den neuen Platz', () {
      final satz = WarmerTakeOut(
        bucket: eimer(),
        closedTimers: const [],
        place: 'Keller · Regal 1',
      ).sentence;

      expect(satz,
          'Herausgenommen – die Uhr ist aus. Steht jetzt: Keller · Regal 1.');
    });

    test('WarmerTakeOut ohne Platz nennt keinen', () {
      final satz = WarmerTakeOut(
        bucket: eimer(),
        closedTimers: const [],
      ).sentence;

      expect(satz, 'Herausgenommen – die Uhr ist aus.');
      expect(satz, isNot(contains('Steht jetzt')));
    });

    test('WarmerTakeOut nach dem Melitherm nennt den Zustand danach', () {
      final danach = HoneyStates.stateForTicks(1);
      final satz = WarmerTakeOut(
        bucket: eimer(state: danach),
        closedTimers: const [],
        melitherm: true,
      ).sentence;

      expect(
        satz,
        'Herausgenommen – die Uhr ist aus. Durch das Melitherm – wieder '
        '${HoneyStates.labelOf(danach)}.',
      );
    });
  });

  group('Zeitpunkte', () {
    test('weekdayTime nennt Wochentag und Uhrzeit', () {
      expect(AppUtils.weekdayTime(DateTime(2026, 12, 5, 9)), 'Sa 09:00');
    });

    test('weekdayTime zählt die Wochentage richtig durch', () {
      // Mo 30.11.2026 bis So 06.12.2026 – ein voller Durchlauf. Ein
      // verschobener Index fiele hier auf und nicht erst am Schrank.
      final erwartet = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
      for (var i = 0; i < 7; i++) {
        expect(AppUtils.weekdayTime(DateTime(2026, 11, 30 + i, 7, 5)),
            '${erwartet[i]} 07:05');
      }
    });

    test('fertigText setzt „fertig" davor', () {
      expect(WarmerFlow.fertigText(DateTime(2026, 12, 3, 21, 30)),
          'fertig Do 21:30');
    });
  });
}
