import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/orders_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Knopf „ohne Rechnung erledigt" und das Blatt davor.
///
/// Seine Frage: „Es gibt auch Bestellungen, für die ich keine Rechnung
/// erzeugen muss." Den Haken gab es schon – aber er hieß nur „erledigt",
/// stand als dritter kleiner Textknopf hinter „Rechnung daraus machen" und
/// buchte nichts. Hier steht, dass er jetzt sagt, wofür er da ist, und dass
/// er vorlegt, bevor er bucht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Ein Merkzettel über 12 Gläser Sommerblüte und 6 Gläser Lindenhonig.
  ///
  /// Von der Sommerblüte liegen nur 4 im Lager – das ist der Fall, der im
  /// Blatt sichtbar werden muss. Der Lindenhonig wird im Lager gar nicht
  /// geführt und kann darum nicht gebucht werden.
  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 20));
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
    await datenbank.insertOrder(OrderModel(
      id: 'b1',
      customerId: 'kunde-1',
      createdAt: DateTime(2026, 11, 20, 9),
    ));
    await datenbank.replaceOrderItems('b1', [
      OrderItemModel(
        id: 'z1',
        orderId: 'b1',
        variety: HoneyVarieties.summer,
        jarSizeG: 500,
        jars: 12,
        sortOrder: 0,
        createdAt: DateTime(2026, 11, 20),
      ),
      OrderItemModel(
        id: 'z2',
        orderId: 'b1',
        variety: HoneyVarieties.lime,
        jarSizeG: 250,
        jars: 6,
        sortOrder: 1,
        createdAt: DateTime(2026, 11, 20),
      ),
    ]);
    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Sommerblüte 500 g',
      category: StockCategories.honey,
      unit: 'Stk',
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-1',
      itemId: 'lager-1',
      date: DateTime(2026, 10, 1),
      quantity: 4,
      reason: StockReasons.purchase,
      createdAt: DateTime(2026, 10, 1),
    ));
    return db;
  }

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

  /// Breit, weil die Testschrift jedes Zeichen als Quadrat setzt.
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

  /// Ein Augenblick mit echter Zeit – genug für eine Buchung, die nicht
  /// kommen soll. Ohne das hieße „nichts passiert" nur „noch nichts
  /// passiert", und ein Abbrechen, das doch abhakt, käme durch.
  Future<void> kurzWarten(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<double> bestand() async {
    final alle = await StockService(datenbank).loadBalances();
    return alle.firstWhere((b) => b.item.id == 'lager-1').quantity;
  }

  testWidgets('der Knopf sagt, wofür er da ist', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('ohne Rechnung erledigt'), findsOneWidget);
    expect(find.text('erledigt'), findsNothing,
        reason: '„erledigt" allein beantwortet seine Frage nicht');
  });

  testWidgets('das Blatt legt vor, was gebucht würde', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('ohne Rechnung erledigt'));
    await wartenAuf(tester, find.text('Ohne Rechnung vom Tisch'),
        warum: 'das Blatt');

    // Nur die Sommerblüte lässt sich buchen – und sie geht ins Minus.
    expect(find.textContaining('Sommerblüte 500 g · 12 Gläser'),
        findsOneWidget);
    expect(find.textContaining('liegen 4'), findsOneWidget);
    expect(find.textContaining('−8'), findsOneWidget);

    // Der Lindenhonig steht mit da, obwohl er nicht gebucht wird. Eine
    // Liste, die nur die Treffer zeigt, sieht aus wie eine vollständige.
    expect(find.textContaining('Linde 250 g · 6 Gläser'), findsOneWidget);
    expect(find.text('nicht im Lager geführt – wird nicht gebucht'),
        findsOneWidget);
  });

  testWidgets('Abbrechen hakt nichts ab und bucht nichts', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('ohne Rechnung erledigt'));
    await wartenAuf(tester, find.text('Abbrechen'), warum: 'das Blatt');
    await tester.tap(find.text('Abbrechen'));
    await kurzWarten(tester);

    expect(find.text('ohne Rechnung erledigt'), findsOneWidget,
        reason: 'der Merkzettel ist noch offen');
    expect(await tester.runAsync(bestand), 4);
    // Und zwar wirklich, nicht nur auf dem Schirm.
    final zettel = await tester.runAsync(() => datenbank.getOrder('b1'));
    expect(zettel!.isDone, isFalse);
  });

  testWidgets('Abhaken und buchen – und wieder zurück', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('ohne Rechnung erledigt'));
    await wartenAuf(tester, find.text('Abhaken und buchen'),
        warum: 'das Blatt');
    await tester.tap(find.text('Abhaken und buchen'));
    // Die Karte ist aus „offen" verschwunden – genau das soll der Haken
    // tun. Zu sehen ist sie unter „alle".
    await wartenAuf(tester, find.textContaining('alle ('),
        warum: 'der Filter');
    await tester.tap(find.textContaining('alle ('));
    await wartenAuf(tester, find.text('wieder offen'),
        warum: 'der abgehakte Merkzettel');

    expect(await tester.runAsync(bestand), -8,
        reason: 'die Gläser sind weg – auch wenn der Bestand ins Minus geht');

    // Und zurück: der Haken geht weg, die Gläser kommen wieder.
    await tester.tap(find.text('wieder offen'));
    await wartenAuf(tester, find.text('ohne Rechnung erledigt'),
        warum: 'der wieder offene Merkzettel');

    expect(await tester.runAsync(bestand), 4);
  });

  testWidgets('„nur abhaken" lässt das Lager in Ruhe', (tester) async {
    // Für den Fall, dass er die Gläser längst von Hand ausgebucht hat.
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('ohne Rechnung erledigt'));
    await wartenAuf(tester, find.text('nur abhaken, nichts buchen'),
        warum: 'das Blatt');
    await tester.tap(find.text('nur abhaken, nichts buchen'));
    await wartenAuf(tester, find.textContaining('alle ('),
        warum: 'der Filter');
    await tester.tap(find.textContaining('alle ('));
    await wartenAuf(tester, find.text('wieder offen'),
        warum: 'der abgehakte Merkzettel');

    expect(await tester.runAsync(bestand), 4);
  });
}
