import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/scan_service.dart';

/// Was hinter einem gescannten Code steckt.
///
/// Die ganze Logik ist die **Reihenfolge**, und die ist hier nachgeprüft:
///
///   1. Volk — zeichengenau über `qr_id`
///   2. Eimer — zeichengenau über den Code
///   3. gelernt — `scan_codes`
///   4. Eimer — nachgebessert, und nur vorgelegt
///   5. unbekannt
///
/// Die zwei Fälle, auf die es ankommt: Ein selbst gedruckter Code darf
/// **keine** Zeile in `scan_codes` brauchen (Stufe 1 und 2 vor Stufe 3), und
/// ein Rateschritt darf eine ausdrückliche Zuordnung **nicht** überstimmen
/// (Stufe 3 vor Stufe 4).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseService datenbank;

  Future<ScanService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 19),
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

  HoneyBucketModel derEimer({String id = 'b1', String code = 'SO-26-042'}) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: 25,
        state: HoneyStates.readyToBottle,
        location: 'Keller Regal B3',
        createdAt: DateTime(2026, 7, 14),
      );

  HiveModel dasVolk({String id = 'h1', String qr = 'hive-ab12cd34'}) =>
      HiveModel(
        id: id,
        number: 7,
        qrId: qr,
        location: 'Hausstand',
        createdAt: DateTime(2026, 4, 1),
      );

  group('Die Reihenfolge', () {
    test('ein Volk-QR trifft das Volk — ohne gelernte Zeile', () async {
      final scan = await dienst();
      await datenbank.insertHive(dasVolk());

      final treffer = await scan.resolve('hive-ab12cd34',
          source: ScanSources.qr);

      expect(treffer.kind, ScanKinds.hive);
      expect(treffer.hive?.id, 'h1');
      expect(treffer.isUnknown, isFalse);
      // Das ist der Punkt: Ein selbst gedruckter Aufkleber braucht keinen
      // Eintrag. Wäre einer nötig, wäre jeder Druck eine zweite Buchführung.
      expect(await datenbank.getScanCode('hive-ab12cd34'), isNull);
    });

    test('ein Volk-QR schlägt eine gelernte Zeile', () async {
      final scan = await dienst();
      await datenbank.insertHive(dasVolk());
      await datenbank.insertHoneyBucket(derEimer());
      // Jemand hat denselben Aufkleber einmal auf den Eimer gelernt. Das
      // Volk trägt die Kennung aber selbst — die Ableitung gewinnt.
      await scan.learn(
          value: 'hive-ab12cd34',
          source: ScanSources.qr,
          kind: ScanKinds.bucket,
          target: 'b1');

      final treffer = await scan.resolve('hive-ab12cd34',
          source: ScanSources.qr);

      expect(treffer.kind, ScanKinds.hive);
    });

    test('ein Eimer-Code trifft den Eimer — ohne gelernte Zeile', () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());

      final treffer = await scan.resolve('SO-26-042', source: ScanSources.qr);

      expect(treffer.kind, ScanKinds.bucket);
      expect(treffer.bucket?.id, 'b1');
      expect(treffer.needsConfirmation, isFalse,
          reason: 'zeichengenau — da ist keine Rückfrage nötig');
    });

    test('ein Eimer-Code wird auch aus Lesemüll gefunden, aber vorgelegt',
        () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());

      // O statt 0 — die Verwechslung, für die `BucketCode` gebaut ist.
      final treffer = await scan.resolve('SO-26-O42', source: ScanSources.qr);

      expect(treffer.kind, ScanKinds.bucket);
      expect(treffer.bucket?.id, 'b1');
      expect(treffer.needsConfirmation, isTrue,
          reason: 'nachgebessert heißt vorlegen, nicht laufen');
    });

    test('das Gelernte schlägt den Rateschritt', () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());
      // Dieser Aufkleber würde über die Ziffern dem Eimer 42 zugeschlagen.
      // Er ist aber ausdrücklich auf einen Ort gelernt — und ausdrücklich
      // schlägt geraten.
      await scan.learn(
          value: '042',
          source: ScanSources.nfc,
          kind: ScanKinds.place,
          target: 'Wärmeschrank 1');

      final treffer = await scan.resolve('042', source: ScanSources.nfc);

      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Wärmeschrank 1');
    });

    test('ohne das Gelernte würde derselbe Code beim Eimer landen', () async {
      // Die Gegenprobe zum Test davor: Der Rateschritt greift wirklich, der
      // vorige Test prüft also eine echte Vorrangfrage und keine Leerstelle.
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());

      final treffer = await scan.resolve('042', source: ScanSources.nfc);

      expect(treffer.kind, ScanKinds.bucket);
      expect(treffer.needsConfirmation, isTrue);
    });
  });

  group('Lernen, ersetzen, lösen', () {
    const fremd = '22106048005278080651000410060019 00';

    test('eine fremde Nummer trifft erst nach dem Lernen', () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());

      expect((await scan.resolve(fremd, source: ScanSources.qr)).isUnknown,
          isTrue);

      await scan.learn(
          value: fremd,
          source: ScanSources.qr,
          kind: ScanKinds.bucket,
          target: 'b1');

      final treffer = await scan.resolve(fremd, source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.bucket);
      expect(treffer.bucket?.code, 'SO-26-042');
      expect(treffer.needsConfirmation, isFalse);
    });

    test('ein zweites Lernen ersetzt — es legt keine zweite Zeile an',
        () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());
      await scan.learn(
          value: fremd,
          source: ScanSources.qr,
          kind: ScanKinds.bucket,
          target: 'b1');
      // Der Aufkleber ist umgeklebt: derselbe Code, neues Ding. Das ist der
      // Normalfall im Keller, kein Fehler.
      await scan.learn(
          value: fremd,
          source: ScanSources.qr,
          kind: ScanKinds.place,
          target: 'Keller Regal B3');

      final treffer = await scan.resolve(fremd, source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Keller Regal B3');
      // Und am Eimer steht der Code nicht mehr. Läge die alte Zeile noch da,
      // zeigte der Eimer eine Verknüpfung an, die ins Nichts führt.
      expect(await scan.codesFor(ScanKinds.bucket, 'b1'), isEmpty);
      expect(await scan.codesFor(ScanKinds.place, 'Keller Regal B3'),
          hasLength(1));
    });

    test('lösen räumt die Verknüpfung weg', () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());
      await scan.learn(
          value: fremd,
          source: ScanSources.nfc,
          kind: ScanKinds.bucket,
          target: 'b1');

      await scan.forget(fremd);

      expect((await scan.resolve(fremd, source: ScanSources.nfc)).isUnknown,
          isTrue);
      expect(await scan.codesFor(ScanKinds.bucket, 'b1'), isEmpty);
    });

    test('die Codes zu einem Ding stehen da, der Reihe nach', () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());
      await scan.learn(
          value: 'aufkleber-1',
          source: ScanSources.qr,
          kind: ScanKinds.bucket,
          target: 'b1');
      await scan.learn(
          value: '04:4B:42:FA:33:1F:90',
          source: ScanSources.nfc,
          kind: ScanKinds.bucket,
          target: 'b1');

      final codes = await scan.codesFor(ScanKinds.bucket, 'b1');
      expect(codes.map((c) => c.value),
          ['aufkleber-1', '04:4B:42:FA:33:1F:90']);
      expect(codes.map((c) => c.source), [ScanSources.qr, ScanSources.nfc]);
    });

    test('Leerzeichen am Rand zählen nicht mit', () async {
      // Ein Chip liefert seine Nummer mal mit Zeilenende. Wäre der Wert
      // ungetrimmt gespeichert, fände ihn der nächste Scan nicht wieder.
      final scan = await dienst();
      await scan.learn(
          value: '  chip-7 \n',
          source: ScanSources.nfc,
          kind: ScanKinds.place,
          target: ' Stand Waldrand ');

      final treffer = await scan.resolve('chip-7', source: ScanSources.nfc);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Stand Waldrand');
    });
  });

  group('Der Wert für ein Orts-Etikett', () {
    test('wird einmal erzeugt und beim zweiten Mal wiederverwendet',
        () async {
      // Sonst wären der Zettel von letzter Woche und der von heute am
      // selben Regal zwei verschiedene Dinge.
      final scan = await dienst();

      final erst = await scan.placeValue('Keller Regal B3');
      final zweit = await scan.placeValue('Keller Regal B3');

      expect(erst, startsWith('ort-'));
      expect(zweit, erst);
      expect(await scan.codesFor(ScanKinds.place, 'Keller Regal B3'),
          hasLength(1));
    });

    test('führt gescannt zum Ort', () async {
      final scan = await dienst();
      final wert = await scan.placeValue('Wärmeschrank 1');

      final treffer = await scan.resolve(wert, source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Wärmeschrank 1');
    });

    test('zwei Orte bekommen zwei Werte', () async {
      final scan = await dienst();
      final a = await scan.placeValue('Keller Regal B3');
      final b = await scan.placeValue('Stand Waldrand');
      expect(a, isNot(b));
    });
  });

  group('Wenn das Ziel weg ist', () {
    test('ein gelöschter Eimer meldet unbekannt, statt abzustürzen', () async {
      final scan = await dienst();
      await datenbank.insertHoneyBucket(derEimer());
      await scan.learn(
          value: 'aufkleber-1',
          source: ScanSources.qr,
          kind: ScanKinds.bucket,
          target: 'b1');

      await datenbank.deleteHoneyBucket('b1');

      final treffer = await scan.resolve('aufkleber-1',
          source: ScanSources.qr);
      // „Unbekannt" ist hier das Richtige: Darauf folgt die Rückfrage, und
      // der Aufkleber ist mit einem Griff neu vergeben.
      expect(treffer.isUnknown, isTrue);
      expect(treffer.value, 'aufkleber-1');
    });

    test('ein gelöschtes Volk meldet unbekannt', () async {
      final scan = await dienst();
      await datenbank.insertHive(dasVolk());
      await scan.learn(
          value: 'aufkleber-2',
          source: ScanSources.qr,
          kind: ScanKinds.hive,
          target: 'h1');

      await datenbank.deleteHive('h1');

      expect(
          (await scan.resolve('aufkleber-2', source: ScanSources.qr))
              .isUnknown,
          isTrue);
    });

    test('eine leere Lesung ist unbekannt und fragt nicht nach Rat', () async {
      final scan = await dienst();
      final treffer = await scan.resolve('   ', source: ScanSources.qr);
      expect(treffer.isUnknown, isTrue);
      expect(treffer.value, isEmpty);
    });
  });
}
