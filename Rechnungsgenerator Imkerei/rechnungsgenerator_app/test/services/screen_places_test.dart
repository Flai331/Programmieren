import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';

/// Wo die Bildschirme stehen: Leiste, Gruppen, Umbenennen, Löschen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final dienst = PersonalizationService();

  Future<Database> frischeDb() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 7),
    );
    await DatabaseService.createPersonalizationTables(db);
    dienst.databaseOverride = db;
    addTearDown(() async {
      dienst.databaseOverride = null;
      dienst.resetForTests();
      await db.close();
    });
    return db;
  }

  CatalogEntry bildschirm(String key, String gruppe, int reihe,
          {String? name}) =>
      CatalogEntry(
        catalog: Catalogs.screen,
        key: key,
        label: name ?? ScreenRegistry.of(key)?.label ?? key,
        sortOrder: reihe,
        grouping: gruppe,
        builtIn: true,
      );

  CatalogEntry gruppe(String key, int reihe, {String? name}) => CatalogEntry(
        catalog: Catalogs.screenGroup,
        key: key,
        label: name ?? ScreenGroups.defaultLabels[key] ?? key,
        sortOrder: reihe,
        builtIn: true,
      );

  /// Eine vollständige Anordnung: was in [plaetze] steht, steht dort – alles
  /// andere unter „Nicht anzeigen". Vollständig muss sie sein, weil ein
  /// Bildschirm, der im Verzeichnis fehlt, auf seinen Werksplatz zurückfällt.
  void anordnen(List<(String, String)> plaetze) {
    final genannt = {for (final p in plaetze) p.$1};
    final zaehler = <String, int>{};
    ScreenPlaces.apply(
      [
        for (var i = 0; i < ScreenGroups.defaults.length; i++)
          gruppe(ScreenGroups.defaults[i], i),
      ],
      [
        for (final platz in plaetze)
          bildschirm(platz.$1, platz.$2,
              zaehler[platz.$2] = (zaehler[platz.$2] ?? -1) + 1),
        for (final e in ScreenRegistry.all)
          if (!genannt.contains(e.key))
            bildschirm(e.key, ScreenGroups.hidden,
                zaehler[ScreenGroups.hidden] =
                    (zaehler[ScreenGroups.hidden] ?? -1) + 1),
      ],
    );
  }

  group('ohne gespeicherte Anordnung', () {
    tearDown(ScreenPlaces.useDefaults);

    test('gilt die Werkseinstellung', () {
      ScreenPlaces.useDefaults();
      expect(ScreenPlaces.groups, ScreenGroups.defaults);
      // Sechs seit Build 133, in dieser Reihenfolge. Artikel, Vorlagen,
      // Briefe und Statistiken stehen seither in ihren Gruppen unter
      // „Mehr“; Honiglager ist aus „Honig und Lager“ hereingekommen. Neun
      // Namen nebeneinander waren nicht mehr zu lesen.
      expect(ScreenPlaces.bar, [
        'start',
        'voelker',
        'honiglager',
        'rechnungen',
        'kunden',
        'mehr',
      ]);
    });

    test('die vier aus der Leiste stehen in ihren Gruppen', () {
      ScreenPlaces.useDefaults();
      // Wohin die vier gewandert sind, steht sonst nirgends geprüft:
      // „an seinem Werksplatz“ darunter liest seine Erwartung aus
      // derselben Zeile, die es prüft, und fängt eine falsche Einordnung
      // darum nie.
      expect(ScreenPlaces.groupOf('artikel'), ScreenGroups.honeyStock,
          reason: 'Was du verkaufst, steht bei Gläsern und Material');
      expect(ScreenPlaces.groupOf('statistik'), ScreenGroups.honeyStock,
          reason: 'Jahreszahlen, wie die Erntebilanz gleich darüber');
      expect(ScreenPlaces.groupOf('vorlagen'), ScreenGroups.paper,
          reason: 'Wie Rechnung und Brief aussehen, gehört aufs Papier');
      expect(ScreenPlaces.groupOf('briefe'), ScreenGroups.paper);
      expect(ScreenPlaces.groupOf('honiglager'), ScreenGroups.bar,
          reason: 'Dafür ist das Honiglager in die Leiste gekommen');
    });

    test('steht jeder Bildschirm an seinem Werksplatz', () {
      ScreenPlaces.useDefaults();
      for (final eintrag in ScreenRegistry.all) {
        expect(ScreenPlaces.groupOf(eintrag.key), eintrag.group);
        expect(ScreenPlaces.labelOf(eintrag.key), eintrag.label);
      }
    });

    test('ein unbekannter Schlüssel verschwindet nicht spurlos', () {
      ScreenPlaces.useDefaults();
      // Nach einem Rückschritt auf eine ältere Fassung steht in der
      // Datenbank ein Bildschirm, den diese App nicht bauen kann.
      expect(ScreenPlaces.groupOf('aus_der_zukunft'), ScreenGroups.hidden);
      expect(ScreenPlaces.labelOf('aus_der_zukunft'), 'aus_der_zukunft');
      for (final g in ScreenPlaces.groups) {
        expect(ScreenPlaces.inGroup(g), isNot(contains('aus_der_zukunft')));
      }
    });
  });

  group('die Leiste unten', () {
    tearDown(ScreenPlaces.useDefaults);

    test('trägt höchstens neun', () {
      ScreenPlaces.apply(
        [gruppe(ScreenGroups.bar, 0), gruppe(ScreenGroups.hidden, 1)],
        [
          for (var i = 0; i < ScreenRegistry.all.length; i++)
            bildschirm(ScreenRegistry.all[i].key, ScreenGroups.bar, i),
        ],
      );

      final leiste = ScreenPlaces.bar;
      expect(leiste, hasLength(ScreenRegistry.maxInBar));
      expect(leiste.toSet(), hasLength(ScreenRegistry.maxInBar));
    });

    test('hat Start vorn und Mehr hinten, auch wenn anders gespeichert', () {
      anordnen([
        (ScreenRegistry.more, ScreenGroups.bar),
        ('kunden', ScreenGroups.bar),
        (ScreenRegistry.start, ScreenGroups.bar),
      ]);

      expect(ScreenPlaces.bar, [
        ScreenRegistry.start,
        'kunden',
        ScreenRegistry.more,
      ]);
    });

    test('hat Start und Mehr auch dann, wenn sie woanders stehen', () {
      // Die Oberfläche lässt das nicht zu; käme es trotzdem so aus der
      // Datenbank, bliebe sonst eine Leiste übrig, aus der man nicht
      // mehr herausfindet.
      anordnen([('kunden', ScreenGroups.bar)]);

      expect(ScreenPlaces.groupOf(ScreenRegistry.start), ScreenGroups.hidden);
      expect(ScreenPlaces.bar.first, ScreenRegistry.start);
      expect(ScreenPlaces.bar.last, ScreenRegistry.more);
    });

    test('nimmt nur, was wirklich in der Leiste steht', () {
      anordnen([
        (ScreenRegistry.start, ScreenGroups.bar),
        ('honiglager', ScreenGroups.bar),
        (ScreenRegistry.more, ScreenGroups.bar),
        ('kunden', ScreenGroups.tools),
      ]);

      expect(ScreenPlaces.bar, [
        ScreenRegistry.start,
        'honiglager',
        ScreenRegistry.more,
      ]);
    });
  });

  group('was im Verzeichnis fehlt', () {
    tearDown(ScreenPlaces.useDefaults);

    test('hängt an seinem Werksplatz hinten an', () {
      // Ein Bildschirm aus einem neuen Update: die Datenbank kennt ihn
      // noch nicht. Er muss trotzdem auffindbar sein.
      ScreenPlaces.apply(
        [gruppe(ScreenGroups.bees, 0)],
        [
          bildschirm('bluehkalender', ScreenGroups.bees, 0),
          bildschirm('orte', ScreenGroups.bees, 1),
        ],
      );

      final bienen = ScreenPlaces.inGroup(ScreenGroups.bees);
      expect(bienen.take(2), ['bluehkalender', 'orte']);
      expect(bienen, contains('staende'));
      expect(bienen, contains('wanderbuch'));
      // Hinten, und untereinander in der Reihenfolge der Werkseinstellung.
      expect(bienen.indexOf('staende'), lessThan(bienen.indexOf('wanderbuch')));
    });
  });

  group('speichern', () {
    test('schreibt Gruppe und Reihenfolge in einem Zug', () async {
      await frischeDb();
      await dienst.load();

      await dienst.saveScreenPlaces([
        (key: ScreenRegistry.start, group: ScreenGroups.bar),
        (key: 'honiglager', group: ScreenGroups.bar),
        (key: ScreenRegistry.more, group: ScreenGroups.bar),
        (key: 'kunden', group: ScreenGroups.tools),
        (key: 'voelker', group: ScreenGroups.tools),
      ]);

      expect(ScreenPlaces.groupOf('honiglager'), ScreenGroups.bar);
      expect(ScreenPlaces.groupOf('kunden'), ScreenGroups.tools);
      expect(ScreenPlaces.bar.first, ScreenRegistry.start);
      expect(ScreenPlaces.bar.last, ScreenRegistry.more);
      expect(ScreenPlaces.bar, contains('honiglager'));
      expect(ScreenPlaces.bar, isNot(contains('kunden')));
      expect(ScreenPlaces.inGroup(ScreenGroups.bar)[1], 'honiglager');
      final werkzeug = ScreenPlaces.inGroup(ScreenGroups.tools);
      expect(werkzeug, containsAll(['kunden', 'voelker']));
      expect(werkzeug.indexOf('kunden'), lessThan(werkzeug.indexOf('voelker')));
    });

    test('zählt die Reihenfolge je Gruppe von vorn', () async {
      final db = await frischeDb();
      await dienst.load();

      await dienst.saveScreenPlaces([
        (key: 'kunden', group: ScreenGroups.tools),
        (key: 'artikel', group: ScreenGroups.paper),
        (key: 'voelker', group: ScreenGroups.tools),
      ]);

      Future<int> reihe(String key) async => (await db.query('catalog_entries',
          columns: ['sort_order'],
          where: 'catalog = ? AND entry_key = ?',
          whereArgs: [Catalogs.screen, key]))[0]['sort_order'] as int;

      expect(await reihe('kunden'), 0);
      expect(await reihe('artikel'), 0);
      expect(await reihe('voelker'), 1);
    });

    test('lässt Bildschirme in Ruhe, die nicht mitkommen', () async {
      await frischeDb();
      await dienst.load();

      await dienst
          .saveScreenPlaces([(key: 'kunden', group: ScreenGroups.tools)]);

      expect(ScreenPlaces.groupOf('artikel'), ScreenGroups.honeyStock);
      expect(ScreenPlaces.groupOf('honiglager'), ScreenGroups.bar,
          reason: 'auch einer aus der Leiste bleibt, wo er war');
    });
  });

  group('Gruppen', () {
    test('werden mit der App gesät', () async {
      await frischeDb();
      await dienst.load();

      expect(dienst.entries(Catalogs.screenGroup).map((e) => e.key),
          ScreenGroups.defaults);
      expect(dienst.entries(Catalogs.screen), hasLength(ScreenRegistry.all.length));
    });

    test('lassen sich umbenennen – Gruppe wie Bildschirm', () async {
      await frischeDb();
      await dienst.load();

      await dienst.save(dienst
          .entry(Catalogs.screenGroup, ScreenGroups.honeyStock)!
          .copyWith(label: 'Keller'));
      await dienst.save(dienst
          .entry(Catalogs.screen, 'honiglager')!
          .copyWith(label: 'Eimer'));

      expect(ScreenPlaces.labelOfGroup(ScreenGroups.honeyStock), 'Keller');
      expect(ScreenPlaces.labelOf('honiglager'), 'Eimer');
    });

    test('eine eigene Gruppe kommt dazu', () async {
      await frischeDb();
      await dienst.load();

      final neu = await dienst.add(Catalogs.screenGroup, label: 'Mein Kram');

      expect(ScreenPlaces.groups, contains(neu.key));
      expect(ScreenPlaces.labelOfGroup(neu.key), 'Mein Kram');
      expect(ScreenPlaces.inGroup(neu.key), isEmpty);
    });

    test('eine Gruppe mit Bildschirmen darin lässt sich nicht löschen',
        () async {
      await frischeDb();
      await dienst.load();
      final neu = await dienst.add(Catalogs.screenGroup, label: 'Mein Kram');

      await dienst.saveScreenPlaces([(key: 'schild', group: neu.key)]);

      expect(await dienst.remove(Catalogs.screenGroup, neu.key), isFalse);
      expect(ScreenPlaces.groups, contains(neu.key));
      expect(ScreenPlaces.inGroup(neu.key), ['schild']);
    });

    test('leer ist sie löschbar, der Bildschirm bleibt', () async {
      await frischeDb();
      await dienst.load();
      final neu = await dienst.add(Catalogs.screenGroup, label: 'Mein Kram');
      await dienst.saveScreenPlaces([(key: 'schild', group: neu.key)]);

      await dienst
          .saveScreenPlaces([(key: 'schild', group: ScreenGroups.tools)]);

      expect(await dienst.remove(Catalogs.screenGroup, neu.key), isTrue);
      expect(ScreenPlaces.groups, isNot(contains(neu.key)));
      expect(ScreenPlaces.inGroup(ScreenGroups.tools), contains('schild'));
    });

    test('eine Werksgruppe lässt sich auch leer nicht löschen', () async {
      await frischeDb();
      await dienst.load();

      expect(await dienst.remove(Catalogs.screenGroup, ScreenGroups.hidden),
          isFalse);
      expect(ScreenPlaces.groups, contains(ScreenGroups.hidden));
    });
  });
}
