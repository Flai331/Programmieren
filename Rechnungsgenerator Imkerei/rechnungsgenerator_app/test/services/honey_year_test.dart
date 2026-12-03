import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/honey_year_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Honigjahr in der Auswertung.
///
/// Die Auswertung kannte Rechnungen und Kasse, aber nicht die Ernte. Hier
/// steht, was ein Jahr zusammenzählt: woher der Honig kam, was er je Sorte
/// war, was davon im Glas ist und was der Zukauf gekostet hat.
void main() {
  /// Ein Eimer mit Stand – die Einwaage ist das, was ins Jahr zählt.
  HoneyBucketStatus eimer({
    required String id,
    String variety = HoneyVarieties.summer,
    String? varietyName,
    String? origin,
    String? beekeeper,
    double kg = 25,
    double abgefuellt = 0,
    double entnommen = 0,
    double? preis,
    DateTime? datum,
  }) =>
      HoneyBucketStatus(
        bucket: HoneyBucketModel(
          id: id,
          code: 'XX-26-$id',
          number: 1,
          variety: variety,
          varietyName: varietyName,
          origin: origin,
          beekeeper: beekeeper,
          harvestDate: datum ?? DateTime(2026, 7, 14),
          filledKg: kg,
          priceTotal: preis,
          state: HoneyStates.readyToBottle,
          createdAt: DateTime(2026, 7, 14),
        ),
        bottledKg: abgefuellt,
        withdrawnKg: entnommen,
      );

  group('Die Jahre', () {
    test('das jüngste steht vorn, jedes nur einmal', () {
      final jahre = HoneyYearService.years([
        eimer(id: '1', datum: DateTime(2024, 6, 1)).bucket,
        eimer(id: '2', datum: DateTime(2026, 7, 14)).bucket,
        eimer(id: '3', datum: DateTime(2026, 5, 2)).bucket,
      ]);

      expect(jahre, [2026, 2024]);
    });

    test('ohne Eimer gibt es kein Jahr', () {
      expect(HoneyYearService.years(const []), isEmpty);
    });
  });

  group('Kilo je Herkunft', () {
    test('geschleudert, gekauft und sonstiges stehen getrennt', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(id: '1', kg: 25),
          eimer(id: '2', kg: 20, origin: HoneyOrigins.bought, preis: 140),
          eimer(id: '3', kg: 5, origin: HoneyOrigins.other),
        ],
      );

      expect(jahr.kg, 50);
      expect(jahr.origins.map((h) => h.label), ['Geschleudert', 'Gekauft', 'Sonstiges'],
          reason: 'die größte Menge zuerst');
      expect(jahr.origins.first.kg, 25);
    });

    test('ohne Eintrag am Eimer zählt der Honig als geschleudert', () {
      // Die Eimer aus der Zeit vor der Herkunft tragen nichts – und sind
      // selbst geschleudert, siehe [HoneyBucketModel.originKey].
      final jahr = HoneyYearService.of(year: 2026, buckets: [eimer(id: '1')]);

      expect(jahr.origins.single.origin, HoneyOrigins.extracted);
    });

    test('ein anderes Jahr bleibt draußen', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(id: '1', kg: 25),
          eimer(id: '2', kg: 30, datum: DateTime(2025, 7, 1)),
        ],
      );

      expect(jahr.kg, 25);
    });

    test('ein Jahr ohne Eimer ist leer', () {
      final jahr = HoneyYearService.of(year: 2026, buckets: [
        eimer(id: '1', datum: DateTime(2025, 7, 1)),
      ]);

      expect(jahr.isEmpty, isTrue);
      expect(jahr.kg, 0);
    });
  });

  group('Kilo je Sorte', () {
    test('abgefüllt und noch im Eimer stehen je Sorte', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(id: '1', kg: 25, abgefuellt: 10),
          eimer(id: '2', kg: 25, abgefuellt: 25),
          eimer(id: '3', variety: HoneyVarieties.rape, kg: 20),
        ],
      );

      final sommer =
          jahr.varieties.firstWhere((s) => s.variety == HoneyVarieties.summer);
      expect(sommer.kg, 50);
      expect(sommer.bottledKg, 35);
      expect(sommer.currentKg, 15);

      expect(jahr.bottledKg, 35);
      expect(jahr.currentKg, 35, reason: '15 kg Sommer und 20 kg Raps');
      expect(jahr.varieties.map((s) => s.label), ['Raps', 'Sommerblüte'],
          reason: 'nach Namen sortiert');
    });

    test('was neben den Gläsern wegging, fehlt in beiden Zahlen', () {
      // Met, Fassware, Futter: Die Einwaage ist nicht abgefüllt und steht
      // auch nicht mehr im Eimer.
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [eimer(id: '1', kg: 25, abgefuellt: 10, entnommen: 5)],
      );

      expect(jahr.kg, 25);
      expect(jahr.bottledKg, 10);
      expect(jahr.currentKg, 10);
    });

    test('der freie Sortenname steht unter seinem Namen', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(
              id: '1',
              variety: HoneyVarieties.other,
              varietyName: 'Phacelia',
              kg: 12),
        ],
      );

      expect(jahr.varieties.single.label, 'Phacelia');
    });
  });

  group('Zukauf in Euro', () {
    test('je Imker, der teuerste zuerst', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(
              id: '1',
              origin: HoneyOrigins.bought,
              beekeeper: 'Imkerei Degen',
              kg: 25,
              preis: 175),
          eimer(
              id: '2',
              origin: HoneyOrigins.bought,
              beekeeper: 'Imkerei Degen',
              kg: 25,
              preis: 175),
          eimer(
              id: '3',
              origin: HoneyOrigins.bought,
              beekeeper: 'Hof Lindemann',
              kg: 20,
              preis: 150),
        ],
      );

      expect(jahr.purchasedKg, 70);
      expect(jahr.purchasedTotal, 500);
      expect(jahr.purchasedPerKg, closeTo(7.142, 0.001));
      expect(jahr.purchases.map((i) => i.beekeeper),
          ['Imkerei Degen', 'Hof Lindemann']);
      expect(jahr.purchases.first.kg, 50);
      expect(jahr.purchases.first.total, 350);
      expect(jahr.purchases.first.perKg, 7);
    });

    test('derselbe Imker anders geschrieben ist eine Zeile', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(
              id: '1',
              origin: HoneyOrigins.bought,
              beekeeper: 'Imkerei Degen',
              preis: 100),
          eimer(
              id: '2',
              origin: HoneyOrigins.bought,
              beekeeper: 'imkerei degen',
              preis: 100),
        ],
      );

      expect(jahr.purchases, hasLength(1));
      expect(jahr.purchases.single.beekeeper, 'Imkerei Degen',
          reason: 'die Schreibweise, die zuerst kam');
      expect(jahr.purchases.single.total, 200);
    });

    test('ein Eimer ohne Preis steht dabei, aber nicht im Geld', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [
          eimer(
              id: '1',
              origin: HoneyOrigins.bought,
              beekeeper: 'Imkerei Degen',
              kg: 25,
              preis: 175),
          eimer(
              id: '2',
              origin: HoneyOrigins.bought,
              beekeeper: 'Imkerei Degen',
              kg: 25),
        ],
      );

      expect(jahr.purchasedKg, 50, reason: 'der Honig ist da');
      expect(jahr.purchasedTotal, 175, reason: 'das Geld nur zur Hälfte belegt');
      expect(jahr.withoutPrice, 1);
    });

    test('eigener Honig ist kein Zukauf', () {
      final jahr = HoneyYearService.of(
        year: 2026,
        buckets: [eimer(id: '1', kg: 25, preis: 999)],
      );

      expect(jahr.purchasedKg, 0);
      expect(jahr.purchasedTotal, 0);
      expect(jahr.purchases, isEmpty);
      expect(jahr.purchasedPerKg, isNull);
    });
  });
}
