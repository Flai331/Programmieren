import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/invoice_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Editor für den dritten Dokumenttyp: eigene Nummer, eigene Wörter, und
/// ein Liefertermin anstelle des Zahlungsziels.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> zeigeEditor(WidgetTester tester, String typ,
      {List<Map<String, Object?>> vorhandene = const []}) async {
    // Unter 720 px legt der Editor die Live-Vorschau nicht daneben, und die
    // braucht dieser Test nicht. Nicht enger: die Testschrift `Ahem` setzt
    // jeden Buchstaben als Quadrat von Schriftgröße Breite, ein Knopf wie
    // „Weiter zu Absenderdaten“ ist damit doppelt so breit wie auf dem Gerät
    // und liefe über, ohne dass am Entwurf etwas falsch wäre.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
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
      for (final zeile in vorhandene) {
        await db.insert('invoices', zeile);
      }
    });

    await tester.pumpWidget(MaterialApp(home: InvoiceEditScreen(documentType: typ)));
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Öffnet den vierten Reiter – den mit den Belegdaten. Er heißt wie das
  /// Dokument, und `TabBarView` baut ihn erst, wenn er dran ist.
  Future<void> oeffneBelegReiter(WidgetTester tester, String typ) async {
    await tester.tap(find.widgetWithText(Tab, InvoiceModel.labelFor(typ)));
    await tester.pumpAndSettle();
  }

  testWidgets('die Bestellung bekommt Bestellnummer und Liefertermin',
      (tester) async {
    await zeigeEditor(tester, 'order');
    await wartenAuf(tester, find.text('Neue Bestellung'),
        warum: 'die Kopfzeile des Editors');

    await oeffneBelegReiter(tester, 'order');

    expect(find.text('Bestellnummer'), findsOneWidget);
    expect(find.text('Liefertermin'), findsOneWidget);
    expect(find.text('Zahlungsziel (Tage)'), findsNothing,
        reason: 'eine Bestellung wird nicht bezahlt, sondern geliefert');
    expect(find.text('Bestelldaten'), findsOneWidget,
        reason: 'die Überschrift des Abschnitts');
  });

  testWidgets('die Nummer der Bestellung fängt mit BE- an', (tester) async {
    await zeigeEditor(tester, 'order', vorhandene: [
      // Eine Rechnung mit laufender Nummer 7: die Bestellung darf davon
      // nichts erben, sie zählt für sich.
      {
        'id': 're-7',
        'invoice_number': 'RE-2026-007',
        'company_id': 'firma-1',
        'customer_id': 'kunde-1',
        'date': '2026-11-20T00:00:00.000',
        'payment_terms': 14,
        'tax_rate': 7.0,
        'subtotal': 10.0,
        'vat': 0.0,
        'total': 10.0,
        'synced': 0,
        'status': 'draft',
        'document_type': 'invoice',
        'created_at': '2026-11-20T09:00:00.000',
      },
    ]);
    await wartenAuf(tester, find.text('Neue Bestellung'));
    await oeffneBelegReiter(tester, 'order');

    expect(find.text('BE-2026-001'), findsOneWidget);
  });

  testWidgets('die Rechnung behält Zahlungsziel und heißt „Neue Rechnung"',
      (tester) async {
    await zeigeEditor(tester, 'invoice');
    // „Neues Rechnung" stand hier bis Build 21 – der Artikel kam aus dem
    // Angebot.
    await wartenAuf(tester, find.text('Neue Rechnung'),
        warum: 'die Kopfzeile des Editors');

    await oeffneBelegReiter(tester, 'invoice');

    expect(find.text('Zahlungsziel (Tage)'), findsOneWidget);
    expect(find.text('Liefertermin'), findsNothing,
        reason: 'eine Rechnung hat ein Zahlungsziel, kein Lieferziel');
    expect(find.text('Rechnungsnummer'), findsOneWidget);
  });

  testWidgets('das Angebot heißt „Neues Angebot"', (tester) async {
    await zeigeEditor(tester, 'quote');
    await wartenAuf(tester, find.text('Neues Angebot'));

    await oeffneBelegReiter(tester, 'quote');
    expect(find.text('Angebotsnummer'), findsOneWidget);
    expect(find.text('AN-2026-001'), findsOneWidget);
  });
}
