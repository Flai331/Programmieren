import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/purchase_service.dart';
import 'package:beebrain/services/stock_service.dart';

/// Der Einkauf: „Ware ist da, hat das gekostet, hier ist der Beleg."
///
/// Zwei Dinge sind hier zu beweisen, und beide könnte man nur auf dem Gerät
/// bemerken:
///
/// * Die Vorsteuer wird **aus** dem Brutto herausgerechnet. Der naheliegende
///   Fehler – Brutto mal Satz – gibt bei 119 € und 19 % nicht 19,00 € sondern
///   22,61 €, und niemand rechnet das im Kopf nach.
/// * Ein zweites Speichern desselben Einkaufs erhöht den Bestand **nicht**
///   noch einmal. Die Posten der Lieferung sind die Lagerbuchungen; würden
///   die alten stehenbleiben, stünden nach einer Korrektur 1000 Gläser im
///   Regal, wo 500 liegen.
PurchaseModel _einkauf({
  String id = 'ek-1',
  String? lieferant = 'Glashandel Nord',
  String? nummer = 'R-4711',
  DateTime? datum,
  double brutto = 119,
  double? satz = 19,
  bool bezahlt = false,
}) =>
    PurchaseModel(
      id: id,
      supplier: lieferant,
      invoiceNumber: nummer,
      date: datum ?? DateTime(2026, 12, 3),
      totalGross: brutto,
      vatRate: satz,
      paid: bezahlt,
      createdAt: DateTime(2026, 12, 3),
    );

StockItemModel _posten({
  required String id,
  required String name,
  String unit = 'Stk',
  double? preis,
}) =>
    StockItemModel(
      id: id,
      name: name,
      category: StockCategories.other,
      unit: unit,
      pricePerUnit: preis,
      createdAt: DateTime(2026, 3, 1),
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Vorsteuer aus dem Brutto', () {
    test('119 € bei 19 % sind 100 netto und 19 Vorsteuer', () {
      final ek = _einkauf(brutto: 119, satz: 19);

      expect(ek.net, closeTo(100, 0.005));
      expect(ek.vat, closeTo(19, 0.005));
      // Die Mutation, die dieser Test fangen soll: Brutto mal Satz. Sie
      // gäbe 22,61 € – auch eine Zahl, die plausibel aussieht.
      expect(ek.vat, isNot(closeTo(119 * 0.19, 0.5)),
          reason: 'die Vorsteuer wird aus dem Brutto heraus-, nicht '
              'obendraufgerechnet');
    });

    test('107 € bei 7 % sind 100 netto und 7 Vorsteuer', () {
      final ek = _einkauf(brutto: 107, satz: 7);

      expect(ek.net, closeTo(100, 0.005));
      expect(ek.vat, closeTo(7, 0.005));
    });

    test('bei 0 % gibt es keine Vorsteuer', () {
      final ek = _einkauf(brutto: 119, satz: 0);

      expect(ek.hasVat, isFalse);
      expect(ek.net, 119);
      expect(ek.vat, 0);
    });

    test('ohne Angabe wird keine erfunden', () {
      final ek = _einkauf(brutto: 119, satz: null);

      expect(ek.hasVat, isFalse);
      expect(ek.net, 119);
      expect(ek.vat, 0);
    });

    test('netOf rechnet einen Einzelpreis mit demselben Satz', () {
      final ek = _einkauf(satz: 19);

      // 0,38 € brutto je Glas → 0,319… netto. Das ist der Preis, der in den
      // Lagerposten übernommen wird.
      expect(ek.netOf(0.38), closeTo(0.3193, 0.0001));
      // Ohne Satz bleibt der Preis, wie er ist – kein stilles Herausrechnen.
      expect(_einkauf(satz: null).netOf(0.38), 0.38);
    });

    test('schreibt und liest sich unverändert', () {
      final ek = _einkauf(bezahlt: true).copyWith(
        note: 'Palette, Versand inklusive',
        receiptPhoto: 'beleg-1.jpg',
      );

      final wieder = PurchaseModel.fromMap(ek.toMap());

      expect(wieder.supplier, 'Glashandel Nord');
      expect(wieder.invoiceNumber, 'R-4711');
      expect(wieder.date, ek.date);
      expect(wieder.totalGross, 119);
      expect(wieder.vatRate, 19);
      expect(wieder.paid, isTrue, reason: 'bezahlt steht als 0/1 in SQLite');
      expect(wieder.receiptPhoto, 'beleg-1.jpg');
      expect(wieder.note, 'Palette, Versand inklusive');
    });
  });

  group('Jahr, Vorsteuer, offene Posten', () {
    final liste = [
      _einkauf(
          id: 'ek-2026-a',
          datum: DateTime(2026, 3, 10),
          brutto: 119,
          satz: 19),
      _einkauf(
          id: 'ek-2026-b',
          datum: DateTime(2026, 9, 2),
          brutto: 107,
          satz: 7,
          bezahlt: true),
      _einkauf(
          id: 'ek-2025',
          datum: DateTime(2025, 11, 20),
          brutto: 500,
          satz: 19),
    ];

    test('die Jahressumme nimmt nur das gefragte Jahr', () {
      expect(PurchaseService.yearTotal(liste, 2026), closeTo(226, 0.005));
      expect(PurchaseService.yearTotal(liste, 2025), closeTo(500, 0.005));
      expect(PurchaseService.yearTotal(liste, 2024), 0);
    });

    test('die Vorsteuer kommt je Einkauf aus seinem eigenen Satz', () {
      // 19 € aus der 19-%-Rechnung plus 7 € aus der 7-%-Rechnung.
      expect(PurchaseService.vatTotal(liste, 2026), closeTo(26, 0.005));
      // Ein Satz auf die Jahressumme gäbe 36,06 € (19 % aus 226 €). Genau
      // dafür steht diese Zeile hier.
      expect(PurchaseService.vatTotal(liste, 2026),
          isNot(closeTo(226 - 226 / 1.19, 0.5)));
    });

    test('offen ist, was nicht bezahlt ist', () {
      expect(PurchaseService.openTotal(liste, 2026), closeTo(119, 0.005));
    });

    test('die Jahre stehen neu zuerst', () {
      expect(PurchaseService.years(liste), [2026, 2025]);
    });

    test('ofYear sortiert den neuesten nach oben', () {
      expect(PurchaseService.ofYear(liste, 2026).map((e) => e.id),
          ['ek-2026-b', 'ek-2026-a']);
    });
  });

  group('Je Lieferant im Jahr', () {
    test('der größte zuerst, in seiner ersten Schreibweise', () {
      // Der größere steht hier absichtlich alphabetisch *hinten*: sonst
      // wäre die Erwartung auch erfüllt, wenn die Summe gar nicht zählte.
      final zeilen = PurchaseService.bySupplier([
        _einkauf(id: '1', lieferant: 'Zuckermühle', brutto: 200),
        _einkauf(id: '2', lieferant: 'Glashandel Nord', brutto: 100),
        _einkauf(id: '3', lieferant: 'zuckermühle', brutto: 50),
      ], 2026);

      expect(zeilen.map((z) => z.supplier), ['Zuckermühle', 'Glashandel Nord']);
      expect(zeilen.first.total, 250);
      expect(zeilen.first.count, 2, reason: 'zwei Rechnungen, eine Zeile');
    });

    test('bei gleicher Summe alphabetisch', () {
      final zeilen = PurchaseService.bySupplier([
        _einkauf(id: '1', lieferant: 'Zuckermühle', brutto: 100),
        _einkauf(id: '2', lieferant: 'Glashandel Nord', brutto: 100),
      ], 2026);

      expect(zeilen.map((z) => z.supplier), ['Glashandel Nord', 'Zuckermühle'],
          reason: 'sonst sähe die Liste bei jedem Aufruf anders aus');
    });

    test('Einkäufe ohne Lieferanten stehen in einer Zeile ohne Namen', () {
      // Weglassen wäre schlimmer: dann ergeben die Zeilen nicht mehr die
      // Jahressumme, und der Imker sucht den Rest.
      final zeilen = PurchaseService.bySupplier([
        _einkauf(id: '1', lieferant: null, brutto: 30),
        _einkauf(id: '2', lieferant: '   ', brutto: 20),
        _einkauf(id: '3', lieferant: 'Zuckermühle', brutto: 10),
      ], 2026);

      expect(zeilen.map((z) => z.supplier), ['', 'Zuckermühle']);
      expect(zeilen.first.total, 50);
      expect(
        zeilen.fold<double>(0, (summe, z) => summe + z.total),
        PurchaseService.yearTotal([
          _einkauf(id: '1', lieferant: null, brutto: 30),
          _einkauf(id: '2', lieferant: '   ', brutto: 20),
          _einkauf(id: '3', lieferant: 'Zuckermühle', brutto: 10),
        ], 2026),
      );
    });

    test('ein anderes Jahr zählt nicht mit', () {
      final zeilen = PurchaseService.bySupplier([
        _einkauf(id: '1', lieferant: 'Zuckermühle', brutto: 100),
        _einkauf(
            id: '2',
            lieferant: 'Zuckermühle',
            brutto: 900,
            datum: DateTime(2025, 11, 2)),
      ], 2026);

      expect(zeilen.single.total, 100);
      expect(zeilen.single.count, 1);
    });
  });

  group('Preis übernehmen', () {
    final glas = _posten(id: 'glas', name: 'Glas 500 g', preis: 0.34);

    test('übernommen wird netto, nicht der Rechnungspreis', () {
      // 0,4522 € brutto bei 19 % sind 0,38 € netto. Der Lagerwert steht
      // netto – die Vorsteuer bekommt der Imker zurück.
      final fragen = PurchaseService.priceUpdates(
        purchase: _einkauf(brutto: 452.20, satz: 19),
        lines: [
          const PurchaseLine(itemId: 'glas', quantity: 1000, unitCost: 0.4522)
        ],
        items: [glas],
      );

      expect(fragen, hasLength(1));
      expect(fragen.single.oldPrice, 0.34);
      expect(fragen.single.newPrice, closeTo(0.38, 0.0001));
    });

    test('ohne Abweichung wird nicht gefragt', () {
      final fragen = PurchaseService.priceUpdates(
        purchase: _einkauf(brutto: 404.60, satz: 19),
        lines: [
          const PurchaseLine(itemId: 'glas', quantity: 1000, unitCost: 0.4046)
        ],
        items: [glas],
      );

      expect(fragen, isEmpty, reason: '0,4046 € brutto sind die 0,34 € netto');
    });

    test('ohne Preis oder ohne Menge sagt die Zeile nichts', () {
      final fragen = PurchaseService.priceUpdates(
        purchase: _einkauf(),
        lines: const [
          PurchaseLine(itemId: 'glas', quantity: 1000),
          PurchaseLine(itemId: 'glas', quantity: 0, unitCost: 9.99),
        ],
        items: [glas],
      );

      expect(fragen, isEmpty);
    });

    test('ein Posten ohne Preis wird gefragt, nicht übergangen', () {
      final fragen = PurchaseService.priceUpdates(
        purchase: _einkauf(brutto: 100, satz: 0),
        lines: const [
          PurchaseLine(itemId: 'deckel', quantity: 100, unitCost: 0.12)
        ],
        items: [_posten(id: 'deckel', name: 'Deckel TO82')],
      );

      expect(fragen.single.oldPrice, isNull);
      expect(fragen.single.newPrice, closeTo(0.12, 0.0001));
    });

    test('zwei Zeilen zum selben Posten: die letzte zählt', () {
      final fragen = PurchaseService.priceUpdates(
        purchase: _einkauf(brutto: 100, satz: 0),
        lines: const [
          PurchaseLine(itemId: 'glas', quantity: 500, unitCost: 0.50),
          PurchaseLine(itemId: 'glas', quantity: 500, unitCost: 0.40),
        ],
        items: [glas],
      );

      expect(fragen.single.newPrice, closeTo(0.40, 0.0001));
    });

    test('ein Posten, den es nicht gibt, wird übersprungen', () {
      final fragen = PurchaseService.priceUpdates(
        purchase: _einkauf(),
        lines: const [
          PurchaseLine(itemId: 'gibtesnicht', quantity: 1, unitCost: 1)
        ],
        items: [glas],
      );

      expect(fragen, isEmpty);
    });
  });

  group('Die Posten der Lieferung sind die Lagerbuchungen', () {
    final datenbank = DatabaseService();

    Future<Database> frischeDb() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 10));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await db.insert('stock_items',
          _posten(id: 'glas', name: 'Glas 500 g', preis: 0.34).toMap());
      await db.insert(
          'stock_items', _posten(id: 'deckel', name: 'Deckel TO82').toMap());
      return db;
    }

    test('zwei Posten werden zu zwei Zugängen mit Preis', () async {
      final db = await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [
          PurchaseLine(itemId: 'glas', quantity: 500, unitCost: 0.38),
          PurchaseLine(itemId: 'deckel', quantity: 500, unitCost: 0.09),
        ],
      );

      final reihen = await db.query('stock_movements', orderBy: 'created_at');
      expect(reihen, hasLength(2));
      // Erst prüfen, dass die Spalten überhaupt da sind: `reihe['x']` ist
      // auch bei fehlender Spalte null, und dann prüfte der Test nichts.
      expect(reihen.first.keys, containsAll(['purchase_id', 'unit_cost']));
      expect(reihen.every((r) => r['purchase_id'] == 'ek-1'), isTrue);
      expect(reihen.every((r) => r['reason'] == StockReasons.purchase), isTrue);
      expect(reihen.map((r) => r['unit_cost']), containsAll([0.38, 0.09]));

      final bestand = await datenbank.getStockBalances();
      expect(bestand['glas'], 500);
      expect(bestand['deckel'], 500);
    });

    test('zweimal buchen zählt einmal', () async {
      final db = await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      for (var i = 0; i < 2; i++) {
        await lager.bookPurchase(
          purchaseId: 'ek-1',
          date: DateTime(2026, 12, 3),
          lines: const [
            PurchaseLine(itemId: 'glas', quantity: 500, unitCost: 0.38),
          ],
        );
      }

      expect(await db.query('stock_movements'), hasLength(1));
      expect((await datenbank.getStockBalances())['glas'], 500,
          reason: 'blieben die alten Buchungen stehen, stünden hier 1000');
    });

    test('eine korrigierte Menge ersetzt die alte', () async {
      await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 500)],
      );
      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 480)],
      );

      expect((await datenbank.getStockBalances())['glas'], 480);
    });

    test('ein Posten, der aus der Lieferung fällt, verschwindet', () async {
      await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [
          PurchaseLine(itemId: 'glas', quantity: 500),
          PurchaseLine(itemId: 'deckel', quantity: 500),
        ],
      );
      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 500)],
      );

      final bestand = await datenbank.getStockBalances();
      expect(bestand['glas'], 500);
      expect(bestand.containsKey('deckel'), isFalse);
    });

    test('eine Buchung aus einem Einkauf hängt an ihm', () async {
      await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 500)],
      );

      final buchungen = await datenbank.getStockMovementsForPurchase('ek-1');
      expect(buchungen, hasLength(1));
      expect(buchungen.single.isLinked, isTrue,
          reason: 'sonst wäre sie im Lager einzeln löschbar – und der '
              'Einkauf behielte einen Posten, den es nicht mehr gibt');
      expect(buchungen.single.unitCost, isNull);
      expect(buchungen.single.lineTotal, isNull,
          reason: 'ohne Preis keine Zeilensumme, und auch keine über 0 €');
    });

    test('die Zeilensumme ist Menge mal Preis', () async {
      await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [
          PurchaseLine(itemId: 'glas', quantity: 500, unitCost: 0.38),
        ],
      );

      final buchung = (await datenbank.getStockMovementsForPurchase('ek-1'))
          .single;
      expect(buchung.lineTotal, closeTo(190, 0.005));
    });

    test('eine leere Zeile wird nicht gebucht', () async {
      final db = await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [
          PurchaseLine(itemId: 'glas', quantity: 500),
          PurchaseLine(itemId: 'deckel', quantity: 0),
        ],
      );

      expect(await db.query('stock_movements'), hasLength(1));
    });

    test('eine negative Menge hebt den Bestand trotzdem', () async {
      await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      // Ein Vorzeichen im Mengenfeld ist ein Tippfehler, keine Rückgabe –
      // die führt die App nicht. Gebucht wird der Grund „Zugang", und der
      // zählt nach oben; ein Abgang mit diesem Grund wäre in sich falsch.
      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: -500)],
      );

      expect((await datenbank.getStockBalances())['glas'], 500);
    });

    test('ein Einkauf ohne Posten ist erlaubt', () async {
      final db = await frischeDb();
      final lager = StockService(datenbank);
      // Werkzeug, Porto, Kursgebühr: Betrag und Beleg, keine Lagerwirkung.
      await datenbank
          .insertPurchase(_einkauf(id: 'ek-porto', brutto: 8.9, satz: 19));

      await lager.bookPurchase(
        purchaseId: 'ek-porto',
        date: DateTime(2026, 12, 3),
        lines: const [],
      );

      expect(await db.query('stock_movements'), isEmpty);
      expect(await datenbank.getAllPurchases(), hasLength(1));
      expect(PurchaseService.yearTotal(await datenbank.getAllPurchases(), 2026),
          closeTo(8.9, 0.005));
    });

    test('ein gelöschter Einkauf nimmt seine Buchungen mit', () async {
      final db = await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf());

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 500)],
      );
      await datenbank.deletePurchase('ek-1');

      expect(await db.query('purchases'), isEmpty);
      expect(await db.query('stock_movements'), isEmpty,
          reason: 'bliebe eine zurück, zeigte das Lager einen Zugang ohne '
              'Beleg – und löschen ließe er sich dort nicht');
    });

    test('ein anderer Einkauf bleibt unberührt', () async {
      await frischeDb();
      final lager = StockService(datenbank);
      await datenbank.insertPurchase(_einkauf(id: 'ek-1'));
      await datenbank.insertPurchase(_einkauf(id: 'ek-2'));

      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 500)],
      );
      await lager.bookPurchase(
        purchaseId: 'ek-2',
        date: DateTime(2026, 12, 10),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 240)],
      );
      // Nachbuchen von ek-1, etwa nach einer Korrektur.
      await lager.bookPurchase(
        purchaseId: 'ek-1',
        date: DateTime(2026, 12, 3),
        lines: const [PurchaseLine(itemId: 'glas', quantity: 500)],
      );

      expect((await datenbank.getStockBalances())['glas'], 740);
      expect(await datenbank.getStockMovementsForPurchase('ek-2'),
          hasLength(1));
    });

    test('speichern, lesen, ändern', () async {
      await frischeDb();
      await datenbank.insertPurchase(_einkauf());

      final gelesen = await datenbank.getPurchase('ek-1');
      expect(gelesen, isNotNull);
      expect(gelesen!.supplier, 'Glashandel Nord');
      expect(gelesen.paid, isFalse);

      await datenbank.updatePurchase(gelesen.copyWith(
        paid: true,
        updatedAt: DateTime(2026, 12, 20),
      ));

      final wieder = await datenbank.getPurchase('ek-1');
      expect(wieder!.paid, isTrue);
      expect(wieder.updatedAt, isNotNull,
          reason: 'beweist, dass geschrieben wurde – „bezahlt" allein könnte '
              'auch der gesäte Wert sein');
    });
  });
}
