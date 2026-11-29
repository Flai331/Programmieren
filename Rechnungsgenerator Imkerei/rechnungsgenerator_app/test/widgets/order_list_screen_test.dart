import 'package:beebrain/screens/invoice_list_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Die Bestellung in der Liste: eigener Umschalter, eigene Stände, und der
/// Vermerk „Abgerechnet", der nicht gespeichert ist, sondern abgelesen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  Future<void> zeigeListe(
    WidgetTester tester,
    List<Map<String, Object?>> dokumente, {
    String typ = 'invoice',
  }) async {
    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 9));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        // Ohne das Schließen trägt der nächste Test seine Tabellen in
        // dieselbe Datenbank ein und scheitert an „table already exists".
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      for (final d in dokumente) {
        await db.insert('invoices', d);
      }
    });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: InvoiceListScreen(initialDocType: typ)),
    ));
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt; ohne
  /// `runAsync` käme die Abfrage in einem Widget-Test nie zurück.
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

  final rechnung = dokumentZeile(
      id: 're-1',
      nummer: 'RE-2026-001',
      typ: 'invoice',
      stand: 'draft',
      summe: 119.0);
  final bestellung = dokumentZeile(
      id: 'best-1',
      nummer: 'BE-2026-001',
      typ: 'order',
      stand: 'open',
      summe: 53.5,
      liefertermin: '2026-12-06T00:00:00.000');

  testWidgets('der dritte Umschalter zeigt die Bestellungen', (tester) async {
    await zeigeListe(tester, [rechnung, bestellung]);
    await wartenAuf(tester, find.text('RE-2026-001'),
        warum: 'die Rechnung in der Liste');
    expect(find.text('BE-2026-001'), findsNothing,
        reason: 'bei den Rechnungen hat die Bestellung nichts zu suchen');

    await tester.tap(find.text('Bestellungen'));
    await tester.pumpAndSettle();

    expect(find.text('BE-2026-001'), findsOneWidget);
    expect(find.text('RE-2026-001'), findsNothing);
  });

  testWidgets('die Bestellung zeigt ihre eigenen Stände', (tester) async {
    await zeigeListe(tester, [bestellung], typ: 'order');
    await wartenAuf(tester, find.text('BE-2026-001'),
        warum: 'die Bestellung in der Liste');

    // Die Stände der Bestellung als Filter, einer davon am Dokument selbst.
    expect(find.text('Offen (1)'), findsOneWidget);
    expect(find.text('Bereit (0)'), findsOneWidget);
    expect(find.text('Geliefert (0)'), findsOneWidget);
    expect(find.textContaining('Entwurf'), findsNothing,
        reason: 'der Entwurf ist ein Rechnungsstand und gehört nicht hierher');
    expect(find.text('Offen'), findsOneWidget,
        reason: 'der Stand am Dokument selbst');
  });

  testWidgets('der Liefertermin steht an der Bestellung', (tester) async {
    await zeigeListe(tester, [bestellung], typ: 'order');
    await wartenAuf(tester, find.text('BE-2026-001'));

    expect(find.text('Liefertermin: 06.12.2026'), findsOneWidget);
  });

  testWidgets('„Abgerechnet" steht da, sobald eine Rechnung darauf zeigt',
      (tester) async {
    await zeigeListe(tester, [
      bestellung,
      dokumentZeile(
          id: 're-7',
          nummer: 'RE-2026-007',
          typ: 'invoice',
          stand: 'draft',
          summe: 53.5,
          quelle: 'best-1'),
    ], typ: 'order');
    await wartenAuf(tester, find.text('BE-2026-001'));

    expect(find.text('Abgerechnet · RE-2026-007'), findsOneWidget);
  });

  testWidgets('ohne Rechnung steht „Abgerechnet" nicht da', (tester) async {
    await zeigeListe(tester, [
      bestellung,
      // Eine Rechnung, die aus etwas anderem kam: sie darf diese Bestellung
      // nicht als abgerechnet erscheinen lassen.
      dokumentZeile(
          id: 're-8',
          nummer: 'RE-2026-008',
          typ: 'invoice',
          stand: 'draft',
          summe: 10.0,
          quelle: 'angebot-99'),
    ], typ: 'order');
    await wartenAuf(tester, find.text('BE-2026-001'));

    expect(find.textContaining('Abgerechnet'), findsNothing);
  });

  testWidgets('die Bestellung lässt sich umwandeln, die Rechnung nicht',
      (tester) async {
    await zeigeListe(tester, [bestellung], typ: 'order');
    await wartenAuf(tester, find.text('BE-2026-001'));
    expect(find.text('→ Rechnung'), findsOneWidget);

    await tester.tap(find.text('Rechnungen'));
    await tester.pumpAndSettle();
    expect(find.text('→ Rechnung'), findsNothing,
        reason: 'eine Rechnung in eine Rechnung umzuwandeln ergibt nichts');
  });

  testWidgets('drei Beschriftungen passen auf ein 360 px breites Gerät',
      (tester) async {
    // Das kleinste Handy, das noch gebaut wird. Läuft hier etwas über, bricht
    // der Test von selbst – Flutter wirft bei Überlauf einen Fehler.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await zeigeListe(tester, [rechnung, bestellung]);
    await wartenAuf(tester, find.text('RE-2026-001'));

    expect(find.text('Rechnungen'), findsOneWidget);
    expect(find.text('Angebote'), findsOneWidget);
    expect(find.text('Bestellungen'), findsOneWidget);
  });
}
