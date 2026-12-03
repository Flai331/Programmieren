import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Was auf einer Lagerzeile steht – und was nicht mehr.
///
/// Auf dem schmalen Handy stand die Fehlmenge am Ende des Untertitels und
/// wurde abgeschnitten („… · es fehlen 5…"), während rechts daneben
/// „min. 5 Stk" Platz hatte. Dieselbe Falle bei der Versprochen-Zeile:
/// „60 Gläser · 5 Kartons ver…". Hier steht fest, dass beides wieder ganz
/// dasteht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 8, 1, 10);

  /// Ein Posten mit Bestand – und wahlweise eine Bestellung darauf.
  Future<void> seede({
    double bestand = 0,
    double? mindest = 5,
    int versprochen = 0,
    String name = '',
    String kategorie = StockCategories.honey,
  }) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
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

    await datenbank.insertStockItem(StockItemModel(
      id: 'p1',
      name: name,
      category: kategorie,
      unit: StockCategories.piece,
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      minQuantity: mindest,
      createdAt: jetzt,
    ));
    if (bestand != 0) {
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'm1',
        itemId: 'p1',
        date: jetzt,
        quantity: bestand,
        reason: StockReasons.bottling,
        createdAt: jetzt,
      ));
    }

    if (versprochen > 0) {
      await datenbank.insertCustomer(CustomerModel(
        id: 'k1',
        name: 'Bäckerei Krume',
        street: 'Mühlenweg 3',
        city: 'Soltau',
        zipcode: '29614',
        createdAt: jetzt,
      ));
      await datenbank.insertOrder(OrderModel(
        id: 'b1',
        customerId: 'k1',
        wantedBy: jetzt.add(const Duration(days: 7)),
        createdAt: jetzt,
      ));
      await datenbank.replaceOrderItems('b1', [
        OrderItemModel(
          id: 'b1-z1',
          orderId: 'b1',
          variety: HoneyVarieties.summer,
          jarSizeG: 500,
          jars: versprochen,
          createdAt: jetzt,
        ),
      ]);
    }
  }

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

  Future<void> zeige(WidgetTester tester) async {
    // Das Testbild ist schmal und die Testschrift quadratisch – genau
    // darum geht es hier.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1100, 2400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: StockScreen()));
    await tester.pump();
  }

  group('Die Zahl rechts an der Zeile', () {
    testWidgets('knapp: die Fehlmenge steht da, nicht der Mindestbestand',
        (tester) async {
      await tester.runAsync(() => seede(bestand: 0, mindest: 5));
      await zeige(tester);

      await wartenAuf(tester, find.text('es fehlen 5 Stk'),
          warum: 'die Fehlmenge');
      expect(find.text('min. 5 Stk'), findsNothing,
          reason: 'Wer knapp ist, kennt seinen Mindestbestand – er braucht '
              'die Zahl, die auf den Einkaufszettel kommt');
    });

    testWidgets('genug da: der Mindestbestand steht da', (tester) async {
      await tester.runAsync(() => seede(bestand: 40, mindest: 5));
      await zeige(tester);

      await wartenAuf(tester, find.text('min. 5 Stk'),
          warum: 'der Mindestbestand');
      expect(find.textContaining('es fehlen'), findsNothing);
    });
  });

  group('Der Untertitel', () {
    testWidgets('zeigt die Warengruppe, solange alle Gruppen dastehen',
        (tester) async {
      await tester.runAsync(
          () => seede(bestand: 40, name: 'Blütenhonig'));
      await zeige(tester);

      await wartenAuf(tester, find.text('Honig · 500 g · Sommerblüte'),
          warum: 'der Untertitel mit Warengruppe');
    });

    testWidgets('lässt sie weg, sobald nach ihr gefiltert wird',
        (tester) async {
      await tester.runAsync(
          () => seede(bestand: 40, name: 'Blütenhonig'));
      await zeige(tester);

      await wartenAuf(tester, find.text('Honig · 500 g · Sommerblüte'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Honig'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('500 g · Sommerblüte'), findsOneWidget,
          reason: 'In einer Liste aus einer Warengruppe steht sie in jeder '
              'Zeile und schiebt die Sorte heraus');
      expect(find.text('Honig · 500 g · Sommerblüte'), findsNothing);
    });
  });

  group('Die Versprochen-Zeile', () {
    testWidgets('steht kurz da – und „frei" an seiner Zahl', (tester) async {
      await tester.runAsync(() => seede(bestand: 106, versprochen: 60));
      await zeige(tester);

      await wartenAuf(tester, find.text('60 versprochen'),
          warum: 'das Versprochene, ohne Kartonzahl');
      // 106 − 60 = 46, und das sind drei volle Kartons und zehn lose.
      expect(find.text('46 frei · 3 Kartons + 10'), findsOneWidget);
    });

    testWidgets('mehr versprochen als da: „24 zu viel"', (tester) async {
      await tester.runAsync(() => seede(bestand: 0, versprochen: 24));
      await zeige(tester);

      await wartenAuf(tester, find.text('24 versprochen'));
      expect(find.text('24 zu viel'), findsOneWidget);
    });
  });
}
