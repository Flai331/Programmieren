import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/bloom_service.dart';
import 'package:beebrain/services/database_service.dart';

/// Der Blühkalender – gegen die echte Datenbank.
///
/// Gespeichert werden nur Zeiträume und Beobachtungen. Was im Kalender steht,
/// rechnet `BloomWindow` aus. Hier geprüft:
///
/// * Je Pflanze und Stand **ein** Zeitraum, und der Eintrag ohne Stand gilt
///   für alle Stände, solange für den Stand selbst nichts dasteht.
/// * Leere Eingaben werden zu `null`, und ohne Pflanze oder Stand wird
///   geworfen, statt etwas zu erfinden.
/// * Löschen nimmt bei einer Pflanze Zeitraum **und** Beobachtungen mit,
///   und nur bei dieser Pflanze.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  /// Die offene Testdatenbank — für die Fälle, in denen die Spalte selbst
  /// geprüft werden muss und nicht das, was `fromMap` daraus macht.
  Database? roheDb;

  /// Eine frische Datenbank im Speicher, die der Dienst benutzt.
  Future<void> frischeDb() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 36));
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    roheDb = db;
    addTearDown(() async {
      datenbank.databaseForTests = null;
      roheDb = null;
      await db.close();
    });
  }

  /// Der Dienst auf der Testdatenbank.
  BloomService dienst() => BloomService(db: datenbank);

  /// Ein Blick auf den Kalender an einem festen Tag.
  Future<BloomOverview> uebersicht({DateTime? stichtag}) =>
      dienst().loadOverview(reference: stichtag ?? DateTime(2026, 5, 5));

  group('saveSpan', () {
    test('legt einen Zeitraum an, der über getBloomSpans zurückkommt',
        () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(1));
      expect(spans.first.plant, 'Raps');
      expect(spans.first.location, 'Hausstand');
      expect(spans.first.from, const YearDay(month: 4, day: 28));
      expect(spans.first.to, const YearDay(month: 5, day: 20));
    });

    test(
        'zweimal für dieselbe Pflanze und denselben Stand ändert den '
        'vorhandenen Zeitraum, statt einen zweiten anzulegen', () async {
      await frischeDb();

      final erster = await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      final zweiter = await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 20),
        to: const YearDay(month: 5, day: 12),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(1));
      expect(zweiter.id, erster.id);
      expect(spans.first.from, const YearDay(month: 4, day: 20));
      expect(spans.first.to, const YearDay(month: 5, day: 12));
    });

    test('dieselbe Pflanze an zwei verschiedenen Ständen sind zwei Zeiträume',
        () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Oberrhein',
        from: const YearDay(month: 4, day: 10),
        to: const YearDay(month: 5, day: 1),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(2));
      expect(spans.map((z) => z.location).toSet(), {'Hausstand', 'Oberrhein'});
    });

    test('ein leerer oder nur aus Leerzeichen bestehender Stand wird zu null',
        () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Linde',
        location: '   ',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(1));
      expect(spans.first.location, isNull);

      // Und zwar in der Spalte selbst: Leerer Text und null sehen beim
      // Lesen gleich aus, in der Abfrage nach dem Eintrag ohne Stand aber
      // nicht.
      final roh = await roheDb!.query('bloom_spans');
      expect(roh.first['location'], isNull);
    });

    test('eine leere Notiz wird zu null, nicht zu leerem Text', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Linde',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
        note: '',
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans.first.note, isNull);
    });

    test('wird eine Notiz beim Ändern geleert, steht hinterher null in der '
        'Spalte', () async {
      await frischeDb();

      final erster = await dienst().saveSpan(
        plant: 'Linde',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
        note: 'am Weg',
      );

      await dienst().saveSpan(
        id: erster.id,
        plant: 'Linde',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
        note: '',
      );

      // In der Spalte nachgesehen und nicht über `fromMap`: Das macht aus
      // leerem Text beim Lesen wieder null und würde den Fehler verdecken.
      final roh = await roheDb!.query('bloom_spans');
      expect(roh, hasLength(1));
      expect(roh.first['note'], isNull);
    });

    test('ohne Pflanze (leerer Name) wirft es ArgumentError', () async {
      await frischeDb();

      await expectLater(
        dienst().saveSpan(
          plant: '   ',
          location: 'Hausstand',
          from: const YearDay(month: 4, day: 28),
          to: const YearDay(month: 5, day: 20),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await datenbank.getBloomSpans(), isEmpty);
    });

    test('mit id wird genau dieser Zeitraum geändert, auch wenn sich der Stand '
        'dabei ändert', () async {
      await frischeDb();

      final vorhanden = await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      await dienst().saveSpan(
        id: vorhanden.id,
        plant: 'Raps',
        location: 'Garten',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(1));
      expect(spans.first.id, vorhanden.id);
      expect(spans.first.location, 'Garten');
    });

    test('mit id und geändertem Pflanzennamen wandert die Zeile mit, statt '
        'eine Leiche zurückzulassen', () async {
      await frischeDb();

      final vorhanden = await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      await dienst().saveSpan(
        id: vorhanden.id,
        plant: 'Rübsen',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(1));
      expect(spans.first.id, vorhanden.id);
      expect(spans.first.plant, 'Rübsen');
    });

    test('wandert eine Zeile mit id auf ein Paar, das schon besetzt ist, '
        'bleibt einer übrig', () async {
      await frischeDb();

      // Je Pflanze und Stand einer: Zwei wären zwei Wahrheiten, und welche
      // im Kalender steht, wäre Zufall.
      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      final zweiter = await dienst().saveSpan(
        plant: 'Raps',
        location: 'Garten',
        from: const YearDay(month: 4, day: 10),
        to: const YearDay(month: 5, day: 1),
      );

      await dienst().saveSpan(
        id: zweiter.id,
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 10),
        to: const YearDay(month: 5, day: 1),
      );

      final spans = await datenbank.getBloomSpans();
      expect(spans, hasLength(1));
      expect(spans.first.id, zweiter.id,
          reason: 'der geänderte ist der, den er in der Hand hatte');
      expect(spans.first.from, const YearDay(month: 4, day: 10));
    });
  });

  group('saveSighting', () {
    test('legt eine Beobachtung an, die über getBloomSightings zurückkommt',
        () async {
      await frischeDb();

      await dienst().saveSighting(
        plant: 'Raps',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 4, 30),
      );

      final beobachtungen = await datenbank.getBloomSightings();
      expect(beobachtungen, hasLength(1));
      expect(beobachtungen.first.plant, 'Raps');
      expect(beobachtungen.first.location, 'Hausstand');
    });

    test('die Uhrzeit wird abgeschnitten: seenOn hat Stunde, Minute und '
        'Sekunde 0', () async {
      await frischeDb();

      await dienst().saveSighting(
        plant: 'Raps',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 4, 30, 14, 22, 11),
      );

      final beobachtung = (await datenbank.getBloomSightings()).first;
      expect(beobachtung.seenOn.hour, 0);
      expect(beobachtung.seenOn.minute, 0);
      expect(beobachtung.seenOn.second, 0);
      expect(beobachtung.seenOn, DateTime(2026, 4, 30));
    });

    test('ohne Stand (leer) wirft es ArgumentError', () async {
      await frischeDb();

      await expectLater(
        dienst().saveSighting(
          plant: 'Raps',
          location: '  ',
          kind: BloomSighting.begins,
          seenOn: DateTime(2026, 4, 30),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await datenbank.getBloomSightings(), isEmpty);
    });

    test('eine unbekannte Art wird zu BloomSighting.begins', () async {
      await frischeDb();

      await dienst().saveSighting(
        plant: 'Raps',
        location: 'Hausstand',
        kind: 'quatsch',
        seenOn: DateTime(2026, 4, 30),
      );

      final beobachtung = (await datenbank.getBloomSightings()).first;
      expect(beobachtung.kind, BloomSighting.begins);
    });
  });

  group('Löschen', () {
    test('deletePlant nimmt Zeitraum und Beobachtungen derselben Pflanze mit',
        () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      await dienst().saveSighting(
        plant: 'Raps',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 4, 30),
      );

      await dienst().deletePlant('Raps');

      expect(await datenbank.getBloomSpans(), isEmpty);
      expect(await datenbank.getBloomSightings(), isEmpty);
    });

    test('deletePlant lässt eine andere Pflanze stehen', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      await dienst().saveSpan(
        plant: 'Linde',
        location: 'Hausstand',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
      );
      await dienst().saveSighting(
        plant: 'Linde',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 6, 2),
      );

      await dienst().deletePlant('Raps');

      final spans = await datenbank.getBloomSpans();
      final beobachtungen = await datenbank.getBloomSightings();
      expect(spans.map((z) => z.plant), ['Linde']);
      expect(beobachtungen.map((b) => b.plant), ['Linde']);
    });

    test('deleteSighting löscht nur die eine Beobachtung', () async {
      await frischeDb();

      final erste = await dienst().saveSighting(
        plant: 'Raps',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 4, 30),
      );
      await dienst().saveSighting(
        plant: 'Raps',
        location: 'Hausstand',
        kind: BloomSighting.ends,
        seenOn: DateTime(2026, 5, 18),
      );

      await dienst().deleteSighting(erste.id);

      final beobachtungen = await datenbank.getBloomSightings();
      expect(beobachtungen, hasLength(1));
      expect(beobachtungen.first.id, isNot(erste.id));
    });
  });

  group('loadOverview', () {
    test('die Stände kommen alphabetisch und ohne Doppelte zurück', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Wiese',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );
      await dienst().saveSpan(
        plant: 'Linde',
        location: 'Hausstand',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
      );
      await dienst().saveSpan(
        plant: 'Klee',
        location: 'garten',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 7, day: 1),
      );
      // Ein zweiter Eintrag für denselben Stand darf den Stand nicht doppeln.
      await dienst().saveSighting(
        plant: 'Linde',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 6, 2),
      );

      final overview = await uebersicht();

      expect(overview.locations, ['garten', 'Hausstand', 'Wiese']);
    });

    test('ein Zeitraum ohne Stand bringt keinen Stand in die Liste', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Linde',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
      );

      final overview = await uebersicht();

      expect(overview.locations, isEmpty);
    });

    test('loadOverview(reference:) rechnet auf das übergebene Datum', () async {
      await frischeDb();

      final overview = await uebersicht(stichtag: DateTime(2026, 5, 5));

      expect(overview.today, const YearDay(month: 5, day: 5));
    });

    test('windows enthält die Pflanze, zu der nur eine Beobachtung existiert',
        () async {
      await frischeDb();

      await dienst().saveSighting(
        plant: 'Schlehe',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 4, 2),
      );

      final overview = await uebersicht();

      final plants = overview.windows.map((f) => f.plant);
      expect(plants, contains('Schlehe'));
    });
  });

  group('bloomingAt', () {
    test('eine Pflanze, deren Zeitraum das Datum enthält, kommt für ihren '
        'Stand zurück', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );

      final bluehend = await dienst().bloomingAt('Hausstand',
          reference: DateTime(2026, 5, 5));

      expect(bluehend.map((f) => f.plant), ['Raps']);
      expect(bluehend.first.location, 'Hausstand');
    });

    test('dieselbe Pflanze kommt nicht zurück, wenn das Datum außerhalb liegt',
        () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );

      final bluehend = await dienst().bloomingAt('Hausstand',
          reference: DateTime(2026, 6, 1));

      expect(bluehend.map((f) => f.plant), isNot(contains('Raps')));
    });

    test('ein Zeitraum ohne Stand gilt an einem Stand mit Beobachtung',
        () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Linde',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
      );
      await dienst().saveSighting(
        plant: 'Linde',
        location: 'Hausstand',
        kind: BloomSighting.begins,
        seenOn: DateTime(2026, 6, 2),
      );

      final bluehend = await dienst().bloomingAt('Hausstand',
          reference: DateTime(2026, 6, 5));

      expect(bluehend.map((f) => f.plant), ['Linde']);
    });

    test('gibt es für den Stand einen EIGENEN Zeitraum, gilt dieser und nicht '
        'der allgemeine', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        from: const YearDay(month: 4, day: 1),
        to: const YearDay(month: 6, day: 30),
      );
      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 5, day: 1),
        to: const YearDay(month: 5, day: 10),
      );

      // Im allgemeinen Zeitraum, aber nicht im eigenen des Standes.
      final spaet = await dienst().bloomingAt('Hausstand',
          reference: DateTime(2026, 5, 20));
      expect(spaet.map((f) => f.plant), isNot(contains('Raps')));

      // Im eigenen Zeitraum des Standes.
      final eigen = await dienst().bloomingAt('Hausstand',
          reference: DateTime(2026, 5, 5));
      expect(eigen.map((f) => f.plant), ['Raps']);
    });
  });

  group('BloomOverview.forLocation', () {
    test('liefert die Zeilen des Standes und die allgemeinen Pflanzen, zu '
        'denen es für den Stand keine eigene Zeile gibt', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Linde',
        from: const YearDay(month: 6, day: 1),
        to: const YearDay(month: 6, day: 20),
      );
      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 4, day: 28),
        to: const YearDay(month: 5, day: 20),
      );

      final overview = await uebersicht();
      final zeilen = overview.forLocation('Hausstand');

      expect(zeilen.map((f) => f.plant).toSet(), {'Raps', 'Linde'});
    });

    test('liefert eine allgemeine Pflanze NICHT doppelt, wenn es für den Stand '
        'eine eigene gibt', () async {
      await frischeDb();

      await dienst().saveSpan(
        plant: 'Raps',
        from: const YearDay(month: 4, day: 1),
        to: const YearDay(month: 6, day: 30),
      );
      await dienst().saveSpan(
        plant: 'Raps',
        location: 'Hausstand',
        from: const YearDay(month: 5, day: 1),
        to: const YearDay(month: 5, day: 10),
      );

      final overview = await uebersicht();
      final rapsZeilen = overview
          .forLocation('Hausstand')
          .where((f) => f.plant == 'Raps')
          .toList();

      expect(rapsZeilen, hasLength(1));
      expect(rapsZeilen.first.location, 'Hausstand');
    });
  });
}
