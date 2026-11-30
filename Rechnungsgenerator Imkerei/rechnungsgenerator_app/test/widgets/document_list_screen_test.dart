import 'package:beebrain/screens/invoice_list_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Die Belegliste: Rechnungen und Angebote – und **keine Bestellungen**.
///
/// Hier stand einmal ein dritter Umschalter „Bestellungen". Er zeigte die
/// alten Bestell-Belege, und ein Knopf darin legte neue davon an: Dokumente,
/// die in der Bestellliste nie auftauchten. Wer seine gerade gespeicherte
/// Bestellung suchte, suchte genau dort und fand nichts. Die Bestellungen
/// liegen jetzt auf einem Haufen in ihrer eigenen Liste, die alten Belege
/// mit – hier ist keine mehr.
///
/// Was von diesem Test übrig ist, prüft die Karte selbst: den Vermerk
/// „Abgerechnet", der nicht gespeichert ist, sondern abgelesen, und den Weg
/// zur Rechnung. Beides steht am **Angebot**, wo es erreichbar bleibt.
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
  final angebot = dokumentZeile(
      id: 'ang-1',
      nummer: 'AN-2026-001',
      typ: 'quote',
      stand: 'sent',
      summe: 53.5,
      liefertermin: '2026-12-06T00:00:00.000');
  final bestellBeleg = dokumentZeile(
      id: 'best-1',
      nummer: 'BE-2026-001',
      typ: 'order',
      stand: 'open',
      summe: 42.0);

  group('Bestellungen stehen hier nicht', () {
    testWidgets('der Umschalter hat nur Rechnungen und Angebote',
        (tester) async {
      await zeigeListe(tester, [rechnung]);
      await wartenAuf(tester, find.text('RE-2026-001'),
          warum: 'die Rechnung in der Liste');

      expect(find.text('Rechnungen'), findsOneWidget);
      expect(find.text('Angebote'), findsOneWidget);
      expect(find.text('Bestellungen'), findsNothing,
          reason: 'dieser Umschalter war die Falle: er führte zu den alten '
              'Belegen und legte neue davon an');
    });

    testWidgets('ein Bestell-Beleg erscheint in keinem der beiden Felder',
        (tester) async {
      await zeigeListe(tester, [rechnung, bestellBeleg, angebot]);
      await wartenAuf(tester, find.text('RE-2026-001'));

      expect(find.text('BE-2026-001'), findsNothing,
          reason: 'bei den Rechnungen hat die Bestellung nichts zu suchen');
      expect(find.text('Alle (1)'), findsOneWidget,
          reason: 'gezählt wird nur die Rechnung');

      await tester.tap(find.text('Angebote'));
      await tester.pumpAndSettle();

      expect(find.text('AN-2026-001'), findsOneWidget);
      expect(find.text('BE-2026-001'), findsNothing,
          reason: 'und bei den Angeboten auch nicht');
    });

    testWidgets('ein alter Weg mit „order" landet bei den Rechnungen',
        (tester) async {
      // Ein gespeicherter Weg oder ein alter Verweis könnte weiter 'order'
      // mitbringen. Ein Umschalter ohne gewähltes Feld wäre ein Bildschirm,
      // aus dem nichts herausführt – also die Rechnungsliste.
      await zeigeListe(tester, [rechnung, bestellBeleg], typ: 'order');
      await wartenAuf(tester, find.text('RE-2026-001'),
          warum: 'die Rechnungsliste als Ausweichweg');

      expect(find.text('BE-2026-001'), findsNothing);
      expect(find.text('Entwurf (1)'), findsOneWidget,
          reason: 'die Stände der Rechnung, nicht die einer Bestellung');
      expect(find.text('Offen (1)'), findsNothing,
          reason: '„offen" ist ein Bestellstand und gehört nicht hierher');
    });
  });

  group('Was an der Karte steht', () {
    testWidgets('„Abgerechnet" steht da, sobald eine Rechnung darauf zeigt',
        (tester) async {
      await zeigeListe(tester, [
        angebot,
        dokumentZeile(
            id: 're-7',
            nummer: 'RE-2026-007',
            typ: 'invoice',
            stand: 'draft',
            summe: 53.5,
            quelle: 'ang-1'),
      ], typ: 'quote');
      await wartenAuf(tester, find.text('AN-2026-001'));

      expect(find.text('Abgerechnet · RE-2026-007'), findsOneWidget);
    });

    testWidgets('ohne Rechnung steht „Abgerechnet" nicht da', (tester) async {
      await zeigeListe(tester, [
        angebot,
        // Eine Rechnung, die aus etwas anderem kam: sie darf dieses Angebot
        // nicht als abgerechnet erscheinen lassen.
        dokumentZeile(
            id: 're-8',
            nummer: 'RE-2026-008',
            typ: 'invoice',
            stand: 'draft',
            summe: 10.0,
            quelle: 'angebot-99'),
      ], typ: 'quote');
      await wartenAuf(tester, find.text('AN-2026-001'));

      expect(find.textContaining('Abgerechnet'), findsNothing);
    });

    testWidgets('der Liefertermin steht an der Karte, wenn einer da ist',
        (tester) async {
      await zeigeListe(tester, [angebot], typ: 'quote');
      await wartenAuf(tester, find.text('AN-2026-001'));

      expect(find.text('Liefertermin: 06.12.2026'), findsOneWidget);
    });

    testWidgets('das Angebot lässt sich umwandeln, die Rechnung nicht',
        (tester) async {
      await zeigeListe(tester, [angebot], typ: 'quote');
      await wartenAuf(tester, find.text('AN-2026-001'));
      expect(find.text('→ Rechnung'), findsOneWidget);

      await tester.tap(find.text('Rechnungen'));
      await tester.pumpAndSettle();
      expect(find.text('→ Rechnung'), findsNothing,
          reason: 'eine Rechnung in eine Rechnung umzuwandeln ergibt nichts');
    });
  });

  testWidgets('zwei Beschriftungen passen auf ein 360 px breites Gerät',
      (tester) async {
    // Das kleinste Handy, das noch gebaut wird. Läuft hier etwas über, bricht
    // der Test von selbst – Flutter wirft bei Überlauf einen Fehler.
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await zeigeListe(tester, [rechnung, angebot]);
    await wartenAuf(tester, find.text('RE-2026-001'));

    expect(find.text('Rechnungen'), findsOneWidget);
    expect(find.text('Angebote'), findsOneWidget);
  });
}
