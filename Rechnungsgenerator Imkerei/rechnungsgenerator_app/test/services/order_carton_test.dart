import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/order_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Kartons einer Lieferung – reine Regeln, ohne Datenbank.
///
/// Der Imker bestellt in Gläsern, liefert aber in Kartons. Was mit einer
/// Lieferung aus dem Lager geht, rechnet [OrderService.cartonLines]: je
/// Glasgröße die Zahl der Kartons, aufgerundet, und nur wo ein Karton-Posten
/// für diese Größe geführt wird und die Zahl je Karton hinterlegt ist.
/// Geraten wird dabei nichts.
void main() {
  setUp(() => CartonSizes.useDefaults());
  tearDown(() => CartonSizes.useDefaults());

  OrderItemModel zeile(
    String id, {
    String sorte = HoneyVarieties.summer,
    int groesse = 500,
    int glaeser = 12,
  }) => OrderItemModel(
    id: id,
    orderId: 'b1',
    variety: sorte,
    jarSizeG: groesse,
    jars: glaeser,
    sortOrder: 0,
    createdAt: DateTime(2026, 11, 20),
  );

  /// Ein Karton-Posten für eine Glasgröße, so wie er im Lager steht.
  StockBalance karton(String id, double menge, {int groesse = 500}) =>
      StockBalance(
        item: StockItemModel(
          id: id,
          name: 'Karton $groesse g',
          category: StockCategories.cartons,
          unit: StockCategories.piece,
          jarSizeG: groesse,
          createdAt: DateTime(2026, 3, 1),
        ),
        quantity: menge,
      );

  /// Ein gefüllter Honigglas-Posten – gleiche Glasgröße, aber kein Karton.
  StockBalance honigglas(
    String id,
    double menge, {
    String sorte = HoneyVarieties.summer,
    int groesse = 500,
  }) => StockBalance(
    item: StockItemModel(
      id: id,
      name: 'Posten $id',
      category: StockCategories.honey,
      unit: StockCategories.piece,
      variety: sorte,
      jarSizeG: groesse,
      createdAt: DateTime(2026, 3, 1),
    ),
    quantity: menge,
  );

  group('Wie viele Kartons gehen mit', () {
    test('12 Gläser à 500 g sind genau ein Karton', () {
      final kartons = OrderService.cartonLines(
        [zeile('z1')],
        [karton('k500', 5)],
      );

      expect(kartons, hasLength(1));
      expect(kartons.single.cartons, 1);
      expect(kartons.single.jars, 12);
      expect(kartons.single.jarSizeG, 500);
    });

    test('13 Gläser à 500 g brauchen zwei Kartons – aufgerundet', () {
      final kartons = OrderService.cartonLines(
        [zeile('z1', glaeser: 13)],
        [karton('k500', 5)],
      );

      expect(
        kartons.single.cartons,
        2,
        reason: 'der angebrochene Karton zählt, es wird nicht abgeschnitten',
      );
    });

    test('24 Gläser à 500 g sind genau zwei Kartons, ohne Aufrunden', () {
      final kartons = OrderService.cartonLines(
        [zeile('z1', glaeser: 24)],
        [karton('k500', 5)],
      );

      expect(kartons.single.cartons, 2);
    });

    test('Zwei Sorten in 500 g werden zusammengezählt, nicht je Zeile', () {
      // Getrennt gerechnet wären das zwei Kartons für 6 + 6 Gläser.
      final kartons = OrderService.cartonLines(
        [
          zeile('z1', glaeser: 6),
          zeile('z2', sorte: HoneyVarieties.rape, glaeser: 6),
        ],
        [karton('k500', 5)],
      );

      expect(kartons, hasLength(1));
      expect(kartons.single.jars, 12);
      expect(kartons.single.cartons, 1);
    });

    test('Zwei Glasgrößen ergeben zwei Zeilen, nach Größe aufsteigend', () {
      final kartons = OrderService.cartonLines(
        [
          zeile('z1', groesse: 1000, glaeser: 6),
          zeile('z2', groesse: 500, glaeser: 12),
        ],
        [karton('k1000', 3, groesse: 1000), karton('k500', 5)],
      );

      expect(kartons, hasLength(2));
      expect(kartons[0].jarSizeG, 500);
      expect(kartons[0].cartons, 1);
      expect(kartons[1].jarSizeG, 1000);
      expect(kartons[1].cartons, 1);
    });
  });

  group('Wo nichts erfunden wird', () {
    test('Kein Karton-Posten für die Größe – keine Zeile', () {
      final kartons = OrderService.cartonLines(
        [zeile('z1')],
        [karton('k1000', 5, groesse: 1000)],
      );

      expect(kartons, isEmpty);
    });

    test('Kein Posten im Lager überhaupt – keine Zeile', () {
      expect(OrderService.cartonLines([zeile('z1')], []), isEmpty);
    });

    test('Größe ohne Zahl je Karton in CartonSizes – keine Zeile', () {
      // 300 g ist eine gültige Glasgröße, aber keine Kartonzahl steht dafür.
      CartonSizes.apply('500:12');

      final kartons = OrderService.cartonLines(
        [zeile('z1', groesse: 300)],
        [karton('k300', 5, groesse: 300)],
      );

      expect(
        kartons,
        isEmpty,
        reason: 'wieviele Gläser in einen Karton gehen, wird nicht geraten',
      );
    });

    test('Karton-Posten mit anderer Glasgröße zählt nicht', () {
      // Posten für 250 g, bestellt werden 500-g-Gläser.
      final kartons = OrderService.cartonLines(
        [zeile('z1')],
        [karton('k250', 5, groesse: 250)],
      );

      expect(kartons, isEmpty);
    });

    test('Ein Honig-Posten mit derselben Glasgröße ist kein Karton', () {
      // Der Honigposten steht zuerst im Lager – gewählt werden muss trotzdem
      // der Karton, und nur der.
      final kartons = OrderService.cartonLines(
        [zeile('z1')],
        [honigglas('h500', 40), karton('k500', 5)],
      );

      expect(kartons.single.balance.item.id, 'k500');
    });

    test('Zeilen ohne Gläser zählen nicht mit', () {
      final kartons = OrderService.cartonLines(
        [
          zeile('z1', glaeser: 0),
          zeile('z2', sorte: HoneyVarieties.rape, glaeser: 12),
        ],
        [karton('k500', 5)],
      );

      expect(kartons, hasLength(1));
      expect(kartons.single.jars, 12);
      expect(kartons.single.cartons, 1);
    });

    test('Lauter Zeilen ohne Gläser – keine Kartonzeile', () {
      final kartons = OrderService.cartonLines(
        [zeile('z1', glaeser: 0)],
        [karton('k500', 5)],
      );

      expect(kartons, isEmpty);
    });
  });

  group('Was die Zeile sagt', () {
    test('Ein Karton ist Einzahl, zwei sind Mehrzahl', () {
      final eins = OrderService.cartonLines(
        [zeile('z1', glaeser: 12)],
        [karton('k500', 5)],
      ).single;
      final zwei = OrderService.cartonLines(
        [zeile('z1', glaeser: 13)],
        [karton('k500', 5)],
      ).single;

      expect(eins.label, '500 g · 1 Karton für 12 Gläser');
      expect(zwei.label, '500 g · 2 Kartons für 13 Gläser');
    });

    test(
      'Reicht der Bestand nicht, geht er ins Minus – und das steht vorher da',
      () {
        // 1 Karton im Lager, 13 Gläser brauchen 2.
        final zeile1 = OrderService.cartonLines(
          [zeile('z1', glaeser: 13)],
          [karton('k500', 1)],
        ).single;

        expect(zeile1.afterwards, -1);
        expect(zeile1.goesNegative, isTrue);
        expect(zeile1.warning, 'im Lager liegen 1 – der Bestand geht auf −1');
      },
    );

    test('Reicht der Bestand, geht er nicht ins Minus', () {
      final zeile1 = OrderService.cartonLines(
        [zeile('z1', glaeser: 12)],
        [karton('k500', 5)],
      ).single;

      expect(zeile1.afterwards, 4);
      expect(zeile1.goesNegative, isFalse);
    });
  });

  group('Gläser und Kartons zusammen', () {
    test('Nur Gläser', () {
      expect(const OrderStockAmount(jars: 12).label, '12 Gläser');
    });

    test('Ein Glas ist Einzahl', () {
      expect(const OrderStockAmount(jars: 1).label, '1 Glas');
    });

    test('Nur Kartons', () {
      expect(const OrderStockAmount(cartons: 1).label, '1 Karton');
      expect(const OrderStockAmount(cartons: 2).label, '2 Kartons');
    });

    test('Beides nebeneinander, nicht addiert', () {
      expect(
        const OrderStockAmount(jars: 12, cartons: 1).label,
        '12 Gläser und 1 Karton',
      );
    });

    test('Nichts gebucht ist leer und hat kein Etikett', () {
      const leer = OrderStockAmount();

      expect(leer.isEmpty, isTrue);
      expect(leer.label, '');
      expect(const OrderStockAmount(jars: 0, cartons: 0).isEmpty, isTrue);
    });

    test('Ein Glas allein ist nicht leer', () {
      expect(const OrderStockAmount(jars: 1).isEmpty, isFalse);
    });
  });
}
