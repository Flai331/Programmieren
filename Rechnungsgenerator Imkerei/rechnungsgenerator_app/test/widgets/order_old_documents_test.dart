import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/orders_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Die alten Bestell-Belege in der Bestellliste.
///
/// Sie standen in der Belegliste, hinter einem eigenen Umschalter. Wer dort
/// nach einer gerade gespeicherten Bestellung suchte, fand nichts – und der
/// Knopf in der leeren Liste legte noch so ein altes Dokument an. Jetzt
/// stehen alle Bestellungen an einem Ort: oben die Merkzettel, unten die
/// Belege, in ihrer eigenen Gruppe.
///
/// Umgeschrieben wird dabei nichts: Der Beleg behält Nummer, Preise und
/// Summe, und zum Ändern öffnet er seinen Editor.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Eine leere Datenbank mit einem Kunden – und den übergebenen Dokumenten
  /// als rohe Zeilen in `invoices`.
  Future<Database> seede(
    WidgetTester tester, {
    List<Map<String, Object?>> dokumente = const [],
    bool mitMerkzettel = false,
  }) async {
    final db = await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 16));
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

      await datenbank.insertCustomer(CustomerModel(
        id: 'kunde-1',
        name: 'Hofladen Meyer',
        street: 'Straße 2',
        zipcode: '54321',
        city: 'Stadt',
        createdAt: DateTime(2026, 1, 1),
      ));
      for (final d in dokumente) {
        await db.insert('invoices', d);
      }
      if (mitMerkzettel) {
        await datenbank.insertOrder(OrderModel(
          id: 'zettel-1',
          customerId: 'kunde-1',
          wantedBy: DateTime(2026, 12, 20),
          createdAt: DateTime(2026, 11, 20),
        ));
        await datenbank.replaceOrderItems('zettel-1', [
          OrderItemModel(
            id: 'zeile-1',
            orderId: 'zettel-1',
            variety: HoneyVarieties.summer,
            jarSizeG: 500,
            jars: 24,
            createdAt: DateTime(2026, 11, 20),
          ),
        ]);
      }
      return db;
    });
    return db!;
  }

  /// Das Fenster ist weit breiter als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt. Über das Aussehen auf dem Gerät sagen diese
  /// Tests nichts.
  void grossesFenster(WidgetTester tester) {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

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

  final beleg = dokumentZeile(
      id: 'best-1',
      nummer: 'BE-2026-001',
      typ: 'order',
      stand: 'ready',
      summe: 139.2,
      liefertermin: '2026-12-06T00:00:00.000');

  testWidgets('ohne alte Belege steht die Gruppe nicht da', (tester) async {
    await seede(tester, mitMerkzettel: true);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('offen (1)'), warum: 'der Merkzettel');

    expect(find.text('Frühere Bestell-Belege'), findsNothing,
        reason: 'eine Überschrift über nichts ist eine Frage ohne Antwort');
  });

  testWidgets('der alte Beleg steht in seiner Gruppe, mit allem, was er hat',
      (tester) async {
    await seede(tester, dokumente: [beleg]);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('Frühere Bestell-Belege'),
        warum: 'die Gruppe der alten Belege');

    expect(find.text('BE-2026-001 · Hofladen Meyer'), findsOneWidget);
    // Nur die Zahl: ob das Eurozeichen mit geschütztem Leerzeichen daneben
    // steht, entscheidet die Währungsformatierung und nicht diese Karte.
    expect(find.textContaining('139,20'), findsOneWidget,
        reason: 'die Preise sind der Grund, warum er ein Beleg bleibt');
    expect(find.text('Bereit'), findsOneWidget,
        reason: 'sein eigener Stand, mit seinem eigenen Wort');
    expect(find.textContaining('Liefertermin 06.12.2026'), findsOneWidget);
  });

  testWidgets('Merkzettel und Beleg stehen im selben Bildschirm',
      (tester) async {
    await seede(tester, dokumente: [beleg], mitMerkzettel: true);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('Hofladen Meyer'),
        warum: 'die Karte des Merkzettels');

    // Das ist der Kern: ein Ort für Bestellungen, nicht zwei.
    expect(find.text('24 × Sommerblüte 500 g'), findsOneWidget,
        reason: 'der Merkzettel');
    expect(find.text('BE-2026-001 · Hofladen Meyer'), findsOneWidget,
        reason: 'der alte Beleg, auf demselben Bildschirm');
    expect(find.text('offen (2)'), findsOneWidget,
        reason: 'beide sind offene Bestellungen und zählen beide');
  });

  testWidgets('ein abgerechneter Beleg zählt nicht als offen', (tester) async {
    await seede(tester, dokumente: [
      beleg,
      dokumentZeile(
          id: 're-7',
          nummer: 'RE-2026-007',
          typ: 'invoice',
          stand: 'draft',
          summe: 139.2,
          quelle: 'best-1'),
    ]);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('offen (0)'),
        warum: 'die leeren offenen Bestellungen');

    expect(find.text('Frühere Bestell-Belege'), findsNothing,
        reason: 'abgerechnet heißt vom Tisch – unter „offen" steht er nicht');

    await tester.tap(find.textContaining('alle (1)'));
    await wartenAuf(tester, find.text('BE-2026-001 · Hofladen Meyer'),
        warum: 'der abgerechnete Beleg unter „alle"');
    expect(find.text('abgerechnet · RE-2026-007'), findsOneWidget,
        reason: 'abgelesen an der Rechnung, nicht gespeichert');
  });

  testWidgets('eine fremde Rechnung rechnet den Beleg nicht ab',
      (tester) async {
    await seede(tester, dokumente: [
      beleg,
      dokumentZeile(
          id: 're-8',
          nummer: 'RE-2026-008',
          typ: 'invoice',
          stand: 'draft',
          summe: 10.0,
          quelle: 'irgendwas-99'),
    ]);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('offen (1)'),
        warum: 'der Beleg, der weiter offen ist');

    expect(find.textContaining('abgerechnet'), findsNothing);
  });

  testWidgets('antippen öffnet den Beleg in seinem Editor', (tester) async {
    await seede(tester, dokumente: [beleg]);
    grossesFenster(tester);

    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    await wartenAuf(tester, find.text('BE-2026-001 · Hofladen Meyer'),
        warum: 'die Karte des Belegs');

    await tester.tap(find.text('BE-2026-001 · Hofladen Meyer'));
    // Die Kopfzeile des Editors trägt das Wort, das zum Dokumenttyp gehört.
    await wartenAuf(tester, find.text('Bestellung bearbeiten'),
        warum: 'der Beleg-Editor');
  });
}
