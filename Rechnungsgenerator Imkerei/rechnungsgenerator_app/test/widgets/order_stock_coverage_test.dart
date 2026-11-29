import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/invoice_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Der Blick ins Lager an der Bestellung – nur lesend.
///
/// Gebucht wird einmal, von der Rechnung. Unter den Posten der Bestellung
/// steht darum bloß die Auskunft, was davon im Lager liegt. Dass hier nichts
/// gebucht wird, hält `order_save_test.dart` fest; dieser Test prüft, dass
/// die Auskunft stimmt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  /// Firma, Kunde, eine Bestellung mit [menge] Gläsern – und ein Lagerposten
  /// mit [bestand] Stück, der über den Namen dazu passt.
  ///
  /// Der Bestand wird über eine Bewegung gesät, nicht in eine Spalte
  /// geschrieben: im Lager ist jede Zahl die Summe ihrer Bewegungen.
  Future<void> seede({
    required double menge,
    required double bestand,
    bool zweiterPostenOhneLager = false,
    String typ = 'order',
  }) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 9));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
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
    await db.insert(
        'invoices',
        dokumentZeile(
          id: 'dok-1',
          nummer: typ == 'order' ? 'BE-2026-001' : 'RE-2026-001',
          typ: typ,
          stand: typ == 'order' ? 'ready' : 'draft',
          summe: 27.5,
          liefertermin: '2026-12-06T00:00:00.000',
        ));
    await datenbank.insertInvoiceItem(InvoiceItemModel(
      id: 'p-1',
      invoiceId: 'dok-1',
      description: 'Sommerblüte 500 g',
      quantity: menge,
      unit: 'Stk',
      price: 5.5,
      taxRate: 7,
      createdAt: DateTime(2026, 11, 20),
    ));
    if (zweiterPostenOhneLager) {
      await datenbank.insertInvoiceItem(InvoiceItemModel(
        id: 'p-2',
        invoiceId: 'dok-1',
        description: 'Anfahrt und Beratung',
        quantity: 1,
        unit: 'Std',
        price: 25,
        taxRate: 19,
        createdAt: DateTime(2026, 11, 20),
      ));
    }
    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Sommerblüte 500 g',
      category: StockCategories.honey,
      unit: 'Stk',
      createdAt: DateTime(2026, 3, 1),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-1',
      itemId: 'lager-1',
      date: DateTime(2026, 10, 1),
      quantity: bestand,
      reason: StockReasons.purchase,
      createdAt: DateTime(2026, 10, 1),
    ));
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Öffnet den Editor und schlägt den Reiter mit den Posten auf.
  ///
  /// Das Fenster ist breiter als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt: auf 400 px liefe ein Knopf über, der auf dem
  /// Gerät passt. 700 px bleibt unter der Schwelle, ab der die Vorschau
  /// daneben steht.
  Future<void> oeffne(WidgetTester tester, {String typ = 'order'}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Liste')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => const InvoiceEditScreen(invoiceId: 'dok-1'),
    ));

    final beschriftung = InvoiceModel.labelFor(typ);
    await wartenAuf(tester, find.widgetWithText(Tab, beschriftung),
        warum: 'der Reiter „$beschriftung"');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, beschriftung));
    await tester.pumpAndSettle();
  }

  testWidgets('deckt das Lager alles, steht es da', (tester) async {
    await tester.runAsync(() => seede(menge: 5, bestand: 40));
    await oeffne(tester);

    await wartenAuf(tester, find.text('Aus dem Lager deckbar: 1 von 1 Posten'),
        warum: 'die Deckungs-Zeile');
    expect(find.textContaining('fehlen'), findsNothing,
        reason: '40 im Lager, 5 bestellt – da fehlt nichts');
    expect(find.text('Abgebucht wird erst mit der Rechnung.'), findsOneWidget,
        reason: 'sonst sucht der Imker die Buchung, die es hier nicht gibt');
  });

  testWidgets('fehlt etwas, steht die Lücke je Posten da', (tester) async {
    await tester.runAsync(() => seede(menge: 50, bestand: 40));
    await oeffne(tester);

    await wartenAuf(tester, find.text('Aus dem Lager deckbar: 0 von 1 Posten'),
        warum: 'die Deckungs-Zeile');
    expect(find.text('Sommerblüte 500 g: 10 Stk fehlen'), findsOneWidget,
        reason: '50 bestellt, 40 im Lager');
  });

  testWidgets('ein Posten ohne Lagerware wird nicht gezählt',
      (tester) async {
    // Über Arbeitszeit weiß das Lager nichts. Sie als „fehlt" zu führen wäre
    // eine falsche Auskunft, und als gedeckt zu zählen auch.
    await tester.runAsync(
        () => seede(menge: 5, bestand: 40, zweiterPostenOhneLager: true));
    await oeffne(tester);

    await wartenAuf(tester, find.text('Aus dem Lager deckbar: 1 von 1 Posten'),
        warum: 'die Deckungs-Zeile');
    expect(find.text('Aus dem Lager deckbar: 1 von 2 Posten'), findsNothing);
    expect(find.textContaining('Anfahrt und Beratung: '), findsNothing,
        reason: 'die Zeile darf nicht als fehlend gemeldet werden');
  });

  testWidgets('an der Rechnung steht die Zeile nicht', (tester) async {
    // Dort fragt der Editor nach dem Abbuchen – zwei Auskünfte zum Lager
    // übereinander wären eine zuviel.
    await tester.runAsync(() => seede(menge: 50, bestand: 40, typ: 'invoice'));
    await oeffne(tester, typ: 'invoice');

    await wartenAuf(tester, find.text('+ Position hinzufügen'),
        warum: 'der Reiter mit den Posten');
    expect(find.textContaining('Aus dem Lager deckbar'), findsNothing);
  });
}
