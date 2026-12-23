import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/invoice_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Der Knopf neben dem Nummernfeld: die Nummer noch einmal holen.
///
/// Wer die Nummer von Hand überschreibt und es sich anders überlegt, hatte
/// bis Build 105 keinen Weg zurück — er musste den Editor verlassen und neu
/// aufmachen. Geprüft wird:
///
/// * Der Knopf holt die **nächste freie** Nummer, auch wenn in der Zwischen-
///   zeit eine dazugekommen ist.
/// * Am **gespeicherten** Beleg steht er nicht: Die Nummer ist hinaus, und
///   zwei Belege mit derselben Nummer wären einer zu viel in der
///   Buchführung.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  /// Das Jahr, mit dem das Muster `RE-{JAHR}-{NR:3}` rechnet.
  final jahr = DateTime.now().year;

  Future<void> saee() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 9),
    );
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

    await datenbank.insertCompany(
      CompanyModel(
        id: 'firma-1',
        name: 'Imkerei zur Probe',
        email: '',
        street: 'Weg 1',
        city: 'Dorf',
        zipcode: '12345',
        phone: '',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    for (final nr in const ['001', '002']) {
      await db.insert(
        'invoices',
        dokumentZeile(
          id: 're-$nr',
          nummer: 'RE-$jahr-$nr',
          typ: 'invoice',
          stand: 'draft',
          summe: 10,
        ),
      );
    }
  }

  Future<void> oeffneEditor(WidgetTester tester, {String? belegId}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(saee);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Liste')),
      ),
    );
    schluessel.currentState!.push(
      MaterialPageRoute(builder: (_) => InvoiceEditScreen(invoiceId: belegId)),
    );
  }

  Future<void> wartenAuf(
    WidgetTester tester,
    Finder finder, {
    String? warum,
  }) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<void> laufenLassen(WidgetTester tester, {int runden = 40}) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Zum Rechnungs-Tab, wo Nummer und Datum stehen.
  Future<void> zumRechnungsTab(WidgetTester tester, String kopfzeile) async {
    await wartenAuf(tester, find.text(kopfzeile), warum: 'die Kopfzeile');
    await laufenLassen(tester);
    await tester.tap(find.widgetWithText(Tab, 'Rechnung'));
    await tester.pumpAndSettle();
  }

  /// Das Nummernfeld – ein schlichtes [TextField] mit Beschriftung, kein
  /// Formularfeld.
  Finder nummernFeld() => find.widgetWithText(TextField, 'Rechnungsnummer');

  String nummer(WidgetTester tester) =>
      tester.widget<TextField>(nummernFeld()).controller!.text;

  /// Lässt den Zeitgeber der Live-Vorschau auslaufen (700 ms) – sonst endet
  /// der Test mit „A Timer is still pending", ohne dass etwas kaputt wäre.
  Future<void> vorschauAuslaufen(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
  }

  testWidgets('der Knopf holt die nächste freie Nummer zurück', (tester) async {
    await oeffneEditor(tester);
    await zumRechnungsTab(tester, 'Neue Rechnung');

    expect(
      nummer(tester),
      'RE-$jahr-003',
      reason: 'zwei Belege stehen schon da',
    );

    await tester.enterText(nummernFeld(), 'von Hand verschrieben');
    await tester.pumpAndSettle();
    expect(nummer(tester), 'von Hand verschrieben');

    await tester.tap(find.byTooltip('Nummer neu holen'));
    await laufenLassen(tester);

    expect(
      nummer(tester),
      'RE-$jahr-003',
      reason: 'der Weg zurück, ohne den Editor zu verlassen',
    );
    await vorschauAuslaufen(tester);
  });

  testWidgets('der Knopf fragt die Datenbank neu', (tester) async {
    await oeffneEditor(tester);
    await zumRechnungsTab(tester, 'Neue Rechnung');
    expect(nummer(tester), 'RE-$jahr-003');

    // In der Zwischenzeit ist 003 vergeben worden – am Gerät etwa durch die
    // Schnellrechnung. Der Knopf darf keine gemerkte Zahl ausgeben.
    await tester.runAsync(() async {
      await db.insert(
        'invoices',
        dokumentZeile(
          id: 're-003',
          nummer: 'RE-$jahr-003',
          typ: 'invoice',
          stand: 'draft',
          summe: 10,
        ),
      );
    });

    await tester.tap(find.byTooltip('Nummer neu holen'));
    await laufenLassen(tester);

    expect(nummer(tester), 'RE-$jahr-004');
    await vorschauAuslaufen(tester);
  });

  testWidgets('am gespeicherten Beleg steht kein Knopf', (tester) async {
    await oeffneEditor(tester, belegId: 're-001');
    await zumRechnungsTab(tester, 'Rechnung bearbeiten');

    expect(nummer(tester), 'RE-$jahr-001');
    expect(
      find.byTooltip('Nummer neu holen'),
      findsNothing,
      reason:
          'die Nummer ist hinausgegangen – sie nachträglich zu ändern hieße, '
          'zwei Belege mit derselben Nummer unterwegs zu haben',
    );
    await vorschauAuslaufen(tester);
  });
}
