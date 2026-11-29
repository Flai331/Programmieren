import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/screens/main_navigation_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Die Bestellungen auf dem Start-Bildschirm.
///
/// Zwei Zahlen stehen hier nebeneinander, und sie sind absichtlich
/// verschieden: der Abschnitt zeigt die **offenen** Bestellungen, die Kachel
/// zählt **alle**. Die Kachel öffnet nämlich die ungefilterte Liste, und was
/// sie zählt, muss dort auch stehen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Legt die Datenbank an und gibt sie zurück – noch ohne Bildschirm.
  Future<void> seed(
    WidgetTester tester,
    List<Map<String, Object?>> dokumente,
  ) async {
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
      // Über das Modell, nicht roh: der Kundenname soll an der Zeile
      // stehen, und dafür muss ihn `getAllCustomers` auch lesen können.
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
    });
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Eine offene und eine abgerechnete Bestellung, dazu die Rechnung, die auf
  /// die zweite zeigt.
  List<Map<String, Object?>> zweiBestellungen() => [
        dokumentZeile(
            id: 'best-1',
            nummer: 'BE-2026-001',
            typ: 'order',
            stand: 'ready',
            summe: 53.5,
            liefertermin: '2026-12-06T00:00:00.000'),
        dokumentZeile(
            id: 'best-2',
            nummer: 'BE-2026-002',
            typ: 'order',
            stand: 'delivered',
            summe: 24.0),
        dokumentZeile(
            id: 're-9',
            nummer: 'RE-2026-009',
            typ: 'invoice',
            stand: 'sent',
            summe: 24.0,
            quelle: 'best-2',
            // Die Rechnung aus einer Bestellung erbt deren Termin – sie
            // zeigt ihn aber nicht, sondern ihr eigenes Datum.
            liefertermin: '2026-12-20T00:00:00.000'),
      ];

  group('Der Abschnitt „Offene Bestellungen"', () {
    testWidgets('zeigt die Bestellung mit ihrem Liefertermin',
        (tester) async {
      await seed(tester, zweiBestellungen());
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      // Nummer und Kundenname stehen in einem Text-Widget beieinander,
      // darum `textContaining`.
      await wartenAuf(tester, find.textContaining('BE-2026-001'),
          warum: 'die offene Bestellung');
      expect(find.text('Offene Bestellungen (1)'), findsOneWidget);
      // Genau so steht es an der Zeile – Nummer und Kunde zusammen. Der
      // Kundenname allein käme auch an der offenen Rechnung vor.
      expect(find.text('BE-2026-001  ·  Hofladen Meyer'), findsOneWidget,
          reason: 'der Kunde gehört an die Zeile');
      expect(find.text('Liefertermin: 06.12.2026'), findsOneWidget,
          reason: 'an der Bestellung zählt, wann die Ware beim Kunden ist');
      expect(find.text('Bereit'), findsOneWidget, reason: 'der Stand');
      expect(find.text('Liefertermin: 20.12.2026'), findsNothing,
          reason: 'die Rechnung erbt den Termin, zeigt aber ihr Datum');
      expect(find.text('20.11.2026'), findsWidgets,
          reason: 'und zwar dieses – sonst prüft die Zeile darüber nichts');
      expect(find.byTooltip('In Rechnung umwandeln'), findsOneWidget,
          reason: 'der Umwandeln-Knopf gehört an die offene Bestellung');
    });

    testWidgets('lässt die abgerechnete Bestellung weg', (tester) async {
      await seed(tester, zweiBestellungen());
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.textContaining('BE-2026-001'));
      // „Abgerechnet" ist abgeleitet: es gibt eine Rechnung, die auf best-2
      // zeigt. Darum ist die Bestellung hier fertig, obwohl ihr Stand
      // „geliefert" ist und niemand ihn weitergeschaltet hat.
      expect(find.textContaining('BE-2026-002'), findsNothing,
          reason: 'RE-2026-009 zeigt auf sie, damit ist sie erledigt');
    });

    testWidgets('sagt es, wenn keine offen ist', (tester) async {
      await seed(tester, [
        dokumentZeile(
            id: 'best-2',
            nummer: 'BE-2026-002',
            typ: 'order',
            stand: 'delivered',
            summe: 24.0),
        dokumentZeile(
            id: 're-9',
            nummer: 'RE-2026-009',
            typ: 'invoice',
            stand: 'sent',
            summe: 24.0,
            quelle: 'best-2'),
      ]);
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Keine offenen Bestellungen'),
          warum: 'der Hinweis im leeren Abschnitt');
      expect(find.text('Offene Bestellungen (0)'), findsOneWidget);
    });
  });

  group('Die Kachel „Bestellungen"', () {
    testWidgets('zählt alle, auch die abgerechnete', (tester) async {
      await seed(tester, zweiBestellungen());
      await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));

      await wartenAuf(tester, find.text('Bestellungen'),
          warum: 'die Kachel');
      final kachel = find.ancestor(
          of: find.text('Bestellungen'), matching: find.byType(Column));
      expect(find.descendant(of: kachel.first, matching: find.text('2')),
          findsOneWidget,
          reason: 'die Kachel öffnet die ungefilterte Liste – dort stehen '
              'beide Bestellungen, also muss sie auch beide zählen');
    });

    testWidgets('öffnet die Liste bei den Bestellungen', (tester) async {
      // Der ganze Weg, nicht nur der Rückruf: tippen, und in der Liste muss
      // die Bestellung stehen und keine Rechnung.
      await seed(tester, zweiBestellungen());
      await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));

      await wartenAuf(tester, find.text('Bestellungen'),
          warum: 'die Kachel auf dem Start-Bildschirm');
      await tester.tap(find.text('Bestellungen').first);
      await tester.pump(const Duration(milliseconds: 20));

      await wartenAuf(tester, find.text('BE-2026-002'),
          warum: 'die zweite Bestellung in der Liste');
      expect(find.text('BE-2026-001'), findsOneWidget);
      expect(find.text('RE-2026-009'), findsNothing,
          reason: 'die Liste steht bei den Bestellungen, nicht bei den '
              'Rechnungen');
    });

    testWidgets('und die Leiste holt die Rechnungen zurück', (tester) async {
      // Sonst bliebe der Dokumenttyp der Kachel hängen: wer danach unten auf
      // „Rechng." tippt, sähe weiter Bestellungen.
      await seed(tester, zweiBestellungen());
      await tester.pumpWidget(const MaterialApp(home: MainNavigationScreen()));

      await wartenAuf(tester, find.text('Bestellungen'),
          warum: 'die Kachel auf dem Start-Bildschirm');
      await tester.tap(find.text('Bestellungen').first);
      await tester.pump(const Duration(milliseconds: 20));
      await wartenAuf(tester, find.text('BE-2026-002'),
          warum: 'die Liste der Bestellungen');

      await tester.tap(find.text('Rechng.'));
      await tester.pump(const Duration(milliseconds: 20));

      await wartenAuf(tester, find.text('RE-2026-009'),
          warum: 'die Rechnung in der Liste');
      expect(find.text('BE-2026-002'), findsNothing,
          reason: 'die Leiste zeigt die Rechnungen, nicht die Bestellungen');
    });
  });
}
