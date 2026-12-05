import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/name_list_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Lagerplatz am Eimer: Ort **und** Platznummer, wie am Volk.
///
/// „Keller Regal B3" in einem Feld ist ein Text, aus dem sich nichts
/// zusammenzählen lässt. Getrennt ist der Keller ein Ort, in dem mehrere
/// Regale stehen – der Ort ist ein Name aus der Liste der Orte, die Nummer
/// ist eine Zahl darin und kein Name, der sich wiederholt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 7, 14, 18);
  late DatabaseService datenbank;

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 27));
    datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  Future<HoneyBucketModel> eimerAnlegen({
    String? ort,
    int? nummer,
  }) async {
    final eimer = HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: jetzt,
      bucketSizeKg: 25,
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      location: ort,
      placeNumber: nummer,
      createdAt: jetzt,
    );
    await datenbank.insertHoneyBucket(eimer);
    return eimer;
  }

  Future<List<HoneyBucketEventModel>> verlauf() =>
      datenbank.getHoneyEvents('b1');

  group('Setzen und Lesen', () {
    test('Ort und Nummer kommen an, der Verlauf zeigt die Zeile', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();

      final nachher =
          await service.setLocation(eimer, 'Keller', number: 1);

      expect(nachher.location, 'Keller');
      expect(nachher.placeNumber, 1);
      expect(nachher.placeLabel, 'Keller · 1');

      final frisch = await datenbank.getHoneyBucket('b1');
      expect(frisch!.placeNumber, 1,
          reason: 'die Nummer muss in der Datenbank stehen, nicht nur im Modell');

      final zeile = (await verlauf())
          .firstWhere((e) => e.kind == HoneyEventKinds.location);
      expect(zeile.location, 'Keller',
          reason: 'der Ortsname steht getrennt von der Nummer');
      expect(zeile.placeNumber, 1);
    });

    test('ein Ort ohne Nummer bleibt ein Ort', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();

      final nachher = await service.setLocation(eimer, 'Wärmeschrank');

      expect(nachher.placeNumber, isNull);
      expect(nachher.placeLabel, 'Wärmeschrank');
    });

    test('ohne Ort geht die Nummer mit – nirgends ist nirgends', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen(ort: 'Keller', nummer: 1);

      final nachher = await service.setLocation(eimer, '');

      expect(nachher.location, isNull);
      expect(nachher.placeNumber, isNull,
          reason: 'eine 1 ohne Keller ist kein Lagerplatz');
      expect(nachher.placeLabel, isEmpty);
    });

    test('eine Nummer ohne Ort wird gar nicht erst gehalten', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();

      final nachher = await service.setLocation(eimer, '', number: 3);

      expect(nachher.placeNumber, isNull);
      expect((await datenbank.getHoneyBucket('b1'))!.placeNumber, isNull);
    });

    test('die Nummer allein wechseln lässt den Ort stehen', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen(ort: 'Keller', nummer: 1);

      final nachher =
          await service.setLocation(eimer, 'Keller', number: 2);

      expect(nachher.placeLabel, 'Keller · 2');
    });
  });

  group('Der Ort kennt seinen Eimer', () {
    test('der Ort steht in der Auswahl „Ort"', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();
      await service.setLocation(eimer, 'Keller', number: 1);

      final namen = NameListService(datenbank);
      expect(await namen.names(NameFields.storagePlace), contains('Keller'));
      expect(await namen.names(NameFields.placeOrSpot), contains('Keller'),
          reason: 'ein Schild darf auf den Ort zeigen');
    });

    test('die Nummer ist kein Name in der Auswahl', () async {
      // Die Nummer steht am Eimer, nicht in der Liste: die Auswahl zeigt
      // den Ort, und „1" taucht nicht als eigener Name auf.
      final service = await dienst();
      final eimer = await eimerAnlegen();
      await service.setLocation(eimer, 'Keller', number: 1);

      final namen = NameListService(datenbank);
      expect(await namen.names(NameFields.storagePlace), ['Keller']);
    });
  });
}
