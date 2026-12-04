import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/hive_weight_year_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Stockgewicht eines Jahres über alle Völker.
///
/// Gerechnet wird ohne Datenbank und ohne Bildschirm: Der Dienst bekommt
/// die Völker und die Maßnahmen und gibt die Zeilen zurück.
void main() {
  setUp(HiveTargetWeights.useDefaults);
  tearDown(HiveTargetWeights.useDefaults);

  HiveModel volk(String id,
          {int? nummer, String? art, String status = 'aktiv'}) =>
      HiveModel(
        id: id,
        number: nummer,
        kind: art,
        qrId: 'qr-$id',
        status: status,
        createdAt: DateTime.parse('2024-01-01'),
      );

  HiveActionModel wiegung(String volkId, String tag, double? kg) =>
      HiveActionModel(
        id: 'w-$volkId-$tag',
        hiveId: volkId,
        date: DateTime.parse(tag),
        type: HiveActionTypes.weighing,
        amount: kg,
        unit: 'kg',
        createdAt: DateTime.parse(tag),
      );

  HiveActionModel andere(String volkId, String tag) => HiveActionModel(
        id: 'a-$volkId-$tag',
        hiveId: volkId,
        date: DateTime.parse(tag),
        type: HiveActionTypes.feeding,
        amount: 5,
        unit: 'kg',
        createdAt: DateTime.parse(tag),
      );

  group('die Jahre, in denen gewogen wurde', () {
    test('ohne Wiegung ist die Liste leer', () {
      expect(HiveWeightYearService.years([]), isEmpty);
      expect(HiveWeightYearService.years([andere('v1', '2026-09-20')]),
          isEmpty);
    });

    test('die neuesten zuerst, jedes Jahr nur einmal', () {
      final jahre = HiveWeightYearService.years([
        wiegung('v1', '2024-09-20', 18),
        wiegung('v1', '2026-09-20', 21),
        wiegung('v2', '2026-09-21', 22),
        wiegung('v1', '2025-09-20', 19),
      ]);
      expect(jahre, [2026, 2025, 2024]);
    });

    test('eine Wiegung ohne Menge bringt kein Jahr', () {
      expect(HiveWeightYearService.years([wiegung('v1', '2026-09-20', null)]),
          isEmpty);
    });
  });

  group('der Stand eines Jahres', () {
    test('ohne Wiegung steht das Jahr leer da', () {
      final g = HiveWeightYearService.of(
          hives: [volk('v1', nummer: 1)], actions: const [], year: 2026);
      expect(g.isEmpty, isTrue);
      expect(g.weighedCount, 0);
      expect(g.notWeighedCount, 1);
      expect(g.averageKg, isNull);
      expect(g.lightestKg, isNull);
      expect(g.heaviestKg, isNull);
    });

    test('je Volk zaehlt die juengste Wiegung des Jahres', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1)],
        actions: [
          wiegung('v1', '2026-07-01', 14),
          wiegung('v1', '2026-09-20', 21),
          // Das Folgejahr gehoert nicht ins Jahr 2026.
          wiegung('v1', '2027-04-01', 9),
        ],
        year: 2026,
      );
      expect(g.rows.single.kg, 21);
    });

    test('die Wiegung eines anderen Volkes zaehlt nicht mit', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1), volk('v2', nummer: 2)],
        actions: [wiegung('v2', '2026-09-20', 21)],
        year: 2026,
      );
      final v1 = g.rows.firstWhere((r) => r.hive.id == 'v1');
      expect(v1.kg, isNull);
      expect(g.weighedCount, 1);
      expect(g.notWeighedCount, 1);
    });

    test('die schwersten zuerst, die ungewogenen ans Ende', () {
      final g = HiveWeightYearService.of(
        hives: [
          volk('v1', nummer: 1),
          volk('v2', nummer: 2),
          volk('v3', nummer: 3),
        ],
        actions: [
          wiegung('v1', '2026-09-20', 17),
          wiegung('v3', '2026-09-20', 22),
        ],
        year: 2026,
      );
      expect([for (final r in g.rows) r.hive.id], ['v3', 'v1', 'v2']);
    });

    test('zwei ungewogene stehen nach ihrer Nummer', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v2', nummer: 7), volk('v1', nummer: 3)],
        actions: const [],
        year: 2026,
      );
      expect([for (final r in g.rows) r.hive.id], ['v1', 'v2']);
    });

    test('ein ungewogenes ohne Nummer steht hinten', () {
      final g = HiveWeightYearService.of(
        hives: [volk('ohne'), volk('mit', nummer: 9)],
        actions: const [],
        year: 2026,
      );
      expect([for (final r in g.rows) r.hive.id], ['mit', 'ohne']);
    });

    test('Mittel, leichtestes und schwerstes aus den gewogenen', () {
      final g = HiveWeightYearService.of(
        hives: [
          volk('v1', nummer: 1),
          volk('v2', nummer: 2),
          volk('v3', nummer: 3),
        ],
        actions: [
          wiegung('v1', '2026-09-20', 16),
          wiegung('v2', '2026-09-20', 20),
          // Das ungewogene Volk v3 darf das Mittel nicht verwaessern.
        ],
        year: 2026,
      );
      expect(g.averageKg, 18);
      expect(g.lightestKg, 16);
      expect(g.heaviestKg, 20);
    });

    test('am Ziel und darunter', () {
      HiveTargetWeights.apply('20, Ableger:12');
      final g = HiveWeightYearService.of(
        hives: [
          volk('v1', nummer: 1),
          volk('v2', nummer: 2, art: 'Ableger'),
          // Ohne eigene Zahl gilt die allgemeine – auch fuer MiniPlus.
          volk('v3', nummer: 3, art: 'MiniPlus'),
        ],
        actions: [
          wiegung('v1', '2026-09-20', 17),
          wiegung('v2', '2026-09-20', 12.5),
          wiegung('v3', '2026-09-20', 6),
        ],
        year: 2026,
      );
      expect(g.reachedCount, 1);
      expect(g.belowCount, 2);
      expect(g.withoutTargetCount, 0);
    });

    test('ohne allgemeine Zahl bleibt die fremde Art ohne Ziel', () {
      HiveTargetWeights.apply('Ableger:12');
      final g = HiveWeightYearService.of(
        hives: [
          volk('v1', nummer: 1),
          volk('v2', nummer: 2, art: 'Ableger'),
        ],
        actions: [
          wiegung('v1', '2026-09-20', 17),
          wiegung('v2', '2026-09-20', 12.5),
        ],
        year: 2026,
      );
      expect(g.reachedCount, 1);
      expect(g.belowCount, 0);
      expect(g.withoutTargetCount, 1);
    });

    test('ohne Ziel steht nirgends ein verfehltes', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1)],
        actions: [wiegung('v1', '2026-09-20', 5)],
        year: 2026,
      );
      expect(g.rows.single.reached, isNull);
      expect(g.belowCount, 0);
      expect(g.reachedCount, 0);
      expect(g.withoutTargetCount, 1);
    });

    test('ein ungewogenes Volk zaehlt nicht als eines ohne Ziel', () {
      // Ohne eingestelltes Ziel hat keines ein Ziel – aber „ohne Ziel"
      // meint die gewogenen: Bei einem ungewogenen fehlt die Wiegung,
      // nicht das Ziel.
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1), volk('v2', nummer: 2)],
        actions: [wiegung('v1', '2026-09-20', 17)],
        year: 2026,
      );
      expect(g.withoutTargetCount, 1);
      expect(g.notWeighedCount, 1);
    });

    test('genau am Ziel ist erreicht', () {
      HiveTargetWeights.apply('20');
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1)],
        actions: [wiegung('v1', '2026-09-20', 20)],
        year: 2026,
      );
      expect(g.rows.single.reached, isTrue);
    });

    test('ein abgegebenes Volk zaehlt im Jahr seiner Wiegung mit', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v1', status: 'abgegeben', nummer: 1)],
        actions: [wiegung('v1', '2026-09-20', 21)],
        year: 2026,
      );
      expect(g.rows.single.kg, 21);
      expect(g.weighedCount, 1);
    });

    test('ein abgegebenes Volk ohne Wiegung bleibt draussen', () {
      final g = HiveWeightYearService.of(
        hives: [
          volk('weg', status: 'eingegangen', nummer: 1),
          volk('da', nummer: 2),
        ],
        actions: const [],
        year: 2026,
      );
      expect([for (final r in g.rows) r.hive.id], ['da']);
      expect(g.notWeighedCount, 1);
    });

    test('eine Wiegung ohne Menge ist keine Wiegung', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1)],
        actions: [wiegung('v1', '2026-09-20', null)],
        year: 2026,
      );
      expect(g.rows.single.kg, isNull);
      expect(g.weighedCount, 0);
    });

    test('eine andere Massnahme ist keine Wiegung', () {
      final g = HiveWeightYearService.of(
        hives: [volk('v1', nummer: 1)],
        actions: [andere('v1', '2026-09-20')],
        year: 2026,
      );
      expect(g.rows.single.kg, isNull);
      expect(g.isEmpty, isTrue);
    });
  });
}
