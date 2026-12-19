import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/season_bundle.dart';
import 'package:beebrain/models/year_day.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/season_alarms.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';

/// Die Meldung zum Stichtag, soweit sie ohne Handy prüfbar ist.
///
/// Was hier steht: wann die Weckzeit fällig ist, was in der Meldung steht,
/// und dass Dart die richtigen Aufrufe mit den richtigen Namen abschickt.
///
/// Was hier NICHT steht und nur auf dem Gerät zu sehen ist: ob Android die
/// Weckzeit über Monate hält und ob die Meldung tatsächlich kommt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final alarme = WarmerAlarms();
  final gerufen = <MethodCall>[];

  /// Die Kotlin-Seite gibt es im Test nicht – also einer, der mitschreibt.
  void kanalErsatz() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      return true;
    });
  }

  setUp(() async {
    gerufen.clear();
    // Im Test läuft kein Android; der Dienst hält sich sonst zurück.
    alarme.available = true;
    kanalErsatz();
    PersonalizationService().resetForTests();
    await PersonalizationService().load();
    // Die Datenbank im Speicher steht über alle Tests hinweg: Ein Tag aus
    // dem vorigen Test käme beim Laden wieder mit.
    for (final gang in SeasonBundleCatalog.bundles) {
      await SeasonService().setDay(gang.id, null);
    }
    gerufen.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, null);
    alarme.available = false;
  });

  final fruehjahr = SeasonBundleCatalog.byId('fruehjahr')!;

  group('Wann die Meldung fällig ist', () {
    test('ohne Stichtag gar nicht', () {
      expect(SeasonAlarms.dueAtOf(null), isNull);
    });

    test('ein Tag, der noch kommt, liegt in diesem Jahr um acht', () {
      final wann = SeasonAlarms.dueAtOf(
        YearDay(month: 3, day: 15),
        now: DateTime(2026, 2, 1, 10),
      );
      expect(wann, DateTime(2026, 3, 15, 8));
    });

    test('heute vor acht meldet noch heute', () {
      final wann = SeasonAlarms.dueAtOf(
        YearDay(month: 3, day: 15),
        now: DateTime(2026, 3, 15, 6, 30),
      );
      expect(wann, DateTime(2026, 3, 15, 8));
    });

    test('heute nach acht ist die Meldung gelaufen – dann erst nächstes Jahr',
        () {
      final wann = SeasonAlarms.dueAtOf(
        YearDay(month: 3, day: 15),
        now: DateTime(2026, 3, 15, 9),
      );
      expect(wann, DateTime(2027, 3, 15, 8),
          reason: 'Eine Weckzeit von heute Morgen würde nie mehr wecken');
    });

    test('um Punkt acht ist die Meldung raus', () {
      // Der Grenzfall zwischen den beiden Tests davor: Zu dieser Minute
      // weckt Android gerade; eine Weckzeit auf genau jetzt käme nie mehr.
      final wann = SeasonAlarms.dueAtOf(
        YearDay(month: 3, day: 15),
        now: DateTime(2026, 3, 15, 8),
      );
      expect(wann, DateTime(2027, 3, 15, 8));
    });

    test('ein Tag, der vorbei ist, liegt im nächsten Jahr', () {
      final wann = SeasonAlarms.dueAtOf(
        YearDay(month: 3, day: 15),
        now: DateTime(2026, 8, 1),
      );
      expect(wann, DateTime(2027, 3, 15, 8));
    });

    test('der 29. Februar rutscht im nächsten Jahr ans Monatsende', () {
      final wann = SeasonAlarms.dueAtOf(
        YearDay(month: 2, day: 29),
        now: DateTime(2028, 6, 1),
      );
      expect(wann, DateTime(2029, 2, 28, 8),
          reason: '2029 ist kein Schaltjahr');
    });

    test('die Weckzeit liegt immer in der Zukunft', () {
      for (final monat in [1, 4, 7, 10, 12]) {
        final jetzt = DateTime(2026, monat, 15, 12);
        final wann = SeasonAlarms.dueAtOf(YearDay(month: 3, day: 15),
            now: jetzt);
        expect(wann!.isAfter(jetzt), isTrue,
            reason: 'Im Monat $monat läge sie sonst hinter uns');
      }
    });
  });

  group('Was in der Meldung steht', () {
    test('der Titel nennt den Gang', () {
      expect(SeasonAlarms.titleFor(fruehjahr),
          'Frühjahrsvorbereitung: Stichtag');
    });

    test('der Text nennt das Datum und die Arbeiten', () {
      final text =
          SeasonAlarms.textFor(fruehjahr, YearDay(month: 3, day: 15));
      expect(text, startsWith('Stichtag ist der 15. März.'));
      for (final arbeit in fruehjahr.tasks) {
        expect(text, contains(arbeit.title));
      }
    });

    test('der Text sagt nicht „heute"', () {
      // Die Meldung kommt ungenau (Doze); nach Mitternacht wäre „heute"
      // falsch, das Datum stimmt immer.
      final text =
          SeasonAlarms.textFor(fruehjahr, YearDay(month: 3, day: 15));
      expect(text.toLowerCase(), isNot(contains('heute')));
    });

    test('ein Gang ohne bekannte Arbeiten nennt nur das Datum', () {
      const leer = SeasonBundle(
        id: 'leer',
        title: 'Leer',
        description: '',
        taskIds: ['gibtesnicht'],
      );
      expect(SeasonAlarms.textFor(leer, YearDay(month: 5, day: 1)),
          'Stichtag ist der 1. Mai.');
    });
  });

  group('Was an die Kotlin-Seite geht', () {
    test('ohne Stichtag wird nichts gesetzt', () async {
      expect(await SeasonAlarms().scheduleFor(fruehjahr), isFalse);
      expect(gerufen, isEmpty);
    });

    test('mit Stichtag geht ein schedule unter dem Saison-Kanal hinaus',
        () async {
      await SeasonService().setDay(fruehjahr.id, YearDay(month: 3, day: 15));
      final gesetzt = await SeasonAlarms()
          .scheduleFor(fruehjahr, now: DateTime(2026, 2, 1));

      expect(gesetzt, isTrue);
      expect(gerufen.single.method, 'schedule');
      final argumente = gerufen.single.arguments as Map;
      expect(argumente['bucketId'], 'fruehjahr',
          reason: 'Die Kennung rechnet Kotlin aus Gang und Art');
      expect(argumente['kind'], 'stichtag');
      expect(argumente['channel'], 'saison',
          reason: 'Sonst stünde über der Meldung „Wärmeschrank"');
      expect(argumente['dueAtMillis'],
          DateTime(2026, 3, 15, 8).millisecondsSinceEpoch);
      expect(argumente['title'], 'Frühjahrsvorbereitung: Stichtag');
    });

    test('ein weggenommener Tag nimmt die Weckzeit ab und setzt keine neue',
        () async {
      await SeasonService().setDay(fruehjahr.id, null);
      final steht = await SeasonAlarms()
          .applyDay(fruehjahr, now: DateTime(2026, 2, 1));

      expect(steht, isFalse);
      expect(gerufen.map((r) => r.method), ['cancel'],
          reason: 'Ohne das Abnehmen meldete sich die alte Weckzeit weiter');
    });

    test('ein gesetzter Tag wird abgenommen und neu gesetzt', () async {
      await SeasonService().setDay(fruehjahr.id, YearDay(month: 3, day: 15));
      final steht = await SeasonAlarms()
          .applyDay(fruehjahr, now: DateTime(2026, 2, 1));

      expect(steht, isTrue);
      expect(gerufen.map((r) => r.method), ['cancel', 'schedule']);
    });

    test('abnehmen nennt nur die eigene Art', () async {
      await SeasonAlarms().cancelFor('fruehjahr');
      expect(gerufen.single.method, 'cancel');
      final argumente = gerufen.single.arguments as Map;
      expect(argumente['bucketId'], 'fruehjahr');
      expect(argumente['kinds'], ['stichtag'],
          reason: 'Die Wärmeschrank-Weckzeiten gehen das nichts an');
    });
  });

  group('Beim Start neu anmelden', () {
    test('jeder Gang wird zuerst abgenommen', () async {
      // Sonst bliebe die Weckzeit eines weggenommenen Stichtags stehen.
      final gesetzt = await SeasonAlarms().reregister();
      expect(gesetzt, 0, reason: 'Kein Gang hat einen Tag');
      expect(gerufen.map((r) => r.method).toSet(), {'cancel'});
      expect(gerufen.length, SeasonBundleCatalog.bundles.length);
    });

    test('nur Gänge mit Stichtag bekommen eine Weckzeit', () async {
      await SeasonService().setDay(fruehjahr.id, YearDay(month: 3, day: 15));
      final gesetzt =
          await SeasonAlarms().reregister(now: DateTime(2026, 2, 1));

      expect(gesetzt, 1);
      final gesetzte =
          gerufen.where((r) => r.method == 'schedule').toList();
      expect(gesetzte.length, 1);
      expect((gesetzte.single.arguments as Map)['bucketId'], 'fruehjahr');
    });

    test('ein weggenommener Tag setzt keine Weckzeit mehr', () async {
      await SeasonService().setDay(fruehjahr.id, YearDay(month: 3, day: 15));
      await SeasonService().setDay(fruehjahr.id, null);

      final gesetzt =
          await SeasonAlarms().reregister(now: DateTime(2026, 2, 1));
      expect(gesetzt, 0);
      expect(gerufen.any((r) => r.method == 'schedule'), isFalse);
    });
  });
}
