import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/order_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Ohne Rechnung erledigt" – und die Gläser gehen aus dem Lager.
///
/// Sein Satz: „Es gibt auch Bestellungen, für die ich keine Rechnung
/// erzeugen muss." Den Haken gab es schon; was fehlte, war die Buchung. Der
/// Direktverkauf an der Tür war der einzige Weg, bei dem die Ware weggeht
/// und das Lager es nicht erfährt – und seit die Liste „frei zum Verkauf"
/// rechnet ([JarAvailability]), ist das nicht nur eine Lücke im Bestand,
/// sondern eine falsche Auskunft: Die verkauften Gläser stünden hinterher
/// wieder als verkäuflich da.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final dienst = OrderService(datenbank);

  OrderItemModel zeile(String id,
          {String sorte = HoneyVarieties.summer,
          int groesse = 500,
          int glaeser = 12}) =>
      OrderItemModel(
        id: id,
        orderId: 'b1',
        variety: sorte,
        jarSizeG: groesse,
        jars: glaeser,
        sortOrder: 0,
        createdAt: DateTime(2026, 11, 20),
      );

  /// Ein Lagerposten mit Bestand – über eine Bewegung, wie im Lager alles.
  Future<void> posten(String id, String name,
      {required String sorte,
      required int groesse,
      required double bestand}) async {
    await datenbank.insertStockItem(StockItemModel(
      id: id,
      name: name,
      category: StockCategories.honey,
      unit: 'Stk',
      variety: sorte,
      jarSizeG: groesse,
      createdAt: DateTime(2026, 3, 1),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'zugang-$id',
      itemId: id,
      date: DateTime(2026, 10, 1),
      quantity: bestand,
      reason: StockReasons.purchase,
      createdAt: DateTime(2026, 10, 1),
    ));
  }

  Future<OrderModel> merkzettel(String id, List<OrderItemModel> zeilen) async {
    final zettel = OrderModel(
      id: id,
      customerId: 'kunde-1',
      createdAt: DateTime(2026, 11, 20, 9),
    );
    await datenbank.insertOrder(zettel);
    await datenbank.replaceOrderItems(
        id, [for (final z in zeilen) z.copyWith(orderId: id)]);
    return zettel;
  }

  Future<void> frisch() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 20));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    await datenbank.insertCustomer(CustomerModel(
      id: 'kunde-1',
      name: 'Hofladen Meyer',
      street: 'Straße 2',
      zipcode: '54321',
      city: 'Stadt',
      createdAt: DateTime(2026, 1, 1),
    ));
  }

  /// Der Bestand eines Postens, so wie das Lager ihn ausrechnet.
  Future<double> bestand(String itemId) async {
    final alle = await StockService(datenbank).loadBalances();
    return alle.firstWhere((b) => b.item.id == itemId).quantity;
  }

  // ── Was vorgelegt wird ──────────────────────────────────────────

  group('Welche Zeilen aus dem Lager gehen', () {
    StockBalance lager(String id, double menge,
            {String sorte = HoneyVarieties.summer, int groesse = 500}) =>
        StockBalance(
          item: StockItemModel(
            id: id,
            name: 'Posten $id',
            category: StockCategories.honey,
            unit: 'Stk',
            variety: sorte,
            jarSizeG: groesse,
            createdAt: DateTime(2026, 3, 1),
          ),
          quantity: menge,
        );

    test('Die Paarung ist die aus der Lagerauskunft', () {
      final deckung = OrderService.coverage([zeile('z1')], [lager('l1', 24)]);
      final zeilen = OrderService.saleLines(deckung);

      expect(zeilen.single.balance.item.id, 'l1');
      expect(zeilen.single.jars, 12);
      expect(zeilen.single.afterwards, 12);
      expect(zeilen.single.goesNegative, isFalse);
    });

    test('Eine Zeile ohne Lagerposten bucht nichts – geraten wird nicht', () {
      // Die Mutation, die das fangen soll: irgendeinen Posten nehmen. Dann
      // ginge das Lindenglas vom Sommerblütenstapel ab.
      final deckung = OrderService.coverage(
          [zeile('z1', sorte: HoneyVarieties.lime, groesse: 250)],
          [lager('l1', 24)]);
      expect(OrderService.saleLines(deckung), isEmpty);
    });

    test('Eine Zeile über null Gläser bucht nichts', () {
      final deckung =
          OrderService.coverage([zeile('z1', glaeser: 0)], [lager('l1', 24)]);
      expect(OrderService.saleLines(deckung), isEmpty);
    });

    test('Mehr als da ist wird gebucht – aber es steht vorher da', () {
      // Die Gläser sind weg; ein Minus ist die Wahrheit über eine Buchung,
      // die anderswo fehlt. Abweisen hieße, den Bestand zu beschönigen.
      final deckung = OrderService.coverage([zeile('z1')], [lager('l1', 4)]);
      final sale = OrderService.saleLines(deckung).single;

      expect(sale.goesNegative, isTrue);
      expect(sale.afterwards, -8);
      expect(sale.warning, contains('liegen 4'));
      expect(sale.warning, contains('−8'),
          reason: 'ein Minuszeichen zum Lesen, kein Bindestrich');
    });
  });

  // ── Am echten Lager ─────────────────────────────────────────────

  group('Abhaken und buchen', () {
    test('Die Gläser gehen aus dem Lager, und der Zettel ist vom Tisch',
        () async {
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      final zettel = await merkzettel('b1', [zeile('z1')]);

      final deckung = OrderService.coverage(
          await datenbank.getOrderItems('b1'),
          await StockService(datenbank).loadBalances());
      final neu = await dienst.settleWithoutInvoice(zettel,
          lines: OrderService.saleLines(deckung));

      expect(neu.isDone, isTrue);
      expect(await bestand('lager-1'), 12);

      // Die Buchung trägt ihren Merkzettel – sonst käme sie nicht zurück.
      final gebucht = await datenbank.getStockMovementsForOrder('b1');
      expect(gebucht.single.quantity, -12);
      expect(gebucht.single.reason, StockReasons.sale);
      expect(gebucht.single.isLinked, isTrue);
    });

    test('„Nur abhaken" bucht nichts', () async {
      // Für den Fall, dass er die Gläser längst von Hand ausgebucht hat.
      // Die Mutation, die das fangen soll: trotzdem buchen – dann steht der
      // Verkauf zweimal im Lager.
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      final zettel = await merkzettel('b1', [zeile('z1')]);

      final neu = await dienst.settleWithoutInvoice(zettel);

      expect(neu.isDone, isTrue);
      expect(await bestand('lager-1'), 24);
      expect(await datenbank.getStockMovementsForOrder('b1'), isEmpty);
    });

    test('Zweimal abhaken bucht nicht doppelt', () async {
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      final zettel = await merkzettel('b1', [zeile('z1')]);

      Future<List<OrderSaleLine>> zeilen() async => OrderService.saleLines(
          OrderService.coverage(await datenbank.getOrderItems('b1'),
              await StockService(datenbank).loadBalances()));

      await dienst.settleWithoutInvoice(zettel, lines: await zeilen());
      // Der Bestand steht jetzt auf 12; die zweite Vorlage rechnet damit,
      // aber gebucht werden darf weiter nur ein Abgang von 12.
      await dienst.settleWithoutInvoice(zettel, lines: await zeilen());

      expect(await datenbank.getStockMovementsForOrder('b1'), hasLength(1));
      expect(await bestand('lager-1'), 12);
    });

    test('Zwei Zeilen gehen von zwei Posten ab', () async {
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      await posten('lager-2', 'Raps 250 g',
          sorte: HoneyVarieties.rape, groesse: 250, bestand: 10);
      final zettel = await merkzettel('b1', [
        zeile('z1'),
        zeile('z2', sorte: HoneyVarieties.rape, groesse: 250, glaeser: 6),
      ]);

      final deckung = OrderService.coverage(
          await datenbank.getOrderItems('b1'),
          await StockService(datenbank).loadBalances());
      await dienst.settleWithoutInvoice(zettel,
          lines: OrderService.saleLines(deckung));

      expect(await bestand('lager-1'), 12);
      expect(await bestand('lager-2'), 4);
    });
  });

  group('Wieder offen', () {
    test('Die Gläser kommen zurück, und der Zettel ist wieder offen',
        () async {
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      final zettel = await merkzettel('b1', [zeile('z1')]);

      final deckung = OrderService.coverage(
          await datenbank.getOrderItems('b1'),
          await StockService(datenbank).loadBalances());
      final abgehakt = await dienst.settleWithoutInvoice(zettel,
          lines: OrderService.saleLines(deckung));

      final zurueck = await dienst.reopenWithoutInvoice(abgehakt);

      expect(zurueck.jars, 12, reason: 'der Satz nennt die Zahl der Gläser');
      expect(zurueck.cartons, 0, reason: 'es war kein Karton gebucht');
      expect(await bestand('lager-1'), 24);
      final wieder = await datenbank.getOrder('b1');
      expect(wieder!.isDone, isFalse);
    });

    test('Fremde Buchungen bleiben stehen', () async {
      // Die Mutation, die das fangen soll: alles löschen, was wie ein
      // Verkauf aussieht. Dann nähme ein Zurücknehmen die Gläser einer
      // anderen Bestellung mit – und die stünden plötzlich wieder im Lager.
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      final eins = await merkzettel('b1', [zeile('z1')]);
      final zwei = await merkzettel('b2', [zeile('z2', glaeser: 6)]);

      Future<List<OrderSaleLine>> zeilenVon(String id) async =>
          OrderService.saleLines(OrderService.coverage(
              await datenbank.getOrderItems(id),
              await StockService(datenbank).loadBalances()));

      await dienst.settleWithoutInvoice(eins, lines: await zeilenVon('b1'));
      await dienst.settleWithoutInvoice(zwei, lines: await zeilenVon('b2'));
      expect(await bestand('lager-1'), 6);

      await dienst.reopenWithoutInvoice(eins);

      expect(await bestand('lager-1'), 18, reason: '12 zurück, 6 bleiben weg');
      expect(await datenbank.getStockMovementsForOrder('b2'), hasLength(1));
    });

    test('War nichts gebucht, kommt nichts zurück', () async {
      await frisch();
      await posten('lager-1', 'Sommerblüte 500 g',
          sorte: HoneyVarieties.summer, groesse: 500, bestand: 24);
      final zettel = await merkzettel('b1', [zeile('z1')]);

      final abgehakt = await dienst.settleWithoutInvoice(zettel);
      expect((await dienst.reopenWithoutInvoice(abgehakt)).isEmpty, isTrue);
      expect(await bestand('lager-1'), 24);
    });
  });
}
