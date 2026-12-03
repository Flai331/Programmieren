import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/screens/order_edit_screen.dart';
import 'package:beebrain/screens/orders_screen.dart';
import 'package:beebrain/screens/stock_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Habe ich zu viel versprochen?" – an allen vier Orten.
///
/// Der Fall ist überall derselbe: **drei Bestellungen über je 20 Gläser,
/// 24 im Lager.** Jede einzelne Bestellung meldet „genug da" – die
/// Zeilenauskunft hält eine Bestellung gegen den ganzen Bestand. Erst
/// zusammengezogen sind es 60 gegen 24.
///
/// Diese Tests laufen am wirklichen Bildschirm und nicht an einer
/// abgeschriebenen Rechnung: Die Zahl stimmt erst, wenn sie auch dasteht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 8, 1, 10);

  /// Legt das Lager an und so viele Bestellungen, wie [bestellungen] sagt.
  ///
  /// [imLager] ist der Bestand in Gläsern, [bestellungen] die Gläserzahl je
  /// Merkzettel – `[20, 20, 20]` ist der Fall, um den es geht.
  Future<void> seede({
    double imLager = 24,
    List<int> bestellungen = const [20, 20, 20],
    bool mitAltemBeleg = false,
    bool lagerposten = true,
  }) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 19));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      CartonSizes.useDefaults();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();

    await datenbank.insertCustomer(CustomerModel(
      id: 'k1',
      name: 'Bäckerei Krume',
      street: 'Mühlenweg 3',
      city: 'Soltau',
      zipcode: '29614',
      createdAt: jetzt,
    ));

    if (lagerposten) {
      await datenbank.insertStockItem(StockItemModel(
        id: 'p1',
        name: '',
        category: StockCategories.honey,
        unit: 'Stück',
        variety: HoneyVarieties.summer,
        jarSizeG: 500,
        createdAt: jetzt,
      ));
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'm1',
        itemId: 'p1',
        date: jetzt,
        quantity: imLager,
        reason: StockReasons.bottling,
        createdAt: jetzt,
      ));
    }

    for (var i = 0; i < bestellungen.length; i++) {
      final id = 'b${i + 1}';
      await datenbank.insertOrder(OrderModel(
        id: id,
        customerId: 'k1',
        wantedBy: jetzt.add(const Duration(days: 7)),
        createdAt: jetzt,
      ));
      await datenbank.replaceOrderItems(id, [
        OrderItemModel(
          id: '$id-z1',
          orderId: id,
          variety: HoneyVarieties.summer,
          jarSizeG: 500,
          jars: bestellungen[i],
          createdAt: jetzt,
        ),
      ]);
    }

    if (mitAltemBeleg) {
      await db.insert('invoices', {
        'id': 'be-alt',
        'invoice_number': 'BE-2026-001',
        'company_id': 'f1',
        'customer_id': 'k1',
        'date': jetzt.toIso8601String(),
        'payment_terms': 14,
        'tax_rate': 7.0,
        'subtotal': 100.0,
        'vat': 7.0,
        'total': 107.0,
        'document_type': 'order',
        'status': 'draft',
        'created_at': jetzt.toIso8601String(),
      });
    }
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die
  /// in einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 150; i++) {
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

  void grosserSchirm(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 3400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> zeige(WidgetTester tester, Widget schirm) async {
    grosserSchirm(tester);
    await tester.pumpWidget(MaterialApp(home: schirm));
    await tester.pump();
  }

  group('Die Bestellliste zieht die Versprechen zusammen', () {
    testWidgets('Drei Bestellungen über je 20 bei 24 im Lager: 36 zu viel',
        (tester) async {
      await tester.runAsync(seede);
      await zeige(tester, const OrdersScreen());

      await wartenAuf(tester, find.text('Versprochen und frei'),
          warum: 'die Karte über der Liste');

      // Die Zahl, die vorher nirgends stand.
      expect(find.text('36 zu viel'), findsOneWidget);
      expect(find.text('60 Gläser'), findsOneWidget,
          reason: 'Insgesamt versprochen, in der Kopfzeile');
      expect(
          find.textContaining(
              '60 Gläser · 5 Kartons versprochen · 24 Gläser · 2 Kartons'),
          findsOneWidget,
          reason: 'Woraus sich die Zahl ergibt, steht mit da');
    });

    testWidgets('Reicht der Bestand, steht da, wieviel frei bleibt',
        (tester) async {
      await tester.runAsync(() => seede(imLager: 72));
      await zeige(tester, const OrdersScreen());

      await wartenAuf(tester, find.text('Versprochen und frei'));
      expect(find.text('12 frei · 1 Karton'), findsOneWidget);
      expect(find.textContaining('zu viel'), findsNothing);
    });

    testWidgets('Ohne Bestellungen steht die Karte nicht da', (tester) async {
      await tester.runAsync(() => seede(bestellungen: const []));
      await zeige(tester, const OrdersScreen());

      // Erst warten, bis der Bildschirm fertig geladen hat – sonst prüft
      // der Test das Rädchen.
      await wartenAuf(tester, find.text('Keine offenen Bestellungen.'),
          warum: 'die leere Liste');
      expect(find.text('Versprochen und frei'), findsNothing,
          reason: 'Ohne Zusagen gibt es nichts gegenzurechnen');
    });

    testWidgets('Der alte Bestell-Beleg wird genannt, nicht verschwiegen',
        (tester) async {
      // Seine Posten sind Freitext mit Preis; Sorte und Größe ließen sich
      // nur raten. Eine Summe, die zu klein ist und sich vollständig gibt,
      // wäre schlimmer als keine.
      await tester.runAsync(() => seede(mitAltemBeleg: true));
      await zeige(tester, const OrdersScreen());

      await wartenAuf(tester, find.text('Versprochen und frei'));
      expect(find.textContaining('nicht mitgerechnet'), findsOneWidget);
    });

    testWidgets('Ohne alten Beleg steht der Satz nicht da', (tester) async {
      await tester.runAsync(seede);
      await zeige(tester, const OrdersScreen());

      await wartenAuf(tester, find.text('Versprochen und frei'));
      expect(find.textContaining('nicht mitgerechnet'), findsNothing);
    });
  });

  group('Am Lagerposten', () {
    testWidgets('Neben dem Bestand steht, wieviel versprochen und frei ist',
        (tester) async {
      await tester.runAsync(seede);
      await zeige(tester, const StockScreen());

      // Am Lagerposten steht die kurze Form: Versprochenes und Freies
      // müssen nebeneinander passen.
      await wartenAuf(tester, find.text('60 versprochen'),
          warum: 'die Zeile am Lagerposten');
      expect(find.text('36 zu viel'), findsOneWidget);
    });

    testWidgets('Ohne Zusagen steht dort nichts – der Bestand genügt',
        (tester) async {
      await tester.runAsync(() => seede(bestellungen: const []));
      await zeige(tester, const StockScreen());

      await wartenAuf(tester, find.textContaining('Honig'),
          warum: 'der Lagerposten');
      expect(find.textContaining('versprochen'), findsNothing,
          reason: '„0 versprochen · 24 frei" wäre dieselbe Zahl zweimal');
    });
  });

  group('Auf dem Startbildschirm', () {
    testWidgets('Die Warnung steht da, ohne dass man sie sucht',
        (tester) async {
      await tester.runAsync(seede);
      await zeige(tester, const DashboardScreen());

      await wartenAuf(tester, find.text('Mehr versprochen als da (1)'),
          warum: 'der neue Abschnitt');
      expect(find.text('Sommerblüte 500 g'), findsOneWidget);
      expect(find.text('36 zu viel'), findsOneWidget);
    });

    testWidgets('Reicht es, warnt der Startbildschirm nicht', (tester) async {
      await tester.runAsync(() => seede(imLager: 72));
      await zeige(tester, const DashboardScreen());

      await wartenAuf(tester, find.textContaining('Offene Bestellungen'),
          warum: 'der geladene Startbildschirm');
      expect(find.textContaining('Mehr versprochen als da'), findsNothing);
    });
  });

  group('Beim Eintippen einer Bestellung', () {
    testWidgets('Was die anderen Bestellungen verplant haben, steht da',
        (tester) async {
      // Zwei fremde Bestellungen über je 20 bei 24 im Lager: Für die neue
      // Zeile sind vier übrig, auch wenn „24 von 12 da" beruhigend klingt.
      await tester.runAsync(() => seede(bestellungen: const [20, 20]));
      await zeige(tester, const OrderEditScreen());

      await wartenAuf(tester, find.text('Gläser'), warum: 'das Zahlenfeld');
      await tester.enterText(find.widgetWithText(TextField, 'Gläser'), '12');
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('mehr versprochen als da'), findsOneWidget,
          reason: '40 versprochen gegen 24 im Lager – 16 zu viel');
    });

    testWidgets('Die eigene Bestellung rechnet nicht gegen sich selbst',
        (tester) async {
      // Ändert man die Bestellung über 20 Gläser, dürfen ihre eigenen 20
      // nicht als „schon versprochen" dagegenstehen – sonst warnte der
      // Bildschirm vor genau der Bestellung, die man ansieht.
      await tester.runAsync(() => seede(bestellungen: const [20]));
      final order = OrderModel(id: 'b1', customerId: 'k1', createdAt: jetzt);
      await zeige(tester, OrderEditScreen(order: order));

      await wartenAuf(tester, find.text('Gläser'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('mehr versprochen als da'), findsNothing,
          reason: 'Die eigenen 20 sind ausgeklammert');
      expect(find.textContaining('nur noch'), findsNothing);
    });

    testWidgets('Reicht es nach den anderen, steht das ruhig da',
        (tester) async {
      await tester.runAsync(
          () => seede(imLager: 100, bestellungen: const [20, 20]));
      await zeige(tester, const OrderEditScreen());

      await wartenAuf(tester, find.text('Gläser'));
      await tester.enterText(find.widgetWithText(TextField, 'Gläser'), '12');
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('nach den anderen Bestellungen'),
          findsOneWidget);
      expect(find.textContaining('zu viel'), findsNothing);
    });

    testWidgets('Ohne fremde Zusagen sagt die zweite Zeile nichts',
        (tester) async {
      // Dann ist „frei" dieselbe Zahl wie „da", und die steht schon
      // darüber. Dieselbe Zahl zweimal ist kein Hinweis.
      await tester.runAsync(() => seede(bestellungen: const []));
      await zeige(tester, const OrderEditScreen());

      await wartenAuf(tester, find.text('Gläser'));
      await tester.enterText(find.widgetWithText(TextField, 'Gläser'), '12');
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('nach den anderen Bestellungen'),
          findsNothing);
      expect(find.textContaining('nur noch'), findsNothing);
    });
  });
}
