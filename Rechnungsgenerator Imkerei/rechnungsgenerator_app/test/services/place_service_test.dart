import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/app_settings_keys.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';

/// Die Orte: anlegen, ändern, umbenennen, löschen, ordnen.
///
/// Der Ortsname ist der **Verweis** — am Eimer, am Schild, in der
/// Verlaufszeile. Darum darf er nie allein geändert werden: Umbenennen
/// zieht überall mit, Löschen ist gesperrt, solange noch etwas darauf
/// steht. Was diese Regeln nicht halten, lässt Eimer auf einen Ort zeigen,
/// den es nicht gibt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 12, 4, 9);

  late DatabaseService datenbank;

  Future<PlaceService> dienst() async {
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
    return PlaceService(datenbank);
  }

  Future<String> eimer(String ort, {int? nummer}) async {
    final db = await datenbank.database;
    final id = const Uuid().v4();
    await db.insert('honey_buckets', {
      'id': id,
      'code': 'HB-$id',
      'number': 1,
      'variety': 'raps',
      'harvest_date': jetzt.toIso8601String(),
      'filled_kg': 25.0,
      'state': 'voll',
      'location': ort,
      'place_number': nummer,
      'created_at': jetzt.toIso8601String(),
    });
    return id;
  }

  Future<PlaceModel> ort(PlaceService d, String name) async =>
      (await d.byName(name))!;

  group('Anlegen', () {
    test('ein Lagerort braucht nur einen Namen', () async {
      final d = await dienst();

      expect(await d.create(name: 'Keller Regal'), isNull);

      final o = await ort(d, 'Keller Regal');
      expect(o.stores, isTrue);
      expect(o.flow, isNull);
    });

    test('Rand-Leerzeichen fallen weg', () async {
      final d = await dienst();
      await d.create(name: '  Keller Regal  ');

      expect((await d.all()).single.name, 'Keller Regal');
    });

    test('ein Ort ohne Namen geht nicht', () async {
      final d = await dienst();

      expect(await d.create(name: '   '), isNotNull);
      expect(await d.all(), isEmpty);
    });

    test('derselbe Name geht nicht zweimal', () async {
      // Zwei Zeilen „Keller" wären genau das, was der Umbau abschaffen
      // sollte: Ein `WHERE location = ?` träfe nur eine von beiden.
      final d = await dienst();
      await d.create(name: 'Keller');

      final problem = await d.create(name: 'keller');
      expect(problem, isNotNull);
      expect(problem, contains('gibt es schon'));
      expect((await d.all()).length, 1);
    });

    test('ein Ort, der nichts trägt und nichts tut, geht nicht', () async {
      // Das wäre eine Zeile, die nirgends erscheint — nicht in der
      // Lagerauswahl und in keinem Ablauf.
      final d = await dienst();

      expect(await d.create(name: 'Nirgendwo', stores: false), isNotNull);
      expect(await d.all(), isEmpty);
    });

    test('am Abfüllplatz liegt nichts', () async {
      final d = await dienst();

      expect(
          await d.create(
              name: 'Abfüllplatz', stores: true, flow: PlaceFlows.bottling),
          isNotNull);
      expect(
          await d.create(
              name: 'Abfüllplatz', stores: false, flow: PlaceFlows.bottling),
          isNull);
    });

    test('im Wärmeschrank liegt etwas und wird gearbeitet', () async {
      final d = await dienst();

      expect(
          await d.create(
              name: 'Wärmeschrank', stores: true, flow: PlaceFlows.warmer),
          isNull);
      final o = await ort(d, 'Wärmeschrank');
      expect(o.stores, isTrue);
      expect(o.works, isTrue);
    });

    test('ein unbekannter Ablauf wird keiner', () async {
      final d = await dienst();
      await d.create(name: 'Kühlraum', flow: 'kuehlraum');

      expect((await ort(d, 'Kühlraum')).flow, isNull);
    });

    test('jeder neue Ort kommt hinten an', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(name: 'Scheune');
      await d.create(name: 'Werkstatt');

      expect([for (final o in await d.all()) o.name],
          ['Keller', 'Scheune', 'Werkstatt']);
    });
  });

  group('Lesen', () {
    test('storing zeigt nur, wo etwas liegen kann', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(
          name: 'Wärmeschrank', stores: true, flow: PlaceFlows.warmer);
      await d.create(
          name: 'Abfüllplatz', stores: false, flow: PlaceFlows.bottling);

      expect([for (final o in await d.storing()) o.name],
          ['Keller', 'Wärmeschrank']);
    });

    test('byName liest groß und klein als denselben Ort', () async {
      final d = await dienst();
      await d.create(name: 'Keller Regal');

      expect((await d.byName(' KELLER regal '))?.name, 'Keller Regal');
      expect(await d.byName('Scheune'), isNull);
      expect(await d.byName('  '), isNull);
    });

    test('flowOf sagt, was an einem Ort getan wird', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(
          name: 'Melitherm', stores: false, flow: PlaceFlows.melitherm);

      expect(await d.flowOf('Melitherm'), PlaceFlows.melitherm);
      expect(await d.flowOf('Keller'), isNull);
      expect(await d.flowOf('Reihe 2'), isNull);
    });

    test('usedNumbers zählt die Fächer, die belegt sind', () async {
      final d = await dienst();
      await d.create(name: 'Keller Regal');
      await eimer('Keller Regal', nummer: 3);
      await eimer('Keller Regal', nummer: 1);
      await eimer('Keller Regal', nummer: 1);
      await eimer('Keller Regal');
      await eimer('Scheune', nummer: 9);

      expect(await d.usedNumbers('Keller Regal'), [1, 3]);
      expect(await d.usedNumbers('  '), isEmpty);
    });
  });

  group('Ändern', () {
    test('der Ablauf lässt sich auch wieder wegnehmen', () async {
      final d = await dienst();
      await d.create(
          name: 'Wärmeschrank', stores: true, flow: PlaceFlows.warmer);

      expect(await d.update(await ort(d, 'Wärmeschrank'), stores: true),
          isNull);
      expect((await ort(d, 'Wärmeschrank')).flow, isNull);
    });

    test('der Haken geht nicht weg, solange etwas daliegt', () async {
      // Sonst stünde der Eimer an einem Ort, den die Auswahl verschweigt.
      final d = await dienst();
      await d.create(name: 'Keller');
      await eimer('Keller');

      final problem = await d.update(await ort(d, 'Keller'),
          stores: false, flow: PlaceFlows.melitherm);
      expect(problem, isNotNull);
      expect(problem, contains('Erst wegstellen'));
      expect((await ort(d, 'Keller')).stores, isTrue);
    });

    test('ein leerer Ort gibt den Haken her', () async {
      final d = await dienst();
      await d.create(name: 'Abfüllplatz');

      expect(
          await d.update(await ort(d, 'Abfüllplatz'),
              stores: false, flow: PlaceFlows.bottling),
          isNull);
      final o = await ort(d, 'Abfüllplatz');
      expect(o.stores, isFalse);
      expect(o.flow, PlaceFlows.bottling);
    });

    test('die Notiz bleibt stehen und lässt sich leeren', () async {
      final d = await dienst();
      await d.create(name: 'Keller', note: 'hinten links');

      expect((await ort(d, 'Keller')).note, 'hinten links');
      await d.update(await ort(d, 'Keller'), stores: true, note: '   ');
      expect((await ort(d, 'Keller')).note, isEmpty);
    });
  });

  group('Umbenennen', () {
    test('der neue Name zieht an den Eimern mit', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      final id = await eimer('Keller', nummer: 2);

      expect(await d.rename(await ort(d, 'Keller'), 'Keller Regal'), isNull);

      expect(await d.byName('Keller'), isNull);
      final db = await datenbank.database;
      final reihe =
          (await db.query('honey_buckets', where: 'id = ?', whereArgs: [id]))
              .single;
      expect(reihe['location'], 'Keller Regal');
      expect(reihe['place_number'], 2, reason: 'das Fach bleibt dasselbe');
    });

    test('derselbe Name tut nichts', () async {
      final d = await dienst();
      await d.create(name: 'Keller');

      expect(await d.rename(await ort(d, 'Keller'), 'Keller'), isNull);
      expect((await d.all()).length, 1);
    });

    test('ein leerer Name geht nicht', () async {
      final d = await dienst();
      await d.create(name: 'Keller');

      expect(await d.rename(await ort(d, 'Keller'), '  '), isNotNull);
      expect(await d.byName('Keller'), isNotNull);
    });

    test('zwei Orte lassen sich zusammenlegen', () async {
      // Die Reparatur für einen Tippfehler: „Kellr" und „Keller" sind
      // derselbe Ort, und die Eimer sollen am Ende an einem stehen.
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(name: 'Kellr');
      await eimer('Keller');
      final id = await eimer('Kellr');

      expect(await d.rename(await ort(d, 'Kellr'), 'Keller'), isNull);

      expect((await d.all()).length, 1);
      expect((await d.all()).single.name, 'Keller');
      final db = await datenbank.database;
      final reihe =
          (await db.query('honey_buckets', where: 'id = ?', whereArgs: [id]))
              .single;
      expect(reihe['location'], 'Keller');
    });

    test('der Zielort behält seine Haken', () async {
      final d = await dienst();
      await d.create(
          name: 'Wärmeschrank', stores: true, flow: PlaceFlows.warmer);
      await d.create(name: 'Wärmeschrnk');

      await d.rename(await ort(d, 'Wärmeschrnk'), 'Wärmeschrank');

      final o = await ort(d, 'Wärmeschrank');
      expect(o.flow, PlaceFlows.warmer);
      expect(o.stores, isTrue);
    });

    test('die Verlaufszeilen ziehen mit, der Verlauf bleibt lesbar', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      final id = await eimer('Keller');
      final db = await datenbank.database;
      await db.insert('honey_bucket_events', {
        'id': 'e1',
        'bucket_id': id,
        'date': jetzt.toIso8601String(),
        'kind': HoneyEventKinds.location,
        'location': 'Keller',
        'place_number': 1,
        'created_at': jetzt.toIso8601String(),
      });

      await d.rename(await ort(d, 'Keller'), 'Keller Regal');

      final reihe = (await db.query('honey_bucket_events')).single;
      expect(reihe['location'], 'Keller Regal');
      expect(reihe['place_number'], 1);
    });
  });

  group('Löschen', () {
    test('ein leerer Ort geht weg', () async {
      final d = await dienst();
      await d.create(name: 'Keller');

      expect(await d.remove(await ort(d, 'Keller')), isNull);
      expect(await d.all(), isEmpty);
    });

    test('ein Ort, auf dem etwas steht, geht nicht weg', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await eimer('Keller');

      final problem = await d.remove(await ort(d, 'Keller'));
      expect(problem, isNotNull);
      expect(problem, contains('Erst wegstellen'));
      expect(await d.byName('Keller'), isNotNull);
    });

    test('die Schilder gehen mit, die Verlaufszeilen bleiben', () async {
      // Ein Schild ohne Ort ist Papier. Dass ein Eimer im Mai im Keller
      // stand, bleibt wahr, auch wenn es den Keller nicht mehr gibt.
      final d = await dienst();
      await d.create(name: 'Keller');
      final id = await eimer('Keller');
      final db = await datenbank.database;
      await db.insert('scan_codes', {
        'id': 'c1',
        'value': 'ort-k1',
        'source': ScanSources.qr,
        'kind': ScanKinds.place,
        'target': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });
      await db.insert('honey_bucket_events', {
        'id': 'e1',
        'bucket_id': id,
        'date': jetzt.toIso8601String(),
        'kind': HoneyEventKinds.location,
        'location': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });
      await db.update('honey_buckets', {'location': null},
          where: 'id = ?', whereArgs: [id]);

      expect(await d.remove(await ort(d, 'Keller')), isNull);

      expect(await db.query('scan_codes'), isEmpty);
      expect((await db.query('honey_bucket_events')).single['location'],
          'Keller');
    });

    test('die Verlaufszeile bleibt, auch wenn der Ort selbst wegfällt',
        () async {
      // Dass ein Eimer im Mai im Keller Regal stand, bleibt wahr, auch wenn
      // es das Regal nicht mehr gibt. Darum bleibt die Zeile unverändert.
      // Hinweis: Die Verlaufsspalte trägt den Standard `carries: true`, darum
      // überspringt `delete` sie schon über den `carries`-Zweig. Dieser Test
      // hält das Verhalten fest, nicht die einzelne Bedingung.
      final d = await dienst();
      await d.create(name: 'Keller Regal');
      final id = await eimer('Scheune', nummer: 9);
      final db = await datenbank.database;
      await db.insert('honey_bucket_events', {
        'id': 'e1',
        'bucket_id': id,
        'date': jetzt.toIso8601String(),
        'kind': HoneyEventKinds.location,
        'location': 'Keller Regal',
        'place_number': 1,
        'created_at': jetzt.toIso8601String(),
      });
      final vorher = (await db.query('honey_bucket_events')).single;

      expect(await d.remove(await ort(d, 'Keller Regal')), isNull);

      expect(await d.byName('Keller Regal'), isNull);
      expect(await db.query('honey_bucket_events'), [vorher]);
    });

    test('ein Schild allein hält den Ort nicht fest', () async {
      // Das Schild zeigt nur darauf, es trägt den Namen nicht: Sonst
      // ließe sich ein Ort nie löschen, ohne vorher Papier abzureißen.
      final d = await dienst();
      await d.create(name: 'Keller');
      final db = await datenbank.database;
      await db.insert('scan_codes', {
        'id': 'c1',
        'value': 'ort-k1',
        'source': ScanSources.qr,
        'kind': ScanKinds.place,
        'target': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });

      expect((await d.usage(await ort(d, 'Keller'))).isFree, isTrue);
      expect(await d.remove(await ort(d, 'Keller')), isNull);
    });
  });

  group('Reihenfolge', () {
    test('ein neuer Ort kommt hinten an, nicht ins Alphabet', () async {
      // Die Reihenfolge ist die Anlegereihenfolge: Ein später angelegter Ort
      // steht weiter hinten, auch wenn das Alphabet ihn nach vorn sortierte.
      // Die Mutation, die das fängt: `sort_order` immer 0. Dann sortierte
      // `all()` nach Namen.
      final d = await dienst();
      await d.create(name: 'Zeller');
      await d.create(name: 'Aller');
      await d.create(name: 'Mittel');

      final liste = await d.all();
      expect([for (final o in liste) o.name], ['Zeller', 'Aller', 'Mittel']);
      expect([for (final o in liste) o.sortOrder], [0, 1, 2]);
    });

    test('reorder schreibt die Liste, wie sie auf dem Schirm steht', () async {
      // Der Keller, in dem alles steht, soll oben stehen und nicht dort,
      // wo das Alphabet ihn hinlegt.
      final d = await dienst();
      await d.create(name: 'Abfüllplatz');
      await d.create(name: 'Keller');
      await d.create(name: 'Scheune');

      final liste = await d.all();
      await d.reorder([liste[1], liste[2], liste[0]]);

      expect([for (final o in await d.all()) o.name],
          ['Keller', 'Scheune', 'Abfüllplatz']);
    });
  });

  group('Die Nachlese', () {
    test('ohne Bericht gibt es keinen Hinweis', () async {
      final d = await dienst();

      expect(await d.migrationReport(), isNull);
    });

    test('abgehakt heißt weg', () async {
      final d = await dienst();
      final db = await datenbank.database;
      await db.insert('app_settings',
          {'name': AppTexts.placeMigration, 'value': 'Zwei Orte geworden.'});

      expect(await d.migrationReport(), 'Zwei Orte geworden.');
      await d.clearMigrationReport();
      expect(await d.migrationReport(), isNull);
    });

    test('ein leerer Bericht ist kein Bericht', () async {
      final d = await dienst();
      final db = await datenbank.database;
      await db.insert(
          'app_settings', {'name': AppTexts.placeMigration, 'value': '   '});

      expect(await d.migrationReport(), isNull);
    });
  });
}
