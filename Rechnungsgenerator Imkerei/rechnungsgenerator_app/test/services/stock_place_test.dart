import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/services/stock_place_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Orte eines Lagerpostens und die Orte selbst.
///
/// Hier stehen die Regeln, die festlegen, **wo** ein Posten geführt wird:
/// wer einen Ort doppelt anlegt, an einem Ort ohne Arbeit oder Lager
/// einträgt, Orte zusammenlegt oder umbenennt. Die Bestände selbst rechnet
/// der Lagerdienst; hier geht es nur um die Zeilen darum.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 8, 1, 10);

  /// Ein frisches Schema in einer Datenbank im Speicher.
  Future<Database> schema() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  PlaceModel ort(
    String id,
    String name, {
    bool stores = true,
    String? flow,
    int sortOrder = 0,
  }) =>
      PlaceModel(
        id: id,
        name: name,
        stores: stores,
        flow: flow,
        sortOrder: sortOrder,
        createdAt: jetzt,
      );

  StockItemPlaceModel zeile(
    String id,
    String itemId,
    String place, {
    int? nummer,
    double? mindest,
    int sortOrder = 0,
  }) =>
      StockItemPlaceModel(
        id: id,
        itemId: itemId,
        place: place,
        placeNumber: nummer,
        minQuantity: mindest,
        sortOrder: sortOrder,
        createdAt: jetzt,
      );

  /// Einen Ort direkt in die Liste `places` schreiben – so, wie er vor dem
  /// Dienst schon da ist.
  Future<void> ortEintragen(PlaceModel o) async {
    final db = await datenbank.database;
    await db.insert('places', o.toMap());
  }

  // ── StockPlaceService.save ─────────────────────────────────────

  group('StockPlaceService.save', () {
    test('ein Ort am Posten wird angelegt', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);

      final problem = await dienst.save(
        itemId: 'posten-1',
        ort: ort('ort-1', 'Keller'),
        number: 3,
        minimum: 200,
      );

      expect(problem, isNull);
      final orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte, hasLength(1),
          reason: 'der Posten wird an genau einem Ort geführt');
      expect(orte.single.place, 'Keller');
      expect(orte.single.placeNumber, 3,
          reason: 'das Fach ist die Zahl, die der Imker getippt hat');
      expect(orte.single.minQuantity, 200,
          reason: 'der Mindestbestand gilt an diesem Ort');
    });

    test('derselbe Ort zweimal wird abgewiesen, ohne zweite Zeile', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);
      await dienst.save(itemId: 'posten-1', ort: ort('ort-1', 'Keller'));

      final problem = await dienst.save(
        itemId: 'posten-1',
        ort: ort('ort-1', 'Keller'),
        minimum: 50,
      );

      expect(problem,
          'Der Posten wird in „Keller" schon geführt. Ändere dort den '
          'Mindestbestand, statt den Ort zweimal einzutragen.',
          reason: 'der Imker soll den Mindestbestand dort ändern, wo er schon '
              'steht – eine zweite Zeile würde zwei Grenzen für denselben Ort '
              'behaupten');
      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'),
          hasLength(1),
          reason: 'bei einer Abweisung entsteht keine zweite Zeile');
    });

    test('ein Ort, an dem nichts liegen kann, wird abgewiesen', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);

      final problem = await dienst.save(
        itemId: 'posten-1',
        ort: ort('ort-1', 'Abfüllplatz',
            stores: false, flow: PlaceFlows.bottling),
      );

      expect(problem,
          'Am Abfüllplatz liegt nichts: Dort wird gearbeitet. Wähle einen '
          'Ort, an dem etwas liegt.',
          reason: 'am Abfüllplatz wird gebucht, und der Eimer steht nie dort '
              '– ein Posten, der dort „liegt", wäre ein Bestand ohne Ort');
      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'), isEmpty,
          reason: 'abgewiesen heißt: nichts geschrieben');
    });

    test('Fach 0 und ein Mindestbestand unter 0 werden abgewiesen', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);

      final fach = await dienst.save(
        itemId: 'posten-1',
        ort: ort('ort-1', 'Keller'),
        number: 0,
      );
      expect(fach, 'Gezählt wird ab 1.',
          reason: 'Fach 0 gibt es nicht; die Zählung beginnt bei 1');

      final minimum = await dienst.save(
        itemId: 'posten-1',
        ort: ort('ort-1', 'Keller'),
        minimum: -1,
      );
      expect(minimum, 'Ein Mindestbestand unter 0 wäre keine Grenze.',
          reason: 'eine Grenze unter 0 löst nie aus, sie wäre ein Fehler');

      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'), isEmpty,
          reason: 'keiner der beiden Versuche hat etwas geschrieben');
    });

    test('mit id wird dieselbe Zeile geändert, und null löscht Fach und '
        'Mindestbestand', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);
      await dienst.save(
        itemId: 'posten-1',
        ort: ort('ort-1', 'Keller'),
        number: 3,
        minimum: 200,
      );
      final id = (await datenbank.getStockItemPlaces(itemId: 'posten-1'))
          .single
          .id;

      final geaendert = await dienst.save(
        itemId: 'posten-1',
        id: id,
        ort: ort('ort-1', 'Keller'),
        number: 5,
        minimum: 120,
      );
      expect(geaendert, isNull);
      var orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte, hasLength(1),
          reason: 'mit id wird geändert, nicht eine zweite Zeile angelegt');
      expect(orte.single.id, id);
      expect(orte.single.placeNumber, 5);
      expect(orte.single.minQuantity, 120);

      final geloescht = await dienst.save(
        itemId: 'posten-1',
        id: id,
        ort: ort('ort-1', 'Keller'),
        number: null,
        minimum: null,
      );
      expect(geloescht, isNull);
      orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte, hasLength(1), reason: 'der Ort selbst bleibt am Posten');
      expect(orte.single.placeNumber, isNull,
          reason: 'null am Fach nimmt das Fach weg');
      expect(orte.single.minQuantity, isNull,
          reason: 'null am Mindestbestand nimmt die Grenze weg');
    });
  });

  // ── StockPlaceService.ensure ───────────────────────────────────

  group('StockPlaceService.ensure', () {
    test('legt die Zeile an, wenn der Posten dort noch nicht geführt wird',
        () async {
      await schema();
      final dienst = StockPlaceService(datenbank);

      await dienst.ensure('posten-1', 'Keller');

      final orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte.map((o) => o.place), ['Keller'],
          reason: 'nach einer Lieferung an diesem Ort steht der Ort in der '
              'Liste des Postens');
    });

    test('zweimal gerufen, auch mit anderer Schreibweise, entsteht keine '
        'zweite Zeile', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);

      await dienst.ensure('posten-1', 'Keller');
      await dienst.ensure('posten-1', 'keller');

      final orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte, hasLength(1),
          reason: '„keller" und „Keller" sind derselbe Ort');
      expect(orte.single.place, 'Keller',
          reason: 'die Zeile behält die Schreibweise, die zuerst kam');
    });

    test('mit leerem oder fehlendem Ort entsteht nichts', () async {
      await schema();
      final dienst = StockPlaceService(datenbank);

      await dienst.ensure('posten-1', '');
      await dienst.ensure('posten-1', null);

      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'), isEmpty,
          reason: 'ein Posten ohne Ort ist kein Ort in der Liste');
    });
  });

  // ── StockPlaceService.remove ───────────────────────────────────

  group('StockPlaceService.remove', () {
    test('mit Bestand wird abgewiesen, die Zeile bleibt', () async {
      await schema();
      await datenbank.insertStockItemPlace(zeile('z-1', 'posten-1', 'Keller'));
      final dienst = StockPlaceService(datenbank);

      final problem = await dienst.remove(
        zeile('z-1', 'posten-1', 'Keller'),
        bestand: 40,
      );

      expect(problem,
          'In „Keller" liegen noch 40. Erst umlagern oder ausbuchen, dann '
          'den Ort wegnehmen.',
          reason: 'sonst verschwände ein Bestand aus der Liste, der weiter in '
              'den Buchungen steht');
      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'),
          hasLength(1));
    });

    test('mit Bestand 0 geht es, die Zeile ist weg', () async {
      await schema();
      await datenbank.insertStockItemPlace(zeile('z-1', 'posten-1', 'Keller'));
      final dienst = StockPlaceService(datenbank);

      final problem = await dienst.remove(
        zeile('z-1', 'posten-1', 'Keller'),
        bestand: 0,
      );

      expect(problem, isNull);
      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'), isEmpty,
          reason: 'liegt dort nichts mehr, darf der Ort vom Posten');
    });
  });

  // ── StockPlaceService.fold ─────────────────────────────────────

  group('StockPlaceService.fold', () {
    test('doppelte Zeilen werden zu einer: Mindestbestände addiert, das erste '
        'Fach bleibt', () async {
      await schema();
      await datenbank.insertStockItemPlace(zeile('fold-a', 'posten-1', 'Keller',
          mindest: 100, sortOrder: 0));
      await datenbank.insertStockItemPlace(zeile('fold-b', 'posten-1', 'Keller',
          nummer: 4, mindest: 50, sortOrder: 1));
      final dienst = StockPlaceService(datenbank);

      final weg = await dienst.fold('Keller');

      expect(weg, 1,
          reason: 'die Rückgabe zählt die weggefallenen Zeilen');
      final orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte, hasLength(1));
      expect(orte.single.id, 'fold-a',
          reason: 'die Zeile mit dem kleineren Reihenfolgewert bleibt');
      expect(orte.single.minQuantity, 150,
          reason: 'beide Mindestbestände gelten an diesem Ort – addieren, '
              'nicht eine Grenze wegwerfen');
      expect(orte.single.placeNumber, 4,
          reason: 'das Fach ist das erste vorhandene');
    });

    test('eine einzelne Zeile bleibt unangetastet, Rückgabe 0', () async {
      await schema();
      await datenbank.insertStockItemPlace(zeile('solo', 'posten-1', 'Keller',
          nummer: 2, mindest: 100));
      final dienst = StockPlaceService(datenbank);

      final weg = await dienst.fold('Keller');

      expect(weg, 0);
      final orte = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(orte.single.minQuantity, 100,
          reason: 'eine Zeile ohne Doppelgänger wird nicht umgeschrieben');
      expect(orte.single.placeNumber, 2);
    });
  });

  // ── PlaceService ───────────────────────────────────────────────

  group('PlaceService.rename', () {
    test('auf einen vorhandenen Ort legt die beiden zusammen', () async {
      await schema();
      final orte = PlaceService(datenbank);
      await ortEintragen(ort('ort-1', 'Keller'));
      await ortEintragen(ort('ort-2', 'Scheune', sortOrder: 1));
      await datenbank.insertStockItemPlace(zeile('zeile-k', 'posten-1', 'Keller',
          mindest: 200, sortOrder: 0));
      await datenbank.insertStockItemPlace(zeile('zeile-s', 'posten-1',
          'Scheune',
          mindest: 100, sortOrder: 1));

      final problem = await orte.rename(ort('ort-2', 'Scheune'), 'Keller');

      expect(problem, isNull);
      final posten = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(posten, hasLength(1),
          reason: 'der Posten stand an beiden Orten und steht jetzt einmal da');
      expect(posten.single.place, 'Keller');
      expect(posten.single.minQuantity, 300,
          reason: 'die Mindestbestände beider Orte werden addiert');
      expect((await orte.all()).map((o) => o.name), ['Keller'],
          reason: 'die alte Zeile „Scheune" in der Liste der Orte ist weg');
    });
  });

  group('PlaceService.usedNumbers', () {
    test('zählt Eimer und Material zusammen', () async {
      await schema();
      final orte = PlaceService(datenbank);
      await datenbank.insertHoneyBucket(HoneyBucketModel(
        id: 'b1',
        code: 'SO-26-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: jetzt,
        bucketSizeKg: 25,
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        location: 'Keller',
        placeNumber: 1,
        createdAt: jetzt,
      ));
      await datenbank.insertStockItemPlace(zeile('zeile-1', 'posten-1', 'Keller',
          nummer: 2));

      expect(await orte.usedNumbers('Keller'), [1, 2],
          reason: 'in Fach 1 kann ein Eimer stehen und in Fach 2 ein Karton '
              '– wer die Nummer vergibt, muss beides sehen');
    });
  });

  group('PlaceService.remove', () {
    test('ein Ort mit Material darauf bleibt, die Zeile ist noch da',
        () async {
      await schema();
      final orte = PlaceService(datenbank);
      await ortEintragen(ort('ort-1', 'Keller'));
      await datenbank.insertStockItemPlace(zeile('zeile-1', 'posten-1', 'Keller'));
      final keller = ort('ort-1', 'Keller');

      final stand = await orte.usage(keller);
      expect(stand.isFree, isFalse,
          reason: 'am Ort wird Material geführt, also ist er nicht frei');

      final problem = await orte.remove(keller);

      expect(problem, startsWith('Hier liegt noch etwas:'),
          reason: 'der Bildschirm zeigt diesen Satz vor dem Löschen');
      expect((await orte.all()).map((o) => o.name), ['Keller'],
          reason: 'gesperrt: die Zeile des Ortes darf nicht verschwinden');
    });
  });

  group('PlaceService.rename mit Lagerbuchungen', () {
    test('zieht den Ort am Posten und an den Buchungen mit', () async {
      await schema();
      final orte = PlaceService(datenbank);
      await ortEintragen(ort('ort-1', 'Keller'));
      await datenbank.insertStockItemPlace(zeile('zeile-1', 'posten-1', 'Keller'));
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'bew-1',
        itemId: 'posten-1',
        date: jetzt,
        quantity: 5,
        reason: StockReasons.consumption,
        place: 'Keller',
        createdAt: jetzt,
      ));

      final problem = await orte.rename(ort('ort-1', 'Keller'), 'Keller Regal');

      expect(problem, isNull);
      final posten = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(posten.single.place, 'Keller Regal',
          reason: 'die Liste des Postens kennt den neuen Namen');
      final buchungen = await datenbank.getStockMovements('posten-1');
      expect(buchungen.single.place, 'Keller Regal',
          reason: 'die Buchung trägt den Ort, aus dem sich der Bestand '
              'rechnet – sonst fiele er unter „ohne Ort"');
    });
  });

  // ── Migration v27 → v28 ────────────────────────────────────────

  group('Migration v27 → v28', () {
    test('eine Entnahme am Regal bekommt ihren Ort aus der Notiz', () async {
      final db = await schema();
      await db.insert('places', ort('ort-2', 'Regal 2').toMap());
      await db.insert(
          'stock_movements',
          StockMovementModel(
            id: 'bew-alt',
            itemId: 'posten-1',
            date: jetzt,
            quantity: -12,
            reason: StockReasons.consumption,
            note: 'Entnahme am Regal Regal 2',
            createdAt: jetzt,
          ).toMap());

      await DatabaseService.readShelfWithdrawalPlaces(db);

      final buchung = (await db.query('stock_movements',
              where: 'id = ?', whereArgs: ['bew-alt']))
          .single;
      expect(buchung['place'], 'Regal 2',
          reason: 'der Ort steht jetzt in der Spalte, wo der Bestand ihn '
              'findet');
      expect(buchung['note'], 'Entnahme am Regal',
          reason: 'die Notiz nennt den Ort nicht mehr – er steht in der '
              'Spalte');

      final posten = await datenbank.getStockItemPlaces(itemId: 'posten-1');
      expect(posten.map((o) => o.place), ['Regal 2'],
          reason: 'wo eine Buchung einen Ort bekommt, wird der Posten dort '
              'geführt');
    });

    test('eine Notiz mit einem unbekannten Ort bleibt, wie sie war', () async {
      final db = await schema();
      await db.insert('places', ort('ort-2', 'Regal 2').toMap());
      await db.insert(
          'stock_movements',
          StockMovementModel(
            id: 'bew-alt',
            itemId: 'posten-1',
            date: jetzt,
            quantity: -12,
            reason: StockReasons.consumption,
            note: 'Entnahme am Regal Regal 3',
            createdAt: jetzt,
          ).toMap());

      await DatabaseService.readShelfWithdrawalPlaces(db);

      final buchung = (await db.query('stock_movements',
              where: 'id = ?', whereArgs: ['bew-alt']))
          .single;
      expect(buchung['place'], isNull,
          reason: 'geraten wird nicht: „Regal 3" gibt es nicht, also kein Ort');
      expect(buchung['note'], 'Entnahme am Regal Regal 3',
          reason: 'die Notiz bleibt unverändert, solange sie nichts übernimmt');
      expect(await datenbank.getStockItemPlaces(itemId: 'posten-1'), isEmpty,
          reason: 'ohne übernommenen Ort wird auch kein Posten-Ort angelegt');
    });
  });
}
