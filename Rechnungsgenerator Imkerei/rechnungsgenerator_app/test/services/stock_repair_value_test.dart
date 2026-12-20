import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/stock_service.dart';

/// Der Lagerwert, seit das Kaputte nicht mehr mitzählt.
///
/// Die Regel in einem Satz: Gerechnet wird über das, was **einsatzbereit**
/// ist — wie der Mindestbestand und die Packliste. Was kaputt daliegt,
/// steht ungekürzt daneben und wird nicht abgeschrieben; eine geschätzte
/// Abschreibung wäre eine erfundene Zahl.
void main() {
  StockItemModel posten({
    String id = 'beute',
    String name = 'Zander-Beute',
    String unit = 'Stk',
    double? pricePerUnit,
  }) =>
      StockItemModel(
        id: id,
        name: name,
        category: StockCategories.other,
        unit: unit,
        pricePerUnit: pricePerUnit,
        createdAt: DateTime(2026, 3, 1),
      );

  RepairModel schaden({
    String id = 'r1',
    String itemId = 'beute',
    double quantity = 3,
    DateTime? fixedAt,
  }) =>
      RepairModel(
        id: id,
        itemId: itemId,
        quantity: quantity,
        problem: 'Loch in der Beute',
        reportedAt: DateTime(2026, 5, 1),
        fixedAt: fixedAt,
        createdAt: DateTime(2026, 5, 1),
      );

  group('Der Wert eines Postens', () {
    test('ohne Schaden ist er der ganze Bestand', () {
      final stand = StockService.buildBalances(
        items: [posten(pricePerUnit: 30)],
        balances: const {'beute': 10},
      ).single;

      expect(stand.value, 300);
      expect(stand.repairValue, 0);
    });

    test('ein offener Schaden zieht vom Wert ab', () {
      final stand = StockService.buildBalances(
        items: [posten(pricePerUnit: 30)],
        balances: const {'beute': 10},
        repairs: [schaden(quantity: 3)],
      ).single;

      expect(stand.usable, 7);
      expect(stand.value, 210,
          reason: 'drei Beuten mit Loch kann man nicht aufstellen');
    });

    test('das Kaputte steht ungekürzt daneben', () {
      final stand = StockService.buildBalances(
        items: [posten(pricePerUnit: 30)],
        balances: const {'beute': 10},
        repairs: [schaden(quantity: 3)],
      ).single;

      expect(stand.repairValue, 90,
          reason: 'zum vollen Preis – was es nach dem Flicken wert ist, '
              'weiß niemand');
      expect(stand.value! + stand.repairValue!, 300,
          reason: 'zusammen bleibt es der ganze Bestand: nur umgeräumt, '
              'nichts abgeschrieben');
    });

    test('ein geflickter Schaden zählt wieder voll', () {
      final stand = StockService.buildBalances(
        items: [posten(pricePerUnit: 30)],
        balances: const {'beute': 10},
        repairs: [schaden(quantity: 3, fixedAt: DateTime(2026, 5, 10))],
      ).single;

      expect(stand.value, 300);
      expect(stand.repairValue, 0);
    });

    test('ohne Preis gibt es keine Zahl – auch nicht fürs Kaputte', () {
      final stand = StockService.buildBalances(
        items: [posten()],
        balances: const {'beute': 10},
        repairs: [schaden(quantity: 3)],
      ).single;

      expect(stand.value, isNull);
      expect(stand.repairValue, isNull,
          reason: 'geraten wird kein Preis');
    });
  });

  group('Die Summen über das Lager', () {
    test('der Lagerwert zählt nur das Einsatzbereite', () {
      final alle = StockService.buildBalances(
        items: [
          posten(pricePerUnit: 30),
          posten(id: 'glas', name: '500-g-Gläser', pricePerUnit: 0.4),
        ],
        balances: const {'beute': 10, 'glas': 200},
        repairs: [schaden(quantity: 3)],
      );

      expect(StockService.totalValue(alle), 210 + 80);
      expect(StockService.repairValue(alle), 90);
    });

    test('Posten ohne Preis gehen in keine der beiden Summen ein', () {
      final alle = StockService.buildBalances(
        items: [posten(), posten(id: 'glas', name: 'Gläser')],
        balances: const {'beute': 10, 'glas': 200},
        repairs: [schaden(quantity: 3)],
      );

      expect(StockService.totalValue(alle), 0);
      expect(StockService.repairValue(alle), 0);
    });

    test('ohne Schäden ist die Reparatursumme 0', () {
      final alle = StockService.buildBalances(
        items: [posten(pricePerUnit: 30)],
        balances: const {'beute': 10},
      );

      expect(StockService.repairValue(alle), 0);
    });
  });
}
