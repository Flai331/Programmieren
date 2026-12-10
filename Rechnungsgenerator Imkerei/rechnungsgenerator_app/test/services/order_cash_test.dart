import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/order_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Wartet auf Barzahlung" – die Ware ist raus und ausgebucht, das Geld fehlt.
///
/// Der Fall zwischen „fehlt die Rechnung" und „erledigt": Die Gläser und
/// Kartons gehen beim Abmachen aus dem Lager, der Merkzettel bleibt offen,
/// bis das Geld da ist. Geprüft wird am Lager, an der Datenbank und an den
/// Regeln, die das Warten lesen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() => OrderInvoiceDeadline.useDefaults());

  final datenbank = DatabaseService();
  final dienst = OrderService(datenbank);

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

  /// Ein Glas-Posten mit Bestand – über eine Bewegung, wie im Lager alles.
  Future<void> posten(
    String id, {
    required String sorte,
    required int groesse,
    required double bestand,
  }) async {
    await datenbank.insertStockItem(
      StockItemModel(
        id: id,
        name: 'Posten $id',
        category: StockCategories.honey,
        unit: 'Stk',
        variety: sorte,
        jarSizeG: groesse,
        createdAt: DateTime(2026, 3, 1),
      ),
    );
    await datenbank.insertStockMovement(
      StockMovementModel(
        id: 'zugang-$id',
        itemId: id,
        date: DateTime(2026, 10, 1),
        quantity: bestand,
        reason: StockReasons.purchase,
        createdAt: DateTime(2026, 10, 1),
      ),
    );
  }

  /// Ein Karton-Posten für eine Glasgröße, mit Bestand.
  Future<void> karton(
    String id, {
    required int groesse,
    required double bestand,
  }) async {
    await datenbank.insertStockItem(
      StockItemModel(
        id: id,
        name: 'Karton $groesse g',
        category: StockCategories.cartons,
        unit: 'Stk',
        jarSizeG: groesse,
        createdAt: DateTime(2026, 3, 1),
      ),
    );
    await datenbank.insertStockMovement(
      StockMovementModel(
        id: 'zugang-$id',
        itemId: id,
        date: DateTime(2026, 10, 1),
        quantity: bestand,
        reason: StockReasons.purchase,
        createdAt: DateTime(2026, 10, 1),
      ),
    );
  }

  Future<OrderModel> merkzettel(String id, List<OrderItemModel> zeilen) async {
    final zettel = OrderModel(
      id: id,
      customerId: 'kunde-1',
      createdAt: DateTime(2026, 11, 20, 9),
    );
    await datenbank.insertOrder(zettel);
    await datenbank.replaceOrderItems(id, [
      for (final z in zeilen) z.copyWith(orderId: id),
    ]);
    return zettel;
  }

  Future<Database> frisch() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 30),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    await datenbank.insertCustomer(
      CustomerModel(
        id: 'kunde-1',
        name: 'Hofladen Meyer',
        street: 'Straße 2',
        zipcode: '54321',
        city: 'Stadt',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    return db;
  }

  /// Der Bestand eines Postens, so wie das Lager ihn ausrechnet.
  Future<double> bestand(String itemId) async {
    final alle = await StockService(datenbank).loadBalances();
    return alle.firstWhere((b) => b.item.id == itemId).quantity;
  }

  /// Gläser- und Kartonzeilen der Bestellung, gegen das Lager gehalten –
  /// so, wie der Bildschirm sie vor dem Abmachen vorlegt.
  Future<({List<OrderSaleLine> glaeser, List<OrderCartonLine> kartons})>
  vorlage(String id) async {
    final zeilen = await datenbank.getOrderItems(id);
    final lager = await StockService(datenbank).loadBalances();
    return (
      glaeser: OrderService.saleLines(OrderService.coverage(zeilen, lager)),
      kartons: OrderService.cartonLines(zeilen, lager),
    );
  }

  Future<OrderModel> lesen(String id) async => (await datenbank.getOrder(id))!;

  // ── Die Buchung ─────────────────────────────────────────────────

  group('Barzahlung buchen', () {
    test('Die Gläser gehen aus dem Lager, und der Zettel wartet', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final v = await vorlage('b1');

      final neu = await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        date: DateTime(2026, 12, 1),
      );

      expect(await bestand('lager-1'), 12);
      expect(neu.cashPendingAt, DateTime(2026, 12, 1));
      expect(neu.doneAt, isNull);
      expect(neu.isCashPending, isTrue);
    });

    test('Die Kartons gehen mit – aufgerundet, als eigene Buchung', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      await karton('karton-500', groesse: 500, bestand: 5);
      final zettel = await merkzettel('b1', [zeile('z1', glaeser: 13)]);
      final v = await vorlage('b1');

      await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        cartons: v.kartons,
        date: DateTime(2026, 12, 1),
      );

      expect(await bestand('lager-1'), 11, reason: '24 − 13 Gläser');
      expect(
        await bestand('karton-500'),
        3,
        reason: '5 − 2 Kartons, denn 13 Gläser brauchen zwei',
      );
    });

    test('Die Bestellung ist damit nicht erledigt, sondern wartet', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final v = await vorlage('b1');

      final neu = await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        date: DateTime(2026, 12, 1),
      );

      expect(OrderService.isSettled(neu, []), isFalse);
      expect(OrderService.waitsForCash(neu, []), isTrue);
    });

    test(
      'Kommt eine Rechnung dazwischen, wartet der Zettel nicht mehr',
      () async {
        // Dann sagt die Rechnung, was bezahlt ist, und nicht mehr der
        // Merkzettel. Stünde weiter „wartet auf Bargeld" daran, würde zu
        // etwas gedrängt, das anderswo geführt wird.
        await frisch();
        await posten(
          'lager-1',
          sorte: HoneyVarieties.summer,
          groesse: 500,
          bestand: 24,
        );
        final zettel = await merkzettel('b1', [zeile('z1')]);
        final v = await vorlage('b1');
        final neu = await dienst.markCashPending(
          zettel,
          lines: v.glaeser,
          date: DateTime(2026, 12, 1),
        );

        final rechnung = InvoiceModel(
          id: 'r1',
          invoiceNumber: 'RE-2026-1',
          companyId: 'firma-1',
          customerId: 'kunde-1',
          date: DateTime(2026, 12, 2),
          paymentTerms: 14,
          taxRate: 7,
          subtotal: 100,
          vat: 7,
          total: 107,
          documentType: 'invoice',
          sourceId: 'b1',
          createdAt: DateTime(2026, 12, 2),
        );

        expect(OrderService.waitsForCash(neu, [rechnung]), isFalse);
        // Das Datum bleibt trotzdem stehen: Es sagt, seit wann gewartet
        // wurde, und das ist keine Behauptung über das Bezahlen.
        expect(neu.cashPendingAt, isNotNull);
      },
    );

    test('Wartet auf Bargeld, fehlt aber keine Rechnung', () async {
      // Die Ware ist raus und ausgebucht. Fragte man nach der Rechnung, hieße
      // das zweimal drängen – dabei ist nur das Geld offen.
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final geliefert = await dienst.setDelivered(zettel, true);
      final v = await vorlage('b1');

      final neu = await dienst.markCashPending(
        geliefert,
        lines: v.glaeser,
        date: DateTime(2026, 12, 1),
      );

      expect(OrderService.needsInvoice(neu, []), isFalse);
      // Zum Vergleich: ohne Barzahlung wäre sie offen.
      expect(OrderService.needsInvoice(geliefert, []), isTrue);
    });

    test('Zweimal buchen verdoppelt den Abgang nicht', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      await karton('karton-500', groesse: 500, bestand: 5);
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final ersterStand = await dienst.markCashPending(
        zettel,
        lines: (await vorlage('b1')).glaeser,
        cartons: (await vorlage('b1')).kartons,
        date: DateTime(2026, 12, 1),
      );

      // Der Bestand steht jetzt auf 12; die zweite Vorlage rechnet damit,
      // aber gebucht wird genau ein Abgang je Posten.
      final zweite = await vorlage('b1');
      await dienst.markCashPending(
        ersterStand,
        lines: zweite.glaeser,
        cartons: zweite.kartons,
        date: DateTime(2026, 12, 1),
      );

      expect(await bestand('lager-1'), 12);
      expect(await bestand('karton-500'), 4);
      expect(
        await datenbank.getStockMovementsForOrder('b1'),
        hasLength(2),
        reason: 'je ein Abgang für Gläser und für Kartons, nicht mehr',
      );
    });

    test('Zweimal buchen schiebt das Datum nicht nach vorn', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final v = await vorlage('b1');

      final erster = await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        date: DateTime(2026, 12, 1),
      );
      await dienst.markCashPending(
        erster,
        lines: v.glaeser,
        date: DateTime(2026, 12, 5),
      );

      expect(
        (await lesen('b1')).cashPendingAt,
        DateTime(2026, 12, 1),
        reason: 'gewartet wird seit der ersten Abmachung',
      );
    });

    test(
      'Ohne Zeilen und Kartons bucht nichts, setzt aber das Warten',
      () async {
        await frisch();
        await posten(
          'lager-1',
          sorte: HoneyVarieties.summer,
          groesse: 500,
          bestand: 24,
        );
        final zettel = await merkzettel('b1', [zeile('z1')]);

        final neu = await dienst.markCashPending(
          zettel,
          date: DateTime(2026, 12, 1),
        );

        expect(await datenbank.getStockMovementsForOrder('b1'), isEmpty);
        expect(await bestand('lager-1'), 24);
        expect(neu.isCashPending, isTrue);
      },
    );

    test(
      'Vom Barweg auf „ohne Rechnung erledigt" bucht nicht obendrauf',
      () async {
        await frisch();
        await posten(
          'lager-1',
          sorte: HoneyVarieties.summer,
          groesse: 500,
          bestand: 24,
        );
        await karton('karton-500', groesse: 500, bestand: 5);
        final zettel = await merkzettel('b1', [zeile('z1')]);
        final v = await vorlage('b1');

        final wartend = await dienst.markCashPending(
          zettel,
          lines: v.glaeser,
          cartons: v.kartons,
          date: DateTime(2026, 12, 1),
        );
        await dienst.settleWithoutInvoice(
          wartend,
          lines: v.glaeser,
          cartons: v.kartons,
          date: DateTime(2026, 12, 2),
        );

        expect(
          await bestand('lager-1'),
          12,
          reason: 'derselbe Stand wie nach einem einzigen Ausbuchen',
        );
        expect(await bestand('karton-500'), 4);
        expect(await datenbank.getStockMovementsForOrder('b1'), hasLength(2));
      },
    );
  });

  // ── Bezahlt und zurück ──────────────────────────────────────────

  group('Wenn das Geld kommt oder die Ware zurückgeht', () {
    test(
      '„Bar bezahlt" erledigt den Zettel, das Warten bleibt im Datum',
      () async {
        await frisch();
        await posten(
          'lager-1',
          sorte: HoneyVarieties.summer,
          groesse: 500,
          bestand: 24,
        );
        final zettel = await merkzettel('b1', [zeile('z1')]);
        final v = await vorlage('b1');
        final wartend = await dienst.markCashPending(
          zettel,
          lines: v.glaeser,
          date: DateTime(2026, 12, 1),
        );

        final bezahlt = await dienst.setDone(wartend, true);

        expect(OrderService.isSettled(bezahlt, []), isTrue);
        expect(
          await datenbank.getStockMovementsForOrder('b1'),
          hasLength(1),
          reason: 'die Buchungen bleiben stehen',
        );
        expect(
          bezahlt.cashPendingAt,
          DateTime(2026, 12, 1),
          reason: 'es steht da, seit wann das Geld ausstand',
        );
        expect(
          bezahlt.isCashPending,
          isFalse,
          reason: 'bezahlt wartet nichts mehr',
        );
      },
    );

    test('Wieder offen nimmt Gläser und Kartons getrennt zurück', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      await karton('karton-500', groesse: 500, bestand: 5);
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final v = await vorlage('b1');
      await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        cartons: v.kartons,
        date: DateTime(2026, 12, 1),
      );

      final zurueck = await dienst.reopenWithoutInvoice((await lesen('b1')));

      expect(zurueck.jars, 12);
      expect(zurueck.cartons, 1);
      expect(zurueck.label, '12 Gläser und 1 Karton');
      expect(await bestand('lager-1'), 24);
      expect(await bestand('karton-500'), 5);
    });

    test('Wieder offen löscht das Warten und das Erledigt-Datum', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final v = await vorlage('b1');
      await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        date: DateTime(2026, 12, 1),
      );

      await dienst.reopenWithoutInvoice((await lesen('b1')));

      final wieder = await lesen('b1');
      expect(wieder.cashPendingAt, isNull);
      expect(wieder.doneAt, isNull);
      expect(wieder.isCashPending, isFalse);
    });

    test('Wieder offen nach „bar bezahlt" nimmt den Haken mit', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final zettel = await merkzettel('b1', [zeile('z1')]);
      final v = await vorlage('b1');
      final wartend = await dienst.markCashPending(
        zettel,
        lines: v.glaeser,
        date: DateTime(2026, 12, 1),
      );
      await dienst.setDone(wartend, true);

      await dienst.reopenWithoutInvoice((await lesen('b1')));

      final wieder = await lesen('b1');
      expect(wieder.doneAt, isNull);
      expect(wieder.cashPendingAt, isNull);
      expect(await bestand('lager-1'), 24);
    });

    test('Wieder offen räumt fremde Buchungen nicht mit auf', () async {
      await frisch();
      await posten(
        'lager-1',
        sorte: HoneyVarieties.summer,
        groesse: 500,
        bestand: 24,
      );
      final eins = await merkzettel('b1', [zeile('z1')]);
      final zwei = await merkzettel('b2', [zeile('z2', glaeser: 6)]);
      final v1 = await vorlage('b1');
      final v2 = await vorlage('b2');
      await dienst.markCashPending(
        eins,
        lines: v1.glaeser,
        date: DateTime(2026, 12, 1),
      );
      await dienst.markCashPending(
        zwei,
        lines: v2.glaeser,
        date: DateTime(2026, 12, 1),
      );
      expect(await bestand('lager-1'), 6);

      await dienst.reopenWithoutInvoice((await lesen('b1')));

      expect(await bestand('lager-1'), 18, reason: '12 zurück, 6 bleiben weg');
      expect(await datenbank.getStockMovementsForOrder('b2'), hasLength(1));
    });
  });

  // ── Wie lange gewartet wird ─────────────────────────────────────

  group('Wie lange auf das Geld gewartet wird', () {
    OrderModel mit(DateTime? seit) => OrderModel(
      id: 'b1',
      customerId: 'kunde-1',
      cashPendingAt: seit,
      createdAt: DateTime(2026, 11, 20),
    );

    test('Ohne Warten gibt es keine Zahl', () {
      expect(
        OrderService.cashWaitDays(mit(null), DateTime(2026, 12, 1)),
        isNull,
      );
    });

    test('Am selben Tag ist es null Tage', () {
      expect(
        OrderService.cashWaitDays(
          mit(DateTime(2026, 12, 1, 9)),
          DateTime(2026, 12, 1, 20),
        ),
        0,
      );
    });

    test('Am Tag darauf ist es ein Tag', () {
      expect(
        OrderService.cashWaitDays(
          mit(DateTime(2026, 12, 1, 23)),
          DateTime(2026, 12, 2, 1),
        ),
        1,
        reason: 'in ganzen Tagen, nicht nach Stunden',
      );
    });

    test('Nach sechs Tagen sind es sechs', () {
      expect(
        OrderService.cashWaitDays(
          mit(DateTime(2026, 12, 1)),
          DateTime(2026, 12, 7),
        ),
        6,
      );
    });

    test('Der Satz dazu', () {
      expect(OrderService.cashWaitLabel(0), 'Bargeld fehlt – seit heute');
      expect(OrderService.cashWaitLabel(1), 'Bargeld fehlt seit einem Tag');
      expect(OrderService.cashWaitLabel(6), 'Bargeld fehlt seit 6 Tagen');
    });

    test('Drängt ab derselben Frist wie die Rechnung', () {
      final frist = OrderInvoiceDeadline.days;

      expect(OrderService.cashOverdue(frist - 1), isFalse);
      expect(OrderService.cashOverdue(frist), isTrue);
    });
  });

  // ── Schema und Migration ────────────────────────────────────────

  group('Die Spalte in der Datenbank', () {
    test('Frisch angelegt hat orders die Spalte cash_pending_at', () async {
      final db = await frisch();

      final info = await db.rawQuery("PRAGMA table_info('orders')");
      final namen = [for (final s in info) s['name'] as String];

      expect(namen, contains('cash_pending_at'));
    });

    test('Eine Bestellung vor v30 bekommt die Spalte leer dazu', () async {
      // Vorversion ist v29. Die Migration v29 → v30 ergänzt nur die Spalte;
      // die Bestellung bleibt wie sie war.
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 29),
      );
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await db.execute('''
        CREATE TABLE orders (
          id TEXT PRIMARY KEY,
          customer_id TEXT NOT NULL,
          wanted_by TEXT,
          planned_date TEXT,
          done_at TEXT,
          delivered_at TEXT,
          note TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      ''');

      // Datensatz im alten Format: nur die Spalten, die v29 hatte. Gegen die
      // Tabelle gefiltert, damit der Test nicht bei jeder neuen Spalte bricht.
      final alt = OrderModel(
        id: 'alt',
        customerId: 'kunde-1',
        deliveredAt: DateTime(2026, 11, 25),
        note: 'vor der Migration',
        createdAt: DateTime(2026, 11, 20),
      ).toMap();
      final v29Spalten = {
        for (final s in await db.rawQuery("PRAGMA table_info('orders')"))
          s['name'] as String,
      };
      alt.removeWhere((spalte, _) => !v29Spalten.contains(spalte));
      await db.insert('orders', alt);

      await DatabaseService().upgradeForTests(db, 29);

      final info = await db.rawQuery("PRAGMA table_info('orders')");
      expect([for (final s in info) s['name']], contains('cash_pending_at'));

      final reihen = await db.query('orders');
      expect(reihen, hasLength(1));
      final gelesen = OrderModel.fromMap(reihen.single);
      expect(gelesen.note, 'vor der Migration');
      expect(gelesen.deliveredAt, DateTime(2026, 11, 25));
      expect(gelesen.cashPendingAt, isNull);
    });

    test('Die Migration ist mehrfach ausführbar', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 29),
      );
      addTearDown(db.close);
      await db.execute(
        'CREATE TABLE orders (id TEXT PRIMARY KEY, customer_id TEXT NOT NULL)',
      );

      for (var i = 0; i < 3; i++) {
        await DatabaseService().upgradeForTests(db, 29);
      }

      final info = await db.rawQuery("PRAGMA table_info('orders')");
      expect(info.where((s) => s['name'] == 'cash_pending_at'), hasLength(1));
    });
  });

  // ── Das Modell ──────────────────────────────────────────────────

  group('Der Merkzettel mit dem Warten', () {
    final seit = DateTime(2026, 12, 3, 10);

    OrderModel basis({
      DateTime? wunsch,
      DateTime? plan,
      DateTime? geliefert,
      DateTime? bar,
    }) => OrderModel(
      id: 'b1',
      customerId: 'kunde-1',
      wantedBy: wunsch,
      plannedDate: plan,
      deliveredAt: geliefert,
      cashPendingAt: bar,
      createdAt: DateTime(2026, 11, 20),
    );

    test('toMap schreibt das Datum und fromMap liest es zurück', () {
      final karte = basis(bar: seit).toMap();

      expect(karte['cash_pending_at'], seit.toIso8601String());
      expect(OrderModel.fromMap(karte).cashPendingAt, seit);
    });

    test('Fehlt die Spalte, ist es nicht gesetzt', () {
      final karte = basis().toMap()..remove('cash_pending_at');

      expect(OrderModel.fromMap(karte).cashPendingAt, isNull);
    });

    test('copyWith ohne Schalter behält das Datum', () {
      final neu = basis(bar: seit).copyWith(note: 'Notiz');

      expect(neu.cashPendingAt, seit);
    });

    test('copyWith mit clearCashPendingAt leert es', () {
      final neu = basis(bar: seit).copyWith(clearCashPendingAt: true);

      expect(neu.cashPendingAt, isNull);
    });

    test('Das Sortierdatum nimmt das Warten vor dem Liefertag', () {
      final o = basis(
        wunsch: DateTime(2026, 12, 1),
        geliefert: DateTime(2026, 12, 2),
        bar: seit,
      );

      expect(o.sortDate, seit);
    });

    test('Ohne Warten zählt der Liefertag', () {
      final o = basis(
        wunsch: DateTime(2026, 12, 1),
        geliefert: DateTime(2026, 12, 2),
      );

      expect(o.sortDate, DateTime(2026, 12, 2));
    });

    test('Ohne Lieferung zählt der Termin', () {
      final o = basis(
        wunsch: DateTime(2026, 12, 9),
        plan: DateTime(2026, 12, 4),
      );

      expect(o.sortDate, DateTime(2026, 12, 9));
    });
  });
}
