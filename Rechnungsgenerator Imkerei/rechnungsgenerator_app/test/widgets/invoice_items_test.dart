import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/invoice_edit_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/invoice_rows.dart';

/// Die Positionen einer Rechnung: was dazukommt, was weggeht, was unten steht.
///
/// Geprüft werden die Regeln, die man am Beleg sieht:
/// * Ein Artikel aus dem Wähler behält **seinen eigenen** Steuersatz – der
///   Standardsatz des Belegs überschreibt ihn nicht. Sonst ginge Honig zu
///   7 % mit 19 % hinaus.
/// * Eine leere Position bekommt den Standardsatz aus dem Feld.
/// * Die Zusammenfassung weist **je Steuersatz** eine eigene Zeile aus.
/// * Der Umschalter Brutto/Netto ändert, was der Preis bedeutet – und damit
///   den Gesamtbetrag.
/// * Ohne Position wird nicht gespeichert.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  late Database db;

  /// Firma und Kunde – mehr braucht der Editor zum Aufmachen nicht.
  Future<void> saee({required double standardSatz}) async {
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
        name: 'Imkerei Otte',
        email: '',
        street: 'Weg 1',
        city: 'Dorf',
        zipcode: '12345',
        phone: '',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    await datenbank.insertCustomer(
      CustomerModel(
        id: 'kunde-1',
        name: 'Hofladen Meyer',
        street: 'Straße 2',
        zipcode: '54321',
        city: 'Stadt',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    await db.insert('invoices', {
      ...dokumentZeile(
        id: 're-1',
        nummer: 'RE-2026-001',
        typ: 'invoice',
        stand: 'draft',
        summe: 27.5,
      ),
      // Der Standardsatz des Belegs – er landet im Feld „Standard-MwSt.“
      // und von dort an jeder neuen leeren Position.
      'tax_rate': standardSatz,
    });
  }

  /// Ein Posten an der Rechnung.
  Future<void> saeePosten({
    required String id,
    required String name,
    required double menge,
    required double preis,
    required double satz,
  }) => datenbank.insertInvoiceItem(
    InvoiceItemModel(
      id: id,
      invoiceId: 're-1',
      description: name,
      quantity: menge,
      unit: 'Stk',
      price: preis,
      taxRate: satz,
      createdAt: DateTime(2026, 11, 20),
    ),
  );

  Future<void> oeffneEditor(
    WidgetTester tester, {
    double standardSatz = 19,
    Future<void> Function()? zusaetzlich,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1000);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await saee(standardSatz: standardSatz);
      if (zusaetzlich != null) await zusaetzlich();
    });

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: schluessel,
        home: const Scaffold(body: Text('Liste')),
      ),
    );
    schluessel.currentState!.push(
      MaterialPageRoute(
        builder: (_) => const InvoiceEditScreen(invoiceId: 're-1'),
      ),
    );
  }

  /// Wartet, bis etwas da ist. Jede Runde gibt der echten Datenbank – die in
  /// einem eigenen Isolate mit echten Zeitgebern läuft – einen Schritt.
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

  /// Lässt den Zeitgeber der Live-Vorschau auslaufen (700 ms).
  ///
  /// Jede Änderung an einer Position stößt ihn neu an. Endet der Test,
  /// während er noch läuft, fällt er mit „A Timer is still pending“ aus –
  /// ohne dass etwas kaputt wäre.
  Future<void> vorschauAuslaufen(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
  }

  /// Lässt die Datenbank weiterlaufen, ohne auf etwas Bestimmtes zu warten.
  ///
  /// `pumpAndSettle` allein genügt dafür nicht: die Datenbank läuft in einem
  /// eigenen Isolate mit echten Zeitgebern, und ohne `runAsync` kommt sie
  /// keinen Schritt weiter.
  Future<void> laufenLassen(WidgetTester tester, {int runden = 40}) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Zum Rechnungs-Tab wechseln, wo die Positionen stehen.
  ///
  /// Vorher wird abgewartet, bis auch der Empfänger im Formular steht: den
  /// lädt der Editor nach. Tippt der Test vorher auf Speichern, bricht es
  /// mit „Empfänger-Name erforderlich“ ab – und prüfte nicht, was es sollte.
  Future<void> zumRechnungsTab(WidgetTester tester) async {
    await wartenAuf(
      tester,
      find.text('Rechnung bearbeiten'),
      warum: 'die Kopfzeile des Editors',
    );
    await laufenLassen(tester);
    await tester.tap(find.widgetWithText(Tab, 'Rechnung'));
    await tester.pumpAndSettle();
  }

  /// Was in einer Zeile der Zusammenfassung rechts neben [label] steht.
  ///
  /// Über die Zeile statt über den Wert allein: derselbe Betrag steht oft
  /// auch am Kopf einer Position, und ein Test, der ihn irgendwo findet,
  /// prüfte nicht die Summe.
  String wertNeben(WidgetTester tester, String label) {
    final zeile = find
        .ancestor(of: find.text(label), matching: find.byType(Row))
        .first;
    final texte = tester.widgetList<Text>(
      find.descendant(of: zeile, matching: find.byType(Text)),
    );
    // Das Währungsformat setzt ein geschütztes Leerzeichen vor das Zeichen.
    // Im Test steht ein gewöhnliches – sonst sähe man den Unterschied nicht.
    return texte.last.data!.replaceAll('\u00a0', ' ');
  }

  /// Antippen und weiterlaufen lassen, ohne auf Ruhe zu warten.
  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('ein Artikel aus dem Wähler behält seinen eigenen Steuersatz', (
    tester,
  ) async {
    // Der Beleg steht auf 19 % – der Artikel ist Honig zu 7 %. Überschriebe
    // das Hinzufügen den Satz, ginge Honig mit 19 % hinaus.
    await oeffneEditor(
      tester,
      zusaetzlich: () async {
        await datenbank.insertArticle(
          InvoiceItemModel(
            id: 'art-1',
            invoiceId: '',
            description: 'Blütenhonig 500 g',
            quantity: 1,
            unit: 'Glas',
            price: 6.0,
            taxRate: 7,
            createdAt: DateTime(2026, 5, 1),
          ),
        );
      },
    );
    await zumRechnungsTab(tester);

    await tippe(tester, find.text('+ Position hinzufügen'));
    await wartenAuf(
      tester,
      find.text('Artikel wählen'),
      warum: 'das Blatt mit den Artikeln',
    );
    await tippe(tester, find.text('Blütenhonig 500 g'));
    await tester.tap(find.text('Leere Position').hitTestable());
    await vorschauAuslaufen(tester);

    // Zwei Positionen: der Honig zu 7 % und die leere zu 19 %.
    expect(
      find.text('Artikel 2'),
      findsOneWidget,
      reason: 'die leere Position schließt das Blatt und kommt dazu',
    );
    expect(
      find.text('MwSt. (7 %):'),
      findsOneWidget,
      reason: 'der Artikel bringt seinen eigenen Satz mit',
    );
    expect(
      wertNeben(tester, 'MwSt. (7 %):'),
      '0,39 €',
      reason: '6,00 € brutto zu 7 % sind 0,39 € Steuer',
    );
  });

  testWidgets('eine leere Position bekommt den Standardsatz aus dem Feld', (
    tester,
  ) async {
    // Beleg auf 7 %, der gesäte Posten auf 19 %: kommt die neue Position mit
    // 7 % dazu, steht danach eine zweite MwSt-Zeile da.
    await oeffneEditor(
      tester,
      standardSatz: 7,
      zusaetzlich: () async {
        await saeePosten(
          id: 'p-1',
          name: 'Kerze',
          menge: 2,
          preis: 5,
          satz: 19,
        );
      },
    );
    await zumRechnungsTab(tester);
    expect(
      find.text('MwSt. (7 %):'),
      findsNothing,
      reason: 'vorher gibt es nur den Satz des gesäten Postens',
    );

    await tippe(tester, find.text('+ Position hinzufügen'));
    // Der Knopf fragt erst die Artikel ab; ohne `runAsync` käme die Abfrage
    // nicht zurück und es entstünde gar keine Position.
    await wartenAuf(tester, find.text('Artikel 2'), warum: 'die neue Position');
    await vorschauAuslaufen(tester);

    expect(
      find.text('Artikel wählen'),
      findsNothing,
      reason:
          'ohne Artikel im Bestand kommt kein Blatt, sondern gleich '
          'eine leere Position',
    );
    expect(
      find.text('MwSt. (7 %):'),
      findsOneWidget,
      reason:
          'die leere Position nimmt den Standardsatz des Belegs, '
          'nicht fest 19 %',
    );
  });

  testWidgets('je Steuersatz steht eine eigene MwSt-Zeile da', (tester) async {
    await oeffneEditor(
      tester,
      zusaetzlich: () async {
        await saeePosten(
          id: 'p-1',
          name: 'Sommerblüte 500 g',
          menge: 5,
          preis: 5.5,
          satz: 7,
        );
        await saeePosten(
          id: 'p-2',
          name: 'Kerze',
          menge: 2,
          preis: 5.95,
          satz: 19,
        );
      },
    );
    await zumRechnungsTab(tester);
    await vorschauAuslaufen(tester);

    // 27,50 € brutto zu 7 % → 1,80 € Steuer; 11,90 € brutto zu 19 % → 1,90 €.
    expect(wertNeben(tester, 'MwSt. (7 %):'), '1,80 €');
    expect(wertNeben(tester, 'MwSt. (19 %):'), '1,90 €');
    expect(
      wertNeben(tester, 'Gesamtbetrag:'),
      '39,40 €',
      reason:
          'bei Brutto-Eingabe ist die Summe der Preise der '
          'Gesamtbetrag – die Steuer steckt schon darin',
    );
  });

  testWidgets('der Umschalter Netto rechnet die Steuer oben drauf', (
    tester,
  ) async {
    await oeffneEditor(
      tester,
      zusaetzlich: () async {
        await saeePosten(
          id: 'p-1',
          name: 'Sommerblüte 500 g',
          menge: 5,
          preis: 5.5,
          satz: 7,
        );
      },
    );
    await zumRechnungsTab(tester);
    await vorschauAuslaufen(tester);

    expect(
      find.text('Netto (berechnet):'),
      findsOneWidget,
      reason: 'bei Brutto-Eingabe wird das Netto herausgerechnet',
    );
    expect(wertNeben(tester, 'Gesamtbetrag:'), '27,50 €');

    await tippe(tester, find.text('Netto'));
    await vorschauAuslaufen(tester);

    expect(
      find.text('Netto (eingegeben):'),
      findsOneWidget,
      reason: 'jetzt ist der eingetippte Preis das Netto',
    );
    expect(
      wertNeben(tester, 'Gesamtbetrag:'),
      '29,43 €',
      reason: '27,50 € netto plus 7 % sind 29,43 €',
    );
  });

  testWidgets('eine gelöschte Position zählt nicht mehr mit', (tester) async {
    await oeffneEditor(
      tester,
      zusaetzlich: () async {
        await saeePosten(
          id: 'p-1',
          name: 'Sommerblüte 500 g',
          menge: 5,
          preis: 5.5,
          satz: 7,
        );
        await saeePosten(
          id: 'p-2',
          name: 'Kerze',
          menge: 2,
          preis: 5.95,
          satz: 19,
        );
      },
    );
    await zumRechnungsTab(tester);
    await vorschauAuslaufen(tester);
    expect(wertNeben(tester, 'Gesamtbetrag:'), '39,40 €');

    // Die zweite Position löschen – die Kerzen zu 19 %.
    await tippe(tester, find.text('Artikel löschen').last);
    await vorschauAuslaufen(tester);

    expect(find.text('Artikel 2'), findsNothing);
    expect(
      find.text('MwSt. (19 %):'),
      findsNothing,
      reason: 'der Satz der gelöschten Position hat keine Zeile mehr',
    );
    expect(
      wertNeben(tester, 'Gesamtbetrag:'),
      '27,50 €',
      reason: 'übrig bleibt die Sommerblüte',
    );
  });

  testWidgets('ohne Position wird nicht gespeichert, sondern nachgefragt', (
    tester,
  ) async {
    await oeffneEditor(
      tester,
      zusaetzlich: () async {
        await saeePosten(
          id: 'p-1',
          name: 'Sommerblüte 500 g',
          menge: 5,
          preis: 5.5,
          satz: 7,
        );
      },
    );
    await zumRechnungsTab(tester);
    await tippe(tester, find.text('Artikel löschen'));
    await vorschauAuslaufen(tester);

    await tester.tap(find.byTooltip('Speichern'));
    await laufenLassen(tester);

    expect(
      find.text('Mindestens eine Position erforderlich'),
      findsOneWidget,
      reason: 'eine Rechnung ohne Position ist keine Rechnung',
    );
    late Map<String, Object?> zeile;
    await tester.runAsync(() async {
      zeile = (await db.query(
        'invoices',
        where: 'id = ?',
        whereArgs: ['re-1'],
      )).single;
    });
    expect(
      zeile['updated_at'],
      isNull,
      reason: 'gespeichert werden darf hier gar nichts',
    );
    await vorschauAuslaufen(tester);
  });
}
