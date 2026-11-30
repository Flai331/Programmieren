import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/orders_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Ausgeliefert, Rechnung fehlt" an der Karte.
///
/// Der Beweis, dass dieser Stand **nicht** aufräumt: Die Bestellung bleibt
/// unter „offen" stehen und trägt eine Marke, statt zu verschwinden. Ginge
/// sie weg, ginge die Rechnung mit ihr.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Firma, Kunde und **eine** Bestellung über 12 Gläser.
  ///
  /// Die Zeilen werden hier in die Tabelle geschrieben statt über die Maske
  /// getippt: Was das Aufschreiben kann, hält `order_note_test.dart` fest;
  /// hier geht es um die Karte danach.
  Future<Database> seede({DateTime? geliefert, double bestand = 0}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 16));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      OrderInvoiceDeadline.useDefaults();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();

    await datenbank.insertCompany(CompanyModel(
      id: 'firma-1',
      name: 'Imkerei Otte',
      email: '',
      street: 'Weg 1',
      city: 'Dorf',
      zipcode: '12345',
      phone: '',
      createdAt: DateTime(2026, 1, 1),
    ));
    await datenbank.insertCustomer(CustomerModel(
      id: 'kunde-1',
      name: 'Hofladen Meyer',
      street: 'Straße 2',
      zipcode: '54321',
      city: 'Stadt',
      createdAt: DateTime(2026, 1, 1),
    ));
    await db.insert('articles', {
      'id': 'art-1',
      'description': 'Honig Sommerblüte 500 g',
      'quantity': 1.0,
      'unit': 'Glas',
      'price': 6.5,
      'tax_rate': 7.0,
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
    });

    await datenbank.insertOrder(OrderModel(
      id: 'b1',
      customerId: 'kunde-1',
      wantedBy: DateTime.now().add(const Duration(days: 3)),
      deliveredAt: geliefert,
      createdAt: DateTime(2026, 11, 1),
    ));
    await datenbank.replaceOrderItems('b1', [
      OrderItemModel(
        id: 'z1',
        orderId: 'b1',
        variety: HoneyVarieties.summer,
        jarSizeG: 500,
        jars: 12,
        createdAt: DateTime(2026, 11, 1),
      ),
    ]);

    // Ein Lagerposten mit zu wenig drin – damit die Fehlmenge überhaupt
    // auftauchen kann und ihr Verschwinden etwas bedeutet.
    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Honig Sommerblüte 500 g',
      category: StockCategories.honey,
      unit: 'Stk',
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    ));
    if (bestand > 0) {
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'bew-1',
        itemId: 'lager-1',
        date: DateTime(2026, 10, 1),
        quantity: bestand,
        reason: StockReasons.purchase,
        createdAt: DateTime(2026, 10, 1),
      ));
    }
    return db;
  }

  /// Wartet, bis etwas da ist – und lässt danach die Animation auslaufen.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Das Fenster ist breiter als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt. Wie die drei Knöpfe auf dem Gerät wirklich
  /// umbrechen, sagt dieser Test deshalb nicht.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('Hofladen Meyer'),
        warum: 'die geladene Liste');
  }

  testWidgets('„ausgeliefert" hält die Lieferung fest, ohne aufzuräumen',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);
    expect(find.text('ausgeliefert'), findsOneWidget);
    expect(find.text('Rechnung fehlt'), findsNothing);

    await tester.tap(find.text('ausgeliefert'));
    await wartenAuf(tester, find.text('Rechnung fehlt'),
        warum: 'die Marke an der Karte');

    // Der Tag steht in der Tabelle, nicht nur auf dem Bildschirm.
    final reihe = (await tester.runAsync(() => db.query('orders')))!.single;
    expect(reihe['delivered_at'], isNotNull);
    expect(reihe['done_at'], isNull, reason: 'abgehakt ist er damit nicht');

    // **Der Kern:** Er bleibt offen. Verschwände er, verschwände mit ihm
    // die Erinnerung an die Rechnung.
    expect(find.text('offen (1)'), findsOneWidget);
    expect(find.text('Rechnung daraus machen'), findsOneWidget);
    expect(find.text('Rechnung fehlt – heute ausgeliefert'), findsOneWidget);
    expect(find.text('nicht geliefert'), findsOneWidget,
        reason: 'ein versehentlicher Griff muss zurückzunehmen sein');
  });

  testWidgets('„nicht geliefert" nimmt es zurück', (tester) async {
    final db = await tester
        .runAsync(() => seede(geliefert: DateTime.now())) as Database;
    await oeffne(tester);
    await wartenAuf(tester, find.text('nicht geliefert'),
        warum: 'der Rückweg');

    await tester.tap(find.text('nicht geliefert'));
    await wartenAuf(tester, find.text('ausgeliefert'),
        warum: 'der Knopf steht wieder da');

    final reihe = (await tester.runAsync(() => db.query('orders')))!.single;
    expect(reihe['delivered_at'], isNull);
    expect(find.text('Rechnung fehlt'), findsNothing);
  });

  testWidgets('nach der Frist drängt der Satz, vorher nicht', (tester) async {
    await tester.runAsync(
        () => seede(geliefert: DateTime.now().subtract(const Duration(days: 6))));
    await oeffne(tester);

    expect(find.text('Rechnung fehlt seit 6 Tagen'), findsOneWidget);
    final satz = tester.widget<Text>(
        find.text('Rechnung fehlt seit 6 Tagen'));
    expect(satz.style!.color, const Color(0xFFff6b6b),
        reason: 'sechs Tage sind über der Vorgabe von fünf');
    expect(satz.style!.fontWeight, FontWeight.w700);

    // Die Marke oben an der Karte trägt dieselbe Warnung.
    final marke = tester.widget<Text>(find.text('Rechnung fehlt'));
    expect(marke.style!.color, const Color(0xFFff6b6b));
  });

  testWidgets('kurz nach der Lieferung bleibt es bernsteinfarben',
      (tester) async {
    await tester.runAsync(() =>
        seede(geliefert: DateTime.now().subtract(const Duration(days: 2))));
    await oeffne(tester);

    final satz =
        tester.widget<Text>(find.text('Rechnung fehlt seit 2 Tagen'));
    expect(satz.style!.color, const Color(0xFFf59e0b));
    expect(tester.widget<Text>(find.text('Rechnung fehlt')).style!.color,
        const Color(0xFFf59e0b));
  });

  testWidgets('die Fehlmenge verschwindet mit der Lieferung', (tester) async {
    // Zwölf bestellt, vier da – solange die Gläser hier stehen, ist das
    // eine Fehlmenge. Danach sind sie beim Kunden.
    await tester.runAsync(() => seede(bestand: 4));
    await oeffne(tester);
    expect(find.textContaining('fehlen'), findsOneWidget);

    await tester.tap(find.text('ausgeliefert'));
    await wartenAuf(tester, find.text('Rechnung fehlt'),
        warum: 'die Marke an der Karte');

    expect(find.textContaining('fehlen'), findsNothing,
        reason: 'nach der Lieferung wäre „8 fehlen" eine Falschaussage');
  });

  testWidgets('die Rechnung daraus beendet das Nagen', (tester) async {
    await tester.runAsync(() => seede(geliefert: DateTime.now()));
    await oeffne(tester);
    await wartenAuf(tester, find.text('Rechnung daraus machen'),
        warum: 'die Karte in der Liste');

    await tester.tap(find.text('Rechnung daraus machen'));
    await wartenAuf(tester, find.textContaining('angelegt'),
        warum: 'die Meldung');
    await wartenAuf(tester, find.byTooltip('Back'),
        warum: 'der Zurück-Pfeil des Rechnungs-Editors');
    await tester.pageBack();
    await wartenAuf(tester, find.text('offen (0)'),
        warum: 'die Liste ohne den abgerechneten Merkzettel');

    await tester.tap(find.text('alle (1)'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('abgerechnet'), findsOneWidget);
    expect(find.text('Rechnung fehlt'), findsNothing,
        reason: 'sie fehlt ja nicht mehr');
  });
}
