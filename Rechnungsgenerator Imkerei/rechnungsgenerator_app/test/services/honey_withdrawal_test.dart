import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';

/// Honig, der ohne Gläser aus dem Eimer geht – Met, Fassware, Futterhonig.
///
/// Das Heikle daran steht hier: Die Menge darf nicht stillschweigend
/// verschwinden und nicht stillschweigend gekürzt werden, und die Statistik
/// „abgefüllt" darf sie nicht mitzählen – in kein Glas gefüllt ist nicht
/// abgefüllt. Dazu die Stelle, an der beide Wege aus dem Eimer zusammenkommen:
/// Ein Eimer, aus dem erst entnommen und dann abgefüllt wurde, muss am Ende
/// „leer" heißen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseService datenbank;

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 15),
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

  Future<HoneyBucketModel> eimer(
    HoneyService service, {
    String state = HoneyStates.otherUse,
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

  Future<double> rest(HoneyService service, HoneyBucketModel bucket) async =>
      (await service.status(bucket)).currentKg;

  group('Eine Entnahme senkt den Rest', () {
    test('eine Buchung', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 10, note: 'Met');

      expect(await rest(service, bucket), 15);
      final verlauf = await datenbank.getHoneyEvents('b1');
      expect(verlauf.single.kind, HoneyEventKinds.withdrawal);
      expect(verlauf.single.removedKg, 10);
      expect(verlauf.single.note, 'Met');
    });

    test('zwei Buchungen addieren sich', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 10);
      await service.withdraw(bucket: bucket, kg: 5);

      expect(await rest(service, bucket), 10);
    });

    test('Abfüllung und Entnahme rechnen zusammen', () async {
      // Die eigentliche Falle: Würde jede Seite nur ihre eigene Summe lesen,
      // stünden hier 15 kg oder 20 kg statt 10.
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 10);
      await service.bottle(
        bucket: bucket,
        plan: HoneyService.planBottling(jarSizeG: 500, kg: 5),
        bookings: const [],
      );

      final stand = await service.status(bucket);
      expect(stand.withdrawnKg, 10);
      expect(stand.bottledKg, 5);
      expect(stand.currentKg, 10);
    });

    test('die Statistik „abgefüllt" zählt die Entnahme nicht mit', () async {
      // In kein Glas gefüllt ist nicht abgefüllt. Sonst stünde im Jahr mehr
      // Honig in Gläsern, als es Gläser gab.
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 10);

      expect(await datenbank.getBottledKgPerBucket(), isEmpty);
      expect((await datenbank.getWithdrawnKgPerBucket())['b1'], 10);
    });
  });

  group('Bei null wird der Eimer leer', () {
    test('die ganze Menge entnommen', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 25, note: 'Fassware Degen');

      final gelesen = await datenbank.getHoneyBucket('b1');
      expect(gelesen!.state, HoneyStates.empty);
      // Der Grund steht in der Notiz der Zustandszeile – im Verlauf ist
      // nachzulesen, wohin der Honig ging.
      final zustandsZeile = (await datenbank.getHoneyEvents('b1'))
          .firstWhere((e) => e.kind == HoneyEventKinds.state);
      expect(zustandsZeile.note, 'vollständig entnommen · Fassware Degen');
    });

    test('ohne Freitext bleibt der Grund kurz', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 25);

      final zustandsZeile = (await datenbank.getHoneyEvents('b1'))
          .firstWhere((e) => e.kind == HoneyEventKinds.state);
      expect(zustandsZeile.note, 'vollständig entnommen');
    });

    test('erst entnommen, dann abgefüllt – am Ende leer', () async {
      final service = await dienst();
      final bucket = await eimer(service, state: HoneyStates.readyToBottle);

      await service.withdraw(bucket: bucket, kg: 20);
      await service.bottle(
        bucket: bucket,
        plan: HoneyService.planBottling(jarSizeG: 500, kg: 5),
        bookings: const [],
      );

      expect((await datenbank.getHoneyBucket('b1'))!.state, HoneyStates.empty);
    });

    test('ein halb geleerter Eimer behält seinen Zustand', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.withdraw(bucket: bucket, kg: 10);

      expect(
          (await datenbank.getHoneyBucket('b1'))!.state, HoneyStates.otherUse);
    });
  });

  group('Was abgewiesen wird', () {
    test('mehr als der Rest', () async {
      final service = await dienst();
      final bucket = await eimer(service);
      await service.withdraw(bucket: bucket, kg: 20);

      await expectLater(
        service.withdraw(bucket: bucket, kg: 10),
        throwsA(isA<HoneyWithdrawalException>().having(
            (e) => e.message, 'nennt den Rest', contains('5 kg'))),
      );

      // Nicht gekürzt, nicht halb gebucht: Es steht genau eine Zeile da.
      expect(await datenbank.getHoneyEvents('b1'), hasLength(1));
      expect(await rest(service, bucket), 5);
    });

    test('null und weniger', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      for (final kg in [0.0, -5.0]) {
        await expectLater(
          service.withdraw(bucket: bucket, kg: kg),
          throwsA(isA<HoneyWithdrawalException>()),
          reason: '$kg kg',
        );
      }

      expect(await datenbank.getHoneyEvents('b1'), isEmpty);
      expect(await rest(service, bucket), 25);
    });

    test('genau der Rest geht noch', () async {
      // Die Grenze gehört auf die erlaubte Seite: Der letzte Rest soll sich
      // buchen lassen, ohne dass der Imker rundet.
      final service = await dienst();
      final bucket = await eimer(service, filledKg: 24.9);

      await expectLater(
          service.withdraw(bucket: bucket, kg: 24.9), completes);
      expect(await rest(service, bucket), 0);
    });
  });

  group('Was nicht mehr als Vorrat zählt', () {
    List<HoneyBucketStatus> staende() => HoneyService.buildStatuses(
          buckets: [
            HoneyBucketModel(
              id: 'kette',
              code: 'SO-001',
              number: 1,
              variety: HoneyVarieties.summer,
              harvestDate: DateTime(2026, 7, 1),
              createdAt: DateTime(2026, 7, 1),
              filledKg: 25,
              state: HoneyStates.extracted,
            ),
            HoneyBucketModel(
              id: 'met',
              code: 'SO-002',
              number: 2,
              variety: HoneyVarieties.summer,
              harvestDate: DateTime(2026, 7, 1),
              createdAt: DateTime(2026, 7, 1),
              filledKg: 25,
              state: HoneyStates.otherUse,
            ),
            HoneyBucketModel(
              id: 'futter',
              code: 'FR-003',
              number: 3,
              variety: HoneyVarieties.spring,
              harvestDate: DateTime(2026, 5, 1),
              createdAt: DateTime(2026, 5, 1),
              filledKg: 12,
              state: HoneyStates.feedHoney,
            ),
          ],
          bottled: const {},
        );

    test('die Honigmenge zählt nur die Kette', () async {
      expect(HoneyService.totalKg(staende()), 25);
    });

    test('je Sorte ebenso', () async {
      final jeSorte = HoneyService.kgPerVariety(staende());
      expect(jeSorte[HoneyVarieties.summer], 25);
      expect(jeSorte[HoneyVarieties.spring], isNull);
    });

    test('die Menge daneben wird genannt, nicht verschwiegen', () async {
      expect(HoneyService.asideKg(staende()), 37);
    });

    test('an diesen Eimern wartet keine Arbeit', () async {
      // „geschleudert" heißt „noch zu impfen" – aber nicht, wenn der Honig
      // als Futter weggeht.
      final offen = HoneyService.needingAttention(HoneyService.buildStatuses(
        buckets: [
          HoneyBucketModel(
            id: 'futter',
            code: 'SO-004',
            number: 4,
            variety: HoneyVarieties.summer,
            harvestDate: DateTime(2026, 7, 1),
            createdAt: DateTime(2026, 7, 1),
            filledKg: 25,
            state: HoneyStates.feedHoney,
            crystallization: HoneyCrystallization.coarse,
          ),
        ],
        bottled: const {},
      ));
      expect(offen, isEmpty);
    });
  });
}
