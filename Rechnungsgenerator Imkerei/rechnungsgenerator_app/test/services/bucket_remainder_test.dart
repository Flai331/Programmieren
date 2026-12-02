import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';

/// „Eimer leer" trotz Restkilo – und was davon in die Statistik kommt.
///
/// Der Anlass, in seinen Worten: „Wenn ich etwas weniger Gläser als Kilo im
/// Eimer sind rausbekommen, weil der Eimer mit gewogen wurde und ich auch
/// immer eine Rückstellprobe habe, ist der Eimer trotzdem leer. Und soll als
/// leer gebucht werden […] und die Menge an Honig die wirklich abgefüllt
/// wurde in die Statistiken einbuchen."
///
/// Zwei Dinge müssen also gleichzeitig gelten, und sie ziehen in
/// verschiedene Richtungen:
///
/// * Der Eimer ist **leer** – obwohl die Einwaage minus Abfüllung noch ein
///   Kilo ergibt.
/// * „Abgefüllt" bleibt bei der Menge, die **wirklich in Gläsern steht**. Das
///   fehlende Kilo war Tara und Rückstellprobe und darf die Zahl nicht
///   aufblähen.
///
/// Darum die eigene Ereignisart [HoneyEventKinds.remainder]: Sie zehrt am
/// Inhalt wie eine Entnahme, zählt aber in keiner Statistik über Ware mit.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  // ── Die Grenze, bis zu der ein Rest als Tara durchgeht ───────────

  group('Ab wann ein Rest nach Tara aussieht', () {
    tearDown(BucketRemainder.useDefaults);

    test('von Haus aus 1,5 kg', () {
      expect(BucketRemainder.grams, 1500);
      expect(BucketRemainder.kg, 1.5);
    });

    test('ein Kilo Rest sieht nach Tara aus, dreizehn nicht', () {
      expect(BucketRemainder.looksLikeTare(1), isTrue);
      expect(BucketRemainder.looksLikeTare(1.5), isTrue);
      expect(BucketRemainder.looksLikeTare(1.6), isFalse);
      // Der halb abgefüllte Eimer: kein Haken, der ihn für leer erklärt.
      expect(BucketRemainder.looksLikeTare(13), isFalse);
    });

    test('kein Rest ist kein Tara-Fall', () {
      // Da ist der Eimer von sich aus leer – es gibt nichts wegzubuchen, und
      // der Haken hat nichts zu entscheiden.
      expect(BucketRemainder.looksLikeTare(0), isFalse);
      expect(BucketRemainder.looksLikeTare(-2), isFalse);
    });

    test('die Einstellung verschiebt die Grenze', () {
      BucketRemainder.apply(800);
      expect(BucketRemainder.grams, 800);
      expect(BucketRemainder.looksLikeTare(1), isFalse);
      expect(BucketRemainder.looksLikeTare(0.75), isTrue);
    });

    test('Unsinn fällt auf die Vorgabe zurück', () {
      for (final wert in <double?>[null, 0, -5, 25001, double.nan]) {
        BucketRemainder.apply(wert);
        expect(BucketRemainder.grams, BucketRemainder.defaultG,
            reason: 'bei $wert');
      }
    });

  });

  // ── Am Eimer ────────────────────────────────────────────────────

  late DatabaseService datenbank;

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 17),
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

  Future<HoneyBucketModel> eimer({
    String state = HoneyStates.readyToBottle,
    double filledKg = 25,
  }) async {
    final bucket = HoneyBucketModel(
      id: 'b1',
      code: 'SO-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: filledKg,
      state: state,
      createdAt: DateTime(2026, 7, 14, 18),
    );
    await datenbank.insertHoneyBucket(bucket);
    return bucket;
  }

  Future<HoneyBucketStatus> stand(HoneyService s, HoneyBucketModel b) =>
      s.status(b);

  Future<String> zustand() async =>
      (await datenbank.getHoneyBucket('b1'))!.state;

  Future<List<HoneyBucketEventModel>> verlauf() =>
      datenbank.getHoneyEvents('b1');

  BottlingPlan plan(int glaeser, {int groesse = 500}) =>
      HoneyService.planBottling(jarSizeG: groesse, jars: glaeser);

  group('Der Rest wird weggebucht, nicht abgefüllt', () {
    test('48 Gläser aus 25 kg, und der Eimer ist leer', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.bottle(
        bucket: bucket,
        plan: plan(48),
        bookings: const [],
        date: DateTime(2026, 11, 20),
        emptyBucket: true,
      );

      final s = await stand(service, bucket);
      // Genau sein Fall: 48 × 0,5 kg = 24 kg in Gläsern, ein Kilo Tara und
      // Rückstellprobe – und der Eimer ist leer.
      expect(s.bottledKg, 24);
      expect(s.remainderKg, 1);
      expect(s.withdrawnKg, 0);
      expect(s.currentKg, 0);
      expect(s.isEmptied, isTrue);
      expect(await zustand(), HoneyStates.empty);
    });

    test('ohne Haken bleibt das Kilo stehen – und der Eimer voll', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.bottle(
        bucket: bucket,
        plan: plan(48),
        bookings: const [],
        date: DateTime(2026, 11, 20),
      );

      final s = await stand(service, bucket);
      expect(s.remainderKg, 0);
      expect(s.currentKg, 1);
      // Die Mutation, die das fangen soll: `emptyBucket` wird übergangen und
      // immer leer gebucht. Dann wäre der halb abgefüllte Eimer verloren.
      expect(await zustand(), HoneyStates.readyToBottle);
    });

    test('der Rest steht als eigene Zeile im Verlauf', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.bottle(
        bucket: bucket,
        plan: plan(48),
        bookings: const [],
        date: DateTime(2026, 11, 20),
        emptyBucket: true,
      );

      final zeilen = await verlauf();
      final restZeile =
          zeilen.firstWhere((e) => e.kind == HoneyEventKinds.remainder);
      expect(restZeile.removedKg, 1);
      expect(restZeile.note, HoneyService.remainderReason);
      expect(restZeile.summary, '1 kg · Tara und Rückstellprobe');
      // Und sie ist keine Abfüllung: sonst zählte sie als Ware.
      expect(restZeile.isBottling, isFalse);
      expect(restZeile.isRemainder, isTrue);
    });

    test('„abgefüllt" zählt den Rest nicht mit', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.bottle(
        bucket: bucket,
        plan: plan(48),
        bookings: const [],
        date: DateTime(2026, 11, 20),
        emptyBucket: true,
      );

      // Die Mutation, die das fangen soll: der Rest wird als
      // HoneyEventKinds.bottling gebucht. Dann stünden 25 kg abgefüllt da,
      // obwohl nur 24 kg in Gläsern sind – genau das, was er nicht will.
      final abgefuellt = await datenbank.getBottledKgPerBucket();
      final rest = await datenbank.getRemainderKgPerBucket();
      expect(abgefuellt['b1'], 24);
      expect(rest['b1'], 1);
    });

    test('und auch nicht als Entnahme – Met ist etwas anderes', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.bookRemainder(bucket, date: DateTime(2026, 11, 20));

      final entnommen = await datenbank.getWithdrawnKgPerBucket();
      expect(entnommen['b1'], isNull);
      expect((await datenbank.getRemainderKgPerBucket())['b1'], 25);
    });
  });

  group('Der Griff am Eimer, nachträglich', () {
    test('bucht den Rest und zieht den Zustand nach', () async {
      final service = await dienst();
      final bucket = await eimer();
      await service.bottle(
          bucket: bucket, plan: plan(48), bookings: const []);
      expect(await zustand(), HoneyStates.readyToBottle);

      final gebucht = await service.bookRemainder(bucket);

      expect(gebucht, 1);
      expect((await stand(service, bucket)).currentKg, 0);
      expect(await zustand(), HoneyStates.empty);
    });

    test('am leeren Eimer wird nichts gebucht', () async {
      final service = await dienst();
      final bucket = await eimer();
      await service.bottle(
          bucket: bucket, plan: plan(50), bookings: const []);
      expect(await zustand(), HoneyStates.empty);
      final vorher = (await verlauf()).length;

      final gebucht = await service.bookRemainder(bucket);

      expect(gebucht, 0);
      // Keine Zeile über null Kilo: eine Buchung ohne Menge ist keine.
      expect((await verlauf()).length, vorher);
      expect(
          (await verlauf())
              .where((e) => e.kind == HoneyEventKinds.remainder)
              .length,
          0);
    });

    test('ein eigener Grund steht im Verlauf', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.bookRemainder(bucket, note: 'Eimer ausgekratzt');

      final zeile = (await verlauf())
          .firstWhere((e) => e.kind == HoneyEventKinds.remainder);
      expect(zeile.note, 'Eimer ausgekratzt');
      expect(zeile.summary, '25 kg · Eimer ausgekratzt');
    });

    test('ein Eimer im Minus wird nicht noch weiter gezogen', () async {
      final service = await dienst();
      final bucket = await eimer();
      // Mehr abgefüllt als drin war – das lässt der Dialog zu, damit der
      // Fehler sichtbar wird.
      await service.bottle(
          bucket: bucket, plan: plan(60), bookings: const []);
      expect((await stand(service, bucket)).currentKg, -5);

      expect(await service.bookRemainder(bucket), 0);
      expect((await datenbank.getRemainderKgPerBucket())['b1'], isNull);
    });
  });

  group('Die Statistik zählt, was in Gläsern steht', () {
    HoneyBucketEventModel zeile(String art,
            {double? kg, int? glaeser, int jahr = 2026}) =>
        HoneyBucketEventModel(
          id: 'e-$art-$jahr-${kg ?? 0}-${glaeser ?? 0}',
          bucketId: 'b1',
          date: DateTime(jahr, 8, 3),
          kind: art,
          removedKg: kg,
          jarCount: glaeser,
          createdAt: DateTime(jahr, 8, 3),
        );

    test('zwei Abfüllungen werden zusammengezählt', () {
      final summe = HoneyService.bottledIn([
        zeile(HoneyEventKinds.bottling, kg: 24, glaeser: 48),
        zeile(HoneyEventKinds.bottling, kg: 12, glaeser: 48),
      ], 2026);

      expect(summe.kg, 36);
      expect(summe.jars, 96);
      expect(summe.label, '36 kg · 96 Gläser');
    });

    test('Rest und Entnahme zählen nicht mit', () {
      // Der Kern seiner Bitte: „die Menge an Honig die wirklich abgefüllt
      // wurde". Die Mutation, die das fangen soll: über alle Zeilen mit
      // `removed_kg` summieren. Dann stünden 30 kg da, obwohl nur 24 kg in
      // Gläsern sind.
      final summe = HoneyService.bottledIn([
        zeile(HoneyEventKinds.bottling, kg: 24, glaeser: 48),
        zeile(HoneyEventKinds.remainder, kg: 1),
        zeile(HoneyEventKinds.withdrawal, kg: 5),
      ], 2026);

      expect(summe.kg, 24);
      expect(summe.jars, 48);
    });

    test('ein anderes Jahr bleibt draußen', () {
      final summe = HoneyService.bottledIn([
        zeile(HoneyEventKinds.bottling, kg: 24, glaeser: 48),
        zeile(HoneyEventKinds.bottling, kg: 99, glaeser: 198, jahr: 2025),
      ], 2026);

      expect(summe.kg, 24);
      expect(summe.jars, 48);
    });

    test('ohne Abfüllung steht nichts da', () {
      expect(HoneyService.bottledIn(const [], 2026).isEmpty, isTrue);
      expect(
          HoneyService.bottledIn(
              [zeile(HoneyEventKinds.remainder, kg: 1)], 2026).isEmpty,
          isTrue);
    });

    test('die Zeilen kommen aus der Datenbank', () async {
      final service = await dienst();
      final bucket = await eimer();
      await service.bottle(
        bucket: bucket,
        plan: plan(48),
        bookings: const [],
        date: DateTime(2026, 11, 20),
        emptyBucket: true,
      );

      final zeilen = await service.bottlingEvents();
      // Nur Abfüllungen – die Rest-Zeile ist nicht dabei, und die Abfrage
      // holt sie auch nicht erst heran.
      expect(zeilen.map((e) => e.kind).toSet(),
          {HoneyEventKinds.bottling});
      expect(HoneyService.bottledIn(zeilen, 2026).kg, 24);
      expect(HoneyService.bottledIn(zeilen, 2026).jars, 48);
    });
  });

  group('Beide Wege aus dem Eimer kommen zusammen', () {
    test('erst Met, dann abgefüllt, dann der Rest', () async {
      final service = await dienst();
      final bucket = await eimer();

      await service.withdraw(bucket: bucket, kg: 5, note: 'Met');
      await service.bottle(
          bucket: bucket, plan: plan(38), bookings: const []);
      final s1 = await stand(service, bucket);
      expect(s1.currentKg, 1);

      await service.bookRemainder(bucket);

      final s = await stand(service, bucket);
      expect(s.withdrawnKg, 5);
      expect(s.bottledKg, 19);
      expect(s.remainderKg, 1);
      // Die Mutation, die das fangen soll: `currentKg` zieht den Rest nicht
      // ab. Dann bliebe der Eimer für immer bei einem Kilo stehen.
      expect(s.currentKg, 0);
      expect(await zustand(), HoneyStates.empty);
    });

    test('die Zeile einer Entnahme nennt jetzt auch die Menge', () async {
      // Vorher stand im Verlauf nur der Freitext; eine Entnahme ohne Notiz
      // war eine leere Zeile.
      final service = await dienst();
      final bucket = await eimer();

      await service.withdraw(bucket: bucket, kg: 5, note: 'Met');
      await service.withdraw(bucket: bucket, kg: 2);

      final zeilen = (await verlauf())
          .where((e) => e.kind == HoneyEventKinds.withdrawal)
          .map((e) => e.summary)
          .toList();
      expect(zeilen, containsAll(<String>['5 kg · Met', '2 kg']));
    });
  });
}
