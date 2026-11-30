import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/stock_service.dart';

HoneyBucketModel _eimer({
  String id = 'b1',
  String code = 'SO-042-26',
  String? origin,
  String? originName,
  String? beekeeper,
  DateTime? harvestDate,
  String? note,
}) =>
    HoneyBucketModel(
      id: id,
      code: code,
      number: 42,
      variety: HoneyVarieties.summer,
      origin: origin,
      originName: originName,
      beekeeper: beekeeper,
      harvestDate: harvestDate ?? DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      waterContent: 17.2,
      state: HoneyStates.readyToBottle,
      note: note,
      createdAt: DateTime(2026, 7, 14, 18),
    );

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Die Herkunft eines Eimers', () {
    test('leer heißt geschleudert – ohne dass es in den Daten steht', () {
      final alt = _eimer(origin: null);

      expect(alt.origin, isNull, reason: 'in der Zeile steht nichts');
      expect(alt.originKey, HoneyOrigins.extracted);
      expect(alt.originLabel, 'Geschleudert');
    });

    test('auch eine Herkunft aus Leerzeichen heißt geschleudert', () {
      expect(_eimer(origin: '   ').originKey, HoneyOrigins.extracted);
    });

    test('das Datum heißt je Herkunft anders', () {
      expect(_eimer(origin: null).dateLabel, 'Schleuderdatum');
      expect(_eimer(origin: HoneyOrigins.extracted).dateLabel,
          'Schleuderdatum');
      expect(_eimer(origin: HoneyOrigins.bought).dateLabel, 'Kaufdatum');
      expect(_eimer(origin: HoneyOrigins.other).dateLabel, 'Datum');
    });

    test('eine eigene Herkunft bekommt das neutrale „Datum"', () {
      // Eigene Einträge lassen sich im Verzeichnis anlegen – für die ist
      // weder „Schleuderdatum" noch „Kaufdatum" richtig.
      expect(_eimer(origin: 'getauscht').dateLabel, 'Datum');
    });

    test('bei Sonstiges steht der freie Name da, nicht „Sonstiges"', () {
      final reste = _eimer(
          origin: HoneyOrigins.other, originName: 'Reste vom Abfüllen');

      expect(reste.originLabel, 'Reste vom Abfüllen');
      expect(reste.originLabel, isNot('Sonstiges'));
    });

    test('Sonstiges ohne Namen bleibt „Sonstiges"', () {
      expect(_eimer(origin: HoneyOrigins.other).originLabel, 'Sonstiges');
      expect(_eimer(origin: HoneyOrigins.other, originName: '  ').originLabel,
          'Sonstiges');
    });

    test('der freie Name gilt nur bei Sonstiges', () {
      // Bliebe er auch beim Zukauf stehen, stünde „Methonig" am gekauften
      // Eimer – darum entscheidet die Herkunft, nicht das gefüllte Feld.
      final gekauft =
          _eimer(origin: HoneyOrigins.bought, originName: 'Methonig');

      expect(gekauft.originLabel, 'Gekauft');
    });

    test('die Kopfzeile nennt den Imker, wenn einer dasteht', () {
      expect(
          _eimer(origin: HoneyOrigins.bought, beekeeper: 'Imkerei Degen')
              .originPhrase,
          'Gekauft von Imkerei Degen');
    });

    test('ohne Imker bleibt es bei der Herkunft allein', () {
      // „Gekauft von" ohne Namen wäre ein angefangener Satz.
      expect(_eimer(origin: HoneyOrigins.bought).originPhrase, 'Gekauft');
      expect(_eimer(origin: HoneyOrigins.bought, beekeeper: '  ').originPhrase,
          'Gekauft');
    });

    test('die drei Werkseinträge stehen im Verzeichnis', () {
      expect(HoneyOrigins.defaultAll, [
        HoneyOrigins.extracted,
        HoneyOrigins.bought,
        HoneyOrigins.other,
      ]);
      for (final schluessel in HoneyOrigins.defaultAll) {
        expect(HoneyOrigins.defaultLabels[schluessel], isNotNull);
        expect(HoneyOrigins.defaultDateLabels[schluessel], isNotNull);
      }
    });
  });

  group('Die Herkunft kommt durch toMap und fromMap zurück', () {
    test('Hin- und Rückweg', () {
      final eimer = _eimer(
        origin: HoneyOrigins.bought,
        originName: 'wird nicht gezeigt',
        beekeeper: 'Imkerei Degen',
      );

      final karte = eimer.toMap();
      expect(karte['origin'], HoneyOrigins.bought);
      expect(karte['origin_name'], 'wird nicht gezeigt');
      expect(karte['beekeeper'], 'Imkerei Degen');

      final zurueck = HoneyBucketModel.fromMap(karte);
      expect(zurueck.origin, HoneyOrigins.bought);
      expect(zurueck.originName, 'wird nicht gezeigt');
      expect(zurueck.beekeeper, 'Imkerei Degen');
    });

    test('ein leeres Feld bleibt leer und wird nicht gefüllt', () {
      // `fromMap` normalisiert absichtlich nicht: so bleibt in den Daten
      // sichtbar, dass nichts eingetragen war.
      final zurueck = HoneyBucketModel.fromMap(_eimer().toMap());
      expect(zurueck.origin, isNull);
      expect(zurueck.beekeeper, isNull);
    });
  });

  group('Imker-Vorschläge', () {
    List<HoneyBucketModel> lager() => [
          _eimer(id: '1', beekeeper: 'Imkerei Degen'),
          _eimer(id: '2', beekeeper: 'imkerei degen'),
          _eimer(id: '3', beekeeper: 'Hof Lindemann'),
          _eimer(id: '4', beekeeper: '  '),
          _eimer(id: '5'),
          _eimer(id: '6', beekeeper: 'Hof Lindemann'),
          _eimer(id: '7', beekeeper: 'Apfelhof Krause'),
        ];

    test('der häufigste zuerst, Schreibweise wie zuerst getippt', () {
      final namen = HoneyService.beekeepers(lager());

      expect(namen, ['Hof Lindemann', 'Imkerei Degen', 'Apfelhof Krause']);
    });

    test('Groß- und Kleinschreibung macht keinen zweiten Eintrag', () {
      expect(HoneyService.beekeepers(lager()), isNot(contains('imkerei degen')));
    });

    test('die eigene Imkerei steht oben, auch ohne eigenen Eimer', () {
      final namen =
          HoneyService.beekeepers(lager(), own: 'Imkerei Otte');

      expect(namen.first, 'Imkerei Otte');
      expect(namen, hasLength(4));
    });

    test('die eigene Imkerei steht nicht zweimal da', () {
      final namen =
          HoneyService.beekeepers(lager(), own: 'imkerei Degen');

      expect(namen.first, 'imkerei Degen');
      expect(namen.where((n) => n.toLowerCase() == 'imkerei degen'),
          hasLength(1));
    });

    test('die Eingabe filtert, Groß- und Kleinschreibung gleich', () {
      expect(HoneyService.beekeeperSuggestions(lager(), 'hof'),
          ['Hof Lindemann', 'Apfelhof Krause']);
      expect(HoneyService.beekeeperSuggestions(lager(), 'DEGEN'),
          ['Imkerei Degen']);
    });

    test('leere Eingabe zeigt alle', () {
      expect(HoneyService.beekeeperSuggestions(lager(), '  '),
          HoneyService.beekeepers(lager()));
    });

    test('ohne Eimer gibt es nichts zu schlagen', () {
      expect(HoneyService.beekeepers(const []), isEmpty);
    });
  });

  group('Stammdaten ändern', () {
    final datenbank = DatabaseService();

    Future<HoneyService> dienst(HoneyBucketModel start) async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 12));
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;
      PersonalizationService().databaseOverride = db;
      addTearDown(() async {
        datenbank.databaseForTests = null;
        PersonalizationService().resetForTests();
        await db.close();
      });
      await datenbank.insertHoneyBucket(start);
      return HoneyService(datenbank, StockService(datenbank));
    }

    Future<HoneyBucketModel> ausDerDb(String id) async =>
        (await datenbank.getHoneyBucket(id))!;

    test('Herkunft, Imker und Datum landen in der Datenbank', () async {
      final service = await dienst(_eimer());

      await service.updateBasics(
        _eimer(),
        origin: HoneyOrigins.bought,
        beekeeper: 'Imkerei Degen',
        harvestDate: DateTime(2026, 12, 3),
      );

      final neu = await ausDerDb('b1');
      expect(neu.originKey, HoneyOrigins.bought);
      expect(neu.beekeeper, 'Imkerei Degen');
      expect(neu.harvestDate, DateTime(2026, 12, 3));
      expect(neu.dateLabel, 'Kaufdatum');
      expect(neu.updatedAt, isNotNull);
    });

    test('der Code bleibt, auch wenn das Datum in ein anderes Jahr '
        'rutscht', () async {
      // Der Code steht mit Permanentmarker auf dem Eimer im Keller. Ein
      // Code, der nicht mehr zum Eimer passt, wäre schlimmer als ein Jahr,
      // das nicht zum Datum passt.
      final service = await dienst(_eimer());

      final neu = await service.updateBasics(
        _eimer(),
        origin: HoneyOrigins.extracted,
        harvestDate: DateTime(2027, 5, 1),
      );

      expect(neu.code, 'SO-042-26');
      expect((await ausDerDb('b1')).code, 'SO-042-26');
      expect(neu.number, 42);
    });

    test('ein leer gemachter Imker geht wieder weg', () async {
      // Ein Name, der nur ein Tippfehler war, muss sich löschen lassen.
      final start = _eimer(beekeeper: 'Imkerei Degn');
      final service = await dienst(start);

      await service.updateBasics(
        start,
        origin: HoneyOrigins.extracted,
        beekeeper: '   ',
        harvestDate: start.harvestDate,
      );

      expect((await ausDerDb('b1')).beekeeper, isNull);
    });

    test('eine leer gemachte Notiz geht wieder weg', () async {
      final start = _eimer(note: 'stand im Wärmeschrank');
      final service = await dienst(start);

      await service.updateBasics(
        start,
        origin: HoneyOrigins.extracted,
        harvestDate: start.harvestDate,
        note: '',
      );

      expect((await ausDerDb('b1')).note, isNull);
    });

    test('der freie Name geht weg, wenn die Herkunft wechselt', () async {
      final start =
          _eimer(origin: HoneyOrigins.other, originName: 'Methonig');
      final service = await dienst(start);

      await service.updateBasics(
        start,
        origin: HoneyOrigins.bought,
        originName: 'Methonig',
        harvestDate: start.harvestDate,
      );

      final neu = await ausDerDb('b1');
      expect(neu.originName, isNull,
          reason: '„Methonig" am gekauften Eimer wäre falsch');
      expect(neu.originLabel, 'Gekauft');
    });

    test('der freie Name bleibt, solange die Herkunft Sonstiges ist',
        () async {
      final start = _eimer(origin: HoneyOrigins.other);
      final service = await dienst(start);

      await service.updateBasics(
        start,
        origin: HoneyOrigins.other,
        originName: '  Reste vom Abfüllen  ',
        harvestDate: start.harvestDate,
      );

      expect((await ausDerDb('b1')).originName, 'Reste vom Abfüllen',
          reason: 'getrimmt gespeichert');
    });

    test('Sorte und Einwaage rührt das Ändern nicht an', () async {
      // Aus der Einwaage wird der Inhalt gerechnet: eine stille Änderung
      // verschöbe jede Abfüllung.
      final service = await dienst(_eimer());

      await service.updateBasics(
        _eimer(),
        origin: HoneyOrigins.bought,
        harvestDate: DateTime(2026, 12, 3),
      );

      final neu = await ausDerDb('b1');
      expect(neu.variety, HoneyVarieties.summer);
      expect(neu.filledKg, 25);
      expect(neu.state, HoneyStates.readyToBottle);
    });
  });
}
