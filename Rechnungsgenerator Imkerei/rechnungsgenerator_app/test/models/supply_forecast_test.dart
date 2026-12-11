import 'package:beebrain/models/models.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Einkaufsliste fürs nächste Jahr – gerechnet, ohne Datenbank.
///
/// Verbrauch aus den Abgängen eines Jahres, je Volk, mal geplante Völker,
/// minus was im Lager liegt. Jede Regel steht unten in einem Test.
void main() {
  /// Ein Posten im Lager. Der Name ist gesetzt, damit die Anzeige nicht von
  /// der Gruppe abhängt.
  StockItemModel posten(String id, {String? name, double? preis}) =>
      StockItemModel(
        id: id,
        name: name ?? 'Posten $id',
        category: StockCategories.feed,
        unit: 'kg',
        pricePerUnit: preis,
        createdAt: DateTime(2025, 1, 1),
      );

  /// Eine Lagerbewegung am [tag] mit der signierten Menge [menge].
  StockMovementModel buchung(
    String id, {
    required String item,
    required DateTime tag,
    required double menge,
    required String grund,
  }) =>
      StockMovementModel(
        id: id,
        itemId: item,
        date: tag,
        quantity: menge,
        reason: grund,
        createdAt: tag,
      );

  /// Ein Verbrauch-Stand: [verbraucht] kg bei [voelker] Völkern.
  YearConsumption verbrauch(StockItemModel p,
          {double verbraucht = 12, int voelker = 3, int jahr = 2026}) =>
      YearConsumption(
        item: p,
        year: jahr,
        consumed: verbraucht,
        hiveCount: voelker,
      );

  /// Eine Zeile der Einkaufsliste. Standard: 3 Völker, 4 geplant, nichts im
  /// Lager.
  SupplyLine zeile(
    StockItemModel p, {
    double verbraucht = 12,
    int voelker = 3,
    int geplant = 4,
    double da = 0,
    double inReparatur = 0,
  }) =>
      SupplyLine(
        basis: verbrauch(p, verbraucht: verbraucht, voelker: voelker),
        plannedHives: geplant,
        onHand: da,
        inRepair: inReparatur,
      );

  // ── Die Jahre ────────────────────────────────────────────────────────────

  group('SupplyForecast.years', () {
    test('nur Jahre mit Verbrauch, das jüngste zuerst', () {
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2024, 9, 1), menge: -4, grund: StockReasons.consumption),
        buchung('b2', item: 'p1', tag: DateTime(2026, 3, 1), menge: -2, grund: StockReasons.ownUse),
        buchung('b3', item: 'p1', tag: DateTime(2025, 6, 1), menge: -1, grund: StockReasons.loss),
      ];

      expect(SupplyForecast.years(bewegungen), [2026, 2025, 2024]);
    });

    test('Verkäufe und Zugänge zählen nicht', () {
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2023, 5, 1), menge: -9, grund: StockReasons.sale),
        buchung('b2', item: 'p1', tag: DateTime(2022, 5, 1), menge: 20, grund: StockReasons.purchase),
        buchung('b3', item: 'p1', tag: DateTime(2021, 5, 1), menge: 3, grund: StockReasons.loss),
      ];

      expect(SupplyForecast.years(bewegungen), isEmpty);
    });
  });

  // ── Der Verbrauch eines Jahres ───────────────────────────────────────────

  group('SupplyForecast.consumption', () {
    test('summiert nur Abgänge mit Verbrauchsgründen', () {
      final futter = posten('p1', name: 'Zucker');
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2026, 4, 1), menge: -4, grund: StockReasons.consumption),
        buchung('b2', item: 'p1', tag: DateTime(2026, 8, 1), menge: -1, grund: StockReasons.ownUse),
        buchung('b3', item: 'p1', tag: DateTime(2026, 9, 1), menge: -2, grund: StockReasons.loss),
      ];

      final liste = SupplyForecast.consumption(
        items: [futter],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste, hasLength(1));
      expect(liste.single.consumed, 7);
    });

    test('ein Zugang mit dem Grund „Schwund" zählt nicht', () {
      final glas = posten('p1', name: 'Glas');
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2026, 4, 1), menge: 5, grund: StockReasons.loss),
      ];

      final liste = SupplyForecast.consumption(
        items: [glas],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste, isEmpty);
    });

    test('ein Verkauf und eine Umlagerung zählen nicht', () {
      final honig = posten('p1', name: 'Honig');
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2026, 4, 1), menge: -9, grund: StockReasons.sale),
        buchung('b2', item: 'p1', tag: DateTime(2026, 4, 2), menge: -3, grund: StockReasons.transfer),
      ];

      final liste = SupplyForecast.consumption(
        items: [honig],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste, isEmpty);
    });

    test('nur das gewählte Jahr zählt', () {
      final futter = posten('p1', name: 'Zucker');
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2025, 4, 1), menge: -40, grund: StockReasons.consumption),
        buchung('b2', item: 'p1', tag: DateTime(2026, 4, 1), menge: -6, grund: StockReasons.consumption),
      ];

      final liste = SupplyForecast.consumption(
        items: [futter],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste.single.consumed, 6);
    });

    test('Posten ohne Verbrauch kommen nicht vor', () {
      final verbraucht = posten('p1', name: 'Zucker');
      final ruhend = posten('p2', name: 'Mittelwand');
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2026, 4, 1), menge: -2, grund: StockReasons.consumption),
      ];

      final liste = SupplyForecast.consumption(
        items: [verbraucht, ruhend],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste.map((v) => v.item.id), ['p1']);
    });

    test('der größte Verbrauch steht vorn', () {
      final klein = posten('p1', name: 'Klein');
      final gross = posten('p2', name: 'Gross');
      final mittel = posten('p3', name: 'Mittel');
      final bewegungen = [
        buchung('b1', item: 'p1', tag: DateTime(2026, 4, 1), menge: -1, grund: StockReasons.consumption),
        buchung('b2', item: 'p2', tag: DateTime(2026, 4, 1), menge: -18, grund: StockReasons.consumption),
        buchung('b3', item: 'p3', tag: DateTime(2026, 4, 1), menge: -5, grund: StockReasons.consumption),
      ];

      final liste = SupplyForecast.consumption(
        items: [klein, gross, mittel],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste.map((v) => v.item.id), ['p2', 'p3', 'p1']);
    });
  });

  group('YearConsumption.perHive', () {
    test('ohne Völker ist es null', () {
      expect(verbrauch(posten('p1'), verbraucht: 12, voelker: 0).perHive, isNull);
    });

    test('sonst der Verbrauch geteilt durch die Völker', () {
      expect(verbrauch(posten('p1'), verbraucht: 12, voelker: 4).perHive, 3);
    });
  });

  // ── Die Zeile der Liste ──────────────────────────────────────────────────

  group('SupplyLine', () {
    test('needed ist je Volk mal geplant', () {
      // 12 kg bei 3 Völkern sind 4 kg je Volk; 6 Völker sind 24 kg.
      final z = zeile(posten('p1'), verbraucht: 12, voelker: 3, geplant: 6);

      expect(z.needed, 24);
    });

    test('toBuy zieht das Vorhandene ab', () {
      final z = zeile(posten('p1'), verbraucht: 12, voelker: 3, geplant: 6, da: 6);

      expect(z.toBuy, 18);
      expect(z.hasNeed, isTrue);
    });

    test('toBuy ist nie negativ: genug da heißt 0 kaufen', () {
      final z = zeile(posten('p1'), verbraucht: 12, voelker: 3, geplant: 4, da: 30);

      expect(z.toBuy, 0);
      expect(z.hasNeed, isFalse);
    });

    test('was in Reparatur liegt, zählt nicht als vorhanden', () {
      final z = zeile(posten('p1'),
          verbraucht: 12, voelker: 3, geplant: 4, da: 10, inReparatur: 4);

      // Brauchen 16 kg, da sind nur 6 einsatzbereit.
      expect(z.usable, 6);
      expect(z.toBuy, 10);
    });

    test('ohne Verbrauch je Volk ist der Bedarf unbekannt', () {
      final z = zeile(posten('p1'), verbraucht: 12, voelker: 0);

      expect(z.needed, isNull);
      expect(z.toBuy, isNull);
      expect(z.hasNeed, isFalse);
    });

    test('cost ist null ohne Preis', () {
      final z = zeile(posten('p1', preis: null), verbraucht: 12, voelker: 3, geplant: 6);

      expect(z.cost, isNull);
    });

    test('cost ist die Menge mal Preis', () {
      final z = zeile(posten('p1', preis: 2.5),
          verbraucht: 12, voelker: 3, geplant: 6, da: 6);

      // 18 kg zu kaufen, je 2,50 €.
      expect(z.cost, 45);
    });
  });

  // ── Die Einkaufsliste ────────────────────────────────────────────────────

  group('SupplyForecast.shoppingList', () {
    test('zu kaufende Zeilen zuerst, darin das Teuerste zuerst, ohne Preis danach', () {
      final a = posten('a', name: 'A', preis: 3);
      final b = posten('b', name: 'B', preis: 10);
      final c = posten('c', name: 'C', preis: null);
      final d = posten('d', name: 'D', preis: 100);

      // Alle drei Völker, 4 geplant, je 12 kg verbraucht → 16 kg Bedarf.
      final verbrauchsliste = [
        verbrauch(a),
        verbrauch(b),
        verbrauch(c),
        verbrauch(d),
      ];
      final liste = SupplyForecast.shoppingList(
        consumption: verbrauchsliste,
        plannedHives: 4,
        onHand: {'a': 6, 'b': 11, 'c': 0, 'd': 100},
      );

      // a: 10 kg zu kaufen, 30 €. b: 5 kg, 50 €. c: 16 kg, ohne Preis.
      // d: genug da, also ganz unten.
      expect(liste.map((z) => z.item.id), ['b', 'a', 'c', 'd']);
    });

    test('Zeilen ohne Preis kommen nach denen mit Preis, auch wenn sie mehr kosten würden', () {
      final teuer = posten('t', name: 'Teuer', preis: 1);
      final ohnePreis = posten('o', name: 'Ohne', preis: null);

      final liste = SupplyForecast.shoppingList(
        consumption: [verbrauch(ohnePreis), verbrauch(teuer)],
        plannedHives: 4,
        onHand: const {},
      );

      expect(liste.map((z) => z.item.id), ['t', 'o']);
    });
  });

  // ── Die Summen und Sätze ─────────────────────────────────────────────────

  group('Summe und Zählung', () {
    test('totalCost summiert nur die Zeilen mit Preis', () {
      final zeilen = [
        zeile(posten('a', preis: 3), verbraucht: 12, voelker: 3, geplant: 4), // 16 kg à 3 = 48
        zeile(posten('b', preis: 10), verbraucht: 3, voelker: 3, geplant: 4, da: 0), // 4 kg à 10 = 40
        zeile(posten('c'), verbraucht: 12, voelker: 3, geplant: 4), // ohne Preis
      ];

      expect(SupplyForecast.totalCost(zeilen), 88);
    });

    test('withoutPrice zählt die, die etwas brauchen und keinen Preis haben', () {
      final zeilen = [
        zeile(posten('a'), verbraucht: 12, voelker: 3, geplant: 4), // braucht, ohne Preis
        zeile(posten('b'), verbraucht: 12, voelker: 3, geplant: 4, da: 99), // reicht, ohne Preis
        zeile(posten('c', preis: 2), verbraucht: 12, voelker: 3, geplant: 4), // mit Preis
      ];

      expect(SupplyForecast.withoutPrice(zeilen), 1);
    });

    test('basisLine im Singular bei einem Volk', () {
      expect(
        SupplyForecast.basisLine(year: 2026, hiveCount: 1, plannedHives: 2),
        'Aus 2026 · 1 Volk heute · geplant 2',
      );
    });

    test('basisLine im Plural bei mehreren Völkern', () {
      expect(
        SupplyForecast.basisLine(year: 2026, hiveCount: 2, plannedHives: 15),
        'Aus 2026 · 2 Völker heute · geplant 15',
      );
    });

    test('costLine ohne Posten ohne Preis nennt keinen Vorbehalt', () {
      final zeilen = [
        zeile(posten('a', preis: 2), verbraucht: 12, voelker: 3, geplant: 4),
      ];

      final satz = SupplyForecast.costLine(zeilen);

      expect(satz, 'Zusammen ${AppUtils.formatCurrency(32)}');
      expect(satz, isNot(contains('ohne Preis')));
    });

    test('costLine mit Posten ohne Preis nennt die Zahl und den Vorbehalt', () {
      final zeilen = [
        zeile(posten('a', preis: 2), verbraucht: 12, voelker: 3, geplant: 4), // 32 €
        zeile(posten('b'), verbraucht: 12, voelker: 3, geplant: 4), // ohne Preis
      ];

      expect(
        SupplyForecast.costLine(zeilen),
        'Zusammen ${AppUtils.formatCurrency(32)} · '
        '1 davon ohne Preis — nicht darin enthalten',
      );
    });
  });
}
