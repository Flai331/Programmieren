import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/utils/bucket_code.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Welchen Code ein neu angelegter Eimer bekommt – durch den Dienst hindurch,
/// gegen eine echte Datenbank.
///
/// Dafür gab es bisher keinen Test, obwohl hier zwei Entscheidungen
/// zusammenkommen: das Schleuderjahr steht im Code, und die laufende Nummer
/// zählt global. Beides lässt sich nur hier prüfen, denn beides entsteht erst
/// aus Datum und Datenbankstand.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 8));
    final datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  Future<HoneyBucketModel> anlegen(
    HoneyService service, {
    String variety = HoneyVarieties.summer,
    required DateTime geschleudert,
  }) =>
      service.createBucket(
        variety: variety,
        harvestDate: geschleudert,
        filledKg: 25,
        bucketSizeKg: 25,
      );

  test('der erste Eimer bekommt Kürzel, Schleuderjahr und die Eins', () async {
    final service = await dienst();

    final eimer = await anlegen(service, geschleudert: DateTime(2026, 7, 14));

    expect(eimer.code, 'SO-26-001');
    expect(eimer.number, 1);
  });

  test('das Jahr kommt aus dem Schleuderdatum, nicht aus heute', () async {
    // Die Entscheidung, um die es hier geht: Trägst du einen Eimer vom
    // August 2024 erst später nach, soll auf dem Deckel 24 stehen. Der Code
    // beschreibt den Honig, nicht den Tag der Eingabe.
    final service = await dienst();

    final eimer = await anlegen(service, geschleudert: DateTime(2024, 8, 3));

    expect(eimer.code, 'SO-24-001');
    expect(BucketCode.yearOf(eimer.code), 2024);
    expect(eimer.harvestDate.year, 2024,
        reason: 'und das Datum selbst bleibt natürlich stehen');
  });

  test('die Nummer zählt global weiter – über Sorten und Jahre hinweg',
      () async {
    final service = await dienst();

    final erster = await anlegen(service,
        variety: HoneyVarieties.summer, geschleudert: DateTime(2025, 6, 1));
    final zweiter = await anlegen(service,
        variety: HoneyVarieties.spring, geschleudert: DateTime(2026, 5, 2));
    final dritter = await anlegen(service,
        variety: HoneyVarieties.summer, geschleudert: DateTime(2026, 8, 9));

    expect(erster.code, 'SO-25-001');
    expect(zweiter.code, 'FR-26-002');
    expect(dritter.code, 'SO-26-003');

    // Keine Nummer kommt zweimal vor. Darauf beruht, dass die Ziffern allein
    // den Eimer benennen – auch wenn Kürzel und Jahr verwischt sind.
    final nummern = [erster, zweiter, dritter].map((e) => e.number).toList();
    expect(nummern.toSet(), hasLength(3));
    expect(nummern, [1, 2, 3]);
  });

  test('Code und gespeicherte Nummer sagen dasselbe', () async {
    final service = await dienst();

    for (var i = 0; i < 3; i++) {
      final eimer =
          await anlegen(service, geschleudert: DateTime(2026, 7, 14));
      expect(BucketCode.numberOf(eimer.code), eimer.number,
          reason: 'liefen die beiden auseinander, führte die Kamera auf den '
              'falschen Eimer');
    }
  });

  test('der vergebene Code taugt auch als Eingabe von Hand', () async {
    final service = await dienst();

    final eimer = await anlegen(service, geschleudert: DateTime(2026, 7, 14));

    expect(BucketCode.isWellFormed(eimer.code), isTrue,
        reason: 'sonst vergäbe die App Codes, die sie selbst ablehnt');
  });

  test('und wird in einer Kamera-Lesung wiedergefunden', () async {
    final service = await dienst();
    final eimer = await anlegen(service, geschleudert: DateTime(2026, 7, 14));

    // So, wie die Texterkennung es im schlimmsten Fall liefert: in Stücken.
    final lesung = BucketCode.fragments([
      ['Sommerhonig'],
      ['SO', '-', '26', '-', '001'],
      ['25', 'kg'],
    ]);
    final treffer = BucketCode.matchAny(lesung, [eimer.code]);

    expect(treffer.code, eimer.code);
    expect(treffer.confidence, BucketCodeConfidence.exact);
  });
}
