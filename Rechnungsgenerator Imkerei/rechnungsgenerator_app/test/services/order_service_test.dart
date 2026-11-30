import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/order_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Rechnen am Merkzettel: abgerechnet, Dringlichkeit, Reihenfolge,
/// Lagerauskunft und die Posten, die daraus auf der Rechnung landen.
///
/// Alles reine Funktionen – keine Datenbank, kein Bildschirm. „Heute" wird
/// übergeben, damit jeder Rand prüfbar ist und der Test nicht am 6. Dezember
/// anders ausgeht als am 7.
void main() {
  OrderModel zettel(
    String id, {
    DateTime? wunsch,
    DateTime? plan,
    DateTime? erledigt,
    DateTime? angelegt,
  }) =>
      OrderModel(
        id: id,
        customerId: 'kunde-1',
        wantedBy: wunsch,
        plannedDate: plan,
        doneAt: erledigt,
        createdAt: angelegt ?? DateTime(2026, 11, 20, 9),
      );

  OrderItemModel zeile(
    String sorte,
    int groesse,
    int anzahl, {
    String? freierName,
    String id = 'z1',
  }) =>
      OrderItemModel(
        id: id,
        orderId: 'b1',
        variety: sorte,
        varietyName: freierName,
        jarSizeG: groesse,
        jars: anzahl,
        createdAt: DateTime(2026, 11, 20, 9),
      );

  InvoiceModel rechnung(
    String id, {
    String? quelle,
    String typ = 'invoice',
  }) =>
      InvoiceModel(
        id: id,
        invoiceNumber: 'RE-2026-$id',
        companyId: 'firma-1',
        customerId: 'kunde-1',
        date: DateTime(2026, 12, 1),
        paymentTerms: 14,
        taxRate: 7,
        subtotal: 100,
        vat: 7,
        total: 107,
        documentType: typ,
        sourceId: quelle,
        createdAt: DateTime(2026, 12, 1),
      );

  InvoiceItemModel artikel(String text, double preis,
          {double satz = 7, String einheit = 'Glas'}) =>
      InvoiceItemModel(
        id: 'a-$text',
        invoiceId: '',
        description: text,
        quantity: 1,
        unit: einheit,
        price: preis,
        taxRate: satz,
        createdAt: DateTime(2026, 1, 1),
      );

  StockBalance posten(String sorte, int groesse, double menge,
          {String id = 'p1'}) =>
      StockBalance(
        item: StockItemModel(
          id: id,
          name: 'Honig ${HoneyVarieties.labelOf(sorte)} $groesse g',
          category: StockCategories.honey,
          unit: 'Stk',
          variety: sorte,
          jarSizeG: groesse,
          createdAt: DateTime(2026, 1, 1),
        ),
        quantity: menge,
      );

  group('Abgerechnet ist abgeleitet, nicht gespeichert', () {
    test('ohne Rechnung ist der Merkzettel offen', () {
      expect(OrderService.isSettled(zettel('b1'), const []), isFalse);
    });

    test('die Rechnung, die hierher zeigt, rechnet ab', () {
      final alle = [rechnung('r1', quelle: 'b1')];
      expect(OrderService.isSettled(zettel('b1'), alle), isTrue);
      expect(OrderService.invoiceOf(zettel('b1'), alle)!.id, 'r1');
    });

    test('eine fremde Rechnung rechnet nichts ab', () {
      // Der naheliegende Fehler: prüfen, ob es überhaupt eine Rechnung gibt.
      // Dann wäre jeder Merkzettel abgerechnet, sobald der Imker irgendeine
      // Rechnung geschrieben hat.
      final alle = [rechnung('r1', quelle: 'anderer'), rechnung('r2')];
      expect(OrderService.isSettled(zettel('b1'), alle), isFalse);
      expect(OrderService.invoiceOf(zettel('b1'), alle), isNull);
    });

    test('ein Angebot aus derselben Quelle rechnet nicht ab', () {
      final alle = [rechnung('a1', quelle: 'b1', typ: 'quote')];
      expect(OrderService.isSettled(zettel('b1'), alle), isFalse);
    });

    test('der Haken „erledigt" reicht auch ohne Rechnung', () {
      // Direktverkauf an der Tür: Geld in die Hand, kein Beleg.
      final abgehakt = zettel('b1', erledigt: DateTime(2026, 12, 2));
      expect(OrderService.isSettled(abgehakt, const []), isTrue);
      expect(OrderService.isInvoiced(abgehakt, const []), isFalse,
          reason: 'abgehakt heißt nicht abgerechnet');
    });

    test('offen und erledigt teilen die Liste vollständig auf', () {
      final alle = [
        zettel('b1'),
        zettel('b2', erledigt: DateTime(2026, 12, 2)),
        zettel('b3'),
      ];
      final rechnungen = [rechnung('r1', quelle: 'b3')];
      expect(OrderService.open(alle, rechnungen).map((o) => o.id), ['b1']);
      expect(OrderService.settled(alle, rechnungen).map((o) => o.id).toSet(),
          {'b2', 'b3'});
    });
  });

  group('Wie dringend es ist', () {
    final heute = DateTime(2026, 12, 1, 14, 30);

    test('gestern ist überfällig', () {
      expect(OrderService.dueOf(zettel('b1', wunsch: DateTime(2026, 11, 30)), heute),
          OrderDue.overdue);
    });

    test('heute ist heute – auch um halb drei nachmittags', () {
      // Gerechnet wird in ganzen Tagen. Würde die Uhrzeit mitzählen, wäre
      // eine heute fällige Bestellung ab 00:01 überfällig.
      expect(
          OrderService.dueOf(
              zettel('b1', wunsch: DateTime(2026, 12, 1, 8)), heute),
          OrderDue.today);
    });

    test('in sieben Tagen ist noch diese Woche, in acht nicht mehr', () {
      expect(
          OrderService.dueOf(zettel('b1', wunsch: DateTime(2026, 12, 8)), heute),
          OrderDue.thisWeek);
      expect(
          OrderService.dueOf(zettel('b1', wunsch: DateTime(2026, 12, 9)), heute),
          OrderDue.later);
    });

    test('ohne Termin drängt nichts', () {
      expect(OrderService.dueOf(zettel('b1'), heute), OrderDue.none);
    });

    test('der Wunsch des Kunden geht vor dem eigenen Plan', () {
      // Der Kunde will sie am 2., geplant ist der 20.: überfällig wird sie
      // am 3. und nicht am 21. – die Zusage ist der Termin, der zählt.
      final beides = zettel('b1',
          wunsch: DateTime(2026, 11, 29), plan: DateTime(2026, 12, 20));
      expect(OrderService.dueOf(beides, heute), OrderDue.overdue);
      expect(beides.dueDate, DateTime(2026, 11, 29));
    });

    test('ohne Wunsch bleibt der eigene Plan', () {
      final nurPlan = zettel('b1', plan: DateTime(2026, 12, 3));
      expect(nurPlan.dueDate, DateTime(2026, 12, 3));
      expect(OrderService.dueOf(nurPlan, heute), OrderDue.thisWeek);
    });

    test('nur überfällig und heute drängen', () {
      expect(OrderDue.overdue.isUrgent, isTrue);
      expect(OrderDue.today.isUrgent, isTrue);
      expect(OrderDue.thisWeek.isUrgent, isFalse);
      expect(OrderDue.none.isUrgent, isFalse);
    });
  });

  group('Die Reihenfolge der Liste', () {
    test('der früheste Termin zuerst, Terminlose ans Ende', () {
      final alle = [
        zettel('ohne'),
        zettel('spaet', wunsch: DateTime(2026, 12, 20)),
        zettel('frueh', wunsch: DateTime(2026, 12, 2)),
      ];
      expect(OrderService.sorted(alle).map((o) => o.id),
          ['frueh', 'spaet', 'ohne']);
    });

    test('zwei Terminlose stehen in der Reihenfolge ihrer Aufnahme', () {
      final alle = [
        zettel('zweiter', angelegt: DateTime(2026, 11, 25)),
        zettel('erster', angelegt: DateTime(2026, 11, 20)),
      ];
      expect(
          OrderService.sorted(alle).map((o) => o.id), ['erster', 'zweiter']);
    });

    test('gleicher Termin: wer zuerst aufgeschrieben wurde', () {
      final termin = DateTime(2026, 12, 5);
      final alle = [
        zettel('b', wunsch: termin, angelegt: DateTime(2026, 11, 25)),
        zettel('a', wunsch: termin, angelegt: DateTime(2026, 11, 20)),
      ];
      expect(OrderService.sorted(alle).map((o) => o.id), ['a', 'b']);
    });

    test('die offenen kommen schon sortiert', () {
      final alle = [
        zettel('ohne'),
        zettel('frueh', wunsch: DateTime(2026, 12, 2)),
      ];
      expect(OrderService.open(alle, const []).map((o) => o.id),
          ['frueh', 'ohne']);
    });
  });

  group('Die Zeilen in Worten', () {
    test('eine Zeile ist Anzahl, Sorte und Größe', () {
      final z = zeile(HoneyVarieties.summer, 500, 24);
      expect(z.label, 'Sommerblüte 500 g');
      expect(z.jarsLabel, '24 Gläser');
      expect(z.summary, '24 × Sommerblüte 500 g');
    });

    test('ein einzelnes Glas heißt Glas', () {
      expect(zeile(HoneyVarieties.rape, 250, 1).jarsLabel, '1 Glas');
    });

    test('bei Sonstige steht der freie Name da', () {
      final z = zeile(HoneyVarieties.other, 500, 6, freierName: 'Phacelia');
      expect(z.varietyLabel, 'Phacelia');
      expect(z.label, 'Phacelia 500 g');
    });

    test('ohne freien Namen bleibt es „Sonstige"', () {
      expect(zeile(HoneyVarieties.other, 500, 6).varietyLabel, 'Sonstige');
    });

    test('der ganze Merkzettel in einer Zeile', () {
      final zeilen = [
        zeile(HoneyVarieties.summer, 500, 24, id: 'z1'),
        zeile(HoneyVarieties.rape, 250, 12, id: 'z2'),
      ];
      expect(OrderService.summaryOf(zeilen),
          '24 × Sommerblüte 500 g · 12 × Raps 250 g');
      expect(OrderService.jarsOf(zeilen), 36);
    });

    test('was die Gläser nominal wiegen', () {
      expect(zeile(HoneyVarieties.summer, 500, 24).nominalKg, 12);
    });
  });

  group('Die Lagerauskunft', () {
    test('genug da', () {
      final deckung = OrderService.coverage(
          [zeile(HoneyVarieties.summer, 500, 24)],
          [posten(HoneyVarieties.summer, 500, 30)]);
      expect(deckung.single.isShort, isFalse);
      expect(deckung.single.available, 30);
      expect(deckung.single.stockLabel, '30 von 24 da');
    });

    test('zu wenig da – gemessen am Bestand, nicht an der Bestellung', () {
      final deckung = OrderService.coverage(
          [zeile(HoneyVarieties.summer, 500, 24)],
          [posten(HoneyVarieties.summer, 500, 12)]);
      expect(deckung.single.isShort, isTrue);
      expect(deckung.single.missing, 12);
      expect(deckung.single.stockLabel, '12 von 24 da');
    });

    test('genau so viele wie bestellt reicht', () {
      final deckung = OrderService.coverage(
          [zeile(HoneyVarieties.summer, 500, 24)],
          [posten(HoneyVarieties.summer, 500, 24)]);
      expect(deckung.single.isShort, isFalse);
    });

    test('kein Posten heißt keine Auskunft, nicht Fehlmenge', () {
      final deckung =
          OrderService.coverage([zeile(HoneyVarieties.summer, 500, 24)], const []);
      expect(deckung.single.isUnknown, isTrue);
      expect(deckung.single.isShort, isFalse,
          reason: 'die App weiß dann einfach nichts darüber');
      expect(deckung.single.stockLabel, 'nicht im Lager geführt');
    });

    test('die falsche Größe ist der falsche Posten', () {
      final deckung = OrderService.coverage(
          [zeile(HoneyVarieties.summer, 500, 24)],
          [posten(HoneyVarieties.summer, 250, 99)]);
      expect(deckung.single.isUnknown, isTrue);
    });

    test('die falsche Sorte ist der falsche Posten', () {
      // Genau der Grund, warum über Sorte und Größe gesucht wird und nicht
      // über den Namen: Raps darf nicht als Sommerblüte durchgehen.
      final deckung = OrderService.coverage(
          [zeile(HoneyVarieties.summer, 500, 24)],
          [posten(HoneyVarieties.rape, 500, 99)]);
      expect(deckung.single.isUnknown, isTrue);
    });

    test('ein Posten ohne Füllgewicht ist kein gefülltes Glas', () {
      final leergut = StockBalance(
        item: StockItemModel(
          id: 'p9',
          name: 'Honig Sommerblüte',
          category: StockCategories.honey,
          unit: 'kg',
          variety: HoneyVarieties.summer,
          createdAt: DateTime(2026, 1, 1),
        ),
        quantity: 100,
      );
      final deckung = OrderService.coverage(
          [zeile(HoneyVarieties.summer, 500, 24)], [leergut]);
      expect(deckung.single.isUnknown, isTrue);
    });

    test('jede Zeile bekommt ihre eigene Auskunft', () {
      final deckung = OrderService.coverage(
        [
          zeile(HoneyVarieties.summer, 500, 24, id: 'z1'),
          zeile(HoneyVarieties.rape, 250, 12, id: 'z2'),
        ],
        [
          posten(HoneyVarieties.summer, 500, 30, id: 'p1'),
          posten(HoneyVarieties.rape, 250, 4, id: 'p2'),
        ],
      );
      expect(deckung.length, 2);
      expect(deckung[0].isShort, isFalse);
      expect(deckung[1].isShort, isTrue);
      expect(deckung[1].missing, 8);
    });
  });

  group('Von den Zeilen zu den Rechnungsposten', () {
    test('Preis, Einheit, Beschreibung und Steuersatz aus dem Artikel', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        [artikel('Honig Sommerblüte 500 g', 6.50, satz: 7, einheit: 'Glas')],
      );
      final posten = entwurf.items.single;
      expect(posten.description, 'Honig Sommerblüte 500 g');
      expect(posten.price, 6.50);
      expect(posten.unit, 'Glas');
      // Der Satz kommt vom Artikel. Honig trägt 7 %, und 19 % stünden hier,
      // wenn der Satz aus der Vorbelegung des Editors käme.
      expect(posten.taxRate, 7);
      expect(entwurf.hasGaps, isFalse);
    });

    test('die Menge ist die Anzahl Gläser, nicht die Menge des Artikels', () {
      // Der Artikel beschreibt ein Glas; seine `quantity` ist eine
      // Vorschlagsmenge und hat hier nichts zu sagen. Stünde dort 1,
      // bekäme der Kunde eine Rechnung über ein Glas.
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        [artikel('Honig Sommerblüte 500 g', 6.50)],
      );
      expect(entwurf.items.single.quantity, 24);
      expect(entwurf.items.single.total, 24 * 6.50);
    });

    test('ohne passenden Artikel steht die Zeile mit 0,00 € da', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        [artikel('Honig Raps 500 g', 6.50)],
      );
      // Die Zeile fehlt nicht: die Gläser sind bestellt. Aber geraten wird
      // kein Preis – eine 0,00 € fällt auf, ein erfundener Preis nicht.
      expect(entwurf.items.single.price, 0);
      expect(entwurf.items.single.description, 'Sommerblüte 500 g');
      expect(entwurf.withoutPrice.length, 1);
      expect(entwurf.hasGaps, isTrue);
    });

    test('die falsche Größe ist nicht der Artikel', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        [artikel('Honig Sommerblüte 250 g', 4.00)],
      );
      expect(entwurf.hasGaps, isTrue);
      expect(entwurf.items.single.price, 0);
    });

    test('„500g" ohne Leerzeichen ist dasselbe Glas', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        [artikel('Sommerblüte 500g im Glas', 6.90)],
      );
      expect(entwurf.items.single.price, 6.90);
    });

    test('bei mehreren Treffern gewinnt der kürzeste', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        [
          artikel('Sommerblüte 500 g im Geschenkkarton mit Schleife', 9.90),
          artikel('Sommerblüte 500 g', 6.50),
        ],
      );
      expect(entwurf.items.single.price, 6.50,
          reason: 'der kürzeste enthält am wenigsten, was nicht gesucht war');
    });

    test('der freie Sortenname findet seinen Artikel', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.other, 500, 6, freierName: 'Phacelia')],
        [artikel('Phacelia 500 g', 7.50)],
      );
      expect(entwurf.items.single.price, 7.50);
    });

    test('jede Zeile wird ein Posten, auch die ohne Preis', () {
      final entwurf = OrderService.invoiceLines(
        [
          zeile(HoneyVarieties.summer, 500, 24, id: 'z1'),
          zeile(HoneyVarieties.rape, 250, 12, id: 'z2'),
        ],
        [artikel('Honig Sommerblüte 500 g', 6.50)],
      );
      expect(entwurf.items.length, 2);
      expect(entwurf.withoutPrice.map((z) => z.id), ['z2']);
    });

    test('die Posten tragen die Kennung der Rechnung', () {
      final entwurf = OrderService.invoiceLines(
        [zeile(HoneyVarieties.summer, 500, 24)],
        const [],
        invoiceId: 're-1',
      );
      expect(entwurf.items.single.invoiceId, 're-1');
      // Jeder Posten eine eigene Kennung – zwei gleiche überschrieben sich
      // in der Tabelle.
      final zwei = OrderService.invoiceLines(
        [
          zeile(HoneyVarieties.summer, 500, 24, id: 'z1'),
          zeile(HoneyVarieties.rape, 250, 12, id: 'z2'),
        ],
        const [],
      );
      expect(zwei.items[0].id, isNot(zwei.items[1].id));
    });
  });
}
