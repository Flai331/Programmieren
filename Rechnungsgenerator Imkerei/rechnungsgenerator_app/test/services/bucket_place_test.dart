import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/name_list_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Lagerplatz am Eimer: Ort **und** Platz, wie am Volk.
///
/// „Keller Regal B3" in einem Feld ist ein Text, aus dem sich nichts
/// zusammenzählen lässt. Getrennt ist der Keller ein Ort, in dem mehrere
/// Regale stehen – derselbe Schnitt wie Standort und Aufstellungsort am
/// Volk, und aus derselben Auswahl.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 7, 14, 18);
  late DatabaseService datenbank;

  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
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
    String? platz,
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
      position: platz,
      createdAt: jetzt,
    );
    await datenbank.insertHoneyBucket(eimer);
    return eimer;
  }

  Future<List<HoneyBucketEventModel>> verlauf() =>
      datenbank.getHoneyEvents('b1');

  group('Setzen und Lesen', () {
    test('beide Teile kommen an, der Verlauf zeigt die Zeile', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();

      final nachher = await service.setLocation(eimer, 'Keller',
          position: 'Regal 1');

      expect(nachher.location, 'Keller');
      expect(nachher.position, 'Regal 1');
      expect(nachher.placeLabel, 'Keller · Regal 1');

      final frisch = await datenbank.getHoneyBucket('b1');
      expect(frisch!.position, 'Regal 1',
          reason: 'der Platz muss in der Datenbank stehen, nicht nur im Modell');

      final zeile = (await verlauf())
          .firstWhere((e) => e.kind == HoneyEventKinds.location);
      expect(zeile.location, 'Keller · Regal 1',
          reason: 'der Verlauf liest sich wie das Schild am Eimer');
    });

    test('ein Ort ohne Platz bleibt ein Ort', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();

      final nachher = await service.setLocation(eimer, 'Wärmeschrank');

      expect(nachher.position, isNull);
      expect(nachher.placeLabel, 'Wärmeschrank');
    });

    test('ohne Ort geht der Platz mit – nirgends ist nirgends', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen(ort: 'Keller', platz: 'Regal 1');

      final nachher = await service.setLocation(eimer, '');

      expect(nachher.location, isNull);
      expect(nachher.position, isNull,
          reason: '„Regal 1" ohne Keller ist kein Lagerplatz');
      expect(nachher.placeLabel, isEmpty);
    });

    test('den Platz allein wechseln lässt den Ort stehen', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen(ort: 'Keller', platz: 'Regal 1');

      final nachher =
          await service.setLocation(eimer, 'Keller', position: 'Regal 2');

      expect(nachher.placeLabel, 'Keller · Regal 2');
    });
  });

  group('Der Ort kennt seinen Eimer', () {
    test('der Platz steht in der Auswahl „Platz am Ort"', () async {
      final service = await dienst();
      final eimer = await eimerAnlegen();
      await service.setLocation(eimer, 'Keller', position: 'Regal 1');

      final namen = NameListService(datenbank);
      expect(
          await namen.names(NameFields.storageLocation), contains('Keller'));
      expect(
          await namen.names(NameFields.storageSpot), contains('Regal 1'));
      expect(await namen.names(NameFields.storageSpot),
          isNot(contains('Keller')),
          reason: 'zwei Listen, nicht eine mit allem darin');
    });

    test('ein Schild darf auf einen Platz zeigen', () async {
      // Der Scanner fragt nicht „Ort oder Platz?" – beschriftet wird
      // beides, und darum sieht [NameFields.placeOrSpot] beides.
      final service = await dienst();
      final eimer = await eimerAnlegen();
      await service.setLocation(eimer, 'Keller', position: 'Regal 1');

      final namen = NameListService(datenbank);
      final alle = await namen.names(NameFields.placeOrSpot);
      expect(alle, containsAll(['Keller', 'Regal 1']));
    });
  });
}
