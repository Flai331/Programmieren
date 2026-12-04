import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/stock_item_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Kunde am Abgang auf dem Posten-Bildschirm.
///
/// Beim Abgang kann man den Kunden wählen, an den die Ware geht. Hier steht:
/// der Knopf gibt es nur beim Abgang, die Wahl ist danach sichtbar und lässt
/// sich wieder entfernen, eine gebuchte Zeile nennt den Kunden in der
/// Herkunft – und eine Kennung ohne Kunden wird nicht zu einem Namen erfunden.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  const postenId = 'posten-1';
  const kundenId = 'kunde-1';
  const kundenName = 'Hofladen Meier';
  const notiz = 'Kasten Gläser';
  const wegKennung = 'k-geloescht';
  const knopfText = 'Kunde (optional)';
  final abgangDatum = DateTime(2026, 12, 3);

  /// Ein Posten mit einem Zugang und einem Abgang. Der Abgang trägt
  /// [abgangKunde] – und den Kunden selbst gibt es nur, wenn [mitKunde] gilt.
  Future<void> seede({
    String? abgangKunde = kundenId,
    bool mitKunde = true,
  }) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    if (mitKunde) {
      await datenbank.insertCustomer(CustomerModel(
        id: kundenId,
        name: kundenName,
        street: 'Bienenweg 4',
        zipcode: '12345',
        city: 'Wiesental',
        createdAt: DateTime(2026, 1, 1),
      ));
    }
    await datenbank.insertStockItem(StockItemModel(
      id: postenId,
      name: 'Leergläser 500 g',
      category: StockCategories.jars,
      unit: 'Stk',
      createdAt: DateTime(2026, 12, 1, 9),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-zugang',
      itemId: postenId,
      date: DateTime(2026, 12, 1),
      quantity: 60,
      reason: StockReasons.purchase,
      createdAt: DateTime(2026, 12, 1, 9),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-abgang',
      itemId: postenId,
      date: abgangDatum,
      quantity: -2,
      reason: StockReasons.sale,
      note: notiz,
      customerId: abgangKunde,
      createdAt: DateTime(2026, 12, 3, 17),
    ));
  }

  /// Ein Handy-Schirm, 360 breit. Die Wartschleife ist die aus dem
  /// Layout-Test: Der Bildschirm liest echte Daten, dafür braucht es echte
  /// Zeitscheiben, sonst bleibt das Rädchen stehen.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const MaterialApp(
      home: StockItemScreen(itemId: postenId),
    ));
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Die Liste baut ihre Zeilen erst beim Scrollen auf. Also bis zur Notiz
  /// scrollen – dann steht die Buchung da.
  Future<void> zurBuchung(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.textContaining(notiz),
      120,
      // Die Liste selbst ist der erste Scrollbereich im Baum.
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Öffnet den Abgang-Dialog über den Knopf in der Bestandskarte.
  Future<void> oeffneAbgang(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(OutlinedButton, 'Abgang'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Abgang buchen'), findsOneWidget,
        reason: 'der Abgang-Dialog muss offen sein, sonst prüft der Test ins '
            'Leere');
  }

  /// Wartet, bis [ziel] im Baum steht – der Kundenauswahl-Dialog lädt seine
  /// Liste aus der echten Datenbank.
  Future<void> wartenBis(WidgetTester tester, Finder ziel) async {
    for (var i = 0; i < 80; i++) {
      if (ziel.evaluate().isNotEmpty) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('A: im Abgang-Dialog steht der Knopf „Kunde (optional)"',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await oeffneAbgang(tester);

    expect(find.widgetWithText(OutlinedButton, knopfText), findsOneWidget,
        reason: 'beim Abgang lässt sich der Kunde wählen');
    expect(tester.takeException(), isNull);
  });

  testWidgets('A: nach der Wahl steht der Kundenname am Knopf, darunter '
      '„Kunde entfernen"', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await oeffneAbgang(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, knopfText));
    await tester.pump(const Duration(milliseconds: 400));
    await wartenBis(tester, find.widgetWithText(ListTile, kundenName));
    expect(find.widgetWithText(ListTile, kundenName), findsOneWidget,
        reason: 'der Kundenauswahl-Dialog zeigt den Kunden aus dem Adressbuch');

    await tester.tap(find.widgetWithText(ListTile, kundenName));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.widgetWithText(OutlinedButton, kundenName), findsOneWidget,
        reason: 'der Knopf trägt jetzt den gewählten Namen');
    expect(find.widgetWithText(OutlinedButton, knopfText), findsNothing);
    expect(find.text('Kunde entfernen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A: „Kunde entfernen" setzt die Wahl zurück auf „Kunde (optional)"',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await oeffneAbgang(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, knopfText));
    await tester.pump(const Duration(milliseconds: 400));
    await wartenBis(tester, find.widgetWithText(ListTile, kundenName));
    await tester.tap(find.widgetWithText(ListTile, kundenName));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Kunde entfernen'), findsOneWidget);

    await tester.tap(find.text('Kunde entfernen'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.widgetWithText(OutlinedButton, knopfText), findsOneWidget,
        reason: 'ohne Kunde steht wieder die Vorgabe am Knopf');
    expect(find.text('Kunde entfernen'), findsNothing);
    expect(find.text(kundenName), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A: der gewählte Kunde landet an der gebuchten Zeile',
      (tester) async {
    // Die Wahl im Dialog nützt nichts, wenn sie beim Buchen liegen bleibt:
    // hier geht der Weg einmal ganz durch, vom Knopf bis in die Zeile.
    await tester.runAsync(seede);
    await oeffne(tester);
    await oeffneAbgang(tester);

    // Das Mengenfeld im Dialog, nicht die Felder des Bildschirms dahinter.
    await tester.enterText(
        find
            .descendant(
                of: find.byType(AlertDialog), matching: find.byType(TextField))
            .first,
        '6');
    await tester.tap(find.widgetWithText(OutlinedButton, knopfText));
    await tester.pump(const Duration(milliseconds: 400));
    await wartenBis(tester, find.widgetWithText(ListTile, kundenName));
    await tester.tap(find.widgetWithText(ListTile, kundenName));
    await tester.pump(const Duration(milliseconds: 400));

    // Der Knopf im Dialog heißt wie der in der Bestandskarte – gemeint ist
    // der im Dialog, und das ist der einzige ElevatedButton darin.
    await tester.tap(find.widgetWithText(ElevatedButton, 'Abgang'));
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.text('Abgang buchen').evaluate().isEmpty) break;
    }

    final zeilen = await tester.runAsync(() async =>
        (await datenbank.getStockMovements(postenId))
            .where((b) => b.quantity == -6)
            .toList());
    expect(zeilen, hasLength(1),
        reason: 'der Abgang über 6 Stück muss gebucht sein');
    expect(zeilen!.single.customerId, kundenId,
        reason: 'die Wahl aus dem Dialog steht an der Buchung');
    expect(tester.takeException(), isNull);
  });

  testWidgets('B: im Zugang-Dialog gibt es keinen Kundenknopf', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Zugang'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Zugang buchen'), findsOneWidget,
        reason: 'der Zugang-Dialog muss offen sein, sonst prüft der Test ins '
            'Leere');

    expect(find.widgetWithText(OutlinedButton, knopfText), findsNothing,
        reason: 'ein Zugang kommt von einem Lieferanten, nicht von einem '
            'Kunden');
    expect(find.textContaining('Kunde'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('C: eine Abgangszeile mit Kunde nennt ihn in der Herkunft',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await zurBuchung(tester);

    final herkunft = find.textContaining(notiz);
    expect(herkunft, findsOneWidget);
    expect(
      tester.widget<Text>(herkunft).data,
      '${AppUtils.formatDate(abgangDatum)} · an $kundenName · $notiz',
      reason: 'die Herkunft zeigt Datum, Kunde und Notiz – in dieser Reihenfolge',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('D: eine Kennung ohne Kunden erscheint nicht und wird nicht '
      'erfunden', (tester) async {
    await tester.runAsync(
        () => seede(abgangKunde: wegKennung, mitKunde: false));
    await oeffne(tester);
    await zurBuchung(tester);

    final herkunft = find.textContaining(notiz);
    expect(herkunft, findsOneWidget);
    expect(
      tester.widget<Text>(herkunft).data,
      '${AppUtils.formatDate(abgangDatum)} · $notiz',
      reason: 'ohne Kunden steht weder die Kennung noch ein „an " da',
    );
    expect(find.textContaining(wegKennung), findsNothing,
        reason: 'die Kennung selbst wird nie angezeigt');
    expect(tester.takeException(), isNull);
  });
}
