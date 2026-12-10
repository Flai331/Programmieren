import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Merkzettel in der Datenbank: Schritt auf v13, schreiben, lesen,
/// löschen.
///
/// Die Ausgangslage ist hier einfach: vor v13 gab es die beiden Tabellen
/// gar nicht. Darum steht in `test/support/legacy_schema.dart` nichts dazu –
/// eine fehlende Tabelle muss man nicht einfrieren.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = DatabaseService();

  /// Die Spaltennamen ausgeschrieben, nicht aus dem Code geholt: so fällt
  /// eine umbenannte Spalte auf. Würde der Test die Liste aus
  /// `ordersTableSql` lesen, prüfte er die Konstante gegen sich selbst.
  const erwarteteOrders = {
    'id',
    'customer_id',
    'wanted_by',
    'planned_date',
    'done_at',
    // Seit v16: „ausgeliefert, Rechnung fehlt noch".
    'delivered_at',
    // Seit v30: „ausgebucht, das Bargeld fehlt noch".
    'cash_pending_at',
    'note',
    'created_at',
    'updated_at',
  };

  const erwarteteZeilen = {
    'id',
    'order_id',
    'variety',
    'variety_name',
    'jar_size_g',
    'jars',
    'sort_order',
    'created_at',
  };

  Future<Set<String>> tabellen(Database db) async {
    final reihen =
        await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'");
    return reihen.map((r) => r['name'] as String).toSet();
  }

  Future<Set<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return reihen.map((r) => r['name'] as String).toSet();
  }

  /// Eine Datenbank, wie sie vor v13 auf dem Gerät lag: ohne die beiden
  /// Tabellen. Ein leeres v12 genügt dafür – der Schritt auf v13 rührt
  /// keine andere Tabelle an.
  Future<Database> v12() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 12));
    addTearDown(db.close);
    return db;
  }

  group('Migration v12 → v13: die Bestellung als Merkzettel', () {
    test('vorher gibt es die Tabellen nicht', () async {
      final db = await v12();
      final vorhanden = await tabellen(db);
      expect(vorhanden, isNot(contains('orders')));
      expect(vorhanden, isNot(contains('order_items')));
    });

    test('nachher stehen beide da, mit allen Spalten', () async {
      final db = await v12();
      await DatabaseService.createOrders(db);

      expect(await tabellen(db), containsAll(['orders', 'order_items']));
      expect(await spalten(db, 'orders'), erwarteteOrders);
      expect(await spalten(db, 'order_items'), erwarteteZeilen);
    });

    test('der Schritt kommt auch bei einem Gerät an, das von v12 hochzieht',
        () async {
      final db = await v12();
      await dienst.upgradeForTests(db, 12);
      expect(await tabellen(db), containsAll(['orders', 'order_items']));
    });

    test('zweimal anlegen tut nicht weh', () async {
      final db = await v12();
      await DatabaseService.createOrders(db);
      await DatabaseService.createOrders(db);
      expect(await spalten(db, 'orders'), erwarteteOrders);
    });

    test('der Index auf die Zeilen steht', () async {
      final db = await v12();
      await DatabaseService.createOrders(db);
      final indizes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index'");
      expect(indizes.map((r) => r['name']),
          contains('idx_order_items_order'),
          reason: 'ohne Index liest die Liste jede Zeile jedes Merkzettels');
    });

    test('kein Preis und kein Stand „abgerechnet" in der Tabelle', () async {
      final db = await v12();
      await DatabaseService.createOrders(db);
      final alle = {
        ...await spalten(db, 'orders'),
        ...await spalten(db, 'order_items'),
      };
      // Das ist keine Spitzfindigkeit: ein gespeichertes „abgerechnet"
      // könnte der Wirklichkeit widersprechen, sobald die Rechnung wieder
      // gelöscht wird. Es wird aus der Rechnung abgeleitet, die hierher
      // zeigt – siehe OrderService.isSettled.
      expect(alle, isNot(contains('price')));
      expect(alle, isNot(contains('tax_rate')));
      expect(alle, isNot(contains('settled')));
      expect(alle, isNot(contains('invoice_id')));
    });
  });

  group('Migration v15 → v16: ausgeliefert, Rechnung fehlt', () {
    /// Die Tabelle, wie sie bis v15 auf dem Gerät lag – von Hand
    /// abgeschrieben und **eingefroren**.
    ///
    /// Käme sie aus `ordersTableSql`, hätte sie die neue Spalte schon und
    /// der Schritt hätte nichts zu tun: der Test prüfte sich selbst.
    const v15Orders = '''
      CREATE TABLE orders (
        id TEXT PRIMARY KEY,
        customer_id TEXT NOT NULL,
        wanted_by TEXT,
        planned_date TEXT,
        done_at TEXT,
        note TEXT,
        created_at TEXT,
        updated_at TEXT
      )
    ''';

    /// Die Spalten, die nach **diesem** Schritt dastehen – eingefroren wie
    /// die Tabelle darüber.
    ///
    /// Nicht `erwarteteOrders`: Dort stehen die Spalten von heute, und ein
    /// Schritt auf v16 kann die von v30 nicht herbeizaubern. Gegen die
    /// heutige Liste zu prüfen hieße, bei jeder neuen Spalte diesen alten
    /// Schritt zu berichtigen – und einmal würde dabei stillschweigend die
    /// Erwartung nachgezogen statt der Fehler gefunden.
    const nachV16 = {
      'id',
      'customer_id',
      'wanted_by',
      'planned_date',
      'done_at',
      'delivered_at',
      'note',
      'created_at',
      'updated_at',
    };

    Future<Database> v15({bool mitTabelle = true}) async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 15));
      addTearDown(db.close);
      if (mitTabelle) await db.execute(v15Orders);
      return db;
    }

    test('vorher fehlt die Spalte, nachher ist sie da', () async {
      final db = await v15();
      expect(await spalten(db, 'orders'), isNot(contains('delivered_at')));

      await DatabaseService.createOrderDelivery(db);

      expect(await spalten(db, 'orders'), contains('delivered_at'));
      expect(await spalten(db, 'orders'), nachV16);
    });

    test('die bestehende Bestellung bleibt stehen und bleibt ungeliefert',
        () async {
      final db = await v15();
      await db.insert('orders', {
        'id': 'alt-1',
        'customer_id': 'kunde-1',
        'wanted_by': '2026-11-20T00:00:00.000',
        'note': 'von früher',
        'created_at': '2026-11-01T08:00:00.000',
      });

      await DatabaseService.createOrderDelivery(db);

      final reihen = await db.query('orders');
      expect(reihen, hasLength(1));
      expect(reihen.first['note'], 'von früher');
      // **Leer, nicht geraten.** Ob diese Bestellung je ausgeliefert wurde,
      // weiß die App nicht – ein gesetztes Datum wäre eine Erfindung.
      expect(reihen.first['delivered_at'], isNull);
      expect(OrderModel.fromMap(reihen.first).isDelivered, isFalse);
    });

    test('der Schritt kommt bei einem Gerät an, das von v15 hochzieht',
        () async {
      final db = await v15();
      await dienst.upgradeForTests(db, 15);
      expect(await spalten(db, 'orders'), contains('delivered_at'));
    });

    test('zweimal anlegen tut nicht weh', () async {
      final db = await v15();
      await DatabaseService.createOrderDelivery(db);
      await DatabaseService.createOrderDelivery(db);
      expect(await spalten(db, 'orders'), nachV16);
    });

    test('ohne die Tabelle bricht der Schritt nicht ab', () async {
      // Ein Gerät vor v13 hat noch kein `orders`; der Schritt auf v13 legt
      // es dann eine Zeile vorher mit der Spalte an. Der Migrationstest
      // fährt aber gegen eingefrorene Minimal-Schemata, und `ALTER TABLE`
      // auf eine fehlende Tabelle wäre ein Fehler.
      final db = await v15(mitTabelle: false);
      await DatabaseService.createOrderDelivery(db);
      expect(await tabellen(db), isNot(contains('orders')));
    });
  });

  group('Schreiben und lesen', () {
    /// Eine frische Datenbank mit dem heutigen Schema.
    Future<Database> frisch() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 13));
      await dienst.createSchemaForTests(db);
      dienst.databaseForTests = db;
      addTearDown(() async {
        dienst.databaseForTests = null;
        await db.close();
      });
      return db;
    }

    OrderModel merkzettel({DateTime? wunsch, DateTime? plan}) => OrderModel(
          id: 'b1',
          customerId: 'kunde-1',
          wantedBy: wunsch,
          plannedDate: plan,
          note: 'klingelt hinten',
          createdAt: DateTime(2026, 11, 20, 9),
        );

    OrderItemModel zeile(String id, String sorte, int groesse, int anzahl,
            {String? freierName}) =>
        OrderItemModel(
          id: id,
          orderId: 'b1',
          variety: sorte,
          varietyName: freierName,
          jarSizeG: groesse,
          jars: anzahl,
          createdAt: DateTime(2026, 11, 20, 9),
        );

    test('alles kommt zurück, Wert für Wert', () async {
      await frisch();
      await dienst.insertOrder(merkzettel(
          wunsch: DateTime(2026, 12, 6), plan: DateTime(2026, 12, 4)));

      final gelesen = await dienst.getOrder('b1');
      expect(gelesen, isNotNull);
      expect(gelesen!.customerId, 'kunde-1');
      // Die zwei Termine einzeln und absichtlich verschieden: wären sie
      // vertauscht, fiele es hier auf.
      expect(gelesen.wantedBy, DateTime(2026, 12, 6));
      expect(gelesen.plannedDate, DateTime(2026, 12, 4));
      expect(gelesen.note, 'klingelt hinten');
      expect(gelesen.doneAt, isNull);
      expect(gelesen.isDone, isFalse);
      expect(gelesen.deliveredAt, isNull);
      expect(gelesen.isDelivered, isFalse);
    });

    test('der Liefertag kommt zurück – und lässt sich wieder wegräumen',
        () async {
      await frisch();
      await dienst.insertOrder(merkzettel(wunsch: DateTime(2026, 12, 6)));

      await dienst.updateOrder((await dienst.getOrder('b1'))!
          .copyWith(deliveredAt: DateTime(2026, 11, 25, 16, 30)));

      final geliefert = await dienst.getOrder('b1');
      expect(geliefert!.deliveredAt, DateTime(2026, 11, 25, 16, 30));
      expect(geliefert.isDelivered, isTrue);
      // Der Haken „erledigt" bleibt davon unberührt: ausgeliefert heißt
      // nicht abgehakt.
      expect(geliefert.isDone, isFalse);

      await dienst
          .updateOrder(geliefert.copyWith(clearDeliveredAt: true));

      final zurueck = await dienst.getOrder('b1');
      expect(zurueck!.deliveredAt, isNull,
          reason: 'ein versehentlicher Griff muss sich zurücknehmen lassen');
      expect(zurueck.wantedBy, DateTime(2026, 12, 6),
          reason: 'das Zurücknehmen darf nichts anderes mitnehmen');
    });

    test('ohne Termine bleibt er terminlos', () async {
      await frisch();
      await dienst.insertOrder(merkzettel());
      final gelesen = await dienst.getOrder('b1');
      expect(gelesen!.wantedBy, isNull);
      expect(gelesen.plannedDate, isNull);
      expect(gelesen.dueDate, isNull);
    });

    test('die Zeilen kommen in der aufgeschriebenen Reihenfolge', () async {
      await frisch();
      await dienst.insertOrder(merkzettel());
      await dienst.replaceOrderItems('b1', [
        zeile('z1', HoneyVarieties.summer, 500, 24),
        zeile('z2', HoneyVarieties.rape, 250, 12),
        zeile('z3', HoneyVarieties.other, 1000, 2,
            freierName: 'Phacelia'),
      ]);

      final zeilen = await dienst.getOrderItems('b1');
      expect(zeilen.map((z) => z.id), ['z1', 'z2', 'z3']);
      expect(zeilen[0].jars, 24);
      expect(zeilen[0].jarSizeG, 500);
      expect(zeilen[1].variety, HoneyVarieties.rape);
      // Der freie Sortenname muss mitkommen – sonst hieße die Zeile beim
      // nächsten Öffnen „Sonstige".
      expect(zeilen[2].varietyName, 'Phacelia');
      expect(zeilen[2].varietyLabel, 'Phacelia');
      // Die Reihenfolge steht in der Tabelle, nicht nur in der Liste.
      expect(zeilen.map((z) => z.sortOrder), [0, 1, 2]);
    });

    test('neu setzen ersetzt die Zeilen, es bleibt keine liegen', () async {
      await frisch();
      await dienst.insertOrder(merkzettel());
      await dienst.replaceOrderItems('b1', [
        zeile('z1', HoneyVarieties.summer, 500, 24),
        zeile('z2', HoneyVarieties.rape, 250, 12),
      ]);
      await dienst.replaceOrderItems(
          'b1', [zeile('z3', HoneyVarieties.lime, 500, 6)]);

      final zeilen = await dienst.getOrderItems('b1');
      expect(zeilen.map((z) => z.id), ['z3']);
    });

    test('der gelöschte Merkzettel nimmt seine Zeilen mit', () async {
      final db = await frisch();
      await dienst.insertOrder(merkzettel());
      await dienst.replaceOrderItems(
          'b1', [zeile('z1', HoneyVarieties.summer, 500, 24)]);

      await dienst.deleteOrder('b1');

      expect(await dienst.getOrder('b1'), isNull);
      // Nicht über die Methode gefragt, sondern in der Tabelle nachgesehen:
      // eine Zeile ohne Merkzettel fiele sonst niemandem auf.
      final uebrig = await db.query('order_items');
      expect(uebrig, isEmpty,
          reason: 'eine Zeile ohne ihren Merkzettel steht für immer da');
    });

    test('„alle Daten löschen" räumt die Merkzettel mit weg', () async {
      final db = await frisch();
      await dienst.insertOrder(merkzettel());
      await dienst.replaceOrderItems(
          'b1', [zeile('z1', HoneyVarieties.summer, 500, 24)]);

      await dienst.clearAllData();

      expect(await db.query('orders'), isEmpty);
      expect(await db.query('order_items'), isEmpty);
    });

    test('alle Zeilen auf einmal – für die Liste', () async {
      await frisch();
      await dienst.insertOrder(merkzettel());
      await dienst.insertOrder(OrderModel(
          id: 'b2', customerId: 'kunde-2', createdAt: DateTime(2026, 11, 21)));
      await dienst.replaceOrderItems(
          'b1', [zeile('z1', HoneyVarieties.summer, 500, 24)]);
      await dienst.replaceOrderItems('b2', [
        OrderItemModel(
            id: 'z9',
            orderId: 'b2',
            variety: HoneyVarieties.forest,
            jarSizeG: 250,
            jars: 4,
            createdAt: DateTime(2026, 11, 21)),
      ]);

      final alle = await dienst.getAllOrderItems();
      expect(alle.length, 2);
      expect(alle.map((z) => z.orderId).toSet(), {'b1', 'b2'});
    });
  });
}
