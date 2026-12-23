import 'package:beebrain/models/models.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rechnet die Einkaufsliste fürs nächste Jahr ohne Datenbank: Verbrauch je
/// Volk mal geplante Völker, minus was im Lager liegt.
void main() {
  /// Ein Posten im Lager. Der Name ist gesetzt, damit die Anzeige nicht von
  /// der Warengruppe abhängt.
  StockItemModel posten({
    required String id,
    String? name,
    String unit = 'kg',
    double? pricePerUnit,
    String category = StockCategories.feed,
  }) => StockItemModel(
    id: id,
    name: name ?? 'Posten $id',
    category: category,
    unit: unit,
    pricePerUnit: pricePerUnit,
    createdAt: DateTime(2025, 1, 1),
  );

  /// Eine Lagerbewegung mit der vorzeichenbehafteten Menge [quantity].
  StockMovementModel buchung({
    required String id,
    required String itemId,
    required DateTime date,
    required double quantity,
    required String reason,
  }) => StockMovementModel(
    id: id,
    itemId: itemId,
    date: date,
    quantity: quantity,
    reason: reason,
    createdAt: date,
  );

  /// Ein Verbrauchsstand: [verbraucht] Einheiten bei [voelker] Völkern.
  YearConsumption verbrauch(
    StockItemModel p, {
    double verbraucht = 12,
    int voelker = 3,
    int jahr = 2026,
  }) => YearConsumption(
    item: p,
    year: jahr,
    consumed: verbraucht,
    hiveCount: voelker,
  );

  /// Eine Zeile der Einkaufsliste. Standard: 3 Völker, 4 geplant, nichts im
  /// Lager, 12 verbraucht – also 16 Einheiten Bedarf.
  SupplyLine zeile(
    StockItemModel p, {
    double verbraucht = 12,
    int voelker = 3,
    int geplant = 4,
    double da = 0,
    double inReparatur = 0,
  }) => SupplyLine(
    basis: verbrauch(p, verbraucht: verbraucht, voelker: voelker),
    plannedHives: geplant,
    onHand: da,
    inRepair: inReparatur,
  );

  // ── Die Jahre ────────────────────────────────────────────────────────────

  group('SupplyForecast.years', () {
    test('nur Jahre mit Verbrauch, das jüngste zuerst', () {
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2024, 9, 1),
          quantity: -4,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b2',
          itemId: 'p1',
          date: DateTime(2026, 3, 1),
          quantity: -2,
          reason: StockReasons.ownUse,
        ),
        buchung(
          id: 'b3',
          itemId: 'p1',
          date: DateTime(2025, 6, 1),
          quantity: -1,
          reason: StockReasons.loss,
        ),
      ];

      expect(SupplyForecast.years(bewegungen), [2026, 2025, 2024]);
    });

    test('jedes Jahr steht nur einmal in der Liste', () {
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2025, 3, 1),
          quantity: -4,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b2',
          itemId: 'p2',
          date: DateTime(2025, 11, 1),
          quantity: -1,
          reason: StockReasons.loss,
        ),
      ];

      expect(SupplyForecast.years(bewegungen), [2025]);
    });

    test('Verkäufe und Zugänge zählen nicht', () {
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2023, 5, 1),
          quantity: -9,
          reason: StockReasons.sale,
        ),
        buchung(
          id: 'b2',
          itemId: 'p1',
          date: DateTime(2022, 5, 1),
          quantity: 20,
          reason: StockReasons.purchase,
        ),
        buchung(
          id: 'b3',
          itemId: 'p1',
          date: DateTime(2021, 5, 1),
          quantity: 3,
          reason: StockReasons.loss,
        ),
      ];

      expect(SupplyForecast.years(bewegungen), isEmpty);
    });

    test('ein Zugang mit Verbrauchsgrund zählt nicht', () {
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2024, 5, 1),
          quantity: 5,
          reason: StockReasons.consumption,
        ),
      ];

      expect(SupplyForecast.years(bewegungen), isEmpty);
    });

    test('ohne Bewegungen ist die Liste leer', () {
      expect(SupplyForecast.years(const []), isEmpty);
    });
  });

  // ── Der Verbrauch eines Jahres ───────────────────────────────────────────

  group('SupplyForecast.consumption', () {
    test('summiert nur Abgänge mit Verbrauchsgründen', () {
      final futter = posten(id: 'p1', name: 'Zucker');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: -4,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b2',
          itemId: 'p1',
          date: DateTime(2026, 8, 1),
          quantity: -1,
          reason: StockReasons.ownUse,
        ),
        buchung(
          id: 'b3',
          itemId: 'p1',
          date: DateTime(2026, 9, 1),
          quantity: -2,
          reason: StockReasons.loss,
        ),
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

    test('ein Zugang mit dem Grund „Schwund“ zählt nicht', () {
      final glas = posten(id: 'p1', name: 'Glas');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: 5,
          reason: StockReasons.loss,
        ),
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
      final honig = posten(id: 'p1', name: 'Honig');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: -9,
          reason: StockReasons.sale,
        ),
        buchung(
          id: 'b2',
          itemId: 'p1',
          date: DateTime(2026, 4, 2),
          quantity: -3,
          reason: StockReasons.transfer,
        ),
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
      final futter = posten(id: 'p1', name: 'Zucker');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2025, 4, 1),
          quantity: -40,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b2',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: -6,
          reason: StockReasons.consumption,
        ),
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
      final verbraucht = posten(id: 'p1', name: 'Zucker');
      final ruhend = posten(id: 'p2', name: 'Mittelwand');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: -2,
          reason: StockReasons.consumption,
        ),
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
      final klein = posten(id: 'p1', name: 'Klein');
      final gross = posten(id: 'p2', name: 'Gross');
      final mittel = posten(id: 'p3', name: 'Mittel');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: -1,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b2',
          itemId: 'p2',
          date: DateTime(2026, 4, 1),
          quantity: -18,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b3',
          itemId: 'p3',
          date: DateTime(2026, 4, 1),
          quantity: -5,
          reason: StockReasons.consumption,
        ),
      ];

      final liste = SupplyForecast.consumption(
        items: [klein, gross, mittel],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste.map((v) => v.item.id), ['p2', 'p3', 'p1']);
    });

    test('bei gleicher Menge entscheidet der Anzeigename', () {
      final zucker = posten(id: 'p1', name: 'Zucker');
      final apiinvert = posten(id: 'p2', name: 'Apiinvert');
      final bewegungen = [
        buchung(
          id: 'b1',
          itemId: 'p1',
          date: DateTime(2026, 4, 1),
          quantity: -5,
          reason: StockReasons.consumption,
        ),
        buchung(
          id: 'b2',
          itemId: 'p2',
          date: DateTime(2026, 4, 1),
          quantity: -5,
          reason: StockReasons.consumption,
        ),
      ];

      final liste = SupplyForecast.consumption(
        items: [zucker, apiinvert],
        movements: bewegungen,
        year: 2026,
        hiveCount: 3,
      );

      expect(liste.map((v) => v.item.id), ['p2', 'p1']);
    });
  });

  group('YearConsumption.perHive', () {
    test('ohne Völker ist es null', () {
      expect(
        verbrauch(posten(id: 'p1'), verbraucht: 12, voelker: 0).perHive,
        isNull,
      );
    });

    test('bei negativer Völkerzahl ist es ebenfalls null', () {
      expect(
        verbrauch(posten(id: 'p1'), verbraucht: 12, voelker: -2).perHive,
        isNull,
      );
    });

    test('sonst der Verbrauch geteilt durch die Völker', () {
      expect(
        verbrauch(posten(id: 'p1'), verbraucht: 12, voelker: 4).perHive,
        3,
      );
    });
  });

  group('YearConsumption.label', () {
    test('nennt Menge und Verbrauch je Volk', () {
      final v = verbrauch(
        posten(id: 'p1', unit: 'kg'),
        verbraucht: 18,
        voelker: 12,
      );

      expect(v.label, '18 kg · 1,5 kg je Volk');
    });

    test('ohne Völker steht nur die Menge da', () {
      final v = verbrauch(
        posten(id: 'p1', unit: 'kg'),
        verbraucht: 18,
        voelker: 0,
      );

      expect(v.label, '18 kg');
    });
  });

  // ── Die Zeile der Liste ──────────────────────────────────────────────────

  group('SupplyLine', () {
    test('needed ist je Volk mal geplant', () {
      // 12 kg bei 3 Völkern sind 4 kg je Volk; 6 Völker sind 24 kg.
      final z = zeile(posten(id: 'p1'), verbraucht: 12, voelker: 3, geplant: 6);

      expect(z.needed, 24);
    });

    test('needed, toBuy und cost sind null ohne Völker', () {
      final z = zeile(
        posten(id: 'p1', pricePerUnit: 2),
        verbraucht: 12,
        voelker: 0,
      );

      expect(z.needed, isNull);
      expect(z.toBuy, isNull);
      expect(z.cost, isNull);
    });

    test('toBuy zieht das Vorhandene ab', () {
      final z = zeile(
        posten(id: 'p1'),
        verbraucht: 12,
        voelker: 3,
        geplant: 6,
        da: 6,
      );

      expect(z.toBuy, 18);
      expect(z.hasNeed, isTrue);
    });

    test('toBuy ist nie negativ: genug da heißt 0 kaufen', () {
      final z = zeile(
        posten(id: 'p1'),
        verbraucht: 12,
        voelker: 3,
        geplant: 4,
        da: 30,
      );

      expect(z.toBuy, 0);
      expect(z.hasNeed, isFalse);
    });

    test('ein Rundungsrest unter 0,0001 gilt als nichts zu kaufen', () {
      // Bedarf 16, da 15,99995: der Rest 0,00005 ist kein Einkauf.
      final z = zeile(posten(id: 'p1'), da: 15.99995);

      expect(z.toBuy, 0);
      expect(z.hasNeed, isFalse);
    });

    test('ein Rest ab 0,0001 zählt als Kaufbedarf', () {
      // Bedarf 16, da 15,9998: der Rest 0,0002 muss gekauft werden.
      final z = zeile(posten(id: 'p1'), da: 15.9998);

      expect(z.toBuy, closeTo(0.0002, 1e-9));
      expect(z.hasNeed, isTrue);
    });

    test('was in Reparatur liegt, zählt nicht als vorhanden', () {
      final z = zeile(
        posten(id: 'p1'),
        verbraucht: 12,
        voelker: 3,
        geplant: 4,
        da: 10,
        inReparatur: 4,
      );

      // Brauchen 16 kg, da sind nur 6 einsatzbereit.
      expect(z.usable, 6);
      expect(z.toBuy, 10);
    });

    test('ohne Verbrauch je Volk ist der Bedarf unbekannt', () {
      final z = zeile(posten(id: 'p1'), verbraucht: 12, voelker: 0);

      expect(z.needed, isNull);
      expect(z.toBuy, isNull);
      expect(z.hasNeed, isFalse);
    });

    test('cost ist null ohne Preis', () {
      final z = zeile(posten(id: 'p1'), verbraucht: 12, voelker: 3, geplant: 6);

      expect(z.cost, isNull);
    });

    test('cost ist die Menge mal Preis', () {
      final z = zeile(
        posten(id: 'p1', pricePerUnit: 2.5),
        verbraucht: 12,
        voelker: 3,
        geplant: 6,
        da: 6,
      );

      // 18 kg zu kaufen, je 2,50 €.
      expect(z.cost, 45);
    });

    test('line nennt Bedarf, Vorhandenes und Einkauf', () {
      final z = zeile(posten(id: 'p1'), da: 6);

      expect(z.line, 'Brauchen 16 kg · 6 kg da · 10 kg kaufen');
    });

    test('line sagt „reicht“, wenn genug da ist', () {
      final z = zeile(posten(id: 'p1'), da: 30);

      expect(z.line, 'Brauchen 16 kg · 30 kg da · reicht');
    });

    test('line nennt „in Reparatur“ nur, wenn dort etwas liegt', () {
      final z = zeile(posten(id: 'p1'), da: 10, inReparatur: 4);

      expect(
        z.line,
        'Brauchen 16 kg · 6 kg da · 4 kg in Reparatur · 10 kg kaufen',
      );
    });

    test('line schreibt Dezimalzahlen mit Komma', () {
      final z = zeile(posten(id: 'p1'), da: 14.5);

      expect(z.line, 'Brauchen 16 kg · 14,5 kg da · 1,5 kg kaufen');
    });

    test('line ohne Verbrauch je Volk steht „Verbrauch je Volk unbekannt“', () {
      final z = zeile(posten(id: 'p1'), voelker: 0);

      expect(z.line, 'Verbrauch je Volk unbekannt');
    });
  });

  // ── Die Einkaufsliste ────────────────────────────────────────────────────

  group('SupplyForecast.shoppingList', () {
    test(
      'zu kaufende Zeilen zuerst, darin das Teuerste zuerst, ohne Preis danach',
      () {
        final a = posten(id: 'a', name: 'A', pricePerUnit: 3);
        final b = posten(id: 'b', name: 'B', pricePerUnit: 10);
        final c = posten(id: 'c', name: 'C', pricePerUnit: null);
        final d = posten(id: 'd', name: 'D', pricePerUnit: 100);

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
      },
    );

    test(
      'Zeilen ohne Preis kommen nach denen mit Preis, auch wenn sie mehr kosten würden',
      () {
        final teuer = posten(id: 't', name: 'Teuer', pricePerUnit: 1);
        final ohnePreis = posten(id: 'o', name: 'Ohne', pricePerUnit: null);

        final liste = SupplyForecast.shoppingList(
          consumption: [verbrauch(ohnePreis), verbrauch(teuer)],
          plannedHives: 4,
          onHand: const {},
        );

        expect(liste.map((z) => z.item.id), ['t', 'o']);
      },
    );

    test(
      'Bestand und Reparatur gehören je Posten; fehlt ein Eintrag, gilt 0',
      () {
        final a = posten(id: 'a', pricePerUnit: 3);
        final b = posten(id: 'b', pricePerUnit: 3);

        final liste = SupplyForecast.shoppingList(
          consumption: [verbrauch(a), verbrauch(b)],
          plannedHives: 4,
          onHand: {'a': 10},
          inRepair: {'a': 4},
        );
        final nachId = {for (final z in liste) z.item.id: z};

        // a: Bedarf 16, einsatzbereit 10 − 4 = 6, also 10 zu kaufen.
        expect(nachId['a']!.usable, 6);
        expect(nachId['a']!.toBuy, 10);
        // b: nichts im Lager und nichts in Reparatur – also der volle Bedarf.
        expect(nachId['b']!.onHand, 0);
        expect(nachId['b']!.inRepair, 0);
        expect(nachId['b']!.toBuy, 16);
      },
    );
  });

  // ── Die Summen und Sätze ─────────────────────────────────────────────────

  group('Summe und Zählung', () {
    test('totalCost summiert nur die Zeilen mit Preis', () {
      final zeilen = [
        zeile(
          posten(id: 'a', pricePerUnit: 3),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // 16 kg à 3 = 48
        zeile(
          posten(id: 'b', pricePerUnit: 10),
          verbraucht: 3,
          voelker: 3,
          geplant: 4,
        ), // 4 kg à 10 = 40
        zeile(
          posten(id: 'c'),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // ohne Preis
      ];

      expect(SupplyForecast.totalCost(zeilen), 88);
    });

    test('totalCost ist 0 ohne Zeilen', () {
      expect(SupplyForecast.totalCost(const []), 0);
    });

    test(
      'withoutPrice zählt die, die etwas brauchen und keinen Preis haben',
      () {
        final zeilen = [
          zeile(
            posten(id: 'a'),
            verbraucht: 12,
            voelker: 3,
            geplant: 4,
          ), // braucht, ohne Preis
          zeile(
            posten(id: 'b'),
            verbraucht: 12,
            voelker: 3,
            geplant: 4,
            da: 99,
          ), // reicht, ohne Preis
          zeile(
            posten(id: 'c', pricePerUnit: 2),
            verbraucht: 12,
            voelker: 3,
            geplant: 4,
          ), // mit Preis
        ];

        expect(SupplyForecast.withoutPrice(zeilen), 1);
      },
    );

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

    test('basisLine im Plural bei null Völkern', () {
      expect(
        SupplyForecast.basisLine(year: 2026, hiveCount: 0, plannedHives: 3),
        'Aus 2026 · 0 Völker heute · geplant 3',
      );
    });

    test('costLine ohne Posten ohne Preis nennt keinen Vorbehalt', () {
      final zeilen = [
        zeile(
          posten(id: 'a', pricePerUnit: 2),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ),
      ];

      final satz = SupplyForecast.costLine(zeilen);

      expect(satz, 'Zusammen ${AppUtils.formatCurrency(32)}');
      expect(satz, isNot(contains('ohne Preis')));
    });

    test('costLine mit Posten ohne Preis nennt die Zahl und den Vorbehalt', () {
      final zeilen = [
        zeile(
          posten(id: 'a', pricePerUnit: 2),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // 32 €
        zeile(
          posten(id: 'b'),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // ohne Preis
      ];

      expect(
        SupplyForecast.costLine(zeilen),
        'Zusammen ${AppUtils.formatCurrency(32)} · '
        '1 davon ohne Preis — nicht darin enthalten',
      );
    });

    test('costLine zählt mehrere Posten ohne Preis', () {
      final zeilen = [
        zeile(
          posten(id: 'a', pricePerUnit: 2),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // 32 €
        zeile(
          posten(id: 'b'),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // ohne Preis
        zeile(
          posten(id: 'c'),
          verbraucht: 12,
          voelker: 3,
          geplant: 4,
        ), // ohne Preis
      ];

      expect(
        SupplyForecast.costLine(zeilen),
        'Zusammen ${AppUtils.formatCurrency(32)} · '
        '2 davon ohne Preis — nicht darin enthalten',
      );
    });
  });
}
