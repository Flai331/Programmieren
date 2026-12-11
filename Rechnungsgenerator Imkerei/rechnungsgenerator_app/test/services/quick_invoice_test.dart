import 'package:flutter_test/flutter_test.dart';
import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/document_service.dart';
import 'package:beebrain/services/quick_invoice_service.dart';
import 'package:beebrain/utils/invoice_number_generator.dart';

InvoiceModel _beleg({
  required String id,
  required String customerId,
  required DateTime date,
  String type = 'invoice',
}) =>
    InvoiceModel(
      id: id,
      invoiceNumber: 'RE-$id',
      companyId: 'firma',
      customerId: customerId,
      date: date,
      paymentTerms: 14,
      taxRate: 7,
      subtotal: 0,
      vat: 0,
      total: 0,
      createdAt: date,
      headerTextSize: 24,
      isGrossPrice: true,
      status: InvoiceModel.initialStatusFor(type),
      documentType: type,
    );

InvoiceItemModel _posten({
  required String invoiceId,
  required String text,
  double quantity = 1,
  String unit = 'Stk',
  double price = 5,
  double taxRate = 7,
}) =>
    InvoiceItemModel(
      id: 'p-$invoiceId-$text-$quantity-$price',
      invoiceId: invoiceId,
      description: text,
      quantity: quantity,
      unit: unit,
      price: price,
      taxRate: taxRate,
      createdAt: DateTime(2026, 1, 1),
    );

InvoiceItemModel _artikel({
  required String text,
  double quantity = 1,
  String unit = 'Stk',
  double price = 5,
  double taxRate = 7,
}) =>
    InvoiceItemModel(
      id: 'a-$text',
      invoiceId: '',
      description: text,
      quantity: quantity,
      unit: unit,
      price: price,
      taxRate: taxRate,
      createdAt: DateTime(2026, 1, 1),
    );

CustomerModel _kunde(String id, String name) => CustomerModel(
      id: id,
      name: name,
      street: '',
      zipcode: '26123',
      city: 'Oldenburg',
      createdAt: DateTime(2026, 1, 1),
    );

QuickItem _finde(List<QuickItem> liste, String text) =>
    liste.firstWhere((q) => q.description == text);

void main() {
  group('Die üblichen Posten kommen aus den Rechnungen', () {
    test('der häufigste steht vorn', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
        _beleg(id: '2', customerId: 'k1', date: DateTime(2026, 6, 2)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g'),
        _posten(invoiceId: '2', text: 'Glas 500 g'),
        _posten(invoiceId: '2', text: 'Glas 250 g'),
      ];
      final liste = QuickInvoiceService.suggest(
          invoices: belege, items: posten);
      expect(liste.first.description, 'Glas 500 g');
      expect(liste.first.uses, 2);
      expect(liste.last.description, 'Glas 250 g');
    });

    test('Angebot und Bestellung zählen nicht als Verkauf', () {
      final belege = [
        _beleg(
            id: 'an', customerId: 'k1', date: DateTime(2026, 6, 1),
            type: 'quote'),
        _beleg(
            id: 'be', customerId: 'k1', date: DateTime(2026, 6, 1),
            type: 'order'),
      ];
      final posten = [
        _posten(invoiceId: 'an', text: 'Glas 500 g'),
        _posten(invoiceId: 'be', text: 'Karton'),
      ];
      expect(
        QuickInvoiceService.suggest(invoices: belege, items: posten),
        isEmpty,
      );
    });

    test('ein Posten ohne Beleg fällt heraus', () {
      final posten = [_posten(invoiceId: 'weg', text: 'Glas 500 g')];
      expect(
        QuickInvoiceService.suggest(invoices: const [], items: posten),
        isEmpty,
      );
    });

    test('ein Posten ohne Beschreibung fällt heraus', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: '   '),
        _posten(invoiceId: '1', text: 'Glas 500 g'),
      ];
      final liste = QuickInvoiceService.suggest(
          invoices: belege, items: posten);
      expect(liste.length, 1);
      expect(liste.first.description, 'Glas 500 g');
    });

    test('Schreibweise und Umlaute machen keinen Unterschied', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
        _beleg(id: '2', customerId: 'k1', date: DateTime(2026, 6, 2)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Cremehonig im Glas'),
        _posten(invoiceId: '2', text: 'cremehonig  im glas'),
      ];
      final liste = QuickInvoiceService.suggest(
          invoices: belege, items: posten);
      expect(liste.length, 1);
      expect(liste.first.uses, 2);
    });

    test('Preis und Steuersatz kommen vom jüngsten Beleg', () {
      final belege = [
        _beleg(id: 'alt', customerId: 'k1', date: DateTime(2026, 1, 10)),
        _beleg(id: 'neu', customerId: 'k1', date: DateTime(2026, 9, 10)),
      ];
      final posten = [
        _posten(invoiceId: 'neu', text: 'Glas 500 g', price: 6, taxRate: 7),
        _posten(invoiceId: 'alt', text: 'Glas 500 g', price: 5, taxRate: 19),
      ];
      final q = QuickInvoiceService.suggest(
              invoices: belege, items: posten)
          .first;
      expect(q.price, 6);
      expect(q.taxRate, 7);
      expect(q.lastUsed, DateTime(2026, 9, 10));
    });

    test('gleich oft verkauft: der jüngere steht vorn', () {
      final belege = [
        _beleg(id: 'alt', customerId: 'k1', date: DateTime(2026, 2, 1)),
        _beleg(id: 'neu', customerId: 'k1', date: DateTime(2026, 10, 1)),
      ];
      final posten = [
        _posten(invoiceId: 'alt', text: 'Alter Posten'),
        _posten(invoiceId: 'neu', text: 'Neuer Posten'),
      ];
      final liste = QuickInvoiceService.suggest(
          invoices: belege, items: posten);
      expect(liste.map((q) => q.description).toList(),
          ['Neuer Posten', 'Alter Posten']);
    });

    test('verschiedene Einheiten sind verschiedene Posten', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Honig', unit: 'kg'),
        _posten(invoiceId: '1', text: 'Honig', unit: 'Stk'),
      ];
      expect(
        QuickInvoiceService.suggest(invoices: belege, items: posten).length,
        2,
      );
    });

    test('limit schneidet ab, 0 heißt alle', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [
        for (var i = 0; i < 5; i++)
          _posten(invoiceId: '1', text: 'Posten $i'),
      ];
      expect(
        QuickInvoiceService.suggest(
                invoices: belege, items: posten, limit: 2)
            .length,
        2,
      );
      expect(
        QuickInvoiceService.suggest(
                invoices: belege, items: posten, limit: 0)
            .length,
        5,
      );
    });
  });

  group('Die Schrittweite kommt aus der verkauften Menge', () {
    test('die häufigste Menge gewinnt', () {
      final belege = [
        for (var i = 1; i <= 3; i++)
          _beleg(id: '$i', customerId: 'k1', date: DateTime(2026, 6, i)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g', quantity: 12),
        _posten(invoiceId: '2', text: 'Glas 500 g', quantity: 12),
        _posten(invoiceId: '3', text: 'Glas 500 g', quantity: 1),
      ];
      final q = QuickInvoiceService.suggest(
              invoices: belege, items: posten)
          .first;
      expect(q.step, 12);
    });

    test('bei Gleichstand die kleinere Menge', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
        _beleg(id: '2', customerId: 'k1', date: DateTime(2026, 6, 2)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g', quantity: 12),
        _posten(invoiceId: '2', text: 'Glas 500 g', quantity: 6),
      ];
      final q = QuickInvoiceService.suggest(
              invoices: belege, items: posten)
          .first;
      expect(q.step, 6);
    });

    test('eine verkaufte Menge von null zählt nicht mit', () {
      final belege = [
        for (var i = 1; i <= 3; i++)
          _beleg(id: '$i', customerId: 'k1', date: DateTime(2026, 6, i)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g', quantity: 0),
        _posten(invoiceId: '2', text: 'Glas 500 g', quantity: 0),
        _posten(invoiceId: '3', text: 'Glas 500 g', quantity: 12),
      ];
      final q = QuickInvoiceService.suggest(
              invoices: belege, items: posten)
          .first;
      expect(q.step, 12);
    });

    test('nur Mengen von null: ein Tipp legt eines dazu', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g', quantity: 0),
      ];
      final q = QuickInvoiceService.suggest(
              invoices: belege, items: posten)
          .first;
      expect(q.step, 1);
    });

    test('ohne Vergangenheit die Menge aus der Artikelliste', () {
      final liste = QuickInvoiceService.suggest(
        invoices: const [],
        items: const [],
        articles: [_artikel(text: 'Karton Honig', quantity: 12)],
      );
      expect(liste.first.step, 12);
      expect(liste.first.uses, 0);
      expect(liste.first.fromArticle, isTrue);
    });

    test('ein Artikel ohne Menge legt eines dazu', () {
      final liste = QuickInvoiceService.suggest(
        invoices: const [],
        items: const [],
        articles: [_artikel(text: 'Glas 500 g', quantity: 0)],
      );
      expect(liste.first.step, 1);
    });
  });

  group('Der Kunde bestimmt die Reihenfolge', () {
    test('seine Posten stehen vorn, auch wenn sie seltener sind', () {
      final belege = [
        _beleg(id: '1', customerId: 'haendler', date: DateTime(2026, 6, 1)),
        _beleg(id: '2', customerId: 'nachbar', date: DateTime(2026, 6, 2)),
        _beleg(id: '3', customerId: 'nachbar', date: DateTime(2026, 6, 3)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Karton Honig'),
        _posten(invoiceId: '2', text: 'Glas 500 g'),
        _posten(invoiceId: '3', text: 'Glas 500 g'),
      ];
      final ohne = QuickInvoiceService.suggest(
          invoices: belege, items: posten);
      expect(ohne.first.description, 'Glas 500 g');

      final fuerHaendler = QuickInvoiceService.suggest(
          invoices: belege, items: posten, customerId: 'haendler');
      expect(fuerHaendler.first.description, 'Karton Honig');
      expect(fuerHaendler.first.forCustomer, isTrue);
      expect(_finde(fuerHaendler, 'Glas 500 g').forCustomer, isFalse);
    });
  });

  group('Die Artikelliste gibt den gepflegten Preis', () {
    test('ihr Preis überstimmt den letzten Verkaufspreis', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g', price: 5),
      ];
      final q = QuickInvoiceService.suggest(
        invoices: belege,
        items: posten,
        articles: [_artikel(text: 'Glas 500 g', price: 5.5)],
      ).first;
      expect(q.price, 5.5);
      expect(q.lastPrice, 5);
      expect(q.fromArticle, isTrue);
      // Die Vergangenheit bleibt: der Posten ist derselbe, nur teurer.
      expect(q.uses, 1);
    });

    test('kein Hinweis, wenn beide Preise gleich sind', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [
        _posten(invoiceId: '1', text: 'Glas 500 g', price: 5),
      ];
      final q = QuickInvoiceService.suggest(
        invoices: belege,
        items: posten,
        articles: [_artikel(text: 'Glas 500 g', price: 5)],
      ).first;
      expect(q.lastPrice, isNull);
    });

    test('ein nie verkaufter Artikel steht hinter den verkauften', () {
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 6, 1)),
      ];
      final posten = [_posten(invoiceId: '1', text: 'Glas 500 g')];
      final liste = QuickInvoiceService.suggest(
        invoices: belege,
        items: posten,
        articles: [_artikel(text: 'Propolistinktur')],
      );
      expect(liste.map((q) => q.description).toList(),
          ['Glas 500 g', 'Propolistinktur']);
    });
  });

  group('Zuletzt abgerechnete Kunden', () {
    test('der jüngste zuerst, nur aus Rechnungen', () {
      final kunden = [
        _kunde('k1', 'Hofladen Meyer'),
        _kunde('k2', 'Nachbar'),
        _kunde('k3', 'Nie gekauft'),
      ];
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 3, 1)),
        _beleg(id: '2', customerId: 'k2', date: DateTime(2026, 9, 1)),
        _beleg(
            id: '3', customerId: 'k3', date: DateTime(2026, 12, 1),
            type: 'quote'),
      ];
      final liste = QuickInvoiceService.recentCustomers(
          invoices: belege, customers: kunden);
      expect(liste.map((k) => k.id).toList(), ['k2', 'k1']);
    });

    test('bei mehreren Rechnungen zählt die jüngste', () {
      final kunden = [_kunde('k1', 'Hofladen'), _kunde('k2', 'Nachbar')];
      final belege = [
        _beleg(id: '1', customerId: 'k1', date: DateTime(2026, 1, 1)),
        _beleg(id: '2', customerId: 'k2', date: DateTime(2026, 6, 1)),
        _beleg(id: '3', customerId: 'k1', date: DateTime(2026, 12, 1)),
      ];
      final liste = QuickInvoiceService.recentCustomers(
          invoices: belege, customers: kunden);
      expect(liste.map((k) => k.id).toList(), ['k1', 'k2']);
    });

    test('limit schneidet ab, 0 heißt alle', () {
      final kunden = [
        for (var i = 1; i <= 3; i++) _kunde('k$i', 'Kunde $i'),
      ];
      final belege = [
        for (var i = 1; i <= 3; i++)
          _beleg(id: '$i', customerId: 'k$i', date: DateTime(2026, i, 1)),
      ];
      expect(
        QuickInvoiceService.recentCustomers(
                invoices: belege, customers: kunden, limit: 2)
            .length,
        2,
      );
      expect(
        QuickInvoiceService.recentCustomers(
                invoices: belege, customers: kunden, limit: 0)
            .length,
        3,
      );
    });
  });

  group('Aus den Knöpfen wird die Rechnung', () {
    const glas = QuickItem(
      description: 'Glas 500 g',
      unit: 'Stk',
      price: 5.35,
      taxRate: 7,
    );
    const pflege = QuickItem(
      description: 'Bienenwachstuch',
      unit: 'Stk',
      price: 11.9,
      taxRate: 19,
    );

    test('Zeilen ohne Menge kommen nicht auf den Beleg', () {
      final posten = QuickInvoiceService.toItems(
        const [
          QuickLine(item: glas, quantity: 2),
          QuickLine(item: pflege, quantity: 0),
        ],
        invoiceId: 'r1',
      );
      expect(posten.length, 1);
      expect(posten.first.description, 'Glas 500 g');
      expect(posten.first.quantity, 2);
      expect(posten.first.unit, 'Stk');
      expect(posten.first.price, 5.35);
      expect(posten.first.taxRate, 7);
      expect(posten.first.invoiceId, 'r1');
    });

    test('jeder Posten bekommt eine eigene Kennung', () {
      final posten = QuickInvoiceService.toItems(
        const [
          QuickLine(item: glas, quantity: 1),
          QuickLine(item: pflege, quantity: 1),
        ],
        invoiceId: 'r1',
      );
      expect(posten[0].id, isNot(posten[1].id));
    });

    test('ein Steuersatz für alle Posten steht im Kopf', () {
      final posten = QuickInvoiceService.toItems(
        const [QuickLine(item: glas, quantity: 2)],
        invoiceId: 'r1',
      );
      expect(QuickInvoiceService.headTaxRate(posten), 7);
    });

    test('gemischte Steuersätze geben die Vorgabe', () {
      final posten = QuickInvoiceService.toItems(
        const [
          QuickLine(item: glas, quantity: 1),
          QuickLine(item: pflege, quantity: 1),
        ],
        invoiceId: 'r1',
      );
      expect(QuickInvoiceService.headTaxRate(posten),
          QuickInvoiceService.mixedTaxRate);
    });

    test('ohne Posten die Vorgabe', () {
      expect(QuickInvoiceService.headTaxRate(const []),
          QuickInvoiceService.mixedTaxRate);
    });

    test('die Steuer wird aus dem Bruttopreis herausgerechnet', () {
      final posten = QuickInvoiceService.toItems(
        const [QuickLine(item: glas, quantity: 2)],
        invoiceId: 'r1',
      );
      final beleg = QuickInvoiceService.buildInvoice(
        id: 'r1',
        invoiceNumber: 'RE-2026-001',
        companyId: 'firma',
        customerId: 'k1',
        items: posten,
        now: DateTime(2026, 7, 1),
      );
      // 2 × 5,35 € brutto bei 7 % → 10,00 € netto, 0,70 € Steuer.
      expect(beleg.total, closeTo(10.70, 0.001));
      expect(beleg.subtotal, closeTo(10.00, 0.01));
      expect(beleg.vat, closeTo(0.70, 0.01));
      expect(beleg.isGrossPrice, isTrue);
    });

    test('der Kopfsatz der Rechnung kommt aus den Posten', () {
      final gemischt = QuickInvoiceService.toItems(
        const [
          QuickLine(item: glas, quantity: 1),
          QuickLine(item: pflege, quantity: 1),
        ],
        invoiceId: 'r1',
      );
      final einheitlich = QuickInvoiceService.toItems(
        const [QuickLine(item: glas, quantity: 1)],
        invoiceId: 'r2',
      );
      InvoiceModel bauen(String id, List<InvoiceItemModel> posten) =>
          QuickInvoiceService.buildInvoice(
            id: id,
            invoiceNumber: 'RE-$id',
            companyId: 'firma',
            customerId: 'k1',
            items: posten,
          );
      expect(bauen('r2', einheitlich).taxRate, 7);
      expect(bauen('r1', gemischt).taxRate,
          QuickInvoiceService.mixedTaxRate);
    });

    test('eine neue Rechnung ist ein Entwurf', () {
      final beleg = QuickInvoiceService.buildInvoice(
        id: 'r1',
        invoiceNumber: 'RE-2026-001',
        companyId: 'firma',
        customerId: 'k1',
        items: QuickInvoiceService.toItems(
          const [QuickLine(item: glas, quantity: 1)],
          invoiceId: 'r1',
        ),
        now: DateTime(2026, 7, 1),
      );
      expect(beleg.documentType, 'invoice');
      expect(beleg.status, 'draft');
      expect(beleg.cashPaid, isFalse);
      // Vierzehn Tage, wie überall sonst in der App – nicht null, sonst wäre
      // die Rechnung am Tag der Ausstellung fällig.
      expect(QuickInvoiceService.defaultPaymentTerms, 14);
      expect(beleg.paymentTerms, 14);
      expect(beleg.date, DateTime(2026, 7, 1));
    });

    test('bar bezahlt heißt bezahlt', () {
      final beleg = QuickInvoiceService.buildInvoice(
        id: 'r1',
        invoiceNumber: 'RE-2026-001',
        companyId: 'firma',
        customerId: 'k1',
        items: QuickInvoiceService.toItems(
          const [QuickLine(item: glas, quantity: 1)],
          invoiceId: 'r1',
        ),
        cashPaid: true,
      );
      expect(beleg.cashPaid, isTrue);
      expect(beleg.status, 'paid');
    });

    test('die Zeilensumme rechnet mit Menge und Preis', () {
      expect(const QuickLine(item: glas, quantity: 3).total,
          closeTo(16.05, 0.001));
    });
  });

  group('Das Nummernformat steht an einer Stelle', () {
    test('die Rechnung nimmt das eingestellte Format', () {
      expect(DocumentService.numberPatternFor('invoice'),
          InvoiceNumberGenerator.defaultPattern);
    });

    test('Angebot und Bestellung bekommen ihr Kürzel davor', () {
      expect(DocumentService.numberPatternFor('quote'), startsWith('AN-'));
      expect(DocumentService.numberPatternFor('order'), startsWith('BE-'));
    });

    test('ausgewichen wird je Typ auf dessen Vorgabe', () {
      expect(DocumentService.numberFallbackFor('invoice'),
          InvoiceNumberGenerator.defaultPattern);
      expect(DocumentService.numberFallbackFor('quote'),
          InvoiceNumberGenerator.quoteDefaultPattern);
      expect(DocumentService.numberFallbackFor('order'),
          InvoiceNumberGenerator.orderDefaultPattern);
    });
  });
}
