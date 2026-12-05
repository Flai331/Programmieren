import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Umlagerung zwischen Orten und die Rechenregeln dahinter.
///
/// Eine Umlagerung ist zwei Buchungen mit einer gemeinsamen Kennung: ein
/// Abgang am alten Ort und ein Zugang am neuen. Der Gesamtbestand bleibt
/// damit gleich, nur der Bestand je Ort wandert. Abgewiesen wird, was nicht
/// stimmt – bevor etwas gebucht ist. Dazu die reinen Rechnungen für Ort,
/// Mindestbestand und „ohne Ort", ohne Datenbank.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 8, 1, 10);

  Future<void> legePosten(String id, String name) async {
    await datenbank.insertStockItem(StockItemModel(
      id: id,
      name: name,
      category: StockCategories.jars,
      unit: 'Stk',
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

  StockItemPlaceModel zeile(String id, String itemId, String ort,
          {double? minimum}) =>
      StockItemPlaceModel(
        id: id,
        itemId: itemId,
        place: ort,
        minQuantity: minimum,
        createdAt: jetzt,
      );

  group('Umlagerung in der Datenbank', () {
    test('zwei Buchungen mit derselben Kennung, Abgang und Zugang', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');

      final kennung = await lager.transfer(
          itemId: 'lager-1', from: 'Keller Regal', to: 'Garten', quantity: 30);

      final bewegungen = (await datenbank.getStockMovements('lager-1'))
          .where((b) => b.transferId == kennung)
          .toList();
      expect(bewegungen, hasLength(2),
          reason: 'eine Umlagerung ist immer ein Abgang und ein Zugang');

      final abgang = bewegungen.singleWhere((b) => b.quantity < 0);
      final zugang = bewegungen.singleWhere((b) => b.quantity > 0);
      expect(abgang.place, 'Keller Regal',
          reason: 'der Abgang steht am alten Ort');
      expect(zugang.place, 'Garten', reason: 'der Zugang steht am neuen Ort');
      expect(abgang.quantity, -30);
      expect(zugang.quantity, 30);

      for (final b in bewegungen) {
        expect(b.reason, StockReasons.transfer,
            reason: 'sonst zählte die Zeile im Verlauf als Verbrauch oder '
                'Zugang – eine Umlagerung ist keines von beiden');
        expect(b.isTransfer, isTrue,
            reason: 'die Kennung macht die Hälfte zur Umlagerung');
      }
    });

    test('der Gesamtbestand bleibt, nur die Orte wandern', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');

      await lager.transfer(
          itemId: 'lager-1', from: 'Keller Regal', to: 'Garten', quantity: 30);

      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['lager-1'], closeTo(120, 0.0001),
          reason: 'umgelagert wird nichts zu- oder abgebucht; ändert sich '
              'der Gesamtbestand, hat die Umlagerung etwas verloren');

      final jeOrt = await datenbank.getStockBalancesByPlace();
      expect(jeOrt['lager-1']?['keller regal'], 90,
          reason: 'am alten Ort liegt jetzt 30 weniger');
      expect(jeOrt['lager-1']?['garten'], 30,
          reason: 'am neuen Ort liegt, was umgelagert wurde');
    });

    test('der Zielort wird danach am Posten geführt', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');

      await lager.transfer(
          itemId: 'lager-1', from: 'Keller Regal', to: 'Garten', quantity: 30);

      final orte = await datenbank.getStockItemPlaces(itemId: 'lager-1');
      expect(orte.map((o) => o.place), unorderedEquals(['Keller Regal', 'Garten']),
          reason: 'ein Bestand am Garten, den der Posten nicht kennt, würde '
              'in der Liste fehlen');
    });

    test('ohne Herkunftsort verortet die Umlagerung, was dalag', () async {
      final lager = await oeffne();
      // Vor Build 64 gebucht: kein Ort.
      await lager.book(
          itemId: 'lager-1', quantity: 120, reason: StockReasons.purchase);

      await lager.transfer(
          itemId: 'lager-1', from: null, to: 'Keller Regal', quantity: 50);

      final bewegungen = (await datenbank.getStockMovements('lager-1'))
          .where((b) => b.isTransfer)
          .toList();
      final abgang = bewegungen.singleWhere((b) => b.quantity < 0);
      final zugang = bewegungen.singleWhere((b) => b.quantity > 0);
      expect(abgang.place, isNull,
          reason: 'der Abgang kommt aus „ohne Ort", also ohne Ortsangabe');
      expect(abgang.note, 'umgelagert nach Keller Regal',
          reason: 'die Notiz sagt, wohin es ging');
      expect(zugang.place, 'Keller Regal');
      expect(zugang.note, 'verortet',
          reason: 'aus „ohne Ort" wird „verortet", nicht „umgelagert aus"');

      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['lager-1'], closeTo(120, 0.0001),
          reason: 'verorten ändert die Summe nicht');
      final jeOrt = await datenbank.getStockBalancesByPlace();
      expect(jeOrt['lager-1']?['keller regal'], 50);
      expect(jeOrt['lager-1']?[''], 70,
          reason: 'der Rest bleibt als „ohne Ort" stehen');
    });

    test('Notiz am Zugang nennt den Herkunftsort', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');

      final kennung = await lager.transfer(
          itemId: 'lager-1', from: 'Keller Regal', to: 'Garten', quantity: 30);

      final bewegungen = (await datenbank.getStockMovements('lager-1'))
          .where((b) => b.transferId == kennung)
          .toList();
      final abgang = bewegungen.singleWhere((b) => b.quantity < 0);
      final zugang = bewegungen.singleWhere((b) => b.quantity > 0);
      expect(abgang.note, 'umgelagert nach Garten');
      expect(zugang.note, 'umgelagert aus Keller Regal',
          reason: 'im Verlauf des Zielortes steht, woher es kam');
    });

    test('Menge 0 wird abgewiesen und nichts gebucht', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');
      final vorher = await anzahlBewegungen('lager-1');

      await expectLater(
        lager.transfer(
            itemId: 'lager-1',
            from: 'Keller Regal',
            to: 'Garten',
            quantity: 0),
        throwsArgumentError,
      );

      expect(await anzahlBewegungen('lager-1'), vorher,
          reason: 'eine Umlagerung über nichts hat im Verlauf nichts zu '
              'suchen – und nur die eine Hälfte wäre ein Fehler');
    });

    test('eine negative Menge wird abgewiesen und nichts gebucht', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');
      final vorher = await anzahlBewegungen('lager-1');

      await expectLater(
        lager.transfer(
            itemId: 'lager-1',
            from: 'Keller Regal',
            to: 'Garten',
            quantity: -5),
        throwsArgumentError,
      );

      expect(await anzahlBewegungen('lager-1'), vorher,
          reason: 'ein Minus würde die Richtung der Umlagerung umdrehen – '
              'das ist eine Rückgabe, und die führt die App nicht');
    });

    test('ein leeres Ziel wird abgewiesen und nichts gebucht', () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');
      final vorher = await anzahlBewegungen('lager-1');

      await expectLater(
        lager.transfer(
            itemId: 'lager-1',
            from: 'Keller Regal',
            to: '   ',
            quantity: 30),
        throwsArgumentError,
      );

      expect(await anzahlBewegungen('lager-1'), vorher,
          reason: 'ohne Ziel gibt es keinen Zugang – der Abgang bliebe '
              'als Verlust stehen');
    });

    test('Ziel gleich Herkunft wird abgewiesen, auch anders geschrieben',
        () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');
      final vorher = await anzahlBewegungen('lager-1');

      await expectLater(
        lager.transfer(
            itemId: 'lager-1',
            from: 'Keller Regal',
            to: 'keller regal',
            quantity: 30),
        throwsArgumentError,
      );

      expect(await anzahlBewegungen('lager-1'), vorher,
          reason: 'derselbe Ort in anderer Schreibweise wäre ein Abgang und '
              'ein Zugang am selben Fleck – die Zahl bliebe, nur der '
              'Verlauf würde lügen');
    });

    test('ein unbekannter Posten wird abgewiesen und nichts gebucht',
        () async {
      final lager = await oeffne();

      await expectLater(
        lager.transfer(
            itemId: 'gibt-es-nicht',
            from: null,
            to: 'Garten',
            quantity: 3),
        throwsArgumentError,
      );

      expect(await anzahlBewegungen('gibt-es-nicht'), 0,
          reason: 'für einen Posten, den es nicht gibt, darf nichts '
              'entstehen');
      expect(await datenbank.getStockBalances(), isEmpty,
          reason: 'auch der Gesamtbestand bleibt unberührt');
    });

    test('mehr als am Herkunftsort abgewiesen, mit dem Satz des Dienstes',
        () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');
      final vorher = await anzahlBewegungen('lager-1');

      final fehler = await lager
          .transfer(
              itemId: 'lager-1',
              from: 'Keller Regal',
              to: 'Garten',
              quantity: 130)
          .then<Object?>((_) => null, onError: (Object e) => e);

      expect(fehler, isA<ArgumentError>());
      expect((fehler as ArgumentError).message,
          'In „Keller Regal" liegen nur 120 Stk.',
          reason: 'der Bildschirm zeigt genau diesen Satz');
      expect(await anzahlBewegungen('lager-1'), vorher,
          reason: 'abgewiesen heißt: nichts gebucht');
    });

    test('mehr als „ohne Ort" abgewiesen, mit dem Satz des Dienstes',
        () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1', quantity: 120, reason: StockReasons.purchase);
      final vorher = await anzahlBewegungen('lager-1');

      final fehler = await lager
          .transfer(
              itemId: 'lager-1', from: null, to: 'Garten', quantity: 130)
          .then<Object?>((_) => null, onError: (Object e) => e);

      expect(fehler, isA<ArgumentError>());
      expect((fehler as ArgumentError).message,
          'Ohne Ort liegen nur 120 Stk.',
          reason: 'bei „ohne Ort" ist der Satz ein anderer – er nennt '
              'keinen Ortsnamen');
      expect(await anzahlBewegungen('lager-1'), vorher);
    });

    test('Löschen nimmt beide Hälften weg, der Bestand ist wieder wie vorher',
        () async {
      final lager = await oeffne();
      await lager.book(
          itemId: 'lager-1',
          quantity: 120,
          reason: StockReasons.purchase,
          place: 'Keller Regal');

      final kennung = await lager.transfer(
          itemId: 'lager-1', from: 'Keller Regal', to: 'Garten', quantity: 30);
      await datenbank.deleteStockMovementsForTransfer(kennung);

      expect(await anzahlBewegungen('lager-1'), 1,
          reason: 'nur die ursprüngliche Buchung bleibt – eine Hälfte allein '
              'würde den Gesamtbestand verschieben');
      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['lager-1'], closeTo(120, 0.0001));
      final jeOrt = await datenbank.getStockBalancesByPlace();
      expect(jeOrt['lager-1']?['keller regal'], 120,
          reason: 'der Ort hat wieder alles, was vor der Umlagerung dalag');
      expect(jeOrt['lager-1']?['garten'], isNull,
          reason: 'am Garten liegt nichts mehr');
    });
  });

  group('Beide Hälften oder keine', () {
    test('scheitert die zweite Buchung, bleibt auch die erste nicht stehen',
        () async {
      await oeffne();
      final db = await datenbank.database;
      // Ein Wächter in der Datenbank, der genau eine Zeile abweist. So lässt
      // sich der Fall provozieren, der sonst nur bei einem Schreibfehler
      // auftritt.
      await db.execute('''
        CREATE TRIGGER testweise_abweisen
        BEFORE INSERT ON stock_movements
        WHEN NEW.id = 'zweite'
        BEGIN SELECT RAISE(ABORT, 'testweise abgewiesen'); END
      ''');
      addTearDown(() => db.execute('DROP TRIGGER IF EXISTS testweise_abweisen'));

      StockMovementModel buchung(String id, double menge, String? ort) =>
          StockMovementModel(
            id: id,
            itemId: 'lager-1',
            date: jetzt,
            quantity: menge,
            reason: StockReasons.transfer,
            place: ort,
            transferId: 'eine-umlagerung',
            createdAt: jetzt,
          );

      await expectLater(
        datenbank.insertStockMovements([
          buchung('erste', -30, 'Keller Regal'),
          buchung('zweite', 30, 'Garten'),
        ]),
        throwsA(anything),
      );

      expect(await anzahlBewegungen('lager-1'), 0,
          reason: 'der Abgang allein würde Material verschwinden lassen, das '
              'noch im Regal liegt – darum gehen beide Hälften zusammen in '
              'die Datenbank oder keine');
    });
  });

  group('Reine Rechnungen ohne Datenbank', () {
    final posten = StockItemModel(
      id: 'x',
      name: 'Gläser 500 g',
      category: StockCategories.jars,
      unit: 'Stk',
      createdAt: DateTime(2026, 8, 1),
    );

    test('ohne Ort liegt, was nicht verortet ist', () {
      final stand = StockService.buildBalances(
        items: [posten],
        balances: {'x': 100},
        places: [
          zeile('z1', 'x', 'Keller Regal'),
          zeile('z2', 'x', 'Garten'),
        ],
        placeBalances: {
          'x': {'keller regal': 60, 'garten': 25},
        },
      ).first;

      expect(stand.unplaced, 15,
          reason: 'Gesamt 100 minus 85 an den Orten');
      expect(stand.hasUnplaced, isTrue);
    });

    test('alles verortet heißt: nichts ohne Ort', () {
      final stand = StockService.buildBalances(
        items: [posten],
        balances: {'x': 100},
        places: [
          zeile('z1', 'x', 'Keller Regal'),
          zeile('z2', 'x', 'Garten'),
        ],
        placeBalances: {
          'x': {'keller regal': 60, 'garten': 40},
        },
      ).first;

      expect(stand.unplaced, 0);
      expect(stand.hasUnplaced, isFalse,
          reason: 'sonst bekäme der Imker einen Hinweis auf etwas, das '
              'es nicht gibt');
    });

    test('ohne Ort kann negativ werden und wird nicht gekappt', () {
      final stand = StockService.buildBalances(
        items: [posten],
        balances: {'x': 50},
        places: [zeile('z1', 'x', 'Keller Regal')],
        placeBalances: {
          'x': {'keller regal': 60},
        },
      ).first;

      expect(stand.unplaced, -10,
          reason: 'mehr an einem Ort gebucht, als insgesamt da ist – '
              'das soll man sehen, statt es auf 0 zu kappen');
      expect(stand.hasUnplaced, isTrue);
    });

    test('PlaceStock: unter dem Mindestbestand des Ortes, mit Fehlmenge', () {
      final knapp = PlaceStock(
        row: zeile('z1', 'x', 'Keller Regal', minimum: 20),
        quantity: 12,
        unit: 'Stk',
      );
      expect(knapp.isBelowMinimum, isTrue,
          reason: '12 liegen da, der Ort verlangt 20');
      expect(knapp.shortfall, 8,
          reason: 'bis zum Mindestbestand fehlen 8 an diesem Ort');

      final voll = PlaceStock(
        row: zeile('z1', 'x', 'Keller Regal', minimum: 20),
        quantity: 25,
        unit: 'Stk',
      );
      expect(voll.isBelowMinimum, isFalse);
      expect(voll.shortfall, 0,
          reason: 'über dem Mindestbestand fehlt nichts – kein negativer Wert');
    });

    test('PlaceStock ohne Mindestbestand warnt nie', () {
      final ohne = PlaceStock(
        row: zeile('z1', 'x', 'Keller Regal'),
        quantity: 0,
        unit: 'Stk',
      );
      expect(ohne.isBelowMinimum, isFalse,
          reason: 'ohne gesetzten Mindestbestand gibt es für den Ort keine '
              'Warnung, auch bei 0');
      expect(ohne.shortfall, 0);
    });

    test('Orte unter dem Mindestbestand, größte Fehlmenge zuerst', () {
      final mitOrten = StockService.buildBalances(
        items: [posten],
        balances: {'x': 60},
        places: [
          zeile('z1', 'x', 'Keller Regal', minimum: 20), // fehlt 5
          zeile('z2', 'x', 'Garten', minimum: 50), // fehlt 40
          zeile('z3', 'x', 'Dachboden', minimum: 10), // fehlt 8
          zeile('z4', 'x', 'Waschküche'), // ohne Mindestbestand
        ],
        placeBalances: {
          'x': {
            'keller regal': 15,
            'garten': 10,
            'dachboden': 2,
            'waschküche': 0,
          },
        },
      ).first;

      expect(mitOrten.placesBelowMinimum.map((o) => o.place),
          ['Garten', 'Dachboden', 'Keller Regal'],
          reason: 'die größte Fehlmenge steht vorn – dort ist am meisten '
              'nachzulegen');
    });

    test('StockService.placesBelowMinimum sammelt über alle Posten', () {
      final zweiterPosten = StockItemModel(
        id: 'y',
        name: 'Zucker',
        category: StockCategories.jars,
        unit: 'kg',
        createdAt: DateTime(2026, 8, 1),
      );
      final alle = StockService.buildBalances(
        items: [posten, zweiterPosten],
        balances: {'x': 60, 'y': 5},
        places: [
          zeile('z1', 'x', 'Keller Regal', minimum: 20), // fehlt 5
          zeile('z2', 'x', 'Garten', minimum: 50), // fehlt 40
          zeile('z3', 'y', 'Keller Regal', minimum: 6), // fehlt 1
        ],
        placeBalances: {
          'x': {'keller regal': 15, 'garten': 10},
          'y': {'keller regal': 5},
        },
      );

      final knapp = StockService.placesBelowMinimum(alle);
      expect(knapp.map((e) => e.place.place).toList(),
          ['Garten', 'Keller Regal', 'Keller Regal'],
          reason: 'über alle Posten hinweg, die größte Fehlmenge zuerst');
      expect(knapp.first.item.name, 'Gläser 500 g',
          reason: 'jeder Eintrag sagt, zu welchem Posten der Ort gehört');
      expect(knapp.last.item.name, 'Zucker');
    });

    group('availableAt', () {
      // 100 gesamt, 60 am Keller Regal, 25 am Garten, also 15 ohne Ort.
      final stand = StockService.buildBalances(
        items: [posten],
        balances: {'x': 100},
        places: [
          zeile('z1', 'x', 'Keller Regal'),
          zeile('z2', 'x', 'Garten'),
        ],
        placeBalances: {
          'x': {'keller regal': 60, 'garten': 25},
        },
      ).first;

      test('mit Ortsnamen, auch anders geschrieben', () {
        expect(StockService.availableAt(stand, 'Keller Regal'), 60);
        expect(StockService.availableAt(stand, '  keller REGAL '), 60,
            reason: 'der Vergleich ist wie bei der Umlagerung: Groß- und '
                'Kleinschreibung und Leerzeichen spielen keine Rolle');
      });

      test('ohne Ort ist es das, was ohne Ort liegt', () {
        expect(StockService.availableAt(stand, null), 15);
        expect(StockService.availableAt(stand, ''), 15,
            reason: 'ein leerer Ortsname ist „ohne Ort", nicht ein Fehler');
      });

      test('an einem Ort, den der Posten nicht führt, liegt nichts', () {
        expect(StockService.availableAt(stand, 'Dachboden'), 0,
            reason: 'was dort nicht geführt wird, kann man nicht wegtragen');
      });
    });
  });

  group('Einkauf mit einem Ort', () {
    test('alle Zeilen landen am einen Ort, und der Posten führt ihn',
        () async {
      final lager = await oeffne();
      await legePosten('a', 'Zucker');
      await legePosten('b', 'Gläser 250 g');

      await lager.bookPurchase(
        purchaseId: 'einkauf-1',
        date: jetzt,
        place: 'Keller Regal',
        lines: const [
          PurchaseLine(itemId: 'a', quantity: 10, unitCost: 2.5),
          PurchaseLine(itemId: 'b', quantity: 4),
        ],
      );

      for (final id in ['a', 'b']) {
        final buchungen = (await datenbank.getStockMovements(id))
            .where((b) => b.purchaseId == 'einkauf-1')
            .toList();
        expect(buchungen, hasLength(1));
        expect(buchungen.single.place, 'Keller Regal',
            reason: 'der Ort gilt für die ganze Fuhre, jede Zeile trägt ihn');
      }

      final orte = await datenbank.getStockItemPlaces(itemId: 'a');
      expect(orte.map((o) => o.place), ['Keller Regal'],
          reason: 'der Posten muss den Ort kennen, sonst fehlt er in der '
              'Ortsliste');
    });

    test('zweimal gespeichert verdoppelt den Bestand nicht', () async {
      final lager = await oeffne();
      await legePosten('a', 'Zucker');

      await lager.bookPurchase(
        purchaseId: 'einkauf-1',
        date: jetzt,
        place: 'Keller Regal',
        lines: const [PurchaseLine(itemId: 'a', quantity: 10)],
      );
      await lager.bookPurchase(
        purchaseId: 'einkauf-1',
        date: jetzt,
        place: 'Keller Regal',
        lines: const [PurchaseLine(itemId: 'a', quantity: 12)],
      );

      final gesamt = await datenbank.getStockBalances();
      expect(gesamt['a'], 12,
          reason: 'die neue Menge ersetzt die alte – 22 wäre doppelt gezählt');
      final buchungen = (await datenbank.getStockMovements('a'))
          .where((b) => b.purchaseId == 'einkauf-1')
          .toList();
      expect(buchungen, hasLength(1),
          reason: 'die früheren Buchungen der Lieferung sind weg');
    });

    test('book ohne Ort legt keine Ortszeile an', () async {
      final lager = await oeffne();

      final buchung = await lager.book(
        itemId: 'lager-1',
        quantity: 5,
        reason: StockReasons.purchase,
      );

      expect(buchung.place, isNull);
      expect(await datenbank.getStockItemPlaces(itemId: 'lager-1'), isEmpty,
          reason: 'ein Ort wird nicht erfunden – ohne Angabe steht nichts '
              'in der Ortsliste');
    });
  });
}
