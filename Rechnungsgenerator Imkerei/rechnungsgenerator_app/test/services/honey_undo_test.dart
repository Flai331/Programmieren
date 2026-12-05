import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/booking_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';

/// Rückgängig an einer Verlaufszeile.
///
/// Seine Bitte: „Und beim Verlauf auch rückgängig machen Knopf einbauen. Auch
/// schon vorher gewesen bevor der Knopf da war." Es geht also nicht nur um
/// neue Zeilen – auch die Abfüllungen, die er längst gebucht hat, müssen sich
/// zurückdrehen lassen. Genau da liegt das Heikle:
///
/// * **Neue** Abfüllungen tragen ihre Kennung an jeder Lagerbuchung
///   (`honey_event_id`, Schema v18). Die Zuordnung ist sicher.
/// * **Alte** tragen nur die Notiz „abgefüllt SO-26-042". Die ist nicht
///   eindeutig – zwei Abfüllungen desselben Eimers am selben Tag sehen
///   gleich aus. Darum heißt der Treffer dort *vermutet*, wird dem Imker
///   vorgelegt und nur auf seinen Haken hin zurückgedreht.
///
/// Und zweitens: Ein Zustand lässt sich nur an der jüngsten Zeile
/// zurücknehmen. Eine ältere zurückzudrehen hieße, den Verlauf umzuschreiben.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // ── Die reine Rechnung ──────────────────────────────────────────

  HoneyBucketModel derEimer({String state = HoneyStates.readyToBottle}) =>
      HoneyBucketModel(
        id: 'b1',
        code: 'SO-26-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        state: state,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  HoneyBucketEventModel zeile({
    required String id,
    required String art,
    DateTime? wann,
    String? state,
    double? kg,
    int? glaeser,
    String? ort,
    String? notiz,
  }) =>
      HoneyBucketEventModel(
        id: id,
        bucketId: 'b1',
        date: wann ?? DateTime(2026, 11, 20),
        kind: art,
        state: state,
        removedKg: kg,
        jarCount: glaeser,
        location: ort,
        note: notiz,
        createdAt: wann ?? DateTime(2026, 11, 20),
      );

  group('Was ein Rückgängig tun würde', () {
    test('eine Abfüllung gibt die Kilo zurück', () {
      final e = zeile(
          id: 'a1', art: HoneyEventKinds.bottling, kg: 24, glaeser: 48);
      final plan = HoneyService.planUndo(
          event: e, bucket: derEimer(), events: [e]);

      expect(plan.isPossible, isTrue);
      expect(plan.effect, '24 kg kommen zurück in den Eimer SO-26-042.');
    });

    test('eine Rest-Zeile sagt, dass der Eimer nicht mehr leer ist', () {
      final e = zeile(id: 'r1', art: HoneyEventKinds.remainder, kg: 1);
      final plan = HoneyService.planUndo(
          event: e, bucket: derEimer(), events: [e]);

      expect(plan.effect, contains('1 kg Rest'));
      expect(plan.effect, contains('nicht mehr als leer'));
    });

    test('ein Zustand geht auf den davor zurück', () {
      final neu = zeile(
          id: 'z2',
          art: HoneyEventKinds.state,
          state: HoneyStates.readyToBottle);
      final alt = zeile(
          id: 'z1',
          art: HoneyEventKinds.state,
          state: HoneyStates.seeded,
          wann: DateTime(2026, 11, 10));

      final plan = HoneyService.planUndo(
          event: neu, bucket: derEimer(), events: [neu, alt]);

      expect(plan.isPossible, isTrue);
      expect(plan.effect,
          'Der Zustand geht zurück auf „${HoneyStates.labelOf(HoneyStates.seeded)}".');
    });

    test('ein älterer Zustand bleibt stehen', () {
      // Die Mutation, die das fangen soll: jede Zustandszeile darf zurück.
      // Dann stünde der Eimer auf „geimpft", obwohl er längst abfüllfertig
      // ist – und der Verlauf behauptete beides.
      final neu = zeile(
          id: 'z2',
          art: HoneyEventKinds.state,
          state: HoneyStates.readyToBottle);
      final alt = zeile(
          id: 'z1',
          art: HoneyEventKinds.state,
          state: HoneyStates.seeded,
          wann: DateTime(2026, 11, 10));

      final plan = HoneyService.planUndo(
          event: alt, bucket: derEimer(), events: [neu, alt]);

      expect(plan.isPossible, isFalse);
      expect(plan.blocked, contains('neuere Zustände'));
    });

    test('der erste Zustand eines Eimers hat kein Davor', () {
      final erste = zeile(
          id: 'z1',
          art: HoneyEventKinds.state,
          state: HoneyStates.extracted);

      final plan = HoneyService.planUndo(
          event: erste, bucket: derEimer(), events: [erste]);

      expect(plan.isPossible, isFalse);
      expect(plan.blocked, contains('erste Zustand'));
    });

    test('„leer" lässt sich nicht von Hand zurücknehmen, solange der Eimer '
        'leer ist', () {
      // Diesen Zustand setzt die App selbst. Ließe er sich wegnehmen, stünde
      // ein leerer Eimer wieder als abfüllfertig in der Liste – und beim
      // nächsten Blick wäre nichts drin.
      final leer = zeile(
          id: 'z2', art: HoneyEventKinds.state, state: HoneyStates.empty);
      final alt = zeile(
          id: 'z1',
          art: HoneyEventKinds.state,
          state: HoneyStates.readyToBottle,
          wann: DateTime(2026, 11, 10));

      final plan = HoneyService.planUndo(
        event: leer,
        bucket: derEimer(state: HoneyStates.empty),
        events: [leer, alt],
        isEmptied: true,
      );

      expect(plan.isPossible, isFalse);
      expect(plan.blocked, contains('Buchung zurück'));
    });

    test('ein Platz geht auf den davor zurück – oder auf keinen', () {
      final neu = zeile(
          id: 'p2', art: HoneyEventKinds.location, ort: 'Keller Regal 3');
      final alt = zeile(
          id: 'p1',
          art: HoneyEventKinds.location,
          ort: 'Wärmeschrank',
          wann: DateTime(2026, 11, 10));

      expect(
          HoneyService.planUndo(
                  event: neu, bucket: derEimer(), events: [neu, alt])
              .effect,
          'Der Platz geht zurück auf „Wärmeschrank".');
      expect(
          HoneyService.planUndo(event: alt, bucket: derEimer(), events: [alt])
              .effect,
          contains('keinen Platz mehr'));
    });

    test('eine Markierung wird über ihre Beschriftung zurückgelesen', () {
      final neu = zeile(
          id: 'm2',
          art: HoneyEventKinds.crystallization,
          notiz: 'Markierung entfernt');
      final alt = zeile(
          id: 'm1',
          art: HoneyEventKinds.crystallization,
          notiz: HoneyCrystallization.labelOf(HoneyCrystallization.coarse),
          wann: DateTime(2026, 11, 10));

      expect(
          HoneyService.planUndo(
                  event: neu, bucket: derEimer(), events: [neu, alt])
              .effect,
          contains(HoneyCrystallization.labelOf(HoneyCrystallization.coarse)));
      // Und davor war keine – dann ist sie danach weg.
      expect(
          HoneyService.planUndo(event: alt, bucket: derEimer(), events: [alt])
              .effect,
          'Die Markierung ist danach weg.');
    });

    test('eine Wärmeschrank-Zeile verschwindet, die Uhr rechnet weiter', () {
      final e = zeile(id: 'w1', art: HoneyEventKinds.warmerIn, notiz: '48 h');
      expect(
          HoneyService.planUndo(event: e, bucket: derEimer(), events: [e])
              .effect,
          contains('Wärmeschrank-Uhr'));
    });

    test('ohne Eimer geht nichts', () {
      final e = zeile(id: 'a1', art: HoneyEventKinds.bottling, kg: 24);
      final plan =
          HoneyService.planUndo(event: e, bucket: null, events: [e]);
      expect(plan.isPossible, isFalse);
    });
  });

  // ── Am echten Eimer ─────────────────────────────────────────────

  late DatabaseService datenbank;

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 18),
    );
    datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  Future<HoneyBucketModel> eimerAnlegen() async {
    final bucket = derEimer();
    await datenbank.insertHoneyBucket(bucket);
    // Die Zeile, die `createBucket` schreibt: Jeder echte Eimer trägt seinen
    // Anfangszustand im Verlauf. Ohne sie wüsste ein Rückgängig nicht, wohin
    // der Zustand zurückgeht.
    await datenbank.insertHoneyEvent(HoneyBucketEventModel(
      id: 'z-angelegt',
      bucketId: 'b1',
      date: DateTime(2026, 7, 14),
      kind: HoneyEventKinds.state,
      state: HoneyStates.readyToBottle,
      note: 'angelegt',
      createdAt: DateTime(2026, 7, 14),
    ));
    await datenbank.insertStockItem(StockItemModel(
      id: 'glas-so-500',
      name: '',
      category: StockCategories.honey,
      unit: 'Stk',
      variety: HoneyVarieties.summer,
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    ));
    await datenbank.insertStockItem(StockItemModel(
      id: 'leer-500',
      name: '',
      category: StockCategories.jars,
      unit: 'Stk',
      jarSizeG: 500,
      createdAt: DateTime(2026, 3, 1),
    ));
    return bucket;
  }

  /// Füllt ab und bucht dabei zwei Lagerzeilen, wie die Vorgabe es tut.
  Future<void> abfuellen(
    HoneyService service,
    HoneyBucketModel bucket, {
    int glaeser = 48,
    bool leer = false,
    DateTime? wann,
  }) async {
    final plan = HoneyService.planBottling(jarSizeG: 500, jars: glaeser);
    await service.bottle(
      bucket: bucket,
      plan: plan,
      bookings: [
        PlannedBooking(
          key: 'ziel',
          item: StockItemModel(
            id: 'glas-so-500',
            name: '',
            category: StockCategories.honey,
            unit: 'Stk',
            variety: HoneyVarieties.summer,
            jarSizeG: 500,
            createdAt: DateTime(2026, 3, 1),
          ),
          label: 'Honig Sommerblüte 500 g',
          quantity: glaeser.toDouble(),
          isInbound: true,
          isTarget: true,
          reason: StockReasons.bottling,
        ),
        PlannedBooking(
          key: 'leergut',
          item: StockItemModel(
            id: 'leer-500',
            name: '',
            category: StockCategories.jars,
            unit: 'Stk',
            jarSizeG: 500,
            createdAt: DateTime(2026, 3, 1),
          ),
          label: 'Gläser (Leergut) 500 g',
          quantity: glaeser.toDouble(),
          isInbound: false,
          reason: StockReasons.bottling,
        ),
      ],
      date: wann ?? DateTime(2026, 11, 20),
      emptyBucket: leer,
    );
  }

  Future<List<HoneyBucketEventModel>> verlauf() =>
      datenbank.getHoneyEvents('b1');

  Future<HoneyBucketEventModel> zeileVom(String art) async =>
      (await verlauf()).firstWhere((e) => e.kind == art);

  /// Der Bestand der beiden Posten – gezählt, nicht gelesen: Die Summe der
  /// Bewegungen *ist* der Bestand. Ein Posten ohne Bewegung fehlt in der
  /// Rückgabe, damit „leer" wirklich leer heißt.
  Future<Map<String, double>> lager() async {
    final summe = <String, double>{};
    for (final id in ['glas-so-500', 'leer-500']) {
      final zeilen = await datenbank.getStockMovements(id);
      if (zeilen.isEmpty) continue;
      summe[id] = zeilen.fold<double>(0, (a, z) => a + z.quantity);
    }
    return summe;
  }

  group('Eine Abfüllung zurücknehmen', () {
    test('die Kilo kommen zurück und das Lager wird mitgedreht', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket, leer: true);
      expect((await service.status(bucket)).currentKg, 0);
      expect(await lager(), {'glas-so-500': 48.0, 'leer-500': -48.0});

      await service.undo(await zeileVom(HoneyEventKinds.bottling));

      // Die Abfüllung ist weg; der Rest, der danach gebucht wurde, bleibt
      // stehen – das war eine eigene Buchung.
      final s = await service.status(bucket);
      expect(s.bottledKg, 0);
      expect(s.remainderKg, 1);
      expect(s.currentKg, 24);
      expect(await lager(), isEmpty);
    });

    test('der Eimer ist danach nicht mehr leer', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket, leer: true);
      expect((await datenbank.getHoneyBucket('b1'))!.state,
          HoneyStates.empty);

      await service.undo(await zeileVom(HoneyEventKinds.bottling));

      // Die Mutation, die das fangen soll: der Zustand bleibt auf „leer".
      // Dann stünde ein Eimer mit 24 kg als erledigt im Keller.
      expect((await datenbank.getHoneyBucket('b1'))!.state,
          HoneyStates.readyToBottle);
      // Und die automatische „leer"-Zeile geht mit: sie war die Folge einer
      // Buchung, die es nicht mehr gibt.
      final zustaende = (await verlauf())
          .where((e) => e.kind == HoneyEventKinds.state)
          .map((e) => e.state)
          .toList();
      expect(zustaende, isNot(contains(HoneyStates.empty)));
    });

    test('ohne Haken bleiben die Lagerzeilen stehen', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket);

      await service.undo(await zeileVom(HoneyEventKinds.bottling),
          withMovements: false);

      expect((await service.status(bucket)).currentKg, 25);
      expect(await lager(), {'glas-so-500': 48.0, 'leer-500': -48.0},
          reason: 'wer den Haken wegnimmt, will die Gläser behalten');
    });

    test('die Lagerzeilen tragen die Kennung der Abfüllung', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket);
      final abfuellung = await zeileVom(HoneyEventKinds.bottling);

      final zeilen =
          await datenbank.getStockMovementsForHoneyEvent(abfuellung.id);

      expect(zeilen, hasLength(2));
      expect(zeilen.every((z) => z.isLinked), isTrue);
      final plan = await service.undoPlan(abfuellung);
      expect(plan.movementsCertain, isTrue,
          reason: 'verknüpft ist nicht geraten');
      expect(plan.movements, hasLength(2));
    });

    test('zwei Abfüllungen an einem Tag bleiben auseinanderzuhalten',
        () async {
      // Genau der Fall, an dem die Notiz allein scheitert – mit Kennung
      // nicht.
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket, glaeser: 20);
      await abfuellen(service, bucket, glaeser: 10);

      final abfuellungen = (await verlauf())
          .where((e) => e.isBottling)
          .toList(growable: false);
      expect(abfuellungen, hasLength(2));

      final erste = abfuellungen.firstWhere((e) => e.jarCount == 20);
      final plan = await service.undoPlan(erste);
      expect(plan.movements.map((z) => z.quantity.abs()).toSet(), {20.0},
          reason: 'nur die Zeilen *dieser* Abfüllung');

      await service.undo(erste);
      expect(await lager(), {'glas-so-500': 10.0, 'leer-500': -10.0});
    });
  });

  group('Eine Abfüllung von früher, ohne Kennung', () {
    /// Dieselbe Buchung wie vor Schema v18: Lagerzeilen mit Notiz und Datum,
    /// aber ohne `honey_event_id`.
    Future<void> alteAbfuellung(DateTime wann, {int glaeser = 48}) async {
      await datenbank.insertHoneyEvent(HoneyBucketEventModel(
        id: 'alt-1',
        bucketId: 'b1',
        date: wann,
        kind: HoneyEventKinds.bottling,
        removedKg: glaeser * 0.5,
        jarCount: glaeser,
        createdAt: wann,
      ));
      for (final (id, menge, zugang) in [
        ('glas-so-500', glaeser.toDouble(), true),
        ('leer-500', -glaeser.toDouble(), false),
      ]) {
        await datenbank.insertStockMovement(StockMovementModel(
          id: 'bew-$id',
          itemId: id,
          date: wann,
          quantity: menge,
          reason: StockReasons.bottling,
          note: HoneyService.movementNote('SO-26-042', inbound: zugang),
          createdAt: wann,
        ));
      }
    }

    test('wird über Notiz und Datum gefunden – und als vermutet gemeldet',
        () async {
      final service = await dienst();
      await eimerAnlegen();
      await alteAbfuellung(DateTime(2026, 10, 2));

      final plan = await service.undoPlan(await zeileVom(
          HoneyEventKinds.bottling));

      expect(plan.isPossible, isTrue);
      expect(plan.movements, hasLength(2));
      // Der Unterschied, auf den es ankommt: gefunden ist nicht verknüpft.
      // Darum ist der Haken im Dialog nicht vorbelegt.
      expect(plan.movementsCertain, isFalse);
    });

    test('und lässt sich mitsamt Lager zurückdrehen', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await alteAbfuellung(DateTime(2026, 10, 2));
      expect((await service.status(bucket)).currentKg, 1);

      await service.undo(await zeileVom(HoneyEventKinds.bottling));

      expect((await service.status(bucket)).currentKg, 25);
      expect(await lager(), isEmpty);
    });

    test('eine Buchung von einem anderen Tag bleibt unberührt', () async {
      // Die Mutation, die das fangen soll: die Suche lässt das Datum weg.
      // Dann nähme ein Rückgängig die Zeilen aller Abfüllungen dieses
      // Eimers mit.
      final service = await dienst();
      await eimerAnlegen();
      await alteAbfuellung(DateTime(2026, 10, 2), glaeser: 48);
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'bew-anderer-tag',
        itemId: 'leer-500',
        date: DateTime(2026, 9, 1),
        quantity: -10,
        reason: StockReasons.bottling,
        note: HoneyService.movementNote('SO-26-042', inbound: false),
        createdAt: DateTime(2026, 9, 1),
      ));

      await service.undo(await zeileVom(HoneyEventKinds.bottling));

      expect(await lager(), {'leer-500': -10.0});
    });

    test('eine Buchung eines anderen Eimers bleibt unberührt', () async {
      final service = await dienst();
      await eimerAnlegen();
      await alteAbfuellung(DateTime(2026, 10, 2));
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'bew-fremd',
        itemId: 'leer-500',
        date: DateTime(2026, 10, 2),
        quantity: -7,
        reason: StockReasons.bottling,
        note: HoneyService.movementNote('FR-26-011', inbound: false),
        createdAt: DateTime(2026, 10, 2),
      ));

      await service.undo(await zeileVom(HoneyEventKinds.bottling));

      expect(await lager(), {'leer-500': -7.0});
    });

    test('eine von Hand gebuchte Zeile wird nicht eingesammelt', () async {
      final service = await dienst();
      await eimerAnlegen();
      await alteAbfuellung(DateTime(2026, 10, 2));
      await datenbank.insertStockMovement(StockMovementModel(
        id: 'bew-hand',
        itemId: 'leer-500',
        date: DateTime(2026, 10, 2),
        quantity: 300,
        reason: StockReasons.purchase,
        note: 'Palette geliefert',
        createdAt: DateTime(2026, 10, 2),
      ));

      await service.undo(await zeileVom(HoneyEventKinds.bottling));

      expect(await lager(), {'leer-500': 300.0});
    });
  });

  group('Einen Platz zurücknehmen', () {
    // Der Platz ist Ort und Nummer zusammen. Das Zurücknehmen setzt beides
    // auf den Stand der Zeile davor – und wo vorher nichts war, ist danach
    // auch nichts.

    /// Zwei Zeilen dürfen nicht dieselbe Zeit tragen, sonst ist „die jüngste"
    /// nicht eindeutig: Der Verlauf sortiert nach Zeit.
    Future<void> kurzWarten() =>
        Future<void>.delayed(const Duration(milliseconds: 2));

    test('die Nummer geht mit zurück', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      final mitNummerEins = await service.setLocation(bucket, 'Keller Regal',
          number: 1);
      await kurzWarten();
      await service.setLocation(mitNummerEins, 'Keller Regal', number: 5);

      await service.undo(await zeileVom(HoneyEventKinds.location));

      final zurueck = await datenbank.getHoneyBucket('b1');
      expect(zurueck!.location, 'Keller Regal');
      expect(zurueck.placeNumber, 1);
    });

    test('hatte er vorher keine Nummer, hat er danach auch keine', () async {
      // Die Mutation, die das fängt: `clearPlaceNumber: false`. Dann bliebe
      // die 3 am Eimer stehen, obwohl die Zeile davor keine Nummer hatte.
      final service = await dienst();
      final bucket = await eimerAnlegen();
      final ohneNummer =
          await service.setLocation(bucket, 'Keller Regal');
      await kurzWarten();
      await service.setLocation(ohneNummer, 'Keller Regal', number: 3);

      await service.undo(await zeileVom(HoneyEventKinds.location));

      final zurueck = await datenbank.getHoneyBucket('b1');
      expect(zurueck!.location, 'Keller Regal');
      expect(zurueck.placeNumber, isNull);
    });

    test('stand er vorher nirgends, steht er danach nirgends', () async {
      // Die Mutation, die das fängt: ohne `clearLocation` bliebe der leere
      // Text `''` als Ort am Eimer stehen – und die Auswahl zeigte einen Ort
      // ohne Namen.
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await service.setLocation(bucket, 'Keller Regal', number: 2);
      final eintrag = await zeileVom(HoneyEventKinds.location);

      final vorschau = await service.undoPlan(eintrag);
      expect(vorschau.effect,
          'Der Eimer hat danach keinen Platz mehr eingetragen.');

      await service.undo(eintrag);

      final zurueck = await datenbank.getHoneyBucket('b1');
      expect(zurueck!.location, isNull, reason: 'nicht der leere Text');
      expect(zurueck.placeNumber, isNull);
    });

    test('die Vorschau nennt den ganzen Platz, der zurückgeht', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      final mitNummerEins = await service.setLocation(bucket, 'Keller Regal',
          number: 1);
      await kurzWarten();
      await service.setLocation(mitNummerEins, 'Keller Regal', number: 5);

      final vorschau =
          await service.undoPlan(await zeileVom(HoneyEventKinds.location));

      expect(vorschau.isPossible, isTrue);
      expect(vorschau.effect, 'Der Platz geht zurück auf „Keller Regal · 1".');
    });
  });

  group('Die anderen Zeilen', () {
    test('ein Rest kommt zurück und der Eimer ist nicht mehr leer', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket, leer: true);

      await service.undo(await zeileVom(HoneyEventKinds.remainder));

      final s = await service.status(bucket);
      expect(s.remainderKg, 0);
      expect(s.currentKg, 1);
      expect((await datenbank.getHoneyBucket('b1'))!.state,
          HoneyStates.readyToBottle);
    });

    test('eine Entnahme kommt zurück', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await service.withdraw(bucket: bucket, kg: 5, note: 'Met');

      await service.undo(await zeileVom(HoneyEventKinds.withdrawal));

      expect((await service.status(bucket)).currentKg, 25);
      expect((await verlauf()).where((e) => e.kind ==
          HoneyEventKinds.withdrawal), isEmpty);
    });

    test('ein Haken geht zurück auf den davor', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      final geimpft = await service.setState(bucket, HoneyStates.seeded);
      await service.setState(geimpft, HoneyStates.readyToBottle);

      await service.undo((await verlauf())
          .firstWhere((e) => e.state == HoneyStates.readyToBottle));

      expect((await datenbank.getHoneyBucket('b1'))!.state,
          HoneyStates.seeded);
    });

    test('ein Platz geht zurück auf den davor', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      final erst = await service.setLocation(bucket, 'Wärmeschrank');
      await service.setLocation(erst, 'Keller Regal 3');

      await service.undo((await verlauf())
          .firstWhere((e) => e.location == 'Keller Regal 3'));

      expect((await datenbank.getHoneyBucket('b1'))!.location,
          'Wärmeschrank');
    });

    test('eine Markierung geht zurück auf die davor', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      final grob = await service.setCrystallization(
          bucket, HoneyCrystallization.coarse);
      await service.setCrystallization(grob, null);
      expect((await datenbank.getHoneyBucket('b1'))!.crystallization, isNull);

      await service.undo((await verlauf()).firstWhere(
          (e) => e.kind == HoneyEventKinds.crystallization));

      expect((await datenbank.getHoneyBucket('b1'))!.crystallization,
          HoneyCrystallization.coarse);
    });

    test('eine Wärmeschrank-Uhr lässt sich zurücknehmen', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await service.startWarmer(bucket, at: DateTime(2026, 11, 20, 8));
      expect(HoneyWarmer.fromEvents(await verlauf()), isNotNull);

      await service.undo(await zeileVom(HoneyEventKinds.warmerIn));

      // Die Uhr wird aus den Zeilen gerechnet – ist die Zeile weg, läuft
      // keine mehr. Keine zweite Wahrheit, die nachgezogen werden müsste.
      expect(HoneyWarmer.fromEvents(await verlauf()), isNull);
    });

    test('„leer" von Hand zurücknehmen wird abgewiesen', () async {
      final service = await dienst();
      final bucket = await eimerAnlegen();
      await abfuellen(service, bucket, glaeser: 50);

      final leerZeile = (await verlauf()).firstWhere((e) =>
          e.kind == HoneyEventKinds.state && e.state == HoneyStates.empty);

      await expectLater(
        service.undo(leerZeile),
        throwsA(isA<HoneyUndoException>()),
      );
      expect((await datenbank.getHoneyBucket('b1'))!.state,
          HoneyStates.empty);
    });
  });

  group('Die Spalte kommt bei einem Update dazu', () {
    /// `stock_movements` wie vor Schema v18 – eingefroren, damit der Test
    /// nicht gegen die heutige Tabelle fährt und sich selbst bestätigt.
    const alteTabelle = '''
      CREATE TABLE stock_movements (
        id TEXT PRIMARY KEY,
        item_id TEXT NOT NULL,
        date TEXT NOT NULL,
        quantity REAL NOT NULL,
        reason TEXT NOT NULL,
        note TEXT,
        hive_action_id TEXT,
        invoice_id TEXT,
        purchase_id TEXT,
        unit_cost REAL,
        created_at TEXT
      )
    ''';

    Future<List<String>> spalten(Database db) async {
      final info = await db.rawQuery('PRAGMA table_info(stock_movements)');
      return info.map((r) => r['name'] as String).toList();
    }

    test('vorher fehlt sie, danach ist sie da', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 17));
      addTearDown(db.close);
      await db.execute(alteTabelle);

      expect(await spalten(db), isNot(contains('honey_event_id')));

      await DatabaseService.createStockMovementHoneyLink(db);

      expect(await spalten(db), contains('honey_event_id'));
    });

    test('bestehende Buchungen bleiben und sind leer', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 17));
      addTearDown(db.close);
      await db.execute(alteTabelle);
      await db.insert('stock_movements', {
        'id': 'alt-1',
        'item_id': 'leer-500',
        'date': DateTime(2026, 4, 1).toIso8601String(),
        'quantity': -120.0,
        'reason': StockReasons.bottling,
        'note': 'abgefüllt SO-26-042',
        'created_at': DateTime(2026, 4, 1).toIso8601String(),
      });

      await DatabaseService.createStockMovementHoneyLink(db);

      final reihe = (await db.query('stock_movements')).single;
      // Erst die Spalten, dann der Wert: null wäre es auch ohne Spalte.
      expect(reihe.keys, contains('honey_event_id'));
      expect(reihe['honey_event_id'], isNull);
      final gelesen = StockMovementModel.fromMap(reihe);
      expect(gelesen.note, 'abgefüllt SO-26-042');
      expect(gelesen.isLinked, isFalse);
    });

    test('ist mehrfach ausführbar', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 17));
      addTearDown(db.close);
      await db.execute(alteTabelle);

      for (var i = 0; i < 3; i++) {
        await DatabaseService.createStockMovementHoneyLink(db);
      }

      expect(
          (await spalten(db)).where((s) => s == 'honey_event_id'),
          hasLength(1));
    });

    test('eine Datenbank ohne die Tabelle hält den Schritt aus', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 17));
      addTearDown(db.close);

      await DatabaseService.createStockMovementHoneyLink(db);
    });

    test('der Schritt läuft auch über upgradeForTests', () async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 17));
      addTearDown(db.close);
      await db.execute(alteTabelle);

      await DatabaseService().upgradeForTests(db, 17);

      expect(await spalten(db), contains('honey_event_id'));
    });
  });
}
