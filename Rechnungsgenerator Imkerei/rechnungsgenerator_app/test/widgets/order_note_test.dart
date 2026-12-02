import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/orders_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der ganze Weg einer Bestellung: aufschreiben, in der Liste wiederfinden,
/// Rechnung daraus machen.
///
/// Der Beweis dieser Stufe. Zwei Dinge hängen daran, die man einzeln nicht
/// sieht: dass der Merkzettel mit vier Angaben auskommt (Kunde, Sorte,
/// Menge, Termin), und dass beim Umwandeln die Preise aus der Artikelliste
/// kommen – nicht vom Merkzettel, auf dem keine stehen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Firma, Kunde, zwei Artikel mit Preisen und ein Lagerposten, von dem zu
  /// wenig da ist.
  ///
  /// Der Bestand kommt über eine Bewegung, nicht in eine Spalte: im Lager
  /// ist jede Zahl die Summe ihrer Bewegungen.
  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 13));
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
    // Die Artikelliste: hier pflegt der Imker seine Preise. Der Satz steht
    // am Artikel – Honig trägt 7 %.
    await db.insert('articles', {
      'id': 'art-1',
      'description': 'Honig Sommerblüte 500 g',
      'quantity': 1.0,
      'unit': 'Glas',
      'price': 6.5,
      'tax_rate': 7.0,
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
    });
    await db.insert('articles', {
      'id': 'art-2',
      'description': 'Honig Raps 250 g',
      'quantity': 1.0,
      'unit': 'Glas',
      'price': 4.0,
      'tax_rate': 7.0,
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
    });

    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Honig Sommerblüte 500 g',
      category: StockCategories.honey,
      unit: 'Stk',
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-1',
      itemId: 'lager-1',
      date: DateTime(2026, 10, 1),
      quantity: 10,
      reason: StockReasons.purchase,
      createdAt: DateTime(2026, 10, 1),
    ));
    return db;
  }

  /// Wartet, bis etwas da ist – und lässt danach die Animation auslaufen.
  ///
  /// Ohne das Auslaufen steht der Bildschirm noch schräg im Seitenwechsel:
  /// gefunden wird der Knopf dann schon, getroffen aber nicht.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 100; i++) {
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

  /// Wartet, bis etwas **weg** ist – und lässt danach die Animation
  /// auslaufen.
  ///
  /// Das Gegenstück zu [wartenAuf], für den Rückweg: dass eine Maske sich
  /// geschlossen hat, erkennt man nur daran, dass ihre Felder fehlen.
  Future<void> wartenBis(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht verschwunden: ${warum ?? finder.toString()}');
  }

  /// Das Fenster ist viel breiter als ein Handy, weil die Testschrift jedes
  /// Zeichen als Quadrat setzt: auf 400 px liefe ein Knopf über, der auf dem
  /// Gerät passt. Der Rechnungs-Editor, der sich hier mit öffnet, braucht
  /// davon am meisten – auf 900 px lief eine seiner Zeilen um 28 px über.
  /// Wie die Masken auf dem Handy wirklich aussehen, sagt dieser Test
  /// deshalb nicht.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1500, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: OrdersScreen()));
    // Auf die Chips warten, nicht auf den Knopf: der steht schon da,
    // während die Liste noch lädt.
    await wartenAuf(tester, find.text('offen (0)'),
        warum: 'die geladene, leere Liste');
  }

  /// Schreibt eine Bestellung auf: Kunde, zwei Zeilen, speichern.
  Future<void> aufschreiben(WidgetTester tester) async {
    await tester.tap(find.text('Bestellung'));
    await wartenAuf(tester, find.text('Kunde auswählen'),
        warum: 'die Maske für eine neue Bestellung');

    await tester.tap(find.text('Kunde auswählen'));
    await wartenAuf(tester, find.text('Hofladen Meyer'),
        warum: 'der Kunde im Adressbuch');
    await tester.tap(find.text('Hofladen Meyer'));
    await tester.pump(const Duration(milliseconds: 400));

    // Zeile 1: Sommerblüte, 500 g, 24 Gläser. Sorte und Größe stehen
    // vorbelegt da – getippt wird nur die Anzahl.
    await tester.enterText(find.widgetWithText(TextField, 'Gläser'), '24');
    await tester.pump();

    await tester.tap(find.text('Zeile dazu'));
    await tester.pump(const Duration(milliseconds: 200));

    // Zeile 2: Raps, 250 g, 12 Gläser. `last`, weil jede Zeile ihre eigenen
    // Chips hat – gemeint sind die der neuen, unteren Zeile.
    await tester.tap(find.text('Raps').last);
    await tester.pump();
    await tester.tap(find.text('250 g').last);
    await tester.pump();
    await tester.enterText(
        find.widgetWithText(TextField, 'Gläser').last, '12');
    await tester.pump();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    // Auf das Verschwinden der Maske warten, nicht auf den Kundennamen: der
    // steht auch auf der Maske, und das Speichern läuft noch.
    await wartenBis(tester, find.text('Zeile dazu'),
        warum: 'die gespeicherte Maske schließt sich');
  }

  testWidgets('aufschreiben, wiederfinden, Rechnung daraus machen',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    expect(find.text('Keine offenen Bestellungen.'), findsOneWidget,
        reason: 'am Anfang steht nichts da');

    await aufschreiben(tester);
    await wartenAuf(tester, find.text('offen (1)'),
        warum: 'die Karte in der Liste');

    expect(find.text('Hofladen Meyer'), findsOneWidget);
    // Die Zeilen in Worten – das ist, was abzufüllen ist.
    expect(find.text('24 × Sommerblüte 500 g · 12 × Raps 250 g'),
        findsOneWidget);
    expect(find.text('offen (1)'), findsOneWidget);
    // Von 24 Gläsern Sommerblüte sind 10 da. Ein Hinweis, kein Hindernis:
    // gespeichert wurde die Bestellung trotzdem.
    expect(find.textContaining('14 fehlen'), findsOneWidget);

    final zeilen = await tester.runAsync(() => db.query('order_items'));
    expect(zeilen!.length, 2);
    // Kein Preis am Merkzettel: die Spalte gibt es nicht, und die Werte, die
    // dastehen, sind Sorte, Größe und Anzahl.
    expect(zeilen.map((z) => z['jars']).toList(), [24, 12]);
    expect(zeilen.map((z) => z['jar_size_g']).toList(), [500, 250]);

    // ── und jetzt die Rechnung daraus ──
    await tester.tap(find.text('Rechnung daraus machen'));
    await wartenAuf(tester, find.textContaining('angelegt'),
        warum: 'die Meldung über die neue Rechnung');

    final rechnungen = await tester.runAsync(() => db.query('invoices'));
    expect(rechnungen!.length, 1, reason: 'genau eine Rechnung');
    final rechnung = rechnungen.single;
    expect(rechnung['document_type'], 'invoice');
    expect(rechnung['status'], 'draft',
        reason: 'Preise und Nummer will der Imker sehen, bevor sie raus geht');
    // Daran – und nur daran – erkennt der Merkzettel, dass er abgerechnet
    // ist. Es gibt keinen gespeicherten Stand dafür.
    expect(rechnung['source_id'], zeilen.first['order_id']);

    final posten = await tester
        .runAsync(() => db.query('invoice_items', orderBy: 'created_at'));
    expect(posten!.length, 2);
    // Preise, Einheit und Steuersatz aus der Artikelliste; die Menge ist die
    // Anzahl Gläser und nicht die Vorschlagsmenge des Artikels.
    final nachPreis = {
      for (final p in posten) p['price'] as double: p,
    };
    expect(nachPreis[6.5]!['quantity'], 24.0);
    expect(nachPreis[6.5]!['description'], 'Honig Sommerblüte 500 g');
    expect(nachPreis[6.5]!['tax_rate'], 7.0);
    expect(nachPreis[4.0]!['quantity'], 12.0);
    // 24 × 6,50 + 12 × 4,00 = 204,00 € brutto.
    expect(rechnung['total'], closeTo(204.0, 0.01));
  });

  testWidgets('die abgerechnete Bestellung ist aus „offen" verschwunden',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await aufschreiben(tester);
    await wartenAuf(tester, find.text('Rechnung daraus machen'),
        warum: 'die Karte in der Liste');

    await tester.tap(find.text('Rechnung daraus machen'));
    await wartenAuf(tester, find.textContaining('angelegt'),
        warum: 'die Meldung');
    // Der Rechnungs-Editor öffnet sich darüber – zurück zur Liste.
    await wartenAuf(tester, find.byTooltip('Back'),
        warum: 'der Zurück-Pfeil des Editors');
    await tester.pageBack();
    await wartenAuf(tester, find.text('offen (0)'),
        warum: 'die Liste ohne den abgerechneten Merkzettel');

    expect(find.text('alle (1)'), findsOneWidget,
        reason: 'weg ist er nicht – nur nicht mehr offen');
    await tester.tap(find.text('alle (1)'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('abgerechnet'), findsOneWidget);
    expect(find.text('Rechnung daraus machen'), findsNothing,
        reason: 'zweimal abrechnen geht nicht');
  });

  testWidgets('„ohne Rechnung erledigt" nimmt ihn aus der Liste',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);
    await aufschreiben(tester);
    await wartenAuf(tester, find.text('ohne Rechnung erledigt'),
        warum: 'der Haken');

    // Erst das Blatt, dann der Haken: Es legt vor, was aus dem Lager ginge.
    await tester.tap(find.text('ohne Rechnung erledigt'));
    await wartenAuf(tester, find.text('Abhaken und buchen'),
        warum: 'das Blatt');
    await tester.tap(find.text('Abhaken und buchen'));
    await wartenAuf(tester, find.text('offen (0)'),
        warum: 'die Liste ohne den abgehakten Merkzettel');

    // Keine Rechnung – das ist der Direktverkauf an der Tür.
    final rechnungen = await tester.runAsync(() => db.query('invoices'));
    expect(rechnungen, isEmpty);

    await tester.tap(find.text('alle (1)'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('erledigt'), findsWidgets);
    expect(find.text('wieder offen'), findsOneWidget,
        reason: 'ein versehentlicher Haken muss zurückzunehmen sein');
  });
}
