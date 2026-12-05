import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';

/// Die Hakenliste und die Markierung durch den Dienst hindurch – gegen eine
/// Datenbank im Speicher, nicht gegen die Rechnung allein.
///
/// Zwei Stellen sind hier wirklich heikel, und genau dafür steht diese Datei:
/// Eine Markierung abzunehmen heißt, eine Spalte auf `null` zu setzen, und
/// `copyWith(crystallization: null)` bedeutet „unverändert" – nur das Flag
/// nimmt sie weg. Und das Melitherm muss zwei Dinge auf einmal tun: zurück auf
/// Haken 1 UND die Markierung löschen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Ein Dienst, der auf eine frische Datenbank im Speicher schreibt.
  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 7),
    );
    await DatabaseService.createStockTables(db);
    // Die Uhren am Eimer stehen in einer eigenen Tabelle, und der Dienst
    // sieht beim Herausnehmen dort nach.
    await DatabaseService.createBucketTimers(db);

    final datenbank = DatabaseService();
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  Future<HoneyBucketModel> eimer(
    HoneyService service, {
    String state = HoneyStates.extracted,
    String? crystallization,
  }) async {
    final bucket = HoneyBucketModel(
      id: 'b1',
      code: 'SO-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      waterContent: 17.2,
      state: state,
      crystallization: crystallization,
      createdAt: DateTime(2026, 7, 14, 18),
    );
    await DatabaseService().insertHoneyBucket(bucket);
    return bucket;
  }

  group('Haken setzen und zurücknehmen', () {
    test('ein Haken schreibt den Zustand und eine Verlaufszeile', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      final geaendert = await service.setState(bucket, HoneyStates.seeded);

      expect(geaendert.state, HoneyStates.seeded);
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.state, HoneyStates.seeded);
      expect(HoneyStates.ticksOf(gelesen.state), 2);

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(1));
      expect(verlauf.first.kind, HoneyEventKinds.state);
      expect(verlauf.first.state, HoneyStates.seeded);
    });

    test('ein Haken zurück schreibt den Verlauf nicht um', () async {
      final service = await dienst();
      var bucket = await eimer(service);

      bucket = await service.setState(bucket, HoneyStates.readyToBottle);
      bucket = await service.setState(
          bucket, HoneyStates.stateForTicks(1)); // zwei Haken weg

      expect(HoneyStates.ticksOf(bucket.state), 1);
      // Beide Schritte stehen im Verlauf: dort steht, was geschah.
      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(2));
      expect(
        verlauf.map((e) => e.state).toSet(),
        {HoneyStates.readyToBottle, HoneyStates.stateForTicks(1)},
      );
    });
  });

  group('Markierung grob und kandiert', () {
    test('setzen lässt die Haken stehen', () async {
      final service = await dienst();
      final bucket = await eimer(service, state: HoneyStates.readyToBottle);

      final geaendert = await service.setCrystallization(
          bucket, HoneyCrystallization.coarse);

      expect(geaendert.crystallization, HoneyCrystallization.coarse);
      expect(geaendert.state, HoneyStates.readyToBottle,
          reason: 'kein Arbeitsschritt');
      expect(geaendert.needsAttention, isTrue);

      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.crystallization, HoneyCrystallization.coarse);
      expect(gelesen.state, HoneyStates.readyToBottle);

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(1));
      expect(verlauf.first.kind, HoneyEventKinds.crystallization);
      expect(verlauf.first.note, 'grob kristallin');
    });

    test('abnehmen räumt die Spalte wirklich leer', () async {
      // Die Falle: copyWith(crystallization: null) heißt „unverändert".
      final service = await dienst();
      final bucket = await eimer(service,
          state: HoneyStates.readyToBottle,
          crystallization: HoneyCrystallization.solid);

      final geaendert = await service.setCrystallization(bucket, null);

      expect(geaendert.crystallization, isNull);
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.crystallization, isNull);
      expect(gelesen.needsAttention, HoneyStates.needsAttention(gelesen.state));

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf.first.note, 'Markierung entfernt');
    });
  });

  group('Durch das Melitherm', () {
    test('setzt auf Haken 1 und löscht die Markierung', () async {
      final service = await dienst();
      final bucket = await eimer(service,
          state: HoneyStates.readyToBottle,
          crystallization: HoneyCrystallization.coarse);

      final geaendert = await service.throughMelitherm(bucket);

      expect(HoneyStates.ticksOf(geaendert.state), 1);
      expect(geaendert.crystallization, isNull);
      expect(geaendert.needsAttention, isTrue,
          reason: 'nach dem Melitherm ist wieder zu impfen');

      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.state, HoneyStates.stateForTicks(1));
      expect(gelesen.crystallization, isNull);

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(1));
      expect(verlauf.first.kind, HoneyEventKinds.state);
      expect(verlauf.first.note, 'durch das Melitherm');
    });

    test('auf einem Eimer ohne Markierung ändert es nichts Falsches',
        () async {
      final service = await dienst();
      final bucket = await eimer(service, state: HoneyStates.extracted);

      final geaendert = await service.throughMelitherm(bucket);

      expect(geaendert.state, HoneyStates.stateForTicks(1));
      expect(geaendert.crystallization, isNull);
    });
  });

  group('Wärmeschrank – die Uhr liegt im Verlauf', () {
    test('die erste Uhr läuft 48 Stunden', () async {
      final service = await dienst();
      final bucket = await eimer(service, state: HoneyStates.readyToBottle);

      final uhr = await service
          .startWarmer(bucket, at: DateTime(2026, 11, 24, 9));

      expect(uhr.requiredHours, HoneyWarmer.defaultFirstHours);
      expect(uhr.dueAt, DateTime(2026, 11, 26, 9));

      // Gespeichert ist nur die Zeile – die Uhr rechnet sich daraus.
      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(1));
      expect(verlauf.first.kind, HoneyEventKinds.warmerIn);
      expect(verlauf.first.note, '48 h');
      final gelesen = HoneyWarmer.fromEvents(verlauf);
      expect(gelesen!.startedAt, DateTime(2026, 11, 24, 9));
      expect(gelesen.requiredHours, 48);
    });

    test('Herausnehmen beendet sie', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.startWarmer(bucket, at: DateTime(2026, 11, 24, 9));
      await service.stopWarmer(bucket, at: DateTime(2026, 11, 26, 10));

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(2));
      expect(HoneyWarmer.fromEvents(verlauf), isNull);
    });

    test('der zweite Durchgang braucht nur 24 Stunden', () async {
      final service = await dienst();
      final bucket = await eimer(service);

      await service.startWarmer(bucket, at: DateTime(2026, 11, 24, 9));
      await service.stopWarmer(bucket, at: DateTime(2026, 11, 26, 10));
      final zweite = await service
          .startWarmer(bucket, at: DateTime(2026, 12, 1, 8));

      expect(zweite.requiredHours, HoneyWarmer.defaultRepeatHours);
      expect(zweite.dueAt, DateTime(2026, 12, 2, 8));

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(3));
      final gelesen = HoneyWarmer.fromEvents(verlauf);
      expect(gelesen!.requiredHours, 24,
          reason: 'die Zahl der früheren Austritte entscheidet');
      expect(gelesen.startedAt, DateTime(2026, 12, 1, 8));
    });

    test('die Haken bleiben davon unberührt', () async {
      // Ein Haken beschreibt den Honig, die Uhr den Ort. Die beiden dürfen
      // einander nicht anfassen.
      final service = await dienst();
      final bucket = await eimer(service, state: HoneyStates.readyToBottle);

      await service.startWarmer(bucket, at: DateTime(2026, 11, 24, 9));

      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.state, HoneyStates.readyToBottle);
      expect(gelesen.crystallization, isNull);
    });

    test('Stunden außerhalb von 1 bis 500 gelten nicht – es bleibt beim '
        'Vorschlag', () async {
      final service = await dienst();
      final bucket = await eimer(service, state: HoneyStates.readyToBottle);

      final null0 = await service.startWarmer(bucket,
          hours: 0, at: DateTime(2026, 11, 24, 9));
      final zuViel = await service.startWarmer(bucket,
          hours: 501, at: DateTime(2026, 11, 24, 10));

      expect(null0.requiredHours, HoneyWarmer.defaultFirstHours);
      expect(zuViel.requiredHours, HoneyWarmer.defaultFirstHours);
      final eingaenge = (await DatabaseService().getHoneyEvents('b1'))
          .where((e) => e.kind == HoneyEventKinds.warmerIn);
      expect(eingaenge.map((e) => e.note), everyElement('48 h'),
          reason: 'der Verlauf schreibt, was tatsächlich gilt');
    });
  });

  group('Der Platz – ohne Ort kein Platz', () {
    test('ohne Ort geht auch eine angegebene Platznummer verloren', () async {
      final service = await dienst();
      var bucket = await eimer(service);
      bucket = await service.setLocation(bucket, 'Keller', number: 1);
      expect(bucket.placeLabel, 'Keller · 1', reason: 'vorher steht sie da');

      await service.setLocation(bucket, '', number: 2);

      // Aus der Datenbank zurücklesen, nicht aus dem Rückgabewert.
      final gelesen = await DatabaseService().getHoneyBucket('b1');
      expect(gelesen!.location, isNull);
      expect(gelesen.placeNumber, isNull,
          reason: 'eine 2 allein ist kein Lagerplatz');
    });

    test('mit Ort und Nummer steht der Platz in der Zeile des Verlaufs',
        () async {
      // Ort und Nummer getrennt im Verlauf – das Zurücknehmen braucht beides.
      final service = await dienst();
      final bucket = await eimer(service);

      await service.setLocation(bucket, 'Keller', number: 3);

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      expect(verlauf, hasLength(1));
      expect(verlauf.first.kind, HoneyEventKinds.location);
      expect(verlauf.first.location, 'Keller');
      expect(verlauf.first.placeNumber, 3);
    });
  });

  group('Zwei Haken werden einer (v14 → v15)', () {
    final datenbank = DatabaseService();

    /// Eine Datenbank, wie sie vor dem Zusammenlegen aussah: zwei Eimer und
    /// das Verzeichnis mit dem eigenen Eintrag „fertig gerührt".
    ///
    /// Der Eintrag wird von Hand geschrieben, nicht ausgesät – im Code steht
    /// er nicht mehr. Nur so prüft der Test den Schritt und nicht sich selbst.
    Future<Database> vorher({String abfuellLabel = 'abfüllfertig'}) async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 14));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;

      Future<void> eintrag(String key, String label, int rang) =>
          db.insert('catalog_entries', {
            'catalog': Catalogs.honeyState,
            'entry_key': key,
            'label': label,
            'sort_order': rang,
            'archived': 0,
            'built_in': 1,
          }, conflictAlgorithm: ConflictAlgorithm.replace);

      await eintrag(HoneyStates.stirred, 'fertig gerührt', 2);
      await eintrag(HoneyStates.readyToBottle, abfuellLabel, 3);

      Future<void> eimerMit(String id, String zustand) =>
          db.insert('honey_buckets', {
            'id': id,
            'code': id,
            'number': 1,
            'variety': HoneyVarieties.summer,
            'harvest_date': DateTime(2026, 7, 14).toIso8601String(),
            'filled_kg': 25.0,
            'state': zustand,
          });

      await eimerMit('geruehrt-eimer', HoneyStates.stirred);
      await eimerMit('geimpft-eimer', HoneyStates.seeded);
      return db;
    }

    Future<Map<String, String>> zustaende(Database db) async {
      final reihen = await db.query('honey_buckets', columns: ['id', 'state']);
      return {
        for (final r in reihen) r['id'] as String: r['state'] as String,
      };
    }

    Future<Map<String, Object?>> eintrag(Database db, String key) async {
      final reihen = await db.query('catalog_entries',
          where: 'catalog = ? AND entry_key = ?',
          whereArgs: [Catalogs.honeyState, key]);
      return reihen.single;
    }

    test('der gerührte Eimer steht danach auf abfüllfertig', () async {
      final db = await vorher();

      await DatabaseService.mergeStirredIntoReady(db);

      final nachher = await zustaende(db);
      expect(nachher['geruehrt-eimer'], HoneyStates.readyToBottle);
      expect(nachher['geimpft-eimer'], HoneyStates.seeded,
          reason: 'die anderen Haken bleiben, wo sie sind');
    });

    test('der alte Eintrag wird ausgeblendet, nicht gelöscht', () async {
      // Alte Verlaufszeilen tragen den Schlüssel noch. Gelöscht wären sie
      // unlesbar.
      final db = await vorher();

      await DatabaseService.mergeStirredIntoReady(db);

      final alt = await eintrag(db, HoneyStates.stirred);
      expect(alt['archived'], 1);
      expect(alt['label'], 'fertig gerührt');
    });

    test('die Werkseinstellung bekommt die neue Beschriftung', () async {
      final db = await vorher();

      await DatabaseService.mergeStirredIntoReady(db);

      expect((await eintrag(db, HoneyStates.readyToBottle))['label'],
          'fertig gerührt – abfüllfertig');
    });

    test('eine eigene Beschriftung überlebt', () async {
      // Eine Migration, die eine Eingabe des Imkers überschreibt, wäre
      // schlimmer als eine Beschriftung, die nicht nachgezogen wird.
      final db = await vorher(abfuellLabel: 'kann in die Gläser');

      await DatabaseService.mergeStirredIntoReady(db);

      expect((await eintrag(db, HoneyStates.readyToBottle))['label'],
          'kann in die Gläser');
    });

    test('der Schritt läuft auch über upgradeForTests', () async {
      final db = await vorher();

      await datenbank.upgradeForTests(db, 14);

      expect((await zustaende(db))['geruehrt-eimer'],
          HoneyStates.readyToBottle);
    });

    test('eine Datenbank ohne Eimer und ohne Verzeichnis hält ihn aus',
        () async {
      // Die Tabellen entstehen erst mit der jeweiligen Fassung; ein Schritt,
      // der liest statt anzulegen, darf daran nicht scheitern.
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 14));
      addTearDown(() async => db.close());
      await expectLater(DatabaseService.mergeStirredIntoReady(db), completes);
    });
  });
}
