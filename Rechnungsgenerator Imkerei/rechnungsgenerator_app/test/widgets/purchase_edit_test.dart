import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/purchase_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:beebrain/widgets/name_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// „Lieferung eintragen" – am Bildschirm.
///
/// Was gerechnet und gebucht wird, steht in `purchase_test`. Hier steht,
/// dass der Imker es mit dem Finger erreicht: Lieferant über die Auswahl,
/// zwei Posten, ein Betrag, speichern – und danach liegt die Ware im Lager.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final schluessel = GlobalKey<NavigatorState>();
  final jetzt = DateTime(2026, 3, 2, 9);

  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    for (final posten in [
      StockItemModel(
        id: 'glas',
        name: 'Glas 500 g',
        category: StockCategories.jars,
        unit: 'Stk',
        pricePerUnit: 0.34,
        createdAt: jetzt,
      ),
      StockItemModel(
        id: 'deckel',
        name: 'Deckel TO82',
        category: StockCategories.other,
        unit: 'Stk',
        createdAt: jetzt,
      ),
    ]) {
      await datenbank.insertStockItem(posten);
    }
    return db;
  }

  /// Wartet, bis etwas da ist – und lässt danach die Animation auslaufen.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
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

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 2400);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Lager')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => const PurchaseEditScreen(),
    ));
    // Gewartet wird auf den Schwebeknopf und nicht auf die Überschrift:
    // Die steht schon, während geladen wird, und der Test liefe los,
    // bevor Posten und Orte da sind.
    await wartenAuf(
        tester, find.widgetWithText(FloatingActionButton, 'Speichern'),
        warum: 'der geladene Bildschirm');
  }

  /// Eine Zeile füllen: Posten wählen, Menge und Preis tippen.
  Future<void> zeile(WidgetTester tester, int i,
      {required String posten, required String menge, String? preis}) async {
    await tester.tap(find.byType(DropdownButtonFormField<String>).at(i));
    await tester.pumpAndSettle();
    await tester.tap(find.text(posten).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Menge').at(i), menge);
    await tester.pump();
    if (preis != null) {
      await tester.enterText(
          find.widgetWithText(TextField, 'Preis je Stk (€)').at(i), preis);
      await tester.pump();
    }
  }

  testWidgets('zwei Posten eintragen und speichern', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    // Der Lieferant kommt über die Auswahl, nicht aus einem zweiten Feld.
    await tester.tap(find.byType(NamePickerField));
    await wartenAuf(
        tester, find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        warum: 'die Auswahl');
    await tester.enterText(
        find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        'Glashandel Nord');
    await tester.pump();
    await tester.tap(find.text('„Glashandel Nord" übernehmen'));
    await wartenAuf(tester, find.text('Glashandel Nord'),
        warum: 'der Name im Feld');

    await tester.enterText(
        find.widgetWithText(TextField, 'Betrag brutto (€)'), '452,20');
    await tester.pump();

    await zeile(tester, 0, posten: 'Glas 500 g', menge: '1000', preis: '0,38');
    await tester.tap(find.text('Zeile dazu'));
    await tester.pump();
    await zeile(tester, 1, posten: 'Deckel TO82', menge: '1000', preis: '0,06');

    // Die Zeilensumme steht neben dem Rechnungsbetrag – 440 € gegen
    // 452,20 €, der Rest ist Versand. Kein Gleichzwang.
    expect(find.textContaining('Zeilen ${AppUtils.formatCurrency(440)}'),
        findsOneWidget);
    expect(find.textContaining('Unterschied ${AppUtils.formatCurrency(12.20)}'),
        findsOneWidget);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));

    // Die Preise weichen von denen im Lager ab: die Rückfrage kommt.
    await wartenAuf(tester, find.text('Preis im Lager mitziehen?'),
        warum: 'die Rückfrage zum Lagerwert');
    await tester.tap(find.widgetWithText(TextButton, 'Nicht ändern'));
    await wartenAuf(tester, find.text('Lager'), warum: 'zurück im Lager');

    final einkauf = (await tester.runAsync(datenbank.getAllPurchases))!.single;
    expect(einkauf.supplier, 'Glashandel Nord');
    expect(einkauf.totalGross, 452.20);

    final buchungen = (await tester.runAsync(
        () => db.query('stock_movements', orderBy: 'item_id')))!;
    expect(buchungen, hasLength(2));
    expect(buchungen.first['item_id'], 'deckel');
    expect(buchungen.first['quantity'], 1000.0);
    expect(buchungen.last['item_id'], 'glas');

    // „Nicht ändern" heißt: der Lagerwert bleibt stehen.
    final glas = await tester.runAsync(() => datenbank.getStockItem('glas'));
    expect(glas?.pricePerUnit, 0.34);
  });

  testWidgets('ohne Betrag wird nicht gespeichert', (tester) async {
    // Der Betrag ist die Leitzahl: ohne ihn gäbe es keine Vorsteuer und
    // keine Ausgabe im Jahr, nur eine Zeile ohne Inhalt.
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('Der Betrag fehlt'),
        warum: 'die Meldung');

    expect(await tester.runAsync(datenbank.getAllPurchases), isEmpty);
  });

  testWidgets('der Preis zieht ins Lager mit, netto', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'Betrag brutto (€)'), '452,20');
    await tester.pump();
    // 19 % ist die Vorgabe nicht – der Satz wird gewählt.
    await tester.tap(find.text('19 %'));
    await tester.pump();
    await zeile(tester, 0,
        posten: 'Glas 500 g', menge: '1000', preis: '0,4522');

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Speichern'));
    await wartenAuf(tester, find.text('Preis im Lager mitziehen?'));
    // 0,4522 € brutto sind 0,38 € netto – das muss dastehen, nicht der
    // Rechnungspreis.
    expect(
      find.textContaining(
          '${AppUtils.formatCurrency(0.34)} → ${AppUtils.formatCurrency(0.38)}'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Übernehmen'));
    await wartenAuf(tester, find.text('Lager'), warum: 'zurück im Lager');

    final glas = await tester.runAsync(() => datenbank.getStockItem('glas'));
    expect(glas?.pricePerUnit, closeTo(0.38, 0.0001));
  });
}
