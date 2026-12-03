import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Kaufpreis eines Eimers: eine Zahl, zwei Seiten.
///
/// Gespeichert ist der Gesamtpreis – das steht auf dem Zettel des
/// Kollegen. €/kg ist gerechnet und zieht mit, wenn die Einwaage
/// berichtigt wird. Zwei gespeicherte Zahlen wären zwei Wahrheiten, die
/// nach der ersten Berichtigung auseinanderlaufen.
void main() {
  group('Preis rechnen', () {
    test('aus dem Gesamtpreis kommt der Kilopreis', () {
      final plan = HoneyService.planPrice(kg: 25, total: 175);

      expect(plan.total, 175);
      expect(plan.perKg, 7);
    });

    test('aus dem Kilopreis kommt der Gesamtpreis', () {
      final plan = HoneyService.planPrice(kg: 25, perKg: 7);

      expect(plan.total, 175);
      expect(plan.perKg, 7);
    });

    test('der Gesamtpreis gilt, auch wenn beides dasteht', () {
      // Auf dem Zettel steht die Summe – die wird gespeichert.
      final plan = HoneyService.planPrice(kg: 25, total: 175, perKg: 99);

      expect(plan.total, 175);
      expect(plan.perKg, 7);
    });

    test('ohne Einwaage gibt es keinen Kilopreis', () {
      final plan = HoneyService.planPrice(kg: 0, total: 175);

      expect(plan.total, 175);
      expect(plan.perKg, isNull, reason: 'geraten wird nicht');
    });

    test('ohne Einwaage lässt sich aus €/kg keine Summe machen', () {
      final plan = HoneyService.planPrice(kg: 0, perKg: 7);

      expect(plan.isEmpty, isTrue);
      expect(plan.total, isNull);
    });

    test('ohne Angabe steht nichts da', () {
      expect(HoneyService.planPrice(kg: 25).isEmpty, isTrue);
    });
  });

  group('Der Preis am Eimer', () {
    HoneyBucketModel eimer({double kg = 25, double? preis}) =>
        HoneyBucketModel(
          id: 'b1',
          code: 'SO-26-042',
          number: 42,
          variety: HoneyVarieties.summer,
          origin: HoneyOrigins.bought,
          harvestDate: DateTime(2026, 7, 14),
          filledKg: kg,
          priceTotal: preis,
          state: HoneyStates.readyToBottle,
          createdAt: DateTime(2026, 7, 14),
        );

    test('der Kilopreis ist abgeleitet', () {
      expect(eimer(preis: 175).pricePerKg, 7);
    });

    test('eine berichtigte Einwaage verschiebt den Kilopreis', () {
      // Der Zettel bleibt, die Waage hat sich geirrt: 175 € auf 24,5 kg.
      expect(eimer(kg: 24.5, preis: 175).pricePerKg, closeTo(7.142, 0.001));
    });

    test('ohne Preis gibt es keinen Kilopreis', () {
      expect(eimer().pricePerKg, isNull);
    });
  });
}
