import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/document_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Umsatzsteuer je Satz – seit Build 90 die einzige Stelle, an der sie
/// gerechnet wird. Vorher stand dieselbe Rechnung dreimal da: im
/// Rechnungs-Editor, im Rechnungs-PDF und hier.
void main() {
  InvoiceItemModel posten({
    required double gesamt,
    required double satz,
  }) =>
      InvoiceItemModel(
        id: 'p-$gesamt-$satz',
        invoiceId: 'r1',
        description: 'Posten',
        quantity: 1,
        unit: 'Stk',
        price: gesamt,
        taxRate: satz,
        createdAt: DateTime(2026, 5, 1),
      );

  group('totalsByRate', () {
    test('ohne Posten kommt nichts zurück', () {
      expect(DocumentService.totalsByRate(const [], isGrossPrice: true),
          isEmpty);
    });

    test('Nettopreise: die Steuer wird aufgeschlagen', () {
      final jeSatz = DocumentService.totalsByRate(
        [posten(gesamt: 100, satz: 19)],
        isGrossPrice: false,
      );
      expect(jeSatz, hasLength(1));
      expect(jeSatz.first.rate, 19);
      expect(jeSatz.first.net, closeTo(100, 0.001));
      expect(jeSatz.first.vat, closeTo(19, 0.001));
    });

    test('Bruttopreise: die Steuer wird herausgerechnet, nicht aufgeschlagen',
        () {
      // Der häufige Fehler wäre brutto × satz: 119 € × 19 % = 22,61 €.
      final jeSatz = DocumentService.totalsByRate(
        [posten(gesamt: 119, satz: 19)],
        isGrossPrice: true,
      );
      expect(jeSatz.first.net, closeTo(100, 0.001));
      expect(jeSatz.first.vat, closeTo(19, 0.001));
      expect(jeSatz.first.vat, lessThan(20));
    });

    test('zwei Sätze auf einer Rechnung bleiben getrennt', () {
      final jeSatz = DocumentService.totalsByRate(
        [
          posten(gesamt: 107, satz: 7),
          posten(gesamt: 119, satz: 19),
        ],
        isGrossPrice: true,
      );
      expect(jeSatz, hasLength(2));
      expect(jeSatz[0].rate, 7);
      expect(jeSatz[0].vat, closeTo(7, 0.001));
      expect(jeSatz[1].rate, 19);
      expect(jeSatz[1].vat, closeTo(19, 0.001));
    });

    test('die Sätze kommen aufsteigend, egal wie die Posten stehen', () {
      final jeSatz = DocumentService.totalsByRate(
        [
          posten(gesamt: 119, satz: 19),
          posten(gesamt: 100, satz: 0),
          posten(gesamt: 107, satz: 7),
        ],
        isGrossPrice: true,
      );
      expect([for (final s in jeSatz) s.rate], [0, 7, 19]);
    });

    test('mehrere Posten desselben Satzes werden zusammengezählt', () {
      final jeSatz = DocumentService.totalsByRate(
        [
          posten(gesamt: 107, satz: 7),
          posten(gesamt: 214, satz: 7),
        ],
        isGrossPrice: true,
      );
      expect(jeSatz, hasLength(1));
      expect(jeSatz.first.net, closeTo(300, 0.001));
      expect(jeSatz.first.vat, closeTo(21, 0.001));
    });

    test('0 % bekommt eine Zeile mit Netto und ohne Steuer', () {
      // Weglassen wäre falsch: das Netto gehört trotzdem in die Summe.
      final jeSatz = DocumentService.totalsByRate(
        [posten(gesamt: 50, satz: 0)],
        isGrossPrice: true,
      );
      expect(jeSatz, hasLength(1));
      expect(jeSatz.first.net, closeTo(50, 0.001));
      expect(jeSatz.first.vat, 0);
    });

    test('brutto ist netto plus Steuer', () {
      final jeSatz = DocumentService.totalsByRate(
        [posten(gesamt: 119, satz: 19)],
        isGrossPrice: true,
      );
      expect(jeSatz.first.gross, closeTo(119, 0.001));
    });
  });

  group('totals zählt genau das zusammen', () {
    test('die Summe stimmt mit den Zeilen je Satz überein', () {
      final posten2 = [
        posten(gesamt: 107, satz: 7),
        posten(gesamt: 119, satz: 19),
        posten(gesamt: 30, satz: 0),
      ];
      final jeSatz =
          DocumentService.totalsByRate(posten2, isGrossPrice: true);
      final summen = DocumentService.totals(posten2, isGrossPrice: true);

      var netto = 0.0;
      var steuer = 0.0;
      for (final s in jeSatz) {
        netto += s.net;
        steuer += s.vat;
      }
      expect(summen['subtotal'], closeTo(netto, 0.001));
      expect(summen['vat'], closeTo(steuer, 0.001));
      expect(summen['total'], closeTo(netto + steuer, 0.001));
    });

    test('gemischte Sätze: die Steuer je Posten, nicht auf die Gesamtsumme',
        () {
      // 107 € zu 7 % und 119 € zu 19 % ergeben 7 € + 19 € = 26 € Steuer.
      // Ein Satz auf die Gesamtsumme von 226 € käme auf etwas anderes.
      final summen = DocumentService.totals(
        [
          posten(gesamt: 107, satz: 7),
          posten(gesamt: 119, satz: 19),
        ],
        isGrossPrice: true,
      );
      expect(summen['vat'], closeTo(26, 0.001));
      expect(summen['subtotal'], closeTo(200, 0.001));
      expect(summen['total'], closeTo(226, 0.001));
    });
  });
}
