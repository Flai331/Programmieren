import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Wächter für den dritten Dokumenttyp.
///
/// Bestellungen liegen in derselben Tabelle wie Rechnungen und Angebote. Das
/// ist billig und richtig – die Felder sind dieselben –, hat aber eine
/// Gefahr: wer die Rechnungen über „nicht Angebot" aussortiert statt über
/// „ist Rechnung", zählt Bestellungen plötzlich als Umsatz. Heute hält der
/// Start-Bildschirm das über `== 'invoice'` ein. Dieser Test hält es fest, und
/// zwar am wirklichen Bildschirm statt an einer abgeschriebenen Rechnung.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Ein Dokument als rohe Zeile – so braucht der Test kein Modell
  /// nachzubauen und prüft genau das, was auf dem Gerät in der Tabelle steht.
  Map<String, Object?> zeile({
    required String id,
    required String nummer,
    required String typ,
    required String stand,
    required double summe,
  }) =>
      {
        'id': id,
        'invoice_number': nummer,
        'company_id': 'firma-1',
        'customer_id': 'kunde-1',
        'date': '2026-11-20T00:00:00.000',
        'payment_terms': 14,
        'tax_rate': 7.0,
        'subtotal': summe,
        'vat': 0.0,
        'total': summe,
        'synced': 0,
        'status': stand,
        'document_type': typ,
        'created_at': '2026-11-20T09:00:00.000',
      };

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

  testWidgets('eine Bestellung ist kein Umsatz', (tester) async {
    await zeigeStart(tester, [
      zeile(
          id: 're-1',
          nummer: 'RE-2026-001',
          typ: 'invoice',
          stand: 'paid',
          summe: 119.0),
      zeile(
          id: 'best-1',
          nummer: 'BE-2026-001',
          typ: 'order',
          stand: 'open',
          summe: 53.5),
    ]);

    // Erst warten, bis der Umsatz dasteht: danach ist der Bildschirm fertig
    // geladen und eine Abwesenheit unten heißt wirklich „kommt nicht vor".
    await wartenAuf(tester, find.text(AppUtils.formatCurrency(119.0)),
        warum: 'die Umsatz-Kachel mit 119 €');

    expect(find.text(AppUtils.formatCurrency(172.5)), findsNothing,
        reason: 'die Bestellung wurde zum Umsatz addiert');
  });

  testWidgets('eine Bestellung ist keine offene Rechnung', (tester) async {
    await zeigeStart(tester, [
      zeile(
          id: 'best-1',
          nummer: 'BE-2026-001',
          typ: 'order',
          stand: 'open',
          summe: 53.5),
    ]);

    await wartenAuf(tester, find.text('Keine offenen Rechnungen'),
        warum: 'der Hinweis, dass keine Rechnung offen ist');

    expect(find.text(AppUtils.formatCurrency(0)), findsWidgets,
        reason: 'ohne Rechnung ist der Umsatz null');
  });
}
