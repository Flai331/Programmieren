import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/quick_invoice_service.dart';

import '../support/widget_fixtures.dart';

void main() {
  group('HomeWidgetState.build', () {
    test('zählt und summiert nur die offenen Rechnungen', () {
      final zustand = HomeWidgetState.build(
        invoices: [
          beleg(
              id: '1',
              kunde: 'k1',
              datum: DateTime(2026, 5, 1),
              stand: 'sent',
              summe: 120),
          beleg(
              id: '2',
              kunde: 'k2',
              datum: DateTime(2026, 5, 2),
              stand: 'draft',
              summe: 80),
          // Bezahlt zählt nicht mehr – das ist der Sinn der Zahl.
          beleg(
              id: '3',
              kunde: 'k3',
              datum: DateTime(2026, 5, 3),
              stand: 'paid',
              summe: 999),
        ],
        customerNames: const {'k1': 'Meyer', 'k2': 'Schulz', 'k3': 'Bezahlt'},
      );
      expect(zustand.openCount, 2);
      expect(zustand.openTotal, 200);
      expect(zustand.draftCount, 1, reason: 'einer ist noch nicht heraus');
      expect(zustand.openNames, isNot(contains('Bezahlt')));
    });

    test('ein Angebot ist keine offene Rechnung', () {
      // Sonst stünde auf dem Startbildschirm Geld, das niemand schuldet.
      final zustand = HomeWidgetState.build(
        invoices: [
          beleg(
              id: 'a',
              kunde: 'k1',
              datum: DateTime(2026, 5, 1),
              stand: 'draft',
              summe: 500,
              typ: 'quote'),
        ],
        customerNames: const {'k1': 'Meyer'},
      );
      expect(zustand.openCount, 0);
      expect(zustand.openTotal, 0);
      expect(zustand.openNames, isEmpty);
    });

    test('die Namen stehen mit der jüngsten Rechnung zuerst', () {
      final zustand = HomeWidgetState.build(
        invoices: [
          beleg(
              id: 'alt',
              kunde: 'k1',
              datum: DateTime(2026, 3, 1),
              stand: 'sent'),
          beleg(
              id: 'neu',
              kunde: 'k2',
              datum: DateTime(2026, 6, 1),
              stand: 'sent'),
        ],
        customerNames: const {'k1': 'Alt', 'k2': 'Neu'},
      );
      expect(zustand.openNames, ['Neu', 'Alt']);
    });

    test('derselbe Kunde steht nur einmal', () {
      // Drei Zeilen hat das Widget. Zweimal derselbe Name verschenkt eine.
      final zustand = HomeWidgetState.build(
        invoices: [
          beleg(
              id: '1',
              kunde: 'k1',
              datum: DateTime(2026, 6, 1),
              stand: 'sent'),
          beleg(
              id: '2',
              kunde: 'k1',
              datum: DateTime(2026, 5, 1),
              stand: 'sent'),
          beleg(
              id: '3',
              kunde: 'k2',
              datum: DateTime(2026, 4, 1),
              stand: 'sent'),
        ],
        customerNames: const {'k1': 'Meyer', 'k2': 'Schulz'},
      );
      expect(zustand.openNames, ['Meyer', 'Schulz']);
      expect(zustand.openCount, 3, reason: 'gezählt wird trotzdem jede');
    });

    test('mehr als drei Namen werden abgeschnitten', () {
      final zustand = HomeWidgetState.build(
        invoices: [
          for (var i = 1; i <= 5; i++)
            beleg(
                id: '$i',
                kunde: 'k$i',
                datum: DateTime(2026, 6, i),
                stand: 'sent'),
        ],
        customerNames: const {
          'k1': 'Eins',
          'k2': 'Zwei',
          'k3': 'Drei',
          'k4': 'Vier',
          'k5': 'Fünf',
        },
      );
      expect(zustand.openNames, ['Fünf', 'Vier', 'Drei']);
      expect(zustand.openCount, 5);
    });

    test('ein gelöschter Kunde heißt „Unbekannter Kunde"', () {
      // Die Kennung sagt niemandem etwas.
      final zustand = HomeWidgetState.build(
        invoices: [
          beleg(
              id: '1',
              kunde: 'weg',
              datum: DateTime(2026, 6, 1),
              stand: 'sent'),
        ],
        customerNames: const {},
      );
      expect(zustand.openNames, ['Unbekannter Kunde']);
    });

    test('ohne Rechnungen bleibt alles leer', () {
      final zustand =
          HomeWidgetState.build(invoices: const [], customerNames: const {});
      expect(zustand.openCount, 0);
      expect(zustand.openTotal, 0);
      expect(zustand.draftCount, 0);
      expect(zustand.openNames, isEmpty);
      expect(zustand.buttons, isEmpty);
    });
  });

  group('HomeWidgetState.toMap', () {
    test('der Betrag kommt fertig gesetzt herüber', () {
      // Android soll nicht ein zweites Mal deutsch rechnen: auf einem Handy
      // mit englischer Oberfläche stünde dort sonst „1,234.50".
      final zustand = HomeWidgetState.build(
        invoices: [
          beleg(
              id: '1',
              kunde: 'k1',
              datum: DateTime(2026, 6, 1),
              stand: 'sent',
              summe: 1234.5),
        ],
        customerNames: const {'k1': 'Meyer'},
      );
      final karte = zustand.toMap();
      // Das Leerzeichen vor dem Zeichen ist geschützt – so setzt es
      // NumberFormat für de_DE, und so muss es im Widget ankommen.
      expect(karte['openTotalLabel'], '1.234,50\u00A0€');
      expect(karte['openCount'], 1);
      expect(karte['openNames'], ['Meyer']);
    });

    test('jeder Knopf bringt seine Beschriftung mit', () {
      const knopf = HomeWidgetButton(
        customerId: 'k1',
        customerName: 'Meyer',
        itemKey: 'sommerbluete 500 g|stk',
        itemLabel: 'Sommerblüte 500 g',
        quantity: 12,
      );
      expect(knopf.label, '12 × Sommerblüte 500 g');
      final karte = HomeWidgetState.empty.toMap();
      expect(karte['buttons'], isEmpty);
      final mitKnopf = HomeWidgetState.build(
        invoices: const [],
        customerNames: const {},
        buttons: const [knopf],
      ).toMap();
      final knoepfe = mitKnopf['buttons'] as List;
      expect(knoepfe, hasLength(1));
      expect((knoepfe.first as Map)['label'], '12 × Sommerblüte 500 g');
      expect((knoepfe.first as Map)['customerId'], 'k1');
      expect((knoepfe.first as Map)['itemKey'], 'sommerbluete 500 g|stk');
    });
  });

  group('QuickInvoiceService.suggestPairs', () {
    test('nimmt das häufigste Paar aus Kunde und Posten', () {
      final belege = [
        beleg(
            id: '1', kunde: 'k1', datum: DateTime(2026, 5, 1), stand: 'paid'),
        beleg(
            id: '2', kunde: 'k1', datum: DateTime(2026, 5, 2), stand: 'paid'),
      ];
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: belege,
        items: [
          posten(beleg: '1', text: 'Sommerblüte 500 g', menge: 12),
          posten(beleg: '2', text: 'Sommerblüte 500 g', menge: 12),
        ],
        customerNames: const {'k1': 'Meyer'},
      );
      expect(knoepfe, hasLength(1));
      expect(knoepfe.first.customerName, 'Meyer');
      expect(knoepfe.first.itemLabel, 'Sommerblüte 500 g');
      expect(knoepfe.first.quantity, 12);
      expect(knoepfe.first.itemKey,
          QuickItem.keyOf('Sommerblüte 500 g', 'Stk'));
    });

    test('je Kunde höchstens ein Knopf', () {
      // Vier Knöpfe und alle vier für denselben Kunden wären drei
      // verschenkt.
      final belege = [
        for (var i = 1; i <= 3; i++)
          beleg(
              id: '$i',
              kunde: 'k1',
              datum: DateTime(2026, 5, i),
              stand: 'paid'),
        beleg(
            id: 'z', kunde: 'k2', datum: DateTime(2026, 4, 1), stand: 'paid'),
      ];
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: belege,
        items: [
          posten(beleg: '1', text: 'Raps 250 g'),
          posten(beleg: '2', text: 'Raps 250 g'),
          posten(beleg: '3', text: 'Lindenblüte 500 g'),
          posten(beleg: 'z', text: 'Sommerblüte 500 g'),
        ],
        customerNames: const {'k1': 'Meyer', 'k2': 'Schulz'},
      );
      expect(knoepfe.map((k) => k.customerId), ['k1', 'k2']);
      expect(knoepfe.first.itemLabel, 'Raps 250 g',
          reason: 'der häufigere Posten des Kunden');
    });

    test('mehr als vier Knöpfe gibt es nicht', () {
      final belege = [
        for (var i = 1; i <= 6; i++)
          beleg(
              id: '$i',
              kunde: 'k$i',
              datum: DateTime(2026, 5, i),
              stand: 'paid'),
      ];
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: belege,
        items: [
          for (var i = 1; i <= 6; i++) posten(beleg: '$i', text: 'Honig $i'),
        ],
        customerNames: {
          for (var i = 1; i <= 6; i++) 'k$i': 'Kunde $i',
        },
      );
      expect(knoepfe, hasLength(4));
    });

    test('ein Kunde ohne Namen kommt nicht auf einen Knopf', () {
      // Auf dem Knopf steht der Name. Ohne Namen stünde dort nichts.
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: [
          beleg(
              id: '1',
              kunde: 'weg',
              datum: DateTime(2026, 5, 1),
              stand: 'paid'),
        ],
        items: [posten(beleg: '1', text: 'Sommerblüte 500 g')],
        customerNames: const {},
      );
      expect(knoepfe, isEmpty);
    });

    test('Posten eines Angebots zählen nicht', () {
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: [
          beleg(
              id: 'a',
              kunde: 'k1',
              datum: DateTime(2026, 5, 1),
              stand: 'draft',
              typ: 'quote'),
        ],
        items: [posten(beleg: 'a', text: 'Sommerblüte 500 g')],
        customerNames: const {'k1': 'Meyer'},
      );
      expect(knoepfe, isEmpty, reason: 'ein Angebot ist kein Verkauf');
    });

    test('die Menge ist die häufigste, bei Gleichstand die kleinere', () {
      final belege = [
        for (var i = 1; i <= 4; i++)
          beleg(
              id: '$i',
              kunde: 'k1',
              datum: DateTime(2026, 5, i),
              stand: 'paid'),
      ];
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: belege,
        items: [
          posten(beleg: '1', text: 'Raps 250 g', menge: 6),
          posten(beleg: '2', text: 'Raps 250 g', menge: 6),
          posten(beleg: '3', text: 'Raps 250 g', menge: 24),
          posten(beleg: '4', text: 'Raps 250 g', menge: 24),
        ],
        customerNames: const {'k1': 'Meyer'},
      );
      expect(knoepfe.first.quantity, 6,
          reason: 'zweimal tippen ist leichter als herunterzählen');
    });

    test('eine Zeile ohne Text zählt nicht', () {
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: [
          beleg(
              id: '1', kunde: 'k1', datum: DateTime(2026, 5, 1), stand: 'paid'),
        ],
        items: [posten(beleg: '1', text: '   ')],
        customerNames: const {'k1': 'Meyer'},
      );
      expect(knoepfe, isEmpty);
    });

    test('ein Kunde ohne Namen bekommt keinen Knopf, auch nicht als '
        'Leerzeichen', () {
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: [
          beleg(
              id: '1', kunde: 'k1', datum: DateTime(2026, 5, 1), stand: 'paid'),
        ],
        items: [posten(beleg: '1', text: 'Sommerblüte 500 g')],
        customerNames: const {'k1': '   '},
      );
      expect(knoepfe, isEmpty);
    });

    test('bei gleich häufigen Paaren steht das jüngere vorn', () {
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: [
          beleg(
              id: 'alt',
              kunde: 'k1',
              datum: DateTime(2026, 3, 1),
              stand: 'paid'),
          beleg(
              id: 'neu',
              kunde: 'k2',
              datum: DateTime(2026, 6, 1),
              stand: 'paid'),
        ],
        items: [
          posten(beleg: 'alt', text: 'Raps 250 g'),
          posten(beleg: 'neu', text: 'Lindenblüte 500 g'),
        ],
        customerNames: const {'k1': 'Alt', 'k2': 'Neu'},
      );
      expect(knoepfe.map((k) => k.customerId), ['k2', 'k1']);
    });

    test('Posten ohne Rechnung zählen nicht', () {
      // Die Artikelliste führt Posten ohne Beleg – die gehören keinem
      // Kunden.
      final knoepfe = QuickInvoiceService.suggestPairs(
        invoices: const [],
        items: [posten(beleg: '', text: 'Sommerblüte 500 g')],
        customerNames: const {'k1': 'Meyer'},
      );
      expect(knoepfe, isEmpty);
    });
  });

  group('QuickInvoiceService.prefill', () {
    QuickItem vorschlag(String text, {String einheit = 'Stk'}) => QuickItem(
          description: text,
          unit: einheit,
          price: 5,
          taxRate: 7,
          step: 1,
        );

    test('legt die Menge auf den passenden Posten', () {
      final belegt = QuickInvoiceService.prefill(
        suggestions: [vorschlag('Sommerbl\u00fcte 500 g'), vorschlag('Raps 250 g')],
        itemKey: QuickItem.keyOf('Raps 250 g', 'Stk'),
        quantity: 12,
      );
      expect(belegt, {QuickItem.keyOf('Raps 250 g', 'Stk'): 12.0});
    });

    test('ein Posten, den es nicht mehr gibt, legt nichts', () {
      // Gez\u00e4hlt wird beim Anlegen \u00fcber die angezeigten Kn\u00f6pfe. Eine
      // Menge ohne Knopf w\u00e4re eine Zahl, die niemand sieht.
      final belegt = QuickInvoiceService.prefill(
        suggestions: [vorschlag('Sommerbl\u00fcte 500 g')],
        itemKey: QuickItem.keyOf('Gibt es nicht', 'Stk'),
        quantity: 12,
      );
      expect(belegt, isEmpty);
    });

    test('ohne Posten und ohne brauchbare Menge legt nichts', () {
      final einer = [vorschlag('Raps 250 g')];
      final schluessel = QuickItem.keyOf('Raps 250 g', 'Stk');
      expect(QuickInvoiceService.prefill(suggestions: einer), isEmpty);
      expect(QuickInvoiceService.prefill(suggestions: einer, itemKey: ''),
          isEmpty);
      expect(
          QuickInvoiceService.prefill(
              suggestions: einer, itemKey: schluessel, quantity: 0),
          isEmpty);
      expect(
          QuickInvoiceService.prefill(
              suggestions: einer, itemKey: schluessel, quantity: -3),
          isEmpty);
    });

    test('ohne Menge wird es eines', () {
      final schluessel = QuickItem.keyOf('Raps 250 g', 'Stk');
      expect(
          QuickInvoiceService.prefill(
              suggestions: [vorschlag('Raps 250 g')], itemKey: schluessel),
          {schluessel: 1.0});
    });
  });
}
