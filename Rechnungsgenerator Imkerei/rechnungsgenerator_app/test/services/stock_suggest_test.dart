import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Regeln der Vorschläge im Lager: welcher Posten vorausgewählt wird,
/// was die Inventur bucht, wann eine Maßnahme oder eine Rechnung ins Lager
/// wandert und wie Rechnungsposten dem Lagerposten zugeordnet werden.
///
/// Die reinen Regeln laufen ohne Datenbank. Inventur, Maßnahmen und Verkauf
/// brauchen die Datenbank im Speicher, wie in stock_transfer_test.dart.

StockItemModel _posten(String id, String name,
        {String category = StockCategories.other, String unit = 'Stk'}) =>
    StockItemModel(
      id: id,
      name: name,
      category: category,
      unit: unit,
      createdAt: DateTime(2026, 3, 1),
    );

StockBalance _stand(String id, String name,
        {String category = StockCategories.other, double menge = 0}) =>
    StockBalance(
      item: _posten(id, name, category: category),
      quantity: menge,
    );

StockMovementModel _bewegung({
  required String itemId,
  required double menge,
  String? aktionId,
}) =>
    StockMovementModel(
      id: 'bewegung-$itemId-$menge',
      itemId: itemId,
      date: DateTime(2026, 4, 1),
      quantity: menge,
      reason: StockReasons.consumption,
      hiveActionId: aktionId,
      createdAt: DateTime(2026, 4, 1),
    );

HiveActionModel _aktion({
  String id = 'aktion-1',
  String typ = HiveActionTypes.feeding,
  double? menge,
  String? mittel,
}) =>
    HiveActionModel(
      id: id,
      hiveId: 'volk-1',
      date: DateTime(2026, 8, 1),
      type: typ,
      amount: menge,
      treatment: mittel,
      createdAt: DateTime(2026, 8, 1),
    );

/// Ein Vorschlag, bei dem nur die Vorauswahl interessiert. Die Art ist
/// Varroa, weil dort ein Mittel angegeben wird.
StockBookingSuggestion _vorschlag({
  required List<StockBalance> kandidaten,
  String? mittel,
  StockMovementModel? existing,
  double menge = -1,
}) =>
    StockBookingSuggestion(
      action: _aktion(typ: HiveActionTypes.varroa, mittel: mittel),
      candidates: kandidaten,
      quantity: menge,
      reason: StockReasons.consumption,
      existing: existing,
    );

InvoiceItemModel _zeile(String id, String beschreibung, double menge) =>
    InvoiceItemModel(
      id: id,
      invoiceId: 'rechnung-1',
      description: beschreibung,
      quantity: menge,
      unit: 'Stk',
      price: 10,
      taxRate: 0,
      createdAt: DateTime(2026, 8, 1),
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 8, 1, 10);

  Future<void> legePosten(
    String id,
    String name, {
    String category = StockCategories.jars,
    String unit = 'Stk',
  }) async {
    await datenbank.insertStockItem(StockItemModel(
      id: id,
      name: name,
      category: category,
      unit: unit,
      createdAt: jetzt,
    ));
  }

  /// Frische Datenbank mit einem Posten „lager-1" und keinem Bestand.
  Future<StockService> oeffne() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    await legePosten('lager-1', 'Gläser 500 g');
    return StockService(datenbank);
  }

  Future<int> anzahlBewegungen(String itemId) async =>
      (await datenbank.getStockMovements(itemId)).length;

  group('Vorauswahl des Postens (preselected)', () {
    test('ohne Kandidaten gibt es keine Vorauswahl', () {
      final vorschlag = _vorschlag(
        kandidaten: const [],
        mittel: 'Ameisensäure',
      );

      expect(vorschlag.preselected, isNull);
    });

    test('der schon gebuchte Posten gewinnt gegen mehrere Kandidaten', () {
      // Beim Nachziehen bleibt es beim Posten, auf den schon gebucht wurde –
      // auch wenn das Mittel auf einen anderen Posten zeigt.
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('oxal', 'Oxalsäure'),
          _stand('ameise', 'Ameisensäure'),
        ],
        mittel: 'Ameisensäure',
        existing: _bewegung(itemId: 'oxal', menge: -1, aktionId: 'aktion-1'),
      );

      expect(vorschlag.preselected?.item.id, 'oxal',
          reason: 'beim Nachziehen bleibt der gebuchte Posten vorgewählt');
    });

    test('ein Posten mit genau dem Namen des Mittels wird vorgewählt', () {
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('oxal', 'Oxalsäure'),
          _stand('ameise', 'Ameisensäure'),
        ],
        mittel: 'Ameisensäure',
      );

      expect(vorschlag.preselected?.item.id, 'ameise');
    });

    test('bei mehreren Treffern gewinnt der exakte vor dem Teiltreffer', () {
      // Der Teiltreffer steht zuerst in der Liste. Maßgeblich bleibt, dass
      // der Name genau passt – nicht die Reihenfolge.
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('lang', 'Ameisensäure 60 %'),
          _stand('kurz', 'Ameisensäure'),
        ],
        mittel: 'Ameisensäure',
      );

      expect(vorschlag.preselected?.item.id, 'kurz',
          reason: 'ein exakter Treffer geht vor einem Teiltreffer');
    });

    test('Groß- und Kleinschreibung sowie Umlaute machen beim Mittel keinen '
        'Unterschied', () {
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('oxal', 'Oxalsäure'),
          _stand('ameise', 'Ameisensaeure'),
        ],
        mittel: 'AMEISENSÄURE',
      );

      expect(vorschlag.preselected?.item.id, 'ameise',
          reason: '„Ameisensäure" und „ameisensaeure" sind derselbe Name');
    });

    test('ein Teiltreffer: der Postenname steckt im Mittel', () {
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('oxal', 'Oxalsäure'),
          _stand('ameise', 'Ameisensäure'),
        ],
        mittel: 'Ameisensäure 60 %',
      );

      expect(vorschlag.preselected?.item.id, 'ameise',
          reason: 'das eingesetzte Mittel trägt den Namen des Postens');
    });

    test('ein Teiltreffer: das Mittel steckt im Postennamen', () {
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('ameise', 'Ameisensäure'),
          _stand('oxal', 'Oxalsäure 3,2 %'),
        ],
        mittel: 'Oxalsäure',
      );

      expect(vorschlag.preselected?.item.id, 'oxal',
          reason: 'der Posten trägt den Namen des Mittels im Zusatz');
    });

    test('ohne Mittel und mit mehreren Kandidaten wird nicht geraten', () {
      final vorschlag = _vorschlag(
        kandidaten: [
          _stand('oxal', 'Oxalsäure'),
          _stand('ameise', 'Ameisensäure'),
        ],
      );

      expect(vorschlag.preselected, isNull,
          reason: 'geraten wird nicht – lieber nichts vorauswählen');
    });

    test('ohne Mittel und mit genau einem Kandidaten wird er vorgewählt', () {
      final vorschlag = _vorschlag(
        kandidaten: [_stand('oxal', 'Oxalsäure')],
      );

      expect(vorschlag.preselected?.item.id, 'oxal');
    });

    test('ein Mittel aus nur Leerzeichen zählt nicht als Mittel', () {
      final mehrere = _vorschlag(
        kandidaten: [
          _stand('oxal', 'Oxalsäure'),
          _stand('ameise', 'Ameisensäure'),
        ],
        mittel: '   ',
      );
      final einer = _vorschlag(
        kandidaten: [_stand('oxal', 'Oxalsäure')],
        mittel: '   ',
      );

      expect(mehrere.preselected, isNull,
          reason: 'ein leeres Mittel darf nicht gegen jeden Posten passen');
      expect(einer.preselected?.item.id, 'oxal',
          reason: 'ohne Mittel gilt die Regel für den einzigen Kandidaten');
    });

    test('ein Vorschlag mit positiver Menge ist eine Zubuchung', () {
      final zu = _vorschlag(
        kandidaten: [_stand('oxal', 'Oxalsäure')],
        menge: 5,
      );
      final ab = _vorschlag(
        kandidaten: [_stand('oxal', 'Oxalsäure')],
        menge: -5,
      );

      expect(zu.isInbound, isTrue);
      expect(ab.isInbound, isFalse,
          reason: 'eine Menge unter 0 ist ein Abgang, keine Zubuchung');
    });

    test('ein Vorschlag ohne frühere Buchung ersetzt nichts', () {
      final neu = _vorschlag(kandidaten: [_stand('oxal', 'Oxalsäure')]);
      final nachzug = _vorschlag(
        kandidaten: [_stand('oxal', 'Oxalsäure')],
        existing: _bewegung(itemId: 'oxal', menge: -1, aktionId: 'aktion-1'),
      );

      expect(neu.isUpdate, isFalse);
      expect(nachzug.isUpdate, isTrue,
          reason: 'mit einer früheren Buchung wird nachgezogen, nicht neu '
              'gebucht');
    });
  });

  group('Inventur bucht die Differenz', () {
    test('gezählt wie gebucht: keine Buchung und keine Rückgabe', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 120, reason: StockReasons.purchase);

      final ergebnis = await lager.takeInventory(
          itemId: 'lager-1', countedQuantity: 120);

      expect(ergebnis, isNull,
          reason: 'ohne Abweichung gibt es nichts zu buchen');
      expect(await anzahlBewegungen('lager-1'), 1,
          reason: 'es darf keine Leerbuchung in den Verlauf');
    });

    test('mehr gezählt: gebucht wird die Differenz, nicht der Zielwert',
        () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 100, reason: StockReasons.purchase);

      final buchung = await lager.takeInventory(
          itemId: 'lager-1', countedQuantity: 120);

      expect(buchung, isNotNull);
      expect(buchung!.quantity, 20,
          reason: 'Gezählt 120, gebucht 100: gebucht wird +20 – nicht 120');
      expect(buchung.reason, StockReasons.correction,
          reason: 'die Korrektur hat einen eigenen Grund im Verlauf');
    });

    test('weniger gezählt: die Differenz ist negativ', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 100, reason: StockReasons.purchase);

      final buchung = await lager.takeInventory(
          itemId: 'lager-1', countedQuantity: 75);

      expect(buchung!.quantity, -25,
          reason: 'Gezählt 75, gebucht 100: gebucht wird -25');
      expect(buchung.reason, StockReasons.correction);
    });

    test('ohne eigene Notiz steht „Inventur" an der Buchung', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 10, reason: StockReasons.purchase);

      final buchung = await lager.takeInventory(
          itemId: 'lager-1', countedQuantity: 12);

      expect(buchung!.note, 'Inventur');
    });

    test('mit eigener Notiz steht genau diese an der Buchung', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 10, reason: StockReasons.purchase);

      final buchung = await lager.takeInventory(
          itemId: 'lager-1',
          countedQuantity: 12,
          note: 'Zählung im Keller');

      expect(buchung!.note, 'Zählung im Keller',
          reason: 'eine eigene Notiz ersetzt das Wort „Inventur"');
    });

    test('nach der Inventur ist der Bestand genau der gezählte Wert',
        () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 100, reason: StockReasons.purchase);

      await lager.takeInventory(itemId: 'lager-1', countedQuantity: 88.5);

      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['lager-1'], closeTo(88.5, 0.0001),
          reason: 'die Summe aller Buchungen muss dem Gezählten entsprechen');
    });
  });

  group('Vorschlag für eine Maßnahme (suggestBooking)', () {
    test('ohne Menge gibt es keinen Vorschlag', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: null));

      expect(vorschlag, isNull);
    });

    test('Menge 0 gibt keinen Vorschlag', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: 0));

      expect(vorschlag, isNull);
    });

    test('eine Durchsicht hat keine Warengruppe und deshalb keinen '
        'Vorschlag', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.inspection, menge: 3));

      expect(vorschlag, isNull,
          reason: 'ohne Warengruppe gibt es nichts zu buchen');
    });

    test('ohne angelegten Posten der Warengruppe gibt es keinen Vorschlag',
        () async {
      final lager = await oeffne();
      // Die Warengruppe „Futter" hat hier keinen Posten – nur das Glas.

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: 5));

      expect(vorschlag, isNull,
          reason: 'ohne Posten gibt es nichts zu wählen, ein Dialog wäre nur '
              'im Weg');
    });

    test('die Ernte ist eine positive Menge in der Honig-Warengruppe',
        () async {
      final lager = await oeffne();
      await legePosten('honig-1', 'Sommerhonig',
          category: StockCategories.honey, unit: 'kg');

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.harvest, menge: 12));

      expect(vorschlag!.quantity, 12,
          reason: 'eine Ernte füllt das Lager auf');
      expect(vorschlag.isInbound, isTrue);
      expect(vorschlag.reason, StockReasons.harvest);
      expect(vorschlag.candidates.map((b) => b.item.id), ['honig-1']);
    });

    test('die Fütterung zehrt: negative Menge im Futter', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: 5));

      expect(vorschlag!.quantity, -5,
          reason: 'eine Fütterung geht vom Futter ab');
      expect(vorschlag.isInbound, isFalse);
      expect(vorschlag.reason, StockReasons.consumption);
    });

    test('jede andere Art zehrt am Lager: Varroa und Waben mit negativer '
        'Menge', () async {
      final lager = await oeffne();
      await legePosten('mittel-1', 'Ameisensäure',
          category: StockCategories.treatment, unit: 'Fl');
      await legePosten('waben-1', 'Rähmchen',
          category: StockCategories.combs, unit: 'Stk');

      final varroa = await lager.suggestBooking(_aktion(
          id: 'aktion-varroa', typ: HiveActionTypes.varroa, menge: 2));
      final waben = await lager.suggestBooking(_aktion(
          id: 'aktion-waben', typ: HiveActionTypes.combs, menge: 4));

      expect(varroa!.quantity, -2,
          reason: 'eine Behandlung verbraucht das Mittel');
      expect(waben!.quantity, -4,
          reason: 'eine Wabenerneuerung verbraucht Rähmchen');
    });

    test('schon gebucht und die Menge stimmt noch: kein Vorschlag', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');
      await lager.book(
        itemId: 'futter-1',
        quantity: -5,
        reason: StockReasons.consumption,
        hiveActionId: 'aktion-1',
      );

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: 5));

      expect(vorschlag, isNull,
          reason: 'die Buchung stimmt mit der Maßnahme überein – nichts zu '
              'fragen');
    });

    test('schon gebucht, die Maßnahme aber geändert: Vorschlag mit der '
        'neuen signierten Menge', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');
      await lager.book(
        itemId: 'futter-1',
        quantity: -5,
        reason: StockReasons.consumption,
        hiveActionId: 'aktion-1',
      );

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: 8));

      expect(vorschlag, isNotNull);
      expect(vorschlag!.isUpdate, isTrue,
          reason: 'es geht ums Nachziehen einer früheren Buchung');
      expect(vorschlag.existing?.itemId, 'futter-1');
      expect(vorschlag.quantity, -8,
          reason: 'die neue Menge, mit dem Vorzeichen der Art');
    });

    test('beim Nachziehen bleibt der gebuchte Posten vorgewählt', () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');
      await legePosten('futter-2', 'Futterteig',
          category: StockCategories.feed, unit: 'kg');
      await lager.book(
        itemId: 'futter-2',
        quantity: -5,
        reason: StockReasons.consumption,
        hiveActionId: 'aktion-1',
      );

      final vorschlag = await lager.suggestBooking(
          _aktion(typ: HiveActionTypes.feeding, menge: 8));

      expect(vorschlag!.preselected?.item.id, 'futter-2',
          reason: 'die Buchung soll auf den Posten nachgezogen werden, auf '
              'den sie schon lief');
    });
  });

  group('Rechnungsposten dem Lagerposten zuordnen (matchInvoiceLines)', () {
    final bestand = [
      _stand('glas', 'Gläser 500 g', category: StockCategories.jars),
      _stand('honig', 'Sommerhonig', category: StockCategories.honey),
    ];

    test('eine Zeile mit Menge 0 oder weniger wird übersprungen', () {
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', 'Gläser 500 g', 0),
        _zeile('z2', 'Gläser 500 g', -1),
      ], bestand);

      expect(treffer, isEmpty,
          reason: 'eine Zeile ohne positive Menge verkauft nichts');
    });

    test('ein genauer Name trifft den Posten', () {
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', 'Gläser 500 g', 2),
      ], bestand);

      expect(treffer.single.balance.item.id, 'glas');
      expect(treffer.single.quantity, 2);
    });

    test('Groß- und Kleinschreibung sowie Umlaute machen keinen Unterschied',
        () {
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', 'GLAESER 500 G', 2),
      ], bestand);

      expect(treffer.single.balance.item.id, 'glas',
          reason: '„Gläser" und „Glaeser" sind derselbe Name');
    });

    test('ein Teiltreffer: der Rechnungsposten nennt den Posten mit Zusatz',
        () {
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', 'Sommerhonig Blüte 500 g', 1),
      ], bestand);

      expect(treffer.single.balance.item.id, 'honig');
    });

    test('was nicht passt, kommt nicht in die Liste', () {
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', 'Porto', 1),
        _zeile('z2', 'Gläser 500 g', 3),
        _zeile('z3', 'Versand', 1),
      ], bestand);

      expect(treffer, hasLength(1),
          reason: 'Porto und Versand gehören nicht zum Lager – geraten wird '
              'nicht');
      expect(treffer.single.label, 'Gläser 500 g');
    });

    test('eine Zeile ohne Beschreibung passt zu keinem Posten', () {
      // Ein leerer Name ist in jedem Namen enthalten. Die Regel „was nicht
      // passt, kommt nicht in die Liste" verlangt, dass er gar nichts trifft.
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', '', 1),
        _zeile('z2', '   ', 1),
      ], bestand);

      expect(treffer, isEmpty,
          reason: 'eine leere Beschreibung darf nicht dem ersten Posten '
              'zufallen');
    });

    test('ein Posten ganz ohne Namen fängt keine Zeile ab', () {
      // Die Sperre gilt in beide Richtungen. Ein Posten hat sonst immer
      // einen Namen – entweder den eigenen oder den aus Warengruppe,
      // Sorte und Größe gerechneten. Ganz leer wird er erst, wenn auch
      // die Warengruppe fehlt: eine kaputte Zeile aus der Datenbank. Die
      // darf nicht jede Rechnungszeile einsammeln.
      final treffer = StockService.matchInvoiceLines([
        _zeile('z1', 'Porto', 1),
        _zeile('z2', 'Sommerhonig', 2),
      ], [
        _stand('kaputt', '', category: ''),
        _stand('honig', 'Sommerhonig', category: StockCategories.honey),
      ]);

      expect(treffer, hasLength(1),
          reason: 'nur der Honig passt – „Porto" darf nicht am namenlosen '
              'Posten hängen bleiben');
      expect(treffer.single.balance.item.id, 'honig');
    });

    test('auch auf der Packliste trifft ein leerer Name nichts', () {
      // Dieselbe Sperre, andere Tür: die Packliste sucht über denselben
      // Weg. Ein Eintrag ohne Beschriftung dürfte nicht als gedeckt gelten.
      final deckung = StockService.coverage(
        const [
          PackListEntry(item: PackItem(''), quantity: 2),
          PackListEntry(item: PackItem('Gläser 500 g'), quantity: 3),
        ],
        bestand,
      );

      expect(deckung.first.balance, isNull,
          reason: 'ohne Beschriftung gibt es keinen Posten im Lager');
      expect(deckung.last.balance?.item.id, 'glas');
    });
  });

  group('Verkauf aus dem Lager (suggestSale und bookSale)', () {
    Future<void> legeVerkaufsposten() async {
      await legePosten('glas', 'Gläser 500 g');
      await legePosten('honig', 'Sommerhonig',
          category: StockCategories.honey, unit: 'kg');
    }

    test('Futter und Etiketten werden nicht angeboten: kein Vorschlag',
        () async {
      final lager = await oeffne();
      await legePosten('futter-1', 'Zuckerwasser',
          category: StockCategories.feed, unit: 'kg');
      await legePosten('etikett-1', 'Etiketten 500 g',
          category: StockCategories.labels);

      final vorschlag = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [
          _zeile('z1', 'Zuckerwasser', 2),
          _zeile('z2', 'Etiketten 500 g', 10),
        ],
      );

      expect(vorschlag, isNull,
          reason: 'eine Rechnung über etwas anderes als Honig und Gläser '
              'mindert kein Lager');
    });

    test('ließ sich keine Zeile zuordnen, gibt es keinen Vorschlag', () async {
      final lager = await oeffne();
      await legeVerkaufsposten();

      final vorschlag = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Beratung', 1)],
      );

      expect(vorschlag, isNull);
    });

    test('Gläser und Honig werden angeboten, mit ihren Zeilen', () async {
      final lager = await oeffne();
      await legeVerkaufsposten();

      final vorschlag = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [
          _zeile('z1', 'Gläser 500 g', 2),
          _zeile('z2', 'Sommerhonig', 1),
        ],
      );

      expect(vorschlag, isNotNull);
      expect(vorschlag!.alreadyBooked, isFalse);
      expect(vorschlag.lines, hasLength(2));
    });

    test('schon gebucht und die Mengen stimmen: kein Vorschlag', () async {
      final lager = await oeffne();
      await legeVerkaufsposten();
      final items = [_zeile('z1', 'Gläser 500 g', 2)];

      final erster = await lager.suggestSale(
          invoiceId: 'rechnung-1', items: items);
      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: erster!.lines, date: jetzt);

      final zweiter = await lager.suggestSale(
          invoiceId: 'rechnung-1', items: items);

      expect(zweiter, isNull,
          reason: 'die Buchung stimmt mit der Rechnung überein – nichts zu '
              'fragen');
    });

    test('schon gebucht, die Rechnung aber geändert: Vorschlag mit '
        'alreadyBooked', () async {
      final lager = await oeffne();
      await legeVerkaufsposten();

      final erster = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Gläser 500 g', 2)],
      );
      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: erster!.lines, date: jetzt);

      final geaendert = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Gläser 500 g', 5)],
      );

      expect(geaendert, isNotNull);
      expect(geaendert!.alreadyBooked, isTrue,
          reason: 'es geht ums Nachziehen einer geänderten Rechnung');
      expect(geaendert.lines.single.quantity, 5);
    });

    test('der Verkauf bucht negativ, mit Grund Verkauf und der Rechnung',
        () async {
      final lager = await oeffne();
      await legeVerkaufsposten();
      final vorschlag = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Gläser 500 g', 2)],
      );

      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: vorschlag!.lines, date: jetzt);

      final gebucht = await datenbank.getStockMovementsForInvoice('rechnung-1');
      expect(gebucht, hasLength(1));
      expect(gebucht.single.quantity, -2,
          reason: 'ein Verkauf zehrt am Lager');
      expect(gebucht.single.reason, StockReasons.sale);
      expect(gebucht.single.invoiceId, 'rechnung-1',
          reason: 'die Buchung hängt an der Rechnung, damit sie sich '
              'nachziehen lässt');
    });

    test('zweimal buchen zieht den Bestand nicht doppelt ab', () async {
      final lager = await oeffne();
      await legeVerkaufsposten();
      await lager.book(
          itemId: 'glas', quantity: 120, reason: StockReasons.purchase);
      final vorschlag = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Gläser 500 g', 2)],
      );

      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: vorschlag!.lines, date: jetzt);
      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: vorschlag.lines, date: jetzt);

      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['glas'], closeTo(118, 0.0001),
          reason: 'zweimal gebucht ist trotzdem nur ein Verkauf von 2');
      expect(await datenbank.getStockMovementsForInvoice('rechnung-1'),
          hasLength(1),
          reason: 'die frühere Buchung derselben Rechnung wird ersetzt');
    });

    test('eine geänderte Rechnung ersetzt die alte Buchung im Lager',
        () async {
      final lager = await oeffne();
      await legeVerkaufsposten();
      await lager.book(
          itemId: 'glas', quantity: 120, reason: StockReasons.purchase);
      final alt = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Gläser 500 g', 2)],
      );
      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: alt!.lines, date: jetzt);

      final neu = await lager.suggestSale(
        invoiceId: 'rechnung-1',
        items: [_zeile('z1', 'Gläser 500 g', 5)],
      );
      await lager.bookSale(
          invoiceId: 'rechnung-1', lines: neu!.lines, date: jetzt);

      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['glas'], closeTo(115, 0.0001),
          reason: 'die Buchung zählt die neue Menge, nicht alt plus neu');
    });
  });
}
