import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/stock_service.dart';

/// Die Lagerbewegungen, wie sie bis Schema v25 auf den Geräten lagen – also
/// ohne `customer_id`. Von Hand ausgeschrieben und nicht aus
/// `DatabaseService.stockMovementsTableSql` gelesen: die Konstante kennt die
/// Spalte inzwischen, und der Migrationstest würde sonst nur sich selbst
/// prüfen.
const _v25Bewegungen = '''
  CREATE TABLE stock_movements (
    id TEXT PRIMARY KEY,
    item_id TEXT NOT NULL,
    date TEXT NOT NULL,
    quantity REAL NOT NULL,
    reason TEXT NOT NULL,
    note TEXT,
    hive_action_id TEXT,
    invoice_id TEXT,
    purchase_id TEXT,
    honey_event_id TEXT,
    order_id TEXT,
    unit_cost REAL,
    created_at TEXT,
    FOREIGN KEY (item_id) REFERENCES stock_items (id) ON DELETE CASCADE
  )
''';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  /// Frisches Schema im Speicher, der Dienst benutzt es für die Dauer des
  /// Tests. Fremdschlüssel sind aus; die Zeilen stehen trotzdem, weil der
  /// Dienst sie direkt schreibt.
  Future<Database> frischeDb() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: DatabaseService.schemaVersion),
    );
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return db;
  }

  CustomerModel kunde({String name = 'Hofladen Meier'}) => CustomerModel(
        id: 'k-1',
        name: name,
        street: 'Bienenweg 4',
        city: 'Wiesental',
        zipcode: '12345',
        createdAt: DateTime(2026, 5, 1),
      );

  Future<String> posten(Database db) async {
    const id = 'glas-500';
    await db.insert('stock_items', {
      'id': id,
      'name': '500-g-Gläser Sommerblüte',
      'category': StockCategories.honey,
      'unit': 'Stk',
      'created_at': DateTime(2026, 3, 1).toIso8601String(),
    });
    return id;
  }

  group('Abgang an einen Kunden', () {
    test('die Kennung steht nach dem Speichern an der Buchung', () async {
      final db = await frischeDb();
      final itemId = await posten(db);
      await db.insert('customers', kunde().toMap());

      await StockService().book(
        itemId: itemId,
        quantity: -6,
        reason: StockReasons.sale,
        customerId: 'k-1',
      );

      final buchungen = await datenbank.getStockMovements(itemId);
      expect(buchungen, hasLength(1));
      expect(buchungen.single.customerId, 'k-1');
    });

    test('ein Abgang ohne Kunde hat keine Kennung', () async {
      final db = await frischeDb();
      final itemId = await posten(db);

      await StockService().book(
        itemId: itemId,
        quantity: -2,
        reason: StockReasons.loss,
      );

      final buchungen = await datenbank.getStockMovements(itemId);
      expect(buchungen.single.customerId, isNull,
          reason: 'Schwund und Eigenbedarf gehen an niemanden');
    });

    test('der Name wird nicht mitgespeichert, nur die Kennung', () async {
      // Begründung: Stünde der Name in der Buchung, liefe er nach einer
      // Umbenennung des Kunden auseinander. Die Buchung zeigt deshalb immer
      // den Namen, der heute in `customers` steht.
      final db = await frischeDb();
      final itemId = await posten(db);
      await db.insert('customers', kunde(name: 'Hofladen Meier').toMap());

      await StockService().book(
        itemId: itemId,
        quantity: -6,
        reason: StockReasons.sale,
        customerId: 'k-1',
      );
      final vorher =
          (await datenbank.getStockMovements(itemId)).single.customerId;

      await datenbank.updateCustomer(kunde(name: 'Hofladen Schulze'));

      final nachher =
          (await datenbank.getStockMovements(itemId)).single.customerId;
      expect(nachher, vorher);
      expect(nachher, 'k-1');

      // Und in der Zeile selbst steht kein Name, auch nicht irgendwo versteckt.
      final zeile = (await db.query('stock_movements')).single;
      for (final wert in zeile.values) {
        expect('$wert', isNot(contains('Meier')));
        expect('$wert', isNot(contains('Schulze')));
      }
    });
  });

  group('toMap und fromMap', () {
    StockMovementModel bewegung({String? customerId}) => StockMovementModel(
          id: 'm-1',
          itemId: 'glas-500',
          date: DateTime(2026, 8, 1),
          quantity: -6,
          reason: StockReasons.sale,
          customerId: customerId,
          createdAt: DateTime(2026, 8, 1),
        );

    test('customer_id wird geschrieben und wieder gelesen', () {
      final map = bewegung(customerId: 'k-1').toMap();
      expect(map['customer_id'], 'k-1');

      final zurueck = StockMovementModel.fromMap(map);
      expect(zurueck.customerId, 'k-1');
    });

    test('ohne Kunde bleibt customer_id null – hin und zurück', () {
      final map = bewegung().toMap();
      expect(map.containsKey('customer_id'), isTrue);
      expect(map['customer_id'], isNull);

      expect(StockMovementModel.fromMap(map).customerId, isNull);
    });
  });

  group('Migration v25 → v26: customer_id', () {
    Future<Database> openV25() async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25),
      );
      await db.execute(_v25Bewegungen);
      await db.insert('stock_movements', {
        'id': 'alt-1',
        'item_id': 'glas-500',
        'date': DateTime(2026, 6, 10).toIso8601String(),
        'quantity': -12.0,
        'reason': StockReasons.sale,
        'note': 'Hofladen, bar',
        'created_at': DateTime(2026, 6, 10).toIso8601String(),
      });
      return db;
    }

    test('die Spalte fehlt vorher und ist hinterher da', () async {
      final db = await openV25();
      addTearDown(db.close);

      Future<bool> hatSpalte() async {
        final s = await db.rawQuery('PRAGMA table_info(stock_movements)');
        return s.any((r) => r['name'] == 'customer_id');
      }

      expect(await hatSpalte(), isFalse);
      await DatabaseService.addMovementCustomer(db);
      expect(await hatSpalte(), isTrue);
    });

    test('die alte Zeile steht noch und ihre Kennung ist null', () async {
      final db = await openV25();
      addTearDown(db.close);

      await DatabaseService.addMovementCustomer(db);

      final zeilen = await db.query('stock_movements');
      expect(zeilen, hasLength(1));
      expect(zeilen.single['id'], 'alt-1');
      expect(zeilen.single['note'], 'Hofladen, bar');
      expect(zeilen.single['quantity'], -12.0);
      // Geraten wird nichts: die Notiz nennt keinen Kunden, und eine ältere
      // App-Fassung hatte die Angabe nie.
      expect(zeilen.single['customer_id'], isNull);
      expect(StockMovementModel.fromMap(zeilen.single).customerId, isNull);
    });

    test('der Schritt hängt in der Kette: v25 hochziehen holt ihn mit',
        () async {
      // Die Spalte anzulegen nützt nichts, wenn beim Update niemand den
      // Schritt aufruft.
      final db = await openV25();
      addTearDown(db.close);

      await DatabaseService().upgradeForTests(db, 25);

      final spalten = await db.rawQuery('PRAGMA table_info(stock_movements)');
      expect(spalten.any((r) => r['name'] == 'customer_id'), isTrue);
    });

    test('ist mehrfach ausführbar', () async {
      // SQLite kennt kein „if not exists" für Spalten – ein zweiter Lauf
      // darf nicht an „duplicate column name" scheitern.
      final db = await openV25();
      addTearDown(db.close);

      for (var i = 0; i < 3; i++) {
        await DatabaseService.addMovementCustomer(db);
      }

      final spalten = await db.rawQuery('PRAGMA table_info(stock_movements)');
      expect(spalten.where((r) => r['name'] == 'customer_id'), hasLength(1));
    });
  });
}
