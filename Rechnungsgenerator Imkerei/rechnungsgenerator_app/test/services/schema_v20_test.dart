import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v20 – auf einer Datenbank, die schon Daten trägt.
///
/// Zwei Sachen kommen dazu: `order_id` an den Lagerbewegungen, damit ein
/// „wieder offen" genau die Gläser **dieses** Merkzettels zurückholt, und
/// die Tabelle `cash_entries` für das Geld, das ohne Rechnung hereinkommt.
///
/// Auf seinem Gerät liegt die Datenbank mit allem drin. Ein Schritt, der
/// eine bestehende Zeile anfasst oder beim zweiten Durchlauf abbricht,
/// wäre dort nicht zu bemerken und nicht zurückzunehmen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Die Lagerbewegungen, wie sie vor v20 aussahen: ohne `order_id`.
  ///
  /// Von Hand abgeschrieben und nicht aus `stockMovementsTableSql`
  /// hergeleitet – diese Tabelle liegt auf seinem Gerät so da, und eine
  /// Vorlage, die mit der neuen Fassung mitwandert, prüfte den Schritt
  /// irgendwann gegen sich selbst.
  const bewegungenV19 = '''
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
        unit_cost REAL,
        created_at TEXT
      )
    ''';

  /// Eine Datenbank im Stand v19 – mit einer Bewegung, die bleiben muss.
  Future<Database> v19() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 19));
    addTearDown(db.close);
    await db.execute(bewegungenV19);
    await db.insert('stock_movements', {
      'id': 'bew-1',
      'item_id': 'lager-1',
      'date': DateTime(2026, 10, 1).toIso8601String(),
      'quantity': 24.0,
      'reason': StockReasons.purchase,
      'note': 'Zugang aus der Abfüllung',
      'created_at': DateTime(2026, 10, 1).toIso8601String(),
    });
    return db;
  }

  Future<Set<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return reihen.map((r) => r['name'] as String).toSet();
  }

  Future<bool> gibtEs(Database db, String tabelle) async {
    final reihen = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        [tabelle]);
    return reihen.isNotEmpty;
  }

  test('vorher fehlen beide – sonst prüft der Test nichts', () async {
    final db = await v19();
    expect(await spalten(db, 'stock_movements'), isNot(contains('order_id')));
    expect(await gibtEs(db, 'cash_entries'), isFalse);
  });

  test('order_id kommt dazu, und die alte Bewegung bleibt stehen', () async {
    final db = await v19();

    await DatabaseService().upgradeForTests(db, 19);

    expect(await spalten(db, 'stock_movements'), contains('order_id'));
    final bewegung =
        StockMovementModel.fromMap((await db.query('stock_movements')).single);
    expect(bewegung.id, 'bew-1');
    expect(bewegung.quantity, 24);
    expect(bewegung.note, 'Zugang aus der Abfüllung');
    // Eine Bewegung von vorher gehört zu keinem Merkzettel – und darf keinem
    // zugeschlagen werden.
    expect(bewegung.orderId, isNull);
    expect(bewegung.isLinked, isFalse);
  });

  test('cash_entries entsteht, und zwar leer', () async {
    final db = await v19();

    await DatabaseService().upgradeForTests(db, 19);

    expect(await gibtEs(db, 'cash_entries'), isTrue);
    expect(await spalten(db, 'cash_entries'),
        {'id', 'date', 'amount', 'source', 'note', 'created_at'});
    expect(await db.query('cash_entries'), isEmpty,
        reason: 'niemand hat je eine Einnahme eingetragen');
  });

  test('eine Einnahme lässt sich danach schreiben und lesen', () async {
    final db = await v19();
    await DatabaseService().upgradeForTests(db, 19);

    final eintrag = CashEntryModel(
      id: 'e1',
      date: DateTime(2026, 7, 4),
      amount: 182.5,
      source: CashSources.paypal,
      note: 'Markt Samstag',
      createdAt: DateTime(2026, 7, 4, 19),
    );
    await db.insert('cash_entries', eintrag.toMap());

    final gelesen =
        CashEntryModel.fromMap((await db.query('cash_entries')).single);
    expect(gelesen.amount, 182.5);
    expect(gelesen.source, CashSources.paypal);
    expect(gelesen.note, 'Markt Samstag');
  });

  test('zweimal heraufziehen tut nichts', () async {
    // ALTER TABLE kennt kein IF NOT EXISTS, und CREATE TABLE ohne
    // IF NOT EXISTS bricht ab: Beides stünde auf seinem Gerät mitten im
    // Start.
    final db = await v19();

    await DatabaseService().upgradeForTests(db, 19);
    await db.insert('cash_entries', {
      'id': 'e1',
      'date': DateTime(2026, 7, 4).toIso8601String(),
      'amount': 20.0,
      'source': CashSources.cash,
      'note': null,
      'created_at': DateTime(2026, 7, 4).toIso8601String(),
    });
    await DatabaseService().upgradeForTests(db, 19);

    expect(await spalten(db, 'stock_movements'), contains('order_id'));
    expect(await db.query('stock_movements'), hasLength(1));
    expect(await db.query('cash_entries'), hasLength(1),
        reason: 'der zweite Durchlauf hat die Einnahme nicht weggeworfen');
  });

  test('ohne Lager läuft der Schritt durch', () async {
    // Nicht jede Datenbank, die hier ankommt, hat ein Lager: Ein `ALTER
    // TABLE` auf eine fehlende Tabelle hielte den Start an.
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 19));
    addTearDown(db.close);

    await DatabaseService().upgradeForTests(db, 19);

    expect(await gibtEs(db, 'stock_movements'), isFalse);
    expect(await gibtEs(db, 'cash_entries'), isTrue);
  });
}
