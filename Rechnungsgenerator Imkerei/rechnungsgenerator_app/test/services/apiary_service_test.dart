import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/apiary_service.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/name_list_service.dart';

/// Die Bienenstände: anlegen, umbenennen, zusammenlegen, löschen, ordnen.
///
/// Der Standname ist der **Verweis** — am Volk, an der Blütezeit, am
/// Schild. Umbenennen zieht überall mit, Löschen ist gesperrt, solange
/// noch etwas darauf steht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 12, 4, 9);

  late DatabaseService datenbank;

  Future<ApiaryService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 37),
    );
    datenbank = DatabaseService();
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    return ApiaryService(datenbank);
  }

  /// Ein Volk direkt in die Tabelle — die Spalten, die der Test braucht.
  Future<String> volk(
    int? nummer, {
    String? standort,
    String? platz,
    String status = 'aktiv',
  }) async {
    final db = await datenbank.database;
    final id = const Uuid().v4();
    await db.insert('hives', {
      'id': id,
      'number': nummer,
      'qr_id': 'QR-$id',
      'location': standort,
      'position': platz,
      'status': status,
      'created_at': jetzt.toIso8601String(),
    });
    return id;
  }

  Future<ApiaryModel> stand(ApiaryService d, String name) async =>
      (await d.byName(name))!;

  group('Anlegen', () {
    test('ein Stand wird angelegt und mit all() wiedergefunden', () async {
      final d = await dienst();

      expect(await d.create(name: 'Hausstand'), isNull);

      final liste = await d.all();
      expect([for (final s in liste) s.name], ['Hausstand']);
    });

    test('derselbe Name geht nicht zweimal — auch in anderer Schreibweise',
        () async {
      // create() wirft keine Ausnahme, sondern gibt den Grund als Text
      // zurück: null heißt „angelegt", ein Text heißt „nicht angelegt".
      final d = await dienst();
      await d.create(name: 'Zuhause');

      final problem = await d.create(name: 'zuhause');

      expect(problem, isNotNull);
      expect(problem, contains('gibt es schon'));
      expect((await d.all()).length, 1);
    });
  });

  group('Umbenennen', () {
    test('der neue Name zieht über Völker, Blütezeit, Beobachtung und Schild',
        () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await volk(1, standort: 'Keller');
      final db = await datenbank.database;
      await db.insert('bloom_spans', {
        'id': 'b1',
        'plant': 'Raps',
        'location': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });
      await db.insert('bloom_sightings', {
        'id': 'b2',
        'plant': 'Raps',
        'location': 'Keller',
        'kind': 'beginn',
        'seen_on': jetzt.toIso8601String(),
        'created_at': jetzt.toIso8601String(),
      });
      await db.insert('scan_codes', {
        'id': 'c1',
        'value': 'ort-k1',
        'source': ScanSources.qr,
        'kind': ScanKinds.place,
        'target': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });

      expect(await d.rename(await stand(d, 'Keller'), 'Keller Regal'), isNull);

      expect(await d.byName('Keller'), isNull);
      expect((await db.query('hives')).single['location'], 'Keller Regal');
      expect((await db.query('bloom_spans')).single['location'],
          'Keller Regal');
      expect((await db.query('bloom_sightings')).single['location'],
          'Keller Regal');
      expect((await db.query('scan_codes')).single['target'], 'Keller Regal');
    });

    test('ein neuer Name, den es schon gibt, legt die beiden zusammen',
        () async {
      // Die Reparatur für einen Tippfehler: „Kellr" wird „Keller".
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(name: 'Kellr');
      await volk(1, standort: 'Keller');
      final vomTippfehler = await volk(2, standort: 'Kellr');

      expect(await d.rename(await stand(d, 'Kellr'), 'Keller'), isNull);

      expect(await d.all(), hasLength(1));
      final db = await datenbank.database;
      final reihe = (await db.query('hives',
              where: 'id = ?', whereArgs: [vomTippfehler]))
          .single;
      expect(reihe['location'], 'Keller',
          reason: 'das Volk des alten Standes zieht um');
      final alle = await db.query('hives', columns: ['location']);
      expect({for (final r in alle) r['location']}, {'Keller'},
          reason: 'die Völker beider Stände tragen danach denselben Namen');
    });
  });

  group('Zusammenlegen vorab', () {
    test('ohne Stand am Ziel gibt es nichts zu melden', () async {
      final d = await dienst();
      await d.create(name: 'Keller');

      expect(await d.mergeWarning(await stand(d, 'Keller'), 'Scheune'), isNull);
    });

    test('gemeinsamer Aufstellungsort: die Warnung nennt ihn und die Nummern',
        () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(name: 'Kellr');
      await volk(1, standort: 'Keller', platz: 'Reihe 2');
      await volk(2, standort: 'Kellr', platz: 'Reihe 2');

      final warnung =
          await d.mergeWarning(await stand(d, 'Keller'), 'Kellr');

      expect(warnung, contains('„Reihe 2"'));
      expect(warnung, contains('Sieh die Nummern nach'));
    });

    test('verschiedene Aufstellungsorte: keine Nummern-Warnung', () async {
      // Abweichung vom Auftrag: Der Code gibt auch dann einen Satz zurück,
      // wenn die Aufstellungsorte verschieden sind — nur eben den allgemeinen
      // Hinweis „werden zusammengelegt", ohne die Nummern-Warnung. Der Test
      // hält das tatsächliche Verhalten fest.
      final d = await dienst();
      await d.create(name: 'Keller');
      await d.create(name: 'Kellr');
      await volk(1, standort: 'Keller', platz: 'Reihe 1');
      await volk(2, standort: 'Kellr', platz: 'Reihe 2');

      final warnung =
          await d.mergeWarning(await stand(d, 'Keller'), 'Kellr');

      expect(warnung, isNotNull);
      expect(warnung, contains('zusammengelegt'));
      expect(warnung, isNot(contains('Sieh die Nummern nach')));
      expect(warnung, isNot(contains('Reihe')));
    });
  });

  group('Löschen', () {
    test('ein Stand mit Völkern geht nicht weg', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      await volk(1, standort: 'Keller');

      final problem = await d.remove(await stand(d, 'Keller'));

      expect(problem, isNotNull);
      expect(problem, contains('Erst umsetzen'));
      expect(await d.byName('Keller'), isNotNull);
    });

    test('ein Stand mit einer Blütezeit geht nicht weg', () async {
      final d = await dienst();
      await d.create(name: 'Keller');
      final db = await datenbank.database;
      await db.insert('bloom_spans', {
        'id': 'b1',
        'plant': 'Raps',
        'location': 'Keller',
        'created_at': jetzt.toIso8601String(),
      });

      expect(await d.remove(await stand(d, 'Keller')), isNotNull);
      expect(await d.byName('Keller'), isNotNull);
    });

    test('ohne Belegung geht er weg, und der Name verschwindet aus der Liste',
        () async {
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
      final namen = NameListService(datenbank);
      expect(await namen.names(NameFields.hiveLocation), contains('Keller'));

      expect(await d.remove(await stand(d, 'Keller')), isNull);

      expect(await d.all(), isEmpty);
      expect(await namen.names(NameFields.hiveLocation), isNot(contains('Keller')));
    });
  });

  group('Reihenfolge', () {
    test('reorder setzt die Reihenfolge so, wie sie übergeben wird', () async {
      final d = await dienst();
      await d.create(name: 'Abfüllplatz');
      await d.create(name: 'Keller');
      await d.create(name: 'Scheune');

      final liste = await d.all();
      await d.reorder([liste[2], liste[0], liste[1]]);

      expect([for (final s in await d.all()) s.name],
          ['Scheune', 'Abfüllplatz', 'Keller']);
    });
  });

  group('Die Völker am Stand', () {
    test('spots zählt nur Völker mit Status aktiv', () async {
      final d = await dienst();
      await d.create(name: 'Zuhause');
      await volk(1, standort: 'Zuhause', platz: 'Reihe 1');
      await volk(2, standort: 'Zuhause', platz: 'Reihe 2');
      await volk(3, standort: 'Zuhause', platz: 'Reihe 1', status: 'abgegeben');
      await volk(4,
          standort: 'Zuhause', platz: 'Reihe 2', status: 'eingegangen');
      await volk(5, standort: 'Anderswo', platz: 'Reihe 1');

      final plaetze = await d.spots('Zuhause');

      expect([for (final p in plaetze) p.name], ['Reihe 1', 'Reihe 2']);
      expect([for (final p in plaetze) p.hives.length], [1, 1]);
      expect(plaetze.first.hives.single.number, 1);
      expect(plaetze.last.hives.single.number, 2);
    });

    test('die Reihenfolge ist dieselbe wie in der Völkerliste', () async {
      // Eine Regel an einer Stelle: Standseite, Völkerliste und der
      // Durchgang am Stand fragen alle [HiveOrder]. Läuft die hier
      // auseinander, geht man am Stand in der falschen Richtung durch.
      final d = await dienst();
      await d.create(name: 'Zuhause');
      await volk(2, standort: 'Zuhause', platz: 'Reihe 1');
      await volk(1, standort: 'Zuhause', platz: 'Reihe 1');
      await volk(1, standort: 'Zuhause', platz: 'Reihe 2');
      await volk(5, standort: 'Zuhause');

      final durchgang = [
        for (final platz in await d.spots('Zuhause')) ...platz.hives,
      ];
      final erwartet = HiveOrder.byApiary(
        (await datenbank.getAllHives())
            .where((h) => h.isActive && h.location == 'Zuhause'),
      );

      expect([for (final h in durchgang) h.id],
          [for (final h in erwartet) h.id]);
      // Und nicht nach Nummer quer über die Reihen: erst Reihe 1 (1, 2),
      // dann Reihe 2, zuletzt der Platz ohne Namen.
      expect([for (final h in durchgang) h.number], [1, 2, 1, 5]);
    });

    test('der Platz ohne Namen steht am Ende, nicht vorn', () async {
      final d = await dienst();
      await d.create(name: 'Zuhause');
      await volk(1, standort: 'Zuhause');
      await volk(1, standort: 'Zuhause', platz: 'Reihe 1');

      final plaetze = await d.spots('Zuhause');
      expect([for (final p in plaetze) p.name], ['Reihe 1', '']);
    });
  });

  group('ApiarySpot', () {
    HiveModel hiveMitNummer(int? nummer) => HiveModel(
          id: 'v${nummer ?? 'x'}',
          number: nummer,
          qrId: 'QR-$nummer',
          createdAt: DateTime(2026, 12, 4),
        );

    ApiarySpot platz(List<int?> nummern) =>
        ApiarySpot('Reihe 1', [for (final n in nummern) hiveMitNummer(n)]);

    test('gaps: Lücken zwischen den Nummern', () {
      expect(platz([1, 2, 4]).gaps, [3]);
    });

    test('gaps: lückenlos gibt nichts', () {
      expect(platz([1, 2, 3]).gaps, isEmpty);
    });

    test('gaps: eine einzige Nummer hat keine Lücke', () {
      expect(platz([1]).gaps, isEmpty);
    });

    test('gaps: gezählt wird ab 1, nicht ab der kleinsten vergebenen', () {
      // Die Plätze sind von links nach rechts durchnummeriert. Stehen die
      // Völker 5 und 6 da, sind 1 bis 4 wirklich frei.
      expect(platz([5, 6]).gaps, [1, 2, 3, 4]);
      expect(platz([3]).gaps, [1, 2]);
    });

    test('gaps: hinter der höchsten Nummer kommt nichts dazu', () {
      // Ob nach Volk 6 noch ein Platz kommt, steht nirgends. Eine erfundene
      // 7 wäre ein falsches Versprechen.
      expect(platz([1, 2, 3, 4, 5, 6]).gaps, isEmpty);
    });

    test('gaps: ohne jede Nummer wird nichts behauptet', () {
      expect(platz([]).gaps, isEmpty);
      expect(platz([null]).gaps, isEmpty);
    });

    test('duplicates: zwei Völker auf derselben Nummer', () {
      expect(platz([3, 3]).duplicates, [3]);
    });
  });
}
