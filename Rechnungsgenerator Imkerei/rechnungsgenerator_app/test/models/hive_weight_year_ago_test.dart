import 'package:beebrain/models/hive_action_model.dart';
import 'package:beebrain/models/hive_weight.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Vergleich mit dem Vorjahr – „vor einem Jahr waren es 19 kg".
///
/// Verglichen wird nicht über das Kalenderdatum, sondern über den Tag, der
/// der jüngsten Wiegung minus ein Jahr am nächsten liegt: Gewogen wird am
/// Stand, nicht im Kalender, und zwei Wiegungen liegen nie auf demselben
/// Tag zweier Jahre.
void main() {
  HiveActionModel wiegung(String tag, double kg) => HiveActionModel(
        id: 'w-$tag-$kg',
        hiveId: 'v1',
        date: DateTime.parse(tag),
        type: HiveActionTypes.weighing,
        amount: kg,
        unit: 'kg',
        createdAt: DateTime.parse(tag),
      );

  HiveActionModel andere(String tag, String art) => HiveActionModel(
        id: 'a-$tag-$art',
        hiveId: 'v1',
        date: DateTime.parse(tag),
        type: art,
        amount: 5,
        unit: 'kg',
        createdAt: DateTime.parse(tag),
      );

  group('die jüngste Wiegung im Jahr', () {
    test('ohne Wiegung im Jahr kommt nichts zurueck', () {
      final liste = [wiegung('2025-09-12', 19)];
      expect(HiveWeighing.latestIn(liste, 2026), isNull);
      expect(HiveWeighing.latestIn(liste, 2025)?.amount, 19);
    });

    test('im Jahr zaehlt die spaeteste, nicht die zuletzt eingetippte', () {
      final liste = [
        wiegung('2026-09-20', 21),
        wiegung('2026-07-01', 14),
        wiegung('2026-09-25', 22),
      ];
      expect(HiveWeighing.latestIn(liste, 2026)?.amount, 22);
    });

    test('das Jahr danach bleibt draussen', () {
      final liste = [wiegung('2026-09-20', 21), wiegung('2027-04-01', 9)];
      expect(HiveWeighing.latestIn(liste, 2026)?.amount, 21);
    });

    test('eine andere Massnahme ist keine Wiegung', () {
      final liste = [andere('2026-09-20', HiveActionTypes.harvest)];
      expect(HiveWeighing.latestIn(liste, 2026), isNull);
    });
  });

  group('die passende Wiegung aus dem Vorjahr', () {
    test('ohne Vorjahr kommt nichts zurueck', () {
      expect(HiveWeighing.yearAgo([wiegung('2026-09-20', 21)]), isNull);
    });

    test('ganz ohne Wiegung kommt nichts zurueck', () {
      expect(HiveWeighing.yearAgo([]), isNull);
      expect(
          HiveWeighing.yearAgo([andere('2026-09-20', HiveActionTypes.feeding)]),
          isNull);
    });

    test('der nächstgelegene Tag im Vorjahr gewinnt', () {
      final liste = [
        wiegung('2026-09-20', 21),
        wiegung('2025-09-18', 19),
        wiegung('2025-08-20', 12),
      ];
      expect(HiveWeighing.yearAgo(liste)?.amount, 19);
    });

    test('auch der Tag nach dem Zieldatum zaehlt', () {
      final liste = [
        wiegung('2026-09-20', 21),
        wiegung('2025-10-05', 17),
        wiegung('2025-07-01', 11),
      ];
      expect(HiveWeighing.yearAgo(liste)?.amount, 17);
    });

    test('mehr als 45 Tage daneben ist kein Vergleich', () {
      final liste = [
        wiegung('2026-09-20', 21),
        // 2025-07-01 liegt 81 Tage vor dem 20.09.2025.
        wiegung('2025-07-01', 11),
      ];
      expect(HiveWeighing.yearAgo(liste), isNull);
    });

    test('genau am Rand zaehlt noch', () {
      final liste = [
        wiegung('2026-09-20', 21),
        wiegung('2025-08-06', 11), // 45 Tage vor dem Zieldatum
      ];
      expect(HiveWeighing.yearAgo(liste)?.amount, 11);
    });

    test('einen Tag weiter nicht mehr', () {
      final liste = [
        wiegung('2026-09-20', 21),
        wiegung('2025-08-05', 11), // 46 Tage
      ];
      expect(HiveWeighing.yearAgo(liste), isNull);
    });

    test('bei gleichem Abstand gewinnt die aeltere – immer dieselbe', () {
      final frueh = wiegung('2025-09-10', 15);
      final spaet = wiegung('2025-09-30', 23);
      expect(
          HiveWeighing.yearAgo([wiegung('2026-09-20', 21), frueh, spaet])?.id,
          frueh.id);
      expect(
          HiveWeighing.yearAgo([wiegung('2026-09-20', 21), spaet, frueh])?.id,
          frueh.id);
    });

    test('eine Wiegung aus demselben Jahr ist kein Vorjahr', () {
      // Verglichen wird gegen das Vorjahr, nicht gegen die vorletzte
      // Wiegung.
      final liste = [wiegung('2026-11-10', 25), wiegung('2026-09-20', 21)];
      expect(HiveWeighing.yearAgo(liste), isNull);
    });

    test('im Dezember gewogen zaehlt der Januar desselben Jahres nicht', () {
      // Der 15.01.2026 liegt nur 26 Tage vom Zieldatum 20.12.2025 weg,
      // ist aber elf Monate her. „Vor einem Jahr" waere falsch.
      final liste = [wiegung('2026-12-20', 24), wiegung('2026-01-15', 11)];
      expect(HiveWeighing.yearAgo(liste), isNull);
      expect(HiveWeighing.yearAgoLine(liste), '');
    });

    test('im Dezember gewogen zaehlt der Dezember des Vorjahres', () {
      final liste = [wiegung('2026-12-20', 24), wiegung('2025-12-18', 20)];
      expect(HiveWeighing.yearAgo(liste)?.amount, 20);
    });

    test('die spaetere Wiegung verschiebt das Zieldatum mit', () {
      final liste = [
        wiegung('2026-05-10', 14),
        wiegung('2025-05-12', 13),
        wiegung('2025-09-20', 19),
      ];
      // Jüngste ist der 10.05.2026 → Zieldatum 10.05.2025 → die 13 kg.
      expect(HiveWeighing.yearAgo(liste)?.amount, 13);
    });

    test('eine Fuetterung aus dem Vorjahr ist kein Vergleich', () {
      // `andere` traegt eine Menge – ohne den Art-Filter saehe sie wie
      // eine Wiegung aus.
      final liste = [
        wiegung('2026-09-20', 21),
        andere('2025-09-18', HiveActionTypes.feeding),
      ];
      expect(HiveWeighing.yearAgo(liste), isNull);
    });

    test('eine naeher liegende Fuetterung verdraengt die Wiegung nicht', () {
      final liste = [
        wiegung('2026-09-20', 21),
        andere('2025-09-19', HiveActionTypes.feeding),
        wiegung('2025-09-10', 15),
      ];
      expect(HiveWeighing.yearAgo(liste)?.amount, 15);
    });

    test('eine Wiegung ohne Menge wird uebergangen', () {
      final ohne = HiveActionModel(
        id: 'leer',
        hiveId: 'v1',
        date: DateTime.parse('2025-09-19'),
        type: HiveActionTypes.weighing,
        createdAt: DateTime.parse('2025-09-19'),
      );
      final liste = [wiegung('2026-09-20', 21), ohne, wiegung('2025-09-10', 15)];
      expect(HiveWeighing.yearAgo(liste)?.amount, 15);
    });
  });

  group('die Zeile zum Vorjahr', () {
    test('ohne Vorjahr steht da nichts', () {
      expect(HiveWeighing.yearAgoLine([wiegung('2026-09-20', 21)]), '');
      expect(HiveWeighing.yearAgoLine([]), '');
    });

    test('mehr als damals', () {
      final zeile = HiveWeighing.yearAgoLine([
        wiegung('2026-09-20', 21),
        wiegung('2025-09-18', 19.5),
      ]);
      expect(zeile, 'Vor einem Jahr am 18.09.2025 waren es 19,5 kg · 1,5 kg mehr');
    });

    test('weniger als damals', () {
      final zeile = HiveWeighing.yearAgoLine([
        wiegung('2026-09-20', 17),
        wiegung('2025-09-18', 19),
      ]);
      expect(zeile, 'Vor einem Jahr am 18.09.2025 waren es 19 kg · 2 kg weniger');
    });

    test('gleich schwer wird gesagt und nicht weggelassen', () {
      final zeile = HiveWeighing.yearAgoLine([
        wiegung('2026-09-20', 19),
        wiegung('2025-09-18', 19),
      ]);
      expect(zeile, 'Vor einem Jahr am 18.09.2025 waren es 19 kg · gleich schwer');
    });
  });
}
