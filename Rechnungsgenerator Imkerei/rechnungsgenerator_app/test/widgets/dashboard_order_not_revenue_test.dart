import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Der Wächter für den dritten Dokumenttyp.
///
/// Bestellungen liegen in derselben Tabelle wie Rechnungen und Angebote. Das
/// ist billig und richtig – die Felder sind dieselben –, hat aber eine
/// Gefahr: wer die Rechnungen über „nicht Angebot" aussortiert statt über
/// „ist Rechnung", zählt Bestellungen plötzlich mit. Heute hält der
/// Start-Bildschirm das über `== 'invoice'` ein. Dieser Test hält es fest, und
/// zwar am wirklichen Bildschirm statt an einer abgeschriebenen Rechnung.
///
/// Dass eine Bestellung auch keinen **Umsatz** macht, steht seit dem Umbau
/// des Start-Bildschirms in `test/services/revenue_service_test.dart`: Der
/// Umsatz wird hier nicht mehr gezeigt, gerechnet wird er weiter.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> zeigeStart(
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
        // Ohne das Schließen trägt der nächste Test seine Tabellen in
        // dieselbe Datenbank ein und scheitert an „table already exists".
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      einstellungen.databaseOverride = db;
      await einstellungen.load();
      for (final d in dokumente) {
        await db.insert('invoices', d);
      }
    });

    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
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

  testWidgets('eine Bestellung zählt nicht als gestellte Rechnung',
      (tester) async {
    // Beide tragen denselben Stand. Wer nach „nicht Angebot" aussortiert,
    // zählt hier zwei.
    await zeigeStart(tester, [
      dokumentZeile(
          id: 're-1',
          nummer: 'RE-2026-001',
          typ: 'invoice',
          stand: 'sent',
          summe: 119.0),
      dokumentZeile(
          id: 'best-1',
          nummer: 'BE-2026-001',
          typ: 'order',
          stand: 'sent',
          summe: 53.5),
    ]);

    await wartenAuf(tester, find.text('Rechnungen gestellt'),
        warum: 'die Zeile auf dem Start-Bildschirm');
    final zeile = find.ancestor(
        of: find.text('Rechnungen gestellt'), matching: find.byType(Row));
    expect(find.descendant(of: zeile.first, matching: find.text('1')),
        findsOneWidget,
        reason: 'die Bestellung wurde mitgezählt');
  });

  testWidgets('eine Bestellung ist keine offene Rechnung', (tester) async {
    await zeigeStart(tester, [
      dokumentZeile(
          id: 'best-1',
          nummer: 'BE-2026-001',
          typ: 'order',
          stand: 'open',
          summe: 53.5),
    ]);

    await wartenAuf(tester, find.text('Keine offenen Rechnungen'),
        warum: 'der Hinweis, dass keine Rechnung offen ist');

    expect(find.textContaining('BE-2026-001'), findsNothing,
        reason: 'die Bestellung steht in der Belegliste, nicht hier');
  });
}
