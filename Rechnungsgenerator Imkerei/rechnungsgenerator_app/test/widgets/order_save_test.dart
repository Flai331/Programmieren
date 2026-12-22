import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/invoice_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Was beim Speichern erhalten bleiben muss.
///
/// Der Editor baut beim Speichern ein **neues** Modell aus den Feldern; was
/// dort nicht abgeschrieben wird, ist weg. Das traf in dieser Reihe vier
/// Dinge: den Liefertermin, die Herkunft, den Barhaken und den abweichenden
/// Absender. Verliert eine aus einer Bestellung erzeugte Rechnung ihre
/// Herkunft, stünde die Bestellung nach dem ersten Bearbeiten wieder als
/// „nicht abgerechnet" da.
///
/// Barhaken und Absender fielen heraus, weil **Speichern** den Beleg ein
/// zweites Mal von Hand zusammensetzte, während **Speichern & Senden** und
/// die Vorschau ihn aus `_buildInvoiceFromFields` nahmen. Seit Build 92 ist
/// es eine Stelle für alle drei.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  /// Firma, Kunde, eine Bestellung mit einem Posten – und ein Lagerposten,
  /// der auf diesen Posten passt. Ohne den gäbe es nichts zu fragen, und der
  /// Test über das Lager bewiese nichts.
  Future<void> seedeAlles() async {
    db = await databaseFactory.openDatabase(inMemoryDatabasePath,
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

    await datenbank.insertCompany(CompanyModel(
      id: 'firma-1',
      name: 'Imkerei Otte',
      email: '',
      street: 'Weg 1',
      city: 'Dorf',
      zipcode: '12345',
      phone: '',
      createdAt: DateTime(2026, 1, 1),
    ));
    await datenbank.insertCustomer(CustomerModel(
      id: 'kunde-1',
      name: 'Hofladen Meyer',
      street: 'Straße 2',
      zipcode: '54321',
      city: 'Stadt',
      createdAt: DateTime(2026, 1, 1),
    ));
    await db.insert(
        'invoices',
        dokumentZeile(
          id: 'best-1',
          nummer: 'BE-2026-001',
          typ: 'order',
          stand: 'ready',
          summe: 27.5,
          liefertermin: '2026-12-06T00:00:00.000',
        ));
    await datenbank.insertInvoiceItem(InvoiceItemModel(
      id: 'p-1',
      invoiceId: 'best-1',
      description: 'Sommerblüte 500 g',
      quantity: 5,
      unit: 'Stk',
      price: 5.5,
      taxRate: 7,
      createdAt: DateTime(2026, 11, 20),
    ));
    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Sommerblüte 500 g',
      category: StockCategories.honey,
      unit: 'Stk',
      createdAt: DateTime(2026, 3, 1),
    ));
  }

  Future<void> oeffneEditor(WidgetTester tester, String kennung,
      {Future<void> Function()? zusaetzlich}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await seedeAlles();
      if (zusaetzlich != null) await zusaetzlich();
    });

    // Über einen eigenen Navigator, damit der Editor sich nach dem Speichern
    // schließen kann – er ruft `Navigator.pop`, und als einzige Seite einer
    // App hätte er keine, von der er wegkäme.
    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Liste')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => InvoiceEditScreen(invoiceId: kennung),
    ));
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      // Mit Dauer: `pump()` ohne sie stellt die Uhr des Tests nicht weiter,
      // der Seitenwechsel bliebe mitten in der Bewegung stehen – sichtbar,
      // aber nicht antippbar.
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  Future<Map<String, Object?>> zeile(WidgetTester tester, String id) async {
    late Map<String, Object?> gefunden;
    await tester.runAsync(() async {
      gefunden = (await db.query('invoices', where: 'id = ?', whereArgs: [id]))
          .single;
    });
    return gefunden;
  }

  /// Tippt auf „Speichern" – nachdem der Empfänger im Formular steht.
  ///
  /// Den lädt der Editor nach dem Aufbau nach. Tippt man vorher, bricht das
  /// Speichern mit „Empfänger-Name erforderlich" ab, die Zeile in der
  /// Datenbank bleibt die gesäte – und der Test wäre grün, ohne etwas
  /// geprüft zu haben.
  Future<void> tippeSpeichern(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Empfänger'));
    await tester.pumpAndSettle();
    await wartenAuf(tester, find.text('Hofladen Meyer'),
        warum: 'der Kunde im Formular');
    await tester.tap(find.byTooltip('Speichern'));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('die Bestellung behält Liefertermin und Stand', (tester) async {
    await oeffneEditor(tester, 'best-1');
    await wartenAuf(tester, find.text('Bestellung bearbeiten'),
        warum: 'die Kopfzeile des Editors');

    await tippeSpeichern(tester);

    final gespeichert = await zeile(tester, 'best-1');
    expect(gespeichert['updated_at'], isNotNull,
        reason: 'die gesäte Zeile hatte kein updated_at – steht da eines, '
            'ist wirklich gespeichert worden');
    expect(gespeichert['delivery_date'], startsWith('2026-12-06'),
        reason: 'der Termin stand im Feld und muss so zurückgeschrieben '
            'werden – nicht als „heute"');
    expect(gespeichert['status'], 'ready',
        reason: 'abgefüllt bleibt abgefüllt');
    expect(gespeichert['document_type'], 'order');
  });

  testWidgets('beim Speichern einer Bestellung fragt niemand nach dem Lager',
      (tester) async {
    await oeffneEditor(tester, 'best-1');
    await wartenAuf(tester, find.text('Bestellung bearbeiten'));

    await tippeSpeichern(tester);

    // Abgebucht wird einmal, von der Rechnung. Buchte die Bestellung mit,
    // ginge der Bestand doppelt ab – die Buchungen hängen an der Kennung des
    // Dokuments, und die Rechnung sieht die der Bestellung nicht.
    //
    // Gesucht wird der Dialog, nicht das Wort „Lager": das steht an der
    // Bestellung auch in der Deckungs-Zeile unter den Posten, und die ist
    // nur zum Ansehen.
    expect(find.text('Nicht buchen'), findsNothing,
        reason: 'der Knopf gehört allein in den Abbuchen-Dialog');
    expect(find.textContaining('abbuchen'), findsNothing,
        reason: 'und seine Überschrift auch');
  });

  testWidgets('die Rechnung aus der Bestellung behält ihre Herkunft',
      (tester) async {
    // Die Rechnung zur Bestellung – mit `source_id`, wie sie der
    // DocumentService anlegt.
    await oeffneEditor(tester, 're-1', zusaetzlich: () async {
      await db.insert(
          'invoices',
          dokumentZeile(
            id: 're-1',
            nummer: 'RE-2026-001',
            typ: 'invoice',
            stand: 'draft',
            summe: 27.5,
            quelle: 'best-1',
          ));
      await datenbank.insertInvoiceItem(InvoiceItemModel(
        id: 'p-2',
        invoiceId: 're-1',
        description: 'Sommerblüte 500 g',
        quantity: 5,
        unit: 'Stk',
        price: 5.5,
        taxRate: 7,
        createdAt: DateTime(2026, 11, 20),
      ));
    });
    await wartenAuf(tester, find.text('Rechnung bearbeiten'),
        warum: 'die Kopfzeile des Editors');

    await tippeSpeichern(tester);

    // Bei der Rechnung fragt das Lager – das ist die Gegenprobe zum Test
    // darüber. Weg damit, sonst hängt der Dialog im nächsten Schritt.
    await wartenAuf(tester, find.text('Nicht buchen'),
        warum: 'die Rückfrage, ob abgebucht werden soll');
    await tester.tap(find.text('Nicht buchen'));
    await tester.pumpAndSettle();

    final gespeichert = await zeile(tester, 're-1');
    expect(gespeichert['updated_at'], isNotNull,
        reason: 'sonst prüfte der Test die gesäte Zeile und nicht die '
            'gespeicherte');
    expect(gespeichert['source_id'], 'best-1',
        reason: 'ohne die Herkunft stünde die Bestellung wieder als '
            'nicht abgerechnet da');
  });

  /// Eine Rechnung, die schon bar bezahlt ist und von einer abweichenden
  /// Anschrift kommt. Beides steht in Feldern des Editors; beides muss das
  /// Speichern überstehen, ohne dass jemand es noch einmal antippt.
  Future<void> saeheBarRechnung() async {
    await datenbank.insertSender(SenderModel(
      id: 'abs-1',
      name: 'Honighof am Moor',
      street: 'Moorweg 3',
      zipcode: '27777',
      city: 'Ganderkesee',
      createdAt: DateTime(2026, 2, 1),
    ));
    await db.insert(
        'invoices',
        dokumentZeile(
          id: 're-bar',
          nummer: 'RE-2026-002',
          typ: 'invoice',
          stand: 'paid',
          summe: 27.5,
          absender: 'abs-1',
          barBezahlt: 1,
        ));
    await datenbank.insertInvoiceItem(InvoiceItemModel(
      id: 'p-3',
      invoiceId: 're-bar',
      description: 'Sommerblüte 500 g',
      quantity: 5,
      unit: 'Stk',
      price: 5.5,
      taxRate: 7,
      createdAt: DateTime(2026, 11, 20),
    ));
  }

  /// Speichern, danach die Lager-Rückfrage wegtippen (bei der Rechnung kommt
  /// sie immer) und die Zeile zurücklesen.
  Future<Map<String, Object?>> speichereUndLies(
      WidgetTester tester, String id) async {
    await tippeSpeichern(tester);
    await wartenAuf(tester, find.text('Nicht buchen'),
        warum: 'die Rückfrage, ob abgebucht werden soll');
    await tester.tap(find.text('Nicht buchen'));
    await tester.pumpAndSettle();
    return zeile(tester, id);
  }

  testWidgets('eine bar bezahlte Rechnung bleibt bar bezahlt', (tester) async {
    // Bis Build 92 war der Haken nach dem Speichern weg und der Stand fiel
    // zurück: auf dem nächsten Ausdruck stand dann wieder die
    // Bankverbindung, obwohl das Geld längst da war.
    await oeffneEditor(tester, 're-bar', zusaetzlich: saeheBarRechnung);
    await wartenAuf(tester, find.text('Rechnung bearbeiten'),
        warum: 'die Kopfzeile des Editors');

    final gespeichert = await speichereUndLies(tester, 're-bar');

    expect(gespeichert['updated_at'], isNotNull,
        reason: 'sonst prüfte der Test die gesäte Zeile');
    expect(gespeichert['cash_paid'], 1,
        reason: 'der Haken stand im Feld und muss zurückgeschrieben werden');
    expect(gespeichert['status'], 'paid',
        reason: 'bar bezahlt heißt bezahlt – kein Rückfall auf Entwurf');
  });

  testWidgets('die abweichende Absenderanschrift bleibt stehen',
      (tester) async {
    // Ein Beleg, der unter einer anderen Anschrift hinausgeht, ging nach dem
    // Speichern wieder unter der Betriebsanschrift hinaus – ohne dass etwas
    // darauf hinwies.
    await oeffneEditor(tester, 're-bar', zusaetzlich: saeheBarRechnung);
    await wartenAuf(tester, find.text('Rechnung bearbeiten'));

    final gespeichert = await speichereUndLies(tester, 're-bar');

    expect(gespeichert['sender_id'], 'abs-1',
        reason: 'sonst stünde auf dem Beleg eine andere Anschrift als vorher');
  });

  testWidgets('ohne Nummer wird nicht gespeichert, sondern nachgefragt',
      (tester) async {
    // Bis Build 92 schrieb der Editor bei leerem Feld „RE-2024-001" auf den
    // Beleg – eine erfundene Nummer, die mit dem Muster des Betriebs nichts
    // zu tun hat und zweimal vergeben sein kann.
    await oeffneEditor(tester, 're-bar', zusaetzlich: saeheBarRechnung);
    await wartenAuf(tester, find.text('Rechnung bearbeiten'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(Tab, 'Rechnung'));
    await tester.pumpAndSettle();
    await wartenAuf(tester, find.text('RE-2026-002'),
        warum: 'die Nummer im Formular');
    await tester.enterText(find.widgetWithText(TextField, 'RE-2026-002'), '');
    await tester.pumpAndSettle();

    await tippeSpeichern(tester);

    expect(find.text('Rechnungsnummer erforderlich'), findsOneWidget,
        reason: 'der Imker soll die Nummer erzeugen oder eintippen');
    final zurueck = await zeile(tester, 're-bar');
    expect(zurueck['updated_at'], isNull,
        reason: 'gespeichert werden darf hier gar nichts');
    expect(zurueck['invoice_number'], 'RE-2026-002',
        reason: 'und schon gar nicht mit einer erfundenen Nummer');
  });
}
