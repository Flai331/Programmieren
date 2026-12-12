import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/season_service.dart';

/// Die Logik des Saisonplans – reine Rechnung, ohne Datenbank.
///
/// Hier steht, was man am Gerät erst im nächsten Jahr merken würde: Ein
/// Stichtag, der im Dezember schon „vorbei" ist, zeigt auf den Frühjahr des
/// nächsten Jahres. Ein Gang über den Jahreswechsel gehört zum Jahr, in dem
/// er begonnen hat. Ein Haken aus dem Vorjahr erledigt nichts. Und die
/// Packliste fällt heraus, sobald eine Arbeit bei allen Völkern getan ist.
void main() {
  HiveModel hive(String id) => HiveModel(
        id: id,
        qrId: 'qr-$id',
        status: 'aktiv',
        createdAt: DateTime(2026, 1, 1),
      );

  HiveActionModel aktion({
    required String hiveId,
    required DateTime date,
    required String type,
  }) =>
      HiveActionModel(
        id: 'a-$hiveId-${date.millisecondsSinceEpoch}',
        hiveId: hiveId,
        date: date,
        type: type,
        createdAt: date,
      );

  /// Alle Aufgaben des Katalogs zum Stand [reference], ohne Maßnahmen.
  List<SeasonTaskStatus> alle({DateTime? reference}) =>
      SeasonService.buildStatuses(
        hives: [hive('h1')],
        actions: const [],
        reference: reference ?? DateTime(2026, 4, 15),
      );

  BundleChore schritt(
    String id, {
    String bundleId = 'fruehjahr',
    int position = 0,
    DateTime? angelegt,
  }) =>
      BundleChore(
        id: id,
        bundleId: bundleId,
        title: 'Schritt $id',
        position: position,
        createdAt: angelegt ?? DateTime(2026, 2, 1),
      );

  BundleChoreMark haken(String id, String choreId, int jahr) => BundleChoreMark(
        id: id,
        choreId: choreId,
        seasonYear: jahr,
        doneAt: DateTime(2026, 4, 2),
      );

  /// Die Frühjahrsgruppe zum Stand im April 2026.
  SeasonBundleStatus fruehjahr({
    required List<HiveModel> hives,
    List<HiveActionModel> actions = const [],
    List<BundleChore> chores = const [],
    List<BundleChoreMark> marks = const [],
  }) {
    final stand = SeasonService.buildStatuses(
      hives: hives,
      actions: actions,
      reference: DateTime(2026, 4, 15),
    );
    return SeasonService.buildBundles(stand, chores: chores, marks: marks)
        .firstWhere((g) => g.bundle.id == 'fruehjahr');
  }

  group('BundleDay – der Stichtag eines Gangs', () {
    test('parse liest „3-15" als 15. März', () {
      final tag = BundleDay.parse('3-15');
      expect(tag, isNotNull);
      expect(tag!.month, 3);
      expect(tag.day, 15);
      expect(tag.stored, '3-15');
      expect(tag.label, '15. März');
    });

    test('parse gibt null bei allem, was kein Tag ist', () {
      expect(BundleDay.parse(null), isNull);
      for (final wert in [
        '',
        '  ',
        'drei-15',
        '3',
        '3-15-2026',
        '0-15',
        '13-1',
        '3-0',
        '3-32',
      ]) {
        expect(BundleDay.parse(wert), isNull,
            reason: '„$wert" ist kein Tag – lieber keiner als ein falscher');
      }
    });

    test('der Name der Einstellung ist gang_tag_<Gang>', () {
      expect(BundleDay.keyFor('fruehjahr'), 'gang_tag_fruehjahr');
    });

    test('inYear: ein Tag, den der Monat nicht hat, rutscht ans Monatsende',
        () {
      // Der 31. Februar darf nicht in den März rutschen.
      expect(BundleDay(month: 2, day: 31).inYear(2026), DateTime(2026, 2, 28),
          reason: '2026 ist kein Schaltjahr');
      expect(BundleDay(month: 2, day: 31).inYear(2028), DateTime(2028, 2, 29),
          reason: '2028 ist ein Schaltjahr');
    });

    test('inYear: ein gewöhnlicher Tag bleibt, wo er ist', () {
      expect(BundleDay(month: 3, day: 15).inYear(2026), DateTime(2026, 3, 15));
    });
  });

  group('SeasonService.daysUntil – Tage bis zum Stichtag', () {
    test('null bei keinem Tag', () {
      expect(SeasonService.daysUntil(null,
          reference: DateTime(2026, 4, 15)), isNull);
    });

    test('0, wenn der Tag heute ist', () {
      expect(
          SeasonService.daysUntil(BundleDay(month: 4, day: 15),
              reference: DateTime(2026, 4, 15)),
          0);
    });

    test('positiv für einen Tag in der Zukunft', () {
      expect(
          SeasonService.daysUntil(BundleDay(month: 4, day: 20),
              reference: DateTime(2026, 4, 15)),
          5);
    });

    test('negativ für einen Tag, der wenige Tage zurückliegt', () {
      expect(
          SeasonService.daysUntil(BundleDay(month: 4, day: 12),
              reference: DateTime(2026, 4, 15)),
          -3);
    });

    test('mehr als ein halbes Jahr zurück: gemeint ist der nächste Durchgang',
        () {
      // Der 15. März 2026 liegt im Dezember 261 Tage zurück. Gemeint ist
      // der 15. März 2027: 104 Tage von hier.
      final tage = SeasonService.daysUntil(BundleDay(month: 3, day: 15),
          reference: DateTime(2026, 12, 1));
      expect(tage, 104);
      expect(tage, greaterThan(0));
      expect(tage, lessThan(120));
    });

    test('knapp innerhalb der 182 Tage bleibt der Tag negativ', () {
      // Der 1. April 2026 liegt am 29. September 181 Tage zurück. Das ist
      // noch im Fenster des laufenden Durchgangs – der Tag bleibt vorbei.
      // Ohne Zeitumstellung dazwischen, daher exakt.
      expect(
          SeasonService.daysUntil(BundleDay(month: 4, day: 1),
              reference: DateTime(2026, 9, 29)),
          -181);
    });

    test('über die Zeitumstellung stimmt die Zahl auf den Tag', () {
      // Vom 1. März bis zum 1. April sind es 31 Kalendertage. In Europa
      // liegt die Umstellung dazwischen: Es sind nur 30 Tage und 23
      // Stunden echte Zeit, und abgeschnitten wären das 30. Gerechnet wird
      // darum über Kalendertage.
      expect(
          SeasonService.daysUntil(BundleDay(month: 4, day: 1),
              reference: DateTime(2026, 3, 1)),
          31);
      // Und zurück: der 1. März vom 1. April aus.
      expect(
          SeasonService.daysUntil(BundleDay(month: 3, day: 1),
              reference: DateTime(2026, 4, 1)),
          -31);
      // Dasselbe über die Umstellung im Oktober.
      expect(
          SeasonService.daysUntil(BundleDay(month: 11, day: 1),
              reference: DateTime(2026, 10, 1)),
          31);
    });
  });

  group('SeasonService.dayDistanceLabel – der Satz unter dem Stichtag', () {
    final ref = DateTime(2026, 4, 15);

    test('ohne Tag steht dort, dass es der Zeitraum der Arbeiten ist', () {
      expect(SeasonService.dayDistanceLabel(null, reference: ref),
          contains('Kein Tag gesetzt'));
    });

    test('am Tag selbst steht „Heute"', () {
      expect(
          SeasonService.dayDistanceLabel(BundleDay(month: 4, day: 15),
              reference: ref),
          'Heute');
    });

    test('Einzahl bei einem Tag: „in 1 Tag"', () {
      expect(
          SeasonService.dayDistanceLabel(BundleDay(month: 4, day: 16),
              reference: ref),
          'in 1 Tag');
    });

    test('Mehrzahl ab zwei Tagen: „in 2 Tagen"', () {
      expect(
          SeasonService.dayDistanceLabel(BundleDay(month: 4, day: 17),
              reference: ref),
          'in 2 Tagen');
    });

    test('Einzahl in der Vergangenheit: „vor 1 Tag"', () {
      expect(
          SeasonService.dayDistanceLabel(BundleDay(month: 4, day: 14),
              reference: ref),
          'vor 1 Tag');
    });

    test('Mehrzahl in der Vergangenheit: „vor 3 Tagen"', () {
      expect(
          SeasonService.dayDistanceLabel(BundleDay(month: 4, day: 12),
              reference: ref),
          'vor 3 Tagen');
    });
  });

  group('SeasonService.withoutBundled – keine Arbeit steht zweimal da', () {
    test('die Arbeiten der Gänge fallen heraus, der Rest bleibt in Ordnung',
        () {
      final tasks = alle();
      final gaenge = SeasonService.buildBundles(tasks);

      final rest = SeasonService.withoutBundled(tasks, gaenge);

      // Im Katalog stehen elf Aufgaben; acht davon sind in einem Gang.
      expect(rest.map((t) => t.task.id),
          ['drohnenrahmen', 'schwarmkontrolle', 'restentmilbung'],
          reason: 'die übrigen bleiben in ihrer Katalogreihenfolge');
    });

    test('ohne Gänge bleibt alles stehen', () {
      final tasks = alle();
      expect(
          SeasonService.withoutBundled(tasks, const []).map((t) => t.task.id),
          tasks.map((t) => t.task.id));
    });

    test('nur die Arbeiten der übergebenen Gänge fallen heraus', () {
      final tasks = alle();
      final nurFruehjahr = SeasonService.buildBundles(tasks)
          .where((g) => g.bundle.id == 'fruehjahr')
          .toList();

      final rest = SeasonService.withoutBundled(tasks, nurFruehjahr);

      expect(rest.map((t) => t.task.id),
          contains('honigernte'),
          reason: 'der Abräum-Gang ist nicht übergeben – seine Arbeit '
              'bleibt einzeln stehen');
      expect(rest.map((t) => t.task.id), isNot(contains('auswinterung')));
    });
  });

  group('SeasonBundleStatus – die Handgriffe eines Gangs', () {
    test('total ist Völker mal Aufgaben plus die Zahl der Schritte', () {
      final ohne = fruehjahr(hives: [hive('h1'), hive('h2')]);
      final mit = fruehjahr(
        hives: [hive('h1'), hive('h2')],
        chores: [schritt('a'), schritt('b')],
      );

      expect(ohne.total, ohne.hiveCount * ohne.tasks.length);
      expect(mit.chores().length, 2);
      expect(mit.total, mit.hiveCount * mit.tasks.length + mit.chores().length,
          reason: 'die Schritte zählen als Handgriffe mit');
      expect(mit.total - ohne.total, 2,
          reason: 'zwei Schritte machen zwei Handgriffe mehr');
    });

    test('ein abgehakter Schritt erhöht doneCount und senkt die offenen', () {
      final offen = fruehjahr(
        hives: [hive('h1')],
        chores: [schritt('a')],
      );
      final erledigt = fruehjahr(
        hives: [hive('h1')],
        chores: [schritt('a')],
        marks: [haken('h', 'a', 2026)],
      );

      expect(erledigt.doneCount, offen.doneCount + 1);
      expect(erledigt.openChores().length, offen.openChores().length - 1);
      expect(erledigt.openChores(), isEmpty);
    });

    test('ein Haken aus einem anderen Saisonjahr zählt nicht', () {
      final g = fruehjahr(
        hives: [hive('h1')],
        chores: [schritt('a')],
        marks: [haken('h', 'a', 2025)],
      );

      expect(g.chores().single.isDone, isFalse,
          reason: 'was im Frühjahr 2025 erledigt wurde, ist 2026 offen');
      expect(g.openChores().single.chore.id, 'a');
    });

    test('seasonYear ist 2026 für den Frühjahrsgang im April 2026', () {
      final g = fruehjahr(hives: [hive('h1')]);
      expect(g.seasonYear(), 2026);
    });

    test('choreStatuses sortiert: position, dann Anlagezeit, dann Kennung', () {
      final gemischt = [
        schritt('x-spaet', position: 2, angelegt: DateTime(2026, 2, 1)),
        schritt('b', position: 1, angelegt: DateTime(2026, 2, 2)),
        schritt('a', position: 1, angelegt: DateTime(2026, 2, 2)),
        schritt('c', position: 1, angelegt: DateTime(2026, 2, 1)),
        // Anderer Gang – darf nicht mitkommen.
        schritt('fremd', bundleId: 'einwintern', position: 0),
      ];

      final stati = SeasonService.choreStatuses(
        bundleId: 'fruehjahr',
        seasonYear: 2026,
        chores: gemischt,
        marks: const [],
      );

      expect(stati.map((s) => s.chore.id), ['c', 'a', 'b', 'x-spaet']);
    });
  });

  group('SeasonService.asFreshRun – der Vorlauf zeigt den kommenden Gang', () {
    // Im Dezember 2026 meint der Vorlauf auf den März den Durchgang 2027.
    final dezember = DateTime(2026, 12, 1);

    test('die Schritte bleiben, der Haken des alten Durchgangs zählt nicht',
        () {
      final laufend = fruehjahr(
        hives: [hive('h1'), hive('h2')],
        actions: [
          aktion(
            hiveId: 'h1',
            date: DateTime(2026, 4, 2),
            type: HiveActionTypes.inspection,
          ),
        ],
        chores: [schritt('a'), schritt('b')],
        marks: [haken('h', 'a', 2026)],
      );
      // Im laufenden Durchgang ist tatsächlich etwas erledigt – sonst
      // prüfte der Test nichts.
      expect(laufend.doneCount, greaterThan(0));
      expect(laufend.chores().first.isDone, isTrue);

      final vorlauf = SeasonService.asFreshRun(laufend, 3);

      expect(vorlauf.isPreview, isTrue);
      expect(vorlauf.previewMonth, 3);
      expect(vorlauf.seasonYear(reference: dezember), 2027);
      expect(vorlauf.chores(reference: dezember).map((c) => c.chore.id),
          ['a', 'b'],
          reason: 'die Schritte selbst bleiben – sie gehören zum Gang');
      expect(vorlauf.chores(reference: dezember).every((c) => !c.isDone),
          isTrue,
          reason: 'der Haken von 2026 gehört zum Durchgang, der vorbei ist');
    });

    test('ein Haken für den kommenden Durchgang steht im Vorlauf schon da',
        () {
      // Darum ist der Vorlauf abhakbar: „Mittelwände bestellen" macht man im
      // Dezember, und im März muss es als erledigt dastehen.
      final laufend = fruehjahr(
        hives: [hive('h1')],
        chores: [schritt('a')],
        marks: [haken('h', 'a', 2027)],
      );
      expect(laufend.chores().single.isDone, isFalse,
          reason: 'für den laufenden Durchgang 2026 ist der Haken nichts');

      final vorlauf = SeasonService.asFreshRun(laufend, 3);

      expect(vorlauf.chores(reference: dezember).single.isDone, isTrue);
    });

    test('die Aufgaben bleiben, die Völker sind alle offen', () {
      final laufend = fruehjahr(
        hives: [hive('h1')],
        actions: [
          aktion(
            hiveId: 'h1',
            date: DateTime(2026, 4, 2),
            type: HiveActionTypes.inspection,
          ),
        ],
      );

      final vorlauf = SeasonService.asFreshRun(laufend, 3);

      expect(vorlauf.tasks.map((t) => t.task.id),
          laufend.tasks.map((t) => t.task.id));
      expect(vorlauf.tasks.first.openCount, 1,
          reason: 'die Maßnahme des letzten Frühjahrs zählt im Vorlauf nicht');
    });
  });

  group('Der Katalog der Gänge', () {
    test('Abräumen und Einwintern stehen im Katalog mit auflösbaren Aufgaben',
        () {
      final abraeumen = SeasonBundleCatalog.byId('abraeumen');
      expect(abraeumen, isNotNull);
      expect(abraeumen!.taskIds, ['honigernte', 'varroa_sommer']);
      expect(abraeumen.tasks.map((t) => t.id), abraeumen.taskIds,
          reason: 'keine Aufgabe darf aus dem Gang herausfallen');

      final einwintern = SeasonBundleCatalog.byId('einwintern');
      expect(einwintern, isNotNull);
      expect(einwintern!.taskIds, ['einfuetterung', 'wintervorbereitung']);
      expect(einwintern.tasks.map((t) => t.id), einwintern.taskIds,
          reason: 'keine Aufgabe darf aus dem Gang herausfallen');
    });

    test('alle Gang-Ids sind eindeutig', () {
      final ids = SeasonBundleCatalog.bundles.map((b) => b.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });
  });
}
