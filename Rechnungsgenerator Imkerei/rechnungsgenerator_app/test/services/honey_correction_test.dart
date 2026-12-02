import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/utils/app_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Einwaage eines Eimers nachträglich berichtigen.
///
/// Sein Satz: „Ich will nachträglich noch was am Gewicht usw. eines Eimers
/// ändern." Der Anlass ist alltäglich – der Eimer stand mit Tara auf der
/// Waage, und danach stand die Zahl für immer falsch da.
///
/// Das Heikle daran ist, dass aus der Einwaage **gerechnet** wird:
/// [HoneyBucketStatus.currentKg] ist Einwaage minus allem, was heraus ist.
/// Also gibt es genau eine Grenze – unter das Herausgenommene darf die
/// Einwaage nicht –, und es gibt eine Pflicht: Die Änderung steht im
/// Verlauf. Sonst springt der Füllstand, und niemand weiß warum.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  HoneyBucketModel derEimer({
    double filledKg = 25,
    double? bucketSizeKg = 25,
    double? waterContent,
  }) =>
      HoneyBucketModel(
        id: 'b1',
        code: 'SO-26-042',
        number: 42,
        variety: HoneyVarieties.summer,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: bucketSizeKg,
        filledKg: filledKg,
        waterContent: waterContent,
        state: HoneyStates.readyToBottle,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  HoneyBucketStatus stand({
    double filledKg = 25,
    double abgefuellt = 0,
    double entnommen = 0,
    double rest = 0,
  }) =>
      HoneyBucketStatus(
        bucket: derEimer(filledKg: filledKg),
        bottledKg: abgefuellt,
        withdrawnKg: entnommen,
        remainderKg: rest,
      );

  // ── Die Grenze, rein ────────────────────────────────────────────

  group('Welche Einwaage geht', () {
    test('Nach oben geht immer', () {
      // Ein nachgewogener Eimer war schwerer als gedacht: Dagegen spricht
      // nichts, der Rest wird einfach größer.
      expect(
          HoneyService.warumKeineEinwaage(30, stand(abgefuellt: 20)), isNull);
    });

    test('Nach unten bis genau auf das Herausgenommene', () {
      // 20 kg sind in Gläsern, 1 kg als Rest gebucht: Eine Einwaage von
      // 21 kg heißt „der Eimer ist leer" und ist eine zulässige Aussage.
      expect(
          HoneyService.warumKeineEinwaage(
              21, stand(abgefuellt: 20, rest: 1)),
          isNull);
    });

    test('Ein Kilo darunter nicht – und der Satz nennt die Menge', () {
      // Die Mutation, die das fangen soll: die Grenze weglassen. Dann
      // stünde der Eimer bei minus, und „−1 kg drin" ist keine Zahl,
      // sondern ein Rechenfehler mit Vorzeichen.
      final grund =
          HoneyService.warumKeineEinwaage(20, stand(abgefuellt: 21));
      expect(grund, isNotNull);
      expect(grund, contains('21 kg'));
      expect(grund, contains('heraus'));
    });

    test('Null geht nicht', () {
      expect(HoneyService.warumKeineEinwaage(0, stand()), isNotNull);
      expect(HoneyService.warumKeineEinwaage(-5, stand()), isNotNull);
    });

    test('Entnahmen zählen zur Grenze wie Abfüllungen', () {
      // Met und Futterhonig sind aus dem Eimer heraus, auch wenn sie in
      // keiner Glas-Statistik stehen. Wer sie hier vergisst, lässt eine
      // Einwaage durch, die den Eimer ins Minus setzt.
      expect(
          HoneyService.warumKeineEinwaage(
              5, stand(abgefuellt: 4, entnommen: 6)),
          isNotNull);
    });

    test('Ein leerer Eimer verträgt jede Einwaage über null', () {
      expect(HoneyService.warumKeineEinwaage(0.5, stand()), isNull);
    });
  });

  // ── Am echten Eimer ─────────────────────────────────────────────

  late DatabaseService datenbank;

  Future<HoneyService> dienst() async {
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
    return HoneyService(datenbank);
  }

  /// Ein Eimer mit 25 kg Einwaage, aus dem [abgefuellt] kg heraus sind.
  Future<HoneyBucketStatus> angelegt(HoneyService honig,
      {double abgefuellt = 0}) async {
    await datenbank.insertHoneyBucket(derEimer());
    if (abgefuellt > 0) {
      await datenbank.insertHoneyEvent(HoneyBucketEventModel(
        id: 'a1',
        bucketId: 'b1',
        date: DateTime(2026, 8, 1),
        kind: HoneyEventKinds.bottling,
        removedKg: abgefuellt,
        jarCount: 40,
        createdAt: DateTime(2026, 8, 1),
      ));
    }
    return honig.status(derEimer());
  }

  group('Berichtigen', () {
    test('Die neue Einwaage steht am Eimer, und der Inhalt zieht mit',
        () async {
      final honig = await dienst();
      final vorher = await angelegt(honig, abgefuellt: 20);
      expect(vorher.currentKg, 5);

      final neu = await honig.correctAmounts(vorher, filledKg: 23.4);
      expect(neu.filledKg, 23.4);

      final nachher = await honig.status(neu);
      expect(nachher.currentKg, closeTo(3.4, 0.0001));
    });

    test('Die Berichtigung steht im Verlauf – mit alter und neuer Zahl',
        () async {
      // Die Mutation, die das fangen soll: still speichern. Dann springt
      // der Füllstand, und in einem Jahr weiß niemand mehr, mit welcher
      // Zahl vorher gerechnet wurde.
      final honig = await dienst();
      final vorher = await angelegt(honig);

      await honig.correctAmounts(vorher, filledKg: 23.4);

      final verlauf = await datenbank.getHoneyEvents('b1');
      final zeile = verlauf
          .firstWhere((e) => e.kind == HoneyEventKinds.correction);
      expect(zeile.note, contains('Einwaage'));
      expect(zeile.note, contains('25 kg'));
      expect(zeile.note, contains('23,4 kg'));
    });

    test('Was sich nicht geändert hat, steht nicht in der Zeile', () async {
      final honig = await dienst();
      final vorher = await angelegt(honig);

      // Nur der Wassergehalt kommt dazu; Einwaage und Gebinde bleiben.
      await honig.correctAmounts(vorher,
          filledKg: 25, bucketSizeKg: 25, waterContent: 17.2);

      final verlauf = await datenbank.getHoneyEvents('b1');
      final zeile = verlauf
          .firstWhere((e) => e.kind == HoneyEventKinds.correction);
      expect(zeile.note, contains('Wassergehalt'));
      expect(zeile.note, isNot(contains('Einwaage')));
      expect(zeile.note, isNot(contains('Gebinde')));
    });

    test('Ändert sich nichts, wird nichts geschrieben', () async {
      // Wer das Blatt öffnet und nur die Notiz ändert, soll keine
      // Berichtigungszeile bekommen. Eine Zeile „Berichtigung" ohne
      // Berichtigung ist eine Zeile, die lügt.
      final honig = await dienst();
      final vorher = await angelegt(honig);

      await honig.correctAmounts(vorher, filledKg: 25, bucketSizeKg: 25);

      final verlauf = await datenbank.getHoneyEvents('b1');
      expect(verlauf.where((e) => e.kind == HoneyEventKinds.correction),
          isEmpty);
    });

    test('Gebinde und Wassergehalt lassen sich wieder löschen', () async {
      final honig = await dienst();
      final vorher = await angelegt(honig);

      final neu = await honig.correctAmounts(vorher, filledKg: 25);
      expect(neu.bucketSizeKg, isNull);
      expect(neu.waterContent, isNull);

      // Und gespeichert ist es auch, nicht nur im zurückgegebenen Modell.
      final geladen = await datenbank.getHoneyBucket('b1');
      expect(geladen!.bucketSizeKg, isNull);
    });

    test('Eine zu kleine Einwaage wird abgewiesen – und nichts ist '
        'geschrieben', () async {
      final honig = await dienst();
      final vorher = await angelegt(honig, abgefuellt: 20);

      await expectLater(
        honig.correctAmounts(vorher, filledKg: 10),
        throwsA(isA<HoneyInputException>()
            .having((e) => e.message, 'Satz', contains('20 kg'))),
      );

      final geladen = await datenbank.getHoneyBucket('b1');
      expect(geladen!.filledKg, 25);
      final verlauf = await datenbank.getHoneyEvents('b1');
      expect(verlauf.where((e) => e.kind == HoneyEventKinds.correction),
          isEmpty);
    });

    test('Der Code bleibt, auch bei berichtigter Einwaage', () async {
      // Er steht mit Stift auf dem Eimer im Keller.
      final honig = await dienst();
      final vorher = await angelegt(honig);
      final neu = await honig.correctAmounts(vorher, filledKg: 23.4);
      expect(neu.code, 'SO-26-042');
      expect(neu.variety, HoneyVarieties.summer);
    });
  });

  group('Was die Zeile sagt', () {
    test('Eine gelöschte Angabe heißt „nicht angegeben", nicht „0"',
        () async {
      final honig = await dienst();
      await datenbank.insertHoneyBucket(derEimer(waterContent: 17.2));
      final vorher = await honig.status(derEimer(waterContent: 17.2));

      await honig.correctAmounts(vorher, filledKg: 25, bucketSizeKg: 25);

      final verlauf = await datenbank.getHoneyEvents('b1');
      final zeile = verlauf
          .firstWhere((e) => e.kind == HoneyEventKinds.correction);
      expect(zeile.note, contains('nicht angegeben'));
      // „Wassergehalt 17,2 % → 0 %" wäre eine Messung, die es nie gab.
      expect(zeile.note, isNot(contains('0 %')));
    });

    test('Die Zahlen stehen so da, wie die App sie überall schreibt', () {
      // Kein `toString()` mit Punkt: Im Verlauf steht „23,4 kg".
      expect(AppUtils.formatNumber(23.4), '23,4');
    });
  });

  group('Zurücknehmen', () {
    test('Eine Berichtigung lässt sich nicht zurücknehmen', () {
      // Die Mutation, die das fangen soll: den Fall weglassen. Dann fällt
      // die Zeile in den Standardzweig und das Rückgängig verspricht „die
      // Zeile verschwindet" – die alte Einwaage käme aber nicht zurück.
      final zeile = HoneyBucketEventModel(
        id: 'k1',
        bucketId: 'b1',
        date: DateTime(2026, 11, 20),
        kind: HoneyEventKinds.correction,
        note: 'Einwaage 25 kg → 23,4 kg',
        createdAt: DateTime(2026, 11, 20),
      );

      final plan = HoneyService.planUndo(
          event: zeile, bucket: derEimer(filledKg: 23.4), events: [zeile]);

      expect(plan.isPossible, isFalse);
      expect(plan.blocked, contains('Berichtigung'));
      expect(plan.blocked, contains('neu ein'));
    });
  });
}
