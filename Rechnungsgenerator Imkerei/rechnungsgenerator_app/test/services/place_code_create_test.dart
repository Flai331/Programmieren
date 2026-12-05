import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/services/scan_service.dart';

/// Einen Ort-Aufkleber anlegen, ohne vorher einen zu scannen.
///
/// Der Aufkleber bekommt entweder die eingetippte Nummer oder eine frische.
/// Zeigt die Nummer schon auf etwas anderes, wird **nichts** ersetzt: Sonst
/// wäre ein Aufkleber vom Eimer genommen, ohne dass es jemand merkt.
///
/// Seit Build 63 steht der Ablauf nicht mehr am Aufkleber, sondern am Ort
/// (`places.flow`). Der Aufkleber trägt nur noch den Ort und das Fach.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseService datenbank;

  Future<ScanService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 27),
    );
    datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return ScanService(datenbank);
  }

  test('ein neuer Aufkleber für einen Ort mit Ablauf wird angelegt', () async {
    final service = await dienst();
    final orte = PlaceService(datenbank);
    expect(
        await orte.create(name: 'Wärmeschrank', flow: PlaceFlows.warmer),
        isNull);

    final zeile = await service.createPlaceCode(name: 'Wärmeschrank');

    expect(zeile, isNotNull);
    expect(zeile!.kind, ScanKinds.place);
    expect(zeile.target, 'Wärmeschrank');
    expect(zeile.value, startsWith('ort-'));

    final alle = await service.allPlaceCodes();
    expect(alle, hasLength(1));
    expect(alle.single.target, 'Wärmeschrank');

    // Der Ablauf kommt vom Ort, nicht vom Aufkleber.
    final treffer = await service.resolve(zeile.value, source: ScanSources.qr);
    expect(treffer.flow, PlaceFlows.warmer);
  });

  test('ein Ort ohne Ablauf bekommt einen Aufkleber ohne Ablauf', () async {
    final service = await dienst();

    final zeile = await service.createPlaceCode(name: 'Keller');

    expect(zeile, isNotNull);
    final gespeichert = await datenbank.getScanCode(zeile!.value);
    expect(gespeichert!.targetNumber, isNull);
    final treffer = await service.resolve(zeile.value, source: ScanSources.qr);
    expect(treffer.kind, ScanKinds.place);
    expect(treffer.flow, isNull,
        reason: 'ein Ort ohne Ablauf ist der gewöhnliche Lagerort');
  });

  test('ein unbekannter Ablauf am Ort wird beim Scannen nicht übernommen',
      () async {
    final service = await dienst();
    // Eine Zeile aus einer späteren Fassung: Der Ort ist da, sein Ablauf
    // kennt diese Fassung nicht.
    final db = await datenbank.database;
    await db.insert('places', {
      'id': 'p-k',
      'name': 'Kühlraum',
      'stores': 1,
      'flow': 'kuehlraum',
      'sort_order': 0,
      'created_at': DateTime(2026, 12, 3).toIso8601String(),
    });

    final zeile = await service.createPlaceCode(name: 'Kühlraum');

    expect(zeile, isNotNull,
        reason: 'der Aufkleber selbst wird trotzdem angelegt');
    final treffer = await service.resolve(zeile!.value, source: ScanSources.qr);
    expect(treffer.place, 'Kühlraum');
    expect(treffer.flow, isNull,
        reason: 'ein Ablauf, den es hier nicht gibt, führt nicht ins Leere');
  });

  test('mit eigener Nummer bekommt der Aufkleber genau diese Nummer', () async {
    final service = await dienst();

    final zeile = await service.createPlaceCode(
      name: 'Keller',
      value: 'ABC-123',
    );

    expect(zeile, isNotNull);
    expect(zeile!.value, 'ABC-123');
    final gespeichert = await datenbank.getScanCode('ABC-123');
    expect(gespeichert!.target, 'Keller');
  });

  test('eine Nummer, die schon auf einen Eimer zeigt, wird NICHT überschrieben',
      () async {
    final service = await dienst();
    // Der Eimer muss wirklich existieren: Zeigt ein gelernter Code auf einen
    // fehlenden Eimer, gilt er als unbekannt und ist frei.
    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'eimer-1',
      code: 'EIMER-1',
      number: 1,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 7, 14),
    ));
    await service.learn(
      value: 'ABC-123',
      source: ScanSources.qr,
      kind: ScanKinds.bucket,
      target: 'eimer-1',
    );

    final ergebnis = await service.createPlaceCode(
      name: 'Keller',
      value: 'ABC-123',
    );

    // Still ersetzen hieße, einen Aufkleber vom Eimer zu nehmen, ohne dass es
    // jemand merkt. Darum null, und die alte Zuordnung bleibt stehen.
    expect(ergebnis, isNull);
    final alt = await datenbank.getScanCode('ABC-123');
    expect(alt, isNotNull);
    expect(alt!.kind, ScanKinds.bucket);
    expect(alt.target, 'eimer-1');
  });

  test('dieselbe Nummer auf DENSELBEN Ort ist derselbe Aufkleber', () async {
    final service = await dienst();

    await service.createPlaceCode(name: 'Keller', value: 'ABC-123');
    final zweite = await service.createPlaceCode(
      name: 'Keller',
      value: 'ABC-123',
      number: 3,
    );

    expect(zweite, isNotNull);
    expect(zweite!.targetNumber, 3,
        reason: 'das Fach der zweiten Angabe gilt');
    final alle = await datenbank.getScanCodesByKind(ScanKinds.place);
    expect(alle, hasLength(1), reason: 'es gibt nur eine Zeile');
    expect(alle.single.targetNumber, 3);
  });

  test('ein leerer Name gibt null zurück und legt nichts an', () async {
    final service = await dienst();

    expect(await service.createPlaceCode(name: ''), isNull);
    expect(await service.createPlaceCode(name: '   '), isNull);
    expect(await service.createPlaceCode(name: '', value: 'ABC-123'), isNull);

    expect(await service.allPlaceCodes(), isEmpty);
    expect(await datenbank.getScanCode('ABC-123'), isNull);
  });

  test('allPlaceCodes führt nur Ort-Codes, keine Eimer- oder Volk-Codes',
      () async {
    final service = await dienst();
    await service.learn(
      value: 'fremd-1',
      source: ScanSources.qr,
      kind: ScanKinds.bucket,
      target: 'b1',
    );
    await service.learn(
      value: 'fremd-2',
      source: ScanSources.nfc,
      kind: ScanKinds.hive,
      target: 'v1',
    );
    await service.createPlaceCode(name: 'Keller', value: 'ABC-123');

    final orte = await service.allPlaceCodes();

    expect(orte, hasLength(1));
    expect(orte.single.kind, ScanKinds.place);
    expect(orte.single.value, 'ABC-123');
  });

  test('zwei Aufkleber für zwei Orte haben verschiedene Werte', () async {
    final service = await dienst();

    final a = await service.createPlaceCode(name: 'Keller');
    final b = await service.createPlaceCode(name: 'Garten');

    expect(a!.value, isNot(b!.value));
    expect(await service.allPlaceCodes(), hasLength(2));
  });

  test('placeValue und createPlaceCode erzeugen Werte derselben Form',
      () async {
    final service = await dienst();

    final vonHand = await service.createPlaceCode(name: 'Keller');
    final vomDruck = await service.placeValue('Garten');

    expect(vonHand!.value, startsWith('ort-'));
    expect(vomDruck, startsWith('ort-'));
    expect(vonHand.value.length, vomDruck.length,
        reason: 'beide Werte haben dieselbe Länge');
  });

  group('Vergeben wird nur, was frei ist', () {
    HoneyBucketModel derEimer() => HoneyBucketModel(
          id: 'b1',
          code: 'SO-26-042',
          number: 42,
          variety: HoneyVarieties.summer,
          harvestDate: DateTime(2026, 7, 14),
          bucketSizeKg: 25,
          filledKg: 25,
          state: HoneyStates.readyToBottle,
          location: 'Keller Regal B3',
          createdAt: DateTime(2026, 7, 14),
        );

    HiveModel dasVolk() => HiveModel(
          id: 'h1',
          number: 7,
          qrId: 'hive-ab12cd34',
          location: 'Hausstand',
          createdAt: DateTime(2026, 4, 1),
        );

    test('die Nummer eines Eimers wird nicht vergeben', () async {
      final service = await dienst();
      await datenbank.insertHoneyBucket(derEimer());

      // Der Eimer kommt beim Scannen vor dem Aufkleber. Ein Ort-Code mit
      // dieser Nummer würde nie gefunden und führte ins Leere.
      final ergebnis = await service.createPlaceCode(
        name: 'Keller',
        value: 'SO-26-042',
      );

      expect(ergebnis, isNull);
      expect(await datenbank.getScanCode('SO-26-042'), isNull);
      expect(await service.allPlaceCodes(), isEmpty);
    });

    test('die qr_id eines Volkes wird nicht vergeben', () async {
      final service = await dienst();
      await datenbank.insertHive(dasVolk());

      // Auch das Volk trägt seine Kennung selbst und kommt vor der Tabelle.
      final ergebnis = await service.createPlaceCode(
        name: 'Keller',
        value: 'hive-ab12cd34',
      );

      expect(ergebnis, isNull);
      expect(await datenbank.getScanCode('hive-ab12cd34'), isNull);
      expect(await service.allPlaceCodes(), isEmpty);
    });

    test('eine nachgebesserte Eimer-Nummer wird ebenfalls nicht vergeben',
        () async {
      final service = await dienst();
      await datenbank.insertHoneyBucket(derEimer());

      // „O" statt „0" — der Treffer kommt nur über die Nachbesserung und wird
      // vorgelegt. Vorher geprüft, damit der Test nicht ins Leere läuft.
      final vorab = await service.resolve('SO-26-O42', source: ScanSources.qr);
      expect(vorab.bucket?.id, 'b1');
      expect(vorab.needsConfirmation, isTrue);

      final ergebnis = await service.createPlaceCode(
        name: 'Keller',
        value: 'SO-26-O42',
      );

      expect(ergebnis, isNull);
      expect(await datenbank.getScanCode('SO-26-O42'), isNull);
    });
  });
}
