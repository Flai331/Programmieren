import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';

/// Die Uhren am Eimer – durch den Dienst hindurch, gegen eine Datenbank im
/// Speicher.
///
/// Die Rechnung selbst steht in `bucket_timer_test.dart`. Hier geht es um
/// das Schreiben und Lesen: Start, Stopp, das zweite Stoppen, der
/// Wärmeschrank, der mitläuft, und die Stundenzahl im Verlauf.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 11, 24, 9);

  tearDown(HoneyWarmer.useDefaults);

  /// Ein Dienst auf einer frischen Datenbank mit dem vollen Schema.
  Future<HoneyService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    final datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return HoneyService(datenbank);
  }

  /// Einen Eimer anlegen – so wie die Honig-Tests es tun.
  Future<HoneyBucketModel> anlegen(String id, String code, int nummer) async {
    final bucket = HoneyBucketModel(
      id: id,
      code: code,
      number: nummer,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      waterContent: 17.2,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 7, 14, 18),
    );
    await DatabaseService().insertHoneyBucket(bucket);
    return bucket;
  }

  group('Starten und Lesen', () {
    test('startTimer legt eine Zeile an, und timersOf findet sie', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);

      final uhr = await service.startTimer(a,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt);

      expect(uhr, isNotNull);
      final gefunden = await service.timersOf(a);
      expect(gefunden, hasLength(1));
      expect(gefunden.single.id, uhr!.id);
      expect(gefunden.single.label, 'Eimer drehen');
      expect(gefunden.single.repeats, 1, reason: 'eine Maßnahme ist ein Mal');
      expect(gefunden.single.isRunning, isTrue);
    });

    test('ohne brauchbare Angaben entsteht weder Uhr noch Zeile', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);

      expect(
          await service.startTimer(a,
              label: '', intervalMinutes: 30, at: jetzt),
          isNull);
      expect(
          await service.startTimer(a,
              label: '   ', intervalMinutes: 30, at: jetzt),
          isNull,
          reason: 'Leerzeichen sind kein Name');
      expect(
          await service.startTimer(a,
              label: 'Melitherm', intervalMinutes: 0, at: jetzt),
          isNull);
      expect(
          await service.startTimer(a,
              label: 'Melitherm',
              intervalMinutes: 30,
              repeats: 0,
              at: jetzt),
          isNull);

      expect(await DatabaseService().getBucketTimers('b1', onlyRunning: false),
          isEmpty,
          reason: 'kein Aufruf des Schreibens, also keine Zeile');
    });
  });

  group('Stoppen', () {
    test('stopTimer setzt das Ende: nicht mehr laufend, aber noch da',
        () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final uhr = (await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt))!;
      final ende = jetzt.add(const Duration(hours: 4));

      await service.stopTimer(uhr, at: ende);

      expect(await service.timersOf(a), isEmpty, reason: 'nur laufende');
      final alle = await service.timersOf(a, onlyRunning: false);
      expect(alle, hasLength(1));
      expect(alle.single.doneAt, ende);
      expect(alle.single.isRunning, isFalse);
    });

    test('zweimal stoppen lässt die erste Zeit stehen', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final uhr = (await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt))!;
      final erst = jetzt.add(const Duration(hours: 1));
      final zweit = jetzt.add(const Duration(hours: 5));

      await service.stopTimer(uhr, at: erst);
      await service.stopTimer(uhr, at: zweit);

      final alle = await service.timersOf(a, onlyRunning: false);
      expect(alle.single.doneAt, erst, reason: 'die wahre Zeit bleibt');
    });

    test('stopWarmer schließt die laufenden Uhren des Eimers und gibt sie zurück',
        () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final b = await anlegen('b2', 'SO-002', 2);
      await service.startWarmer(a, at: jetzt);
      final ta1 = (await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt))!;
      final ta2 = (await service.startTimer(a,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt))!;
      final tb = (await service.startTimer(b,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt))!;

      final zurueck = await service.stopWarmer(a,
          at: jetzt.add(const Duration(hours: 3)));

      expect(zurueck.map((u) => u.id).toSet(), {ta1.id, ta2.id});
      expect(await service.timersOf(a), isEmpty,
          reason: 'der Eimer ist heraus – keine seiner Uhren läuft mehr');
      expect((await service.timersOf(b)).map((u) => u.id), [tb.id],
          reason: 'der andere Eimer läuft weiter');
    });
  });

  group('Laufende Uhren über alle Eimer', () {
    test('getRunningBucketTimers findet die Uhren mehrerer Eimer, die '
        'gestoppten nicht', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final b = await anlegen('b2', 'SO-002', 2);
      final ta = (await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt))!;
      final tb = (await service.startTimer(b,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt))!;
      final alt = (await service.startTimer(a,
          label: 'Alt', intervalMinutes: 60, at: jetzt))!;
      await service.stopTimer(alt, at: jetzt.add(const Duration(hours: 1)));

      final laufend = await DatabaseService().getRunningBucketTimers();

      expect(laufend.map((u) => u.id).toSet(), {ta.id, tb.id});
    });

    test('runningTimers liefert Eimer und Uhr zusammen', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final b = await anlegen('b2', 'SO-002', 2);
      final ta = (await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt))!;
      await service.startTimer(b,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt);

      final laeufe = await service.runningTimers();

      expect(laeufe, hasLength(2));
      for (final lauf in laeufe) {
        expect(lauf.timer.bucketId, lauf.bucket.id,
            reason: 'jede Uhr trägt ihren eigenen Eimer');
      }
      final zuTa =
          laeufe.singleWhere((lauf) => lauf.timer.id == ta.id);
      expect(zuTa.bucket.id, 'b1');
      expect(zuTa.bucket.code, 'SO-001');
    });

    test('ein gelöschter Eimer nimmt seine Uhren aus den laufenden mit',
        () async {
      // Warum nicht über `ON DELETE CASCADE`: `_initDatabase` setzt kein
      // `PRAGMA foreign_keys`, und sqflite schaltet Fremdschlüssel standard-
      // mäßig ab. `deleteHoneyBucket` löscht die Uhren darum selbst. Hier
      // wird nur geprüft, dass keine mehr läuft; dass auch die Zeile weg
      // ist, prüft der Test darunter.
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final b = await anlegen('b2', 'SO-002', 2);
      await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt);
      final tb = (await service.startTimer(b,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt))!;

      await DatabaseService().deleteHoneyBucket('b1');

      final laeufe = await service.runningTimers();
      expect(laeufe.map((lauf) => lauf.timer.id), [tb.id]);
    });

    test('ein gelöschter Eimer räumt seine Uhren physisch aus der Tabelle',
        () async {
      // Anders als der Test darüber: hier zählt die Zeile selbst. Ein Eintrag,
      // der „nicht mehr läuft", aber noch dasteht, wäre ein Müllrest.
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);
      final b = await anlegen('b2', 'SO-002', 2);
      await service.startTimer(a,
          label: 'Melitherm', intervalMinutes: 30, repeats: 7, at: jetzt);
      final tb = (await service.startTimer(b,
          label: 'Eimer drehen', intervalMinutes: 360, at: jetzt))!;

      await DatabaseService().deleteHoneyBucket('b1');

      final db = await DatabaseService().database;
      final vonB1 = await db.query('bucket_timers',
          where: 'bucket_id = ?', whereArgs: ['b1']);
      expect(vonB1, isEmpty, reason: 'keine Zeile des Eimers darf bleiben');
      final vonB2 = await db.query('bucket_timers',
          where: 'bucket_id = ?', whereArgs: ['b2']);
      expect(vonB2.map((r) => r['id']), [tb.id],
          reason: 'der andere Eimer bleibt unberührt');
    });
  });

  group('Der Wärmeschrank und seine Stunden', () {
    test('startWarmer(hours: 36) schreibt „36 h" und liest 36 zurück',
        () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);

      final uhr = await service.startWarmer(a, hours: 36, at: jetzt);

      expect(uhr.requiredHours, 36);
      final verlauf = await DatabaseService().getHoneyEvents('b1');
      final ein = verlauf.singleWhere(
          (e) => e.kind == HoneyEventKinds.warmerIn);
      expect(ein.note, '36 h');

      final gelesen = HoneyWarmer.fromEvents(verlauf);
      expect(gelesen, isNotNull);
      expect(gelesen!.requiredHours, 36, reason: 'nicht 48');
      expect(gelesen.dueAt, jetzt.add(const Duration(hours: 36)));
    });

    test('ohne hours bleibt es bei 48 Stunden', () async {
      final service = await dienst();
      final a = await anlegen('b1', 'SO-001', 1);

      await service.startWarmer(a, at: jetzt);

      final verlauf = await DatabaseService().getHoneyEvents('b1');
      final ein = verlauf.singleWhere(
          (e) => e.kind == HoneyEventKinds.warmerIn);
      expect(ein.note, '48 h');
      expect(HoneyWarmer.fromEvents(verlauf)!.requiredHours, 48);
    });
  });
}
