import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/invoice_list_screen.dart';
import 'package:beebrain/screens/main_navigation_screen.dart';
import 'package:beebrain/screens/order_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/home_widget_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Eine gespeicherte Bestellung muss man wiederfinden.
///
/// Diese Tests gibt es wegen eines Fehlberichts aus Build 25: zwei
/// Bestellungen waren gespeichert – `INSERT [orders]`, `REPLACE
/// [order_items]`, beide ohne Fehler – und trotzdem hieß es, das Speichern
/// habe nicht geklappt. Es hatte geklappt; nur führte kein Weg dorthin.
///
/// Der Plus-Knopf hängt am Rechnungen-Tab, und nach dem Speichern landete
/// man wieder auf der Rechnungsliste, in der ein Merkzettel nie steht.
/// Daneben hießen zwei verschiedene Dinge „Bestellungen": ein Umschalter in
/// der Belegliste zeigte die alten Bestell-Belege, und wer dort suchte, fand
/// eine leere Liste. Dieser Umschalter ist weg – alle Bestellungen stehen
/// auf einem Haufen, die alten Belege mit.
///
/// Jeder dieser Tests hält einen der Wege offen, der letzte hält den
/// falschen zu.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Ohne diese Naht fragt die Navigationsleiste beim Start den
    // Android-Kanal nach einem wartenden Schnellknopf-Tipp, bekommt eine
    // MissingPluginException und schreibt eine Fehlermeldung – und die
    // legt einen echten Zeitgeber an, der den Test unter Last mit
    // „A Timer is still pending" scheitern lässt.
    HomeWidgetService.takeTapFn = () async => null;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Eine leere Datenbank auf v13 – und auf Wunsch ein Kunde darin.
  Future<Database> seede(WidgetTester tester, {bool mitKunde = true}) async {
    final db = await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 13));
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
      if (mitKunde) {
        await datenbank.insertCustomer(CustomerModel(
          id: 'kunde-1',
          name: 'Hofladen Meyer',
          street: 'Straße 2',
          zipcode: '54321',
          city: 'Stadt',
          createdAt: DateTime(2026, 1, 1),
        ));
      }
      return db;
    });
    return db!;
  }

  /// Wartet, bis etwas da ist, und lässt danach die Animation auslaufen.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 120; i++) {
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

  /// Das Fenster ist weit breiter als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt. Über das Aussehen auf dem Gerät sagen diese
  /// Tests deshalb nichts.
  void grossesFenster(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('nach dem Speichern steht die Bestellung in ihrer Liste',
      (tester) async {
    final db = await seede(tester);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));
    // Auf den Rechnungen-Tab, denn dort hängt der Plus-Knopf.
    await wartenAuf(tester, find.text('Rechng.'), warum: 'die Leiste');
    await tester.tap(find.text('Rechng.'));
    await wartenAuf(tester, find.text('Neu'), warum: 'der Plus-Knopf');

    await tester.tap(find.text('Neu'));
    await wartenAuf(tester, find.text('Neue Bestellung'),
        warum: 'die Auswahl im Plus-Knopf');
    await tester.tap(find.text('Neue Bestellung'));
    await wartenAuf(tester, find.text('Kunde auswählen'),
        warum: 'die Maske für eine neue Bestellung');

    await tester.tap(find.text('Kunde auswählen'));
    await wartenAuf(tester, find.text('Hofladen Meyer'), warum: 'der Kunde');
    await tester.tap(find.text('Hofladen Meyer'));
    await tester.pump(const Duration(milliseconds: 400));

    await tester.enterText(find.widgetWithText(TextField, 'Gläser'), '24');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));

    // Das ist der Kern: nicht zurück auf die Rechnungsliste, sondern in die
    // Liste, in der der Merkzettel steht – und eine Meldung, dass gespeichert
    // wurde.
    await wartenAuf(tester, find.text('offen (1)'),
        warum: 'die Bestellungen-Liste mit dem neuen Merkzettel');
    expect(find.text('✓ Bestellung gespeichert'), findsOneWidget,
        reason: 'ohne Rückmeldung schreibt man dieselbe Bestellung zweimal');
    expect(find.text('24 × Sommerblüte 500 g'), findsOneWidget);

    final zeilen = await tester.runAsync(() => db.query('orders'));
    expect(zeilen!.length, 1, reason: 'genau eine, nicht zwei');
  });

  testWidgets('abbrechen führt nirgendwo hin', (tester) async {
    final db = await seede(tester);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));
    await wartenAuf(tester, find.text('Rechng.'), warum: 'die Leiste');
    await tester.tap(find.text('Rechng.'));
    await wartenAuf(tester, find.text('Neu'), warum: 'der Plus-Knopf');
    await tester.tap(find.text('Neu'));
    await wartenAuf(tester, find.text('Neue Bestellung'),
        warum: 'die Auswahl im Plus-Knopf');
    await tester.tap(find.text('Neue Bestellung'));
    await wartenAuf(tester, find.text('Kunde auswählen'), warum: 'die Maske');

    await tester.pageBack();
    await wartenAuf(tester, find.text('Neu'),
        warum: 'die Rechnungsliste, auf der man war');

    expect(find.text('offen (0)'), findsNothing,
        reason: 'ein Abbruch öffnet keine Liste');
    expect(find.text('✓ Bestellung gespeichert'), findsNothing);
    final zeilen = await tester.runAsync(() => db.query('orders'));
    expect(zeilen, isEmpty);
  });

  testWidgets('in der Belegliste gibt es keine Bestellungen mehr',
      (tester) async {
    await seede(tester);
    grossesFenster(tester);

    // Hier stand einmal ein Hinweis, der erklärte, dass dieser Umschalter
    // die *alten* Belege zeigt, und ein Knopf, der in die richtige Liste
    // führte. Beides ist nicht verschwunden, sondern unnötig geworden: der
    // Umschalter ist weg, und mit ihm der Knopf, der ein neues altes
    // Bestell-Dokument anlegte. Genau das hält dieser Test fest.
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: InvoiceListScreen()),
    ));
    await wartenAuf(tester, find.text('Rechnungen'), warum: 'die Belegliste');

    expect(find.text('Bestellungen'), findsNothing,
        reason: 'der Umschalter, in dem man vergeblich suchte');
    expect(find.textContaining('Bestell-Belege'), findsNothing,
        reason: 'der Hinweis erklärte eine Verwechslung, die es nicht '
            'mehr gibt');
    expect(find.textContaining('Erste Bestellung erstellen'), findsNothing,
        reason: 'der einzige Knopf, der noch alte Bestell-Dokumente anlegte');
  });

  testWidgets('ohne Kunden ist die Auswahl keine Sackgasse', (tester) async {
    final db = await seede(tester, mitKunde: false);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrderEditScreen()));
    await wartenAuf(tester, find.text('Kunde auswählen'), warum: 'die Maske');
    await tester.tap(find.text('Kunde auswählen'));
    await wartenAuf(tester, find.text('Noch keine Kunden vorhanden.'),
        warum: 'das leere Adressbuch');

    await tester.tap(find.widgetWithText(TextButton, 'Neuer Kunde'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
        find.widgetWithText(TextField, 'Name'), 'Dorfladen Schmidt');
    await tester.enterText(find.widgetWithText(TextField, 'Ort'), 'Kleindorf');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Anlegen'));

    // Der neue Kunde steht auf dem Zettel, und der Zettel steht noch: man
    // musste die Maske nicht verlassen.
    //
    // Geprüft wird am Knopf der Maske, nicht mit `find.text`: das trifft
    // auch den getippten Text im Feld des Dialogs, und der Dialog steht
    // während seiner Schließ-Animation noch da. Eine Mutation, die den
    // neuen Kunden gar nicht zurückgibt, überlebte das.
    await wartenAuf(
        tester, find.widgetWithText(OutlinedButton, 'Dorfladen Schmidt'),
        warum: 'der neue Kunde auf dem Knopf der Maske');
    expect(find.text('Zeile dazu'), findsOneWidget,
        reason: 'die halb gefüllte Bestellung ist nicht verloren gegangen');
    expect(find.widgetWithText(TextField, 'Name'), findsNothing,
        reason: 'der Dialog ist zu');

    final kunden = await tester.runAsync(() => db.query('customers'));
    expect(kunden!.length, 1);
    expect(kunden.single['name'], 'Dorfladen Schmidt');
    expect(kunden.single['city'], 'Kleindorf');
    expect(kunden.single['customer_number'], isNotNull,
        reason: 'die Kundennummer vergibt die Datenbank, nicht der Dialog');
  });
}
