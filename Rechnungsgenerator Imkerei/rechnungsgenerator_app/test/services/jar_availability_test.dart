import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/jar_availability_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Rechnung, die vorher fehlte.
///
/// `OrderService.coverage` hält jede Bestellzeile einzeln gegen das Lager –
/// und **jede sieht dabei den ganzen Bestand**. Drei Bestellungen über je
/// 20 Gläser bei 24 im Lager: jede einzelne meldet „genug da", und in
/// Summe fehlen 36. Niemand zog die Versprechen zusammen.
///
/// Der erste Test in dieser Datei ist genau dieser Fall. Die übrigen
/// halten fest, welche Bestellung mitzählt und welche nicht – denn das ist
/// die Stelle, an der sich die Zahl still verschieben würde.
void main() {
  final jetzt = DateTime(2026, 8, 1, 10);

  OrderModel bestellung(String id,
          {DateTime? doneAt, DateTime? deliveredAt}) =>
      OrderModel(
        id: id,
        customerId: 'k1',
        doneAt: doneAt,
        deliveredAt: deliveredAt,
        createdAt: jetzt,
      );

  OrderItemModel zeile(String orderId, int jars,
          {String variety = HoneyVarieties.summer,
          int jarSizeG = 500,
          String? varietyName}) =>
      OrderItemModel(
        id: '$orderId-$jars-$jarSizeG',
        orderId: orderId,
        variety: variety,
        varietyName: varietyName,
        jarSizeG: jarSizeG,
        jars: jars,
        createdAt: jetzt,
      );

  StockBalance posten(String id, double menge,
      {String variety = HoneyVarieties.summer,
      int jarSizeG = 500,
      String category = StockCategories.honey,
      String name = ''}) {
    return StockBalance(
      item: StockItemModel(
        id: id,
        name: name,
        category: category,
        unit: 'Stück',
        variety: variety,
        jarSizeG: jarSizeG,
        createdAt: jetzt,
      ),
      quantity: menge,
    );
  }

  /// Ein Beleg, nur so weit gefüllt, wie diese Rechnung ihn liest: Typ und
  /// Quelle. Die Summen stehen auf 0 – hier geht es um Gläser.
  InvoiceModel beleg(String id,
          {required String typ, String? quelle, String nummer = 'RE-2026-001'}) =>
      InvoiceModel(
        id: id,
        invoiceNumber: nummer,
        companyId: 'f1',
        customerId: 'k1',
        date: jetzt,
        paymentTerms: 14,
        taxRate: 7,
        subtotal: 0,
        vat: 0,
        total: 0,
        createdAt: jetzt,
        documentType: typ,
        sourceId: quelle,
      );

  InvoiceModel rechnungAuf(String orderId) =>
      beleg('re-$orderId', typ: 'invoice', quelle: orderId);

  setUp(CartonSizes.useDefaults);
  tearDownAll(CartonSizes.useDefaults);

  group('Die Versprechen werden zuerst zusammengezogen', () {
    test('Drei Bestellungen über je 20 bei 24 im Lager sind zu viel', () {
      // Der Anlass. Einzeln gelesen meldet jede dieser drei „genug da".
      final toepfe = JarAvailability.pools(
        orders: [
          bestellung('b1'),
          bestellung('b2'),
          bestellung('b3'),
        ],
        items: [zeile('b1', 20), zeile('b2', 20), zeile('b3', 20)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );

      expect(toepfe, hasLength(1));
      final topf = toepfe.single;
      expect(topf.promised, 60);
      expect(topf.inStock, 24);
      expect(topf.free, -36);
      expect(topf.isOversold, isTrue);
      expect(topf.freeLabel, '36 zu viel');
    });

    test('Schon ein einziges Glas zu viel ist zu viel', () {
      // Der Grenzfall, und er ist kein Haarspalten: Beim Packen fehlt
      // dann genau ein Glas, und der Kunde steht vor der Tür. Eine
      // Warnung, die erst ab zweien anschlägt, kommt zu spät.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 25)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.free, -1);
      expect(toepfe.single.isOversold, isTrue);
      expect(toepfe.single.freeLabel, '1 zu viel');
    });

    test('Genau aufgehen ist nicht zu viel', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 24)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.free, 0);
      expect(toepfe.single.isOversold, isFalse);
    });

    test('Zeilen derselben Bestellung zählen auch zusammen', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 12), zeile('b1', 6)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 18);
      expect(toepfe.single.free, 6);
    });

    test('Verschiedene Sorten und Größen sind verschiedene Töpfe', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [
          zeile('b1', 10),
          zeile('b1', 10, jarSizeG: 250),
          zeile('b1', 10, variety: HoneyVarieties.rape),
        ],
        invoices: const [],
        stock: const [],
      );
      expect(toepfe, hasLength(3));
      expect(JarAvailability.totalPromised(toepfe), 30);
    });
  });

  group('Welche Bestellung mitzählt', () {
    test('Eine abgerechnete zählt nicht mehr – sie ist ausgebucht', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1'), bestellung('b2')],
        items: [zeile('b1', 20), zeile('b2', 20)],
        invoices: [rechnungAuf('b2')],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 20);
      expect(toepfe.single.free, 4);
    });

    test('Eine ausgelieferte ohne Rechnung zählt weiter', () {
      // Die Gläser stehen noch im Bestand – gebucht wird erst an der
      // Rechnung –, sind aber beim Kunden. Sie nicht zu zählen hieße, sie
      // zweimal zu verkaufen.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1', deliveredAt: jetzt)],
        items: [zeile('b1', 20)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 20);
      expect(toepfe.single.free, 4);
    });

    test('Eine von Hand abgehakte zählt nicht', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1', doneAt: jetzt)],
        items: [zeile('b1', 20)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 0);
      expect(toepfe.single.free, 24);
    });

    test('Zeilen einer Bestellung, die es nicht gibt, zählen nicht', () {
      // Eine verwaiste Zeile ist kein Versprechen – sonst nagte eine
      // gelöschte Bestellung für immer am freien Bestand.
      final toepfe = JarAvailability.pools(
        orders: const [],
        items: [zeile('weg', 20)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 0);
    });

    test('Eine Zeile ohne Gläser oder ohne Größe zählt nicht', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 0), zeile('b1', 5, jarSizeG: 0)],
        invoices: const [],
        stock: const [],
      );
      expect(toepfe, isEmpty);
    });
  });

  group('Was im Lager liegt', () {
    test('Zwei Posten derselben Sorte und Größe werden addiert', () {
      // `stock_items` hat keine Eindeutigkeit auf Sorte und Füllgewicht.
      // Wer „Sommerblüte 500 g" in zwei Glasformen führt, hat zwei Posten –
      // nur den ersten zu zählen hieße, die Hälfte des Lagers zu
      // übersehen, und zwar in Richtung einer Warnung, die nicht stimmt.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 30)],
        invoices: const [],
        stock: [
          posten('p1', 24, name: 'Einheitsglas'),
          posten('p2', 12, name: 'Imkerglas rund'),
        ],
      );
      expect(toepfe.single.inStock, 36);
      expect(toepfe.single.isOversold, isFalse);
      expect(toepfe.single.free, 6);
    });

    test('Ein Topf ohne Lagerposten ist Unwissen, keine Fehlmenge', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 20)],
        invoices: const [],
        stock: const [],
      );
      final topf = toepfe.single;
      expect(topf.isTracked, isFalse);
      expect(topf.inStock, isNull);
      expect(topf.free, isNull);
      expect(topf.isOversold, isFalse,
          reason: 'Nicht wissen ist nicht dasselbe wie zu wenig haben');
      expect(topf.stockLabel, 'nicht im Lager geführt');
      expect(topf.freeLabel, '–');
    });

    test('Ein Posten ohne Honig darin zählt nicht mit', () {
      // Leere Gläser liegen in der Warengruppe „Gläser" und sind keine
      // Ware: Sie zu zählen hieße, leere Gläser zu verkaufen.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 20)],
        invoices: const [],
        stock: [posten('p1', 500, category: StockCategories.jars)],
      );
      expect(toepfe.single.isTracked, isFalse);
    });

    test('Ein Lagerposten ohne Bestellung steht trotzdem da', () {
      // Was frei ist, will man auch wissen, wenn es niemand bestellt hat.
      final toepfe = JarAvailability.pools(
        orders: const [],
        items: const [],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 0);
      expect(toepfe.single.free, 24);
    });
  });

  group('Die eigene Bestellung rechnet nicht gegen sich selbst', () {
    test('exceptOrderId klammert sie aus', () {
      // Beim Ändern einer Bestellung muss sie aus dem Topf heraus, sonst
      // warnt der Bildschirm vor genau der Bestellung, die man ansieht.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1'), bestellung('b2')],
        items: [zeile('b1', 20), zeile('b2', 10)],
        invoices: const [],
        stock: [posten('p1', 24)],
        exceptOrderId: 'b1',
      );
      expect(toepfe.single.promised, 10);
      expect(toepfe.single.free, 14);
    });

    test('Ohne die Ausklammerung wäre derselbe Fall überversprochen', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1'), bestellung('b2')],
        items: [zeile('b1', 20), zeile('b2', 10)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.promised, 30);
      expect(toepfe.single.isOversold, isTrue);
    });
  });

  group('Wie es dasteht', () {
    test('Gläser und Kartons stehen nebeneinander', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 48)],
        invoices: const [],
        stock: [posten('p1', 60)],
      );
      final topf = toepfe.single;
      expect(topf.label, 'Sommerblüte 500 g');
      expect(topf.promisedLabel, '48 Gläser · 4 Kartons');
      expect(topf.stockLabel, '60 Gläser · 5 Kartons');
      expect(topf.freeLabel, '12 Gläser · 1 Karton frei');
    });

    test('Ohne hinterlegte Kartongröße stehen nur Gläser da', () {
      CartonSizes.apply('500:12');
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 40, jarSizeG: 250)],
        invoices: const [],
        stock: [posten('p1', 60, jarSizeG: 250)],
      );
      expect(toepfe.single.promisedLabel, '40 Gläser');
    });

    test('Die Kopfzeile zählt Gläser, aber keine Kartons', () {
      // Über verschiedene Glasgrößen hinweg gibt es keine Kartonzahl, die
      // stimmt: 60 à 500 g und 12 à 1 kg sind fünf plus zwei Kartons, nicht
      // sechs. Eine Zahl, die sich zusammengerechnet nennt, aber keine
      // Summe ist, wäre schlimmer als keine.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 60), zeile('b1', 12, jarSizeG: 1000)],
        invoices: const [],
        stock: const [],
      );
      expect(JarAvailability.totalLabel(toepfe), '72 Gläser');
      expect(JarAvailability.totalLabel(toepfe), isNot(contains('Karton')));
    });

    test('Ein einzelnes Glas heißt Glas', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 1)],
        invoices: const [],
        stock: const [],
      );
      expect(JarAvailability.totalLabel(toepfe), '1 Glas');
    });

    test('„Sonstige" behält ihren freien Namen', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [
          zeile('b1', 10,
              variety: HoneyVarieties.other, varietyName: 'Löwenzahn')
        ],
        invoices: const [],
        stock: const [],
      );
      expect(toepfe.single.label, 'Löwenzahn 500 g');
    });

    test('Der Satz beim Eintippen nennt beide Zahlen', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [zeile('b1', 16)],
        invoices: const [],
        stock: [posten('p1', 24)],
      );
      expect(toepfe.single.warnungFuer(12), 'nur noch 8 frei – 12 bestellt');
    });

    test('Überversprochene Töpfe stehen oben – auch gegen das Alphabet',
        () {
      // Die Probe muss die alphabetische Folge **brechen**, sonst prüft
      // sie nichts: „Frühjahrsblüte" stünde ohnehin vor „Raps". Darum ist
      // hier der Raps der überversprochene – er muss trotzdem oben
      // stehen.
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [
          zeile('b1', 100, variety: HoneyVarieties.rape),
          zeile('b1', 10, variety: HoneyVarieties.spring),
        ],
        invoices: const [],
        stock: [
          posten('p1', 50, variety: HoneyVarieties.rape),
          posten('p2', 50, variety: HoneyVarieties.spring),
        ],
      );
      expect(toepfe.first.variety, HoneyVarieties.rape,
          reason: 'Was drängt, steht oben – nicht, was vorn im Alphabet '
              'steht');
      expect(toepfe.first.isOversold, isTrue);
      expect(toepfe.last.variety, HoneyVarieties.spring);
      expect(JarAvailability.oversold(toepfe), hasLength(1));
    });

    test('Ohne Überversprechen entscheidet Sorte, dann Größe', () {
      final toepfe = JarAvailability.pools(
        orders: [bestellung('b1')],
        items: [
          zeile('b1', 5, variety: HoneyVarieties.rape),
          zeile('b1', 5, jarSizeG: 1000),
          zeile('b1', 5),
        ],
        invoices: const [],
        stock: const [],
      );
      expect(toepfe.map((t) => t.label).toList(), [
        'Raps 500 g',
        'Sommerblüte 500 g',
        'Sommerblüte 1 kg',
      ]);
    });
  });

  group('Die alten Bestell-Belege fehlen in dieser Rechnung – und das steht da',
      () {
    InvoiceModel bestellBeleg(String id) =>
        beleg(id, typ: 'order', nummer: 'BE-2026-001');

    test('Ohne alte Belege steht kein Satz da', () {
      expect(JarAvailability.uncountedLabel(const []), isNull);
      expect(JarAvailability.uncountedLabel([rechnungAuf('b1')]), isNull);
    });

    test('Ein offener alter Beleg wird gezählt und genannt', () {
      final satz = JarAvailability.uncountedLabel([bestellBeleg('be1')]);
      expect(satz, contains('1 alter Bestell-Beleg ist'));
      expect(satz, contains('keine Sorte und Größe'));
    });

    test('Ein abgerechneter alter Beleg nicht', () {
      final rechnung = rechnungAuf('be1');
      expect(
          JarAvailability.uncountedDocs([bestellBeleg('be1'), rechnung]), 0);
    });

    test('Zwei offene heißen Belege, im Plural', () {
      final satz = JarAvailability.uncountedLabel(
          [bestellBeleg('be1'), bestellBeleg('be2')]);
      expect(satz, contains('2 alte Bestell-Belege sind'));
    });
  });
}
