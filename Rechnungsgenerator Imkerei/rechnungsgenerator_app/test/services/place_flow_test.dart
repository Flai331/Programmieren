import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/services/scan_service.dart';

/// Was an einem Ort getan wird — vom Ort bis zum Treffer.
///
/// Bis Build 62 stand der Ablauf am Aufkleber (`scan_codes.role`). Das war
/// falsch: Kleben zwei Schilder am Wärmeschrank, dürfen sie nicht zwei
/// verschiedene Dinge behaupten. Jetzt zeigt das Schild nur auf einen Ort,
/// und der Ablauf steht an diesem Ort ([PlaceFlows]). Unbekanntes wird zu
/// null, damit ein Schild den Scan nicht ins Leere führt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseService datenbank;

  Future<ScanService> dienst() async {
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
    return ScanService(datenbank);
  }

  group('PlaceFlows', () {
    test('normalize: Unbekanntes ist kein Ablauf', () {
      expect(PlaceFlows.normalize('kuehlraum'), isNull);
    });

    test('normalize: Leeres ist kein Ablauf', () {
      expect(PlaceFlows.normalize(null), isNull);
      expect(PlaceFlows.normalize(''), isNull);
      expect(PlaceFlows.normalize('   '), isNull);
    });

    test('normalize: Rand-Leerzeichen fallen weg', () {
      expect(PlaceFlows.normalize(' waermeschrank '), PlaceFlows.warmer);
      expect(PlaceFlows.normalize(' waermeschrank '), 'waermeschrank');
      expect(PlaceFlows.normalize(' melitherm '), PlaceFlows.melitherm);
    });

    test('label: ohne Ablauf liegt dort nur etwas', () {
      expect(PlaceFlows.label(null), 'nur Lagerort');
    });

    test('label: jeder Ablauf hat seinen eigenen Namen', () {
      expect(PlaceFlows.label(PlaceFlows.warmer), 'Wärmeschrank');
      expect(PlaceFlows.label(PlaceFlows.melitherm), 'Melitherm');
      expect(PlaceFlows.label(PlaceFlows.bottling), 'Abfüllplatz');
      expect(PlaceFlows.label(PlaceFlows.shelf), 'Regal');
      // Nicht „Wärmeschrank" für das Melitherm: am Schild im Keller steht,
      // was dort steht, und beides zu verwechseln wäre der teure Fehler.
      expect(PlaceFlows.label(PlaceFlows.melitherm),
          isNot(PlaceFlows.label(PlaceFlows.warmer)));
    });

    test('all führt jeden Ablauf, den es gibt', () {
      // Aus dieser Liste baut die Ortsmaske ihre Chips. Fehlt ein Ablauf
      // hier, ließe sich kein Ort darauf setzen – der Ablauf wäre im Code
      // vorhanden und am Gerät unerreichbar.
      expect(PlaceFlows.all, contains(PlaceFlows.warmer));
      expect(PlaceFlows.all, contains(PlaceFlows.melitherm));
      expect(PlaceFlows.all, contains(PlaceFlows.bottling));
      expect(PlaceFlows.all, contains(PlaceFlows.shelf));
      for (final ablauf in PlaceFlows.all) {
        expect(PlaceFlows.normalize(ablauf), ablauf);
        expect(PlaceFlows.label(ablauf), isNot('nur Lagerort'),
            reason: 'jeder Ablauf in all braucht seine eigene Beschriftung');
        expect(PlaceFlows.hint(ablauf), isNot(PlaceFlows.hint(null)),
            reason: 'jeder Ablauf sagt, was er tut');
      }
    });

    test('canStore: im Wärmeschrank und im Regal liegt etwas', () {
      // Was darin steht, steht darin. Ein Regal ohne diesen Haken wäre der
      // Ort, an dem die Eimer stehen und den die Auswahl verschweigt.
      expect(PlaceFlows.canStore(PlaceFlows.warmer), isTrue);
      expect(PlaceFlows.canStore(PlaceFlows.shelf), isTrue);
      expect(PlaceFlows.canStore(null), isTrue);
    });

    test('canStore: am Melitherm und am Abfüllplatz liegt nichts', () {
      // Am Melitherm hängt ein Eimer für die Dauer des Laufs, am
      // Abfüllplatz wird er leer – gelagert wird an keinem von beiden.
      expect(PlaceFlows.canStore(PlaceFlows.melitherm), isFalse);
      expect(PlaceFlows.canStore(PlaceFlows.bottling), isFalse);
    });
  });

  group('ScanCodeModel', () {
    final jetzt = DateTime(2026, 12, 3, 9);

    ScanCodeModel zeile({int? number}) => ScanCodeModel(
          id: 'z1',
          value: 'ort-abcd1234',
          source: ScanSources.qr,
          kind: ScanKinds.place,
          target: 'Keller Regal',
          targetNumber: number,
          createdAt: jetzt,
        );

    test('toMap nimmt das Fach mit, wenn es gesetzt ist', () {
      expect(zeile(number: 3).toMap()['target_number'], 3);
    });

    test('toMap führt die Spalte auch ohne Fach mit, als null', () {
      final map = zeile().toMap();

      expect(map.containsKey('target_number'), isTrue,
          reason: 'die Spalte steht immer in der Zeile');
      expect(map['target_number'], isNull);
    });

    test('fromMap liest das Fach zurück', () {
      expect(ScanCodeModel.fromMap(zeile(number: 3).toMap()).targetNumber, 3);
    });

    test('fromMap liest ein fehlendes Fach als null', () {
      final map = zeile().toMap()..remove('target_number');

      expect(ScanCodeModel.fromMap(map).targetNumber, isNull);
    });

    test('targetLabel stellt Ort und Fach zusammen', () {
      expect(zeile(number: 3).targetLabel, PlaceName.numbered('Keller Regal', 3));
      expect(zeile().targetLabel, 'Keller Regal');
    });

    test('targetLabel lässt ein Fach weg, was kein Ort ist', () {
      // Ein Eimer-Code zeigt auf eine Kennung, nicht auf ein Regalfach.
      final eimer = ScanCodeModel(
        id: 'z2',
        value: 'eimer-1',
        source: ScanSources.qr,
        kind: ScanKinds.bucket,
        target: 'b1',
        targetNumber: 7,
        createdAt: jetzt,
      );

      expect(eimer.targetLabel, 'b1');
    });
  });

  group('Lernen und Treffer', () {
    test('der Ablauf kommt vom Ort, nicht vom Schild', () async {
      final service = await dienst();
      final orte = PlaceService(datenbank);
      expect(
          await orte.create(name: 'Wärmeschrank', flow: PlaceFlows.warmer),
          isNull);

      await service.learn(
        value: 'ort-w1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Wärmeschrank',
      );

      final treffer = await service.resolve('ort-w1', source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Wärmeschrank');
      expect(treffer.flow, PlaceFlows.warmer);
    });

    test('zwei Schilder am selben Ort führen in denselben Ablauf', () async {
      // Das ist der Grund für den Umbau: Vorher hing der Ablauf am Schild,
      // und zwei Schilder am Wärmeschrank konnten zwei verschiedene Dinge
      // behaupten.
      final service = await dienst();
      final orte = PlaceService(datenbank);
      await orte.create(name: 'Wärmeschrank', flow: PlaceFlows.warmer);

      for (final wert in ['ort-w1', 'ort-w2']) {
        await service.learn(
          value: wert,
          source: ScanSources.qr,
          kind: ScanKinds.place,
          target: 'Wärmeschrank',
        );
        final treffer = await service.resolve(wert, source: ScanSources.qr);
        expect(treffer.flow, PlaceFlows.warmer);
      }
    });

    test('ein Ort ohne Ablauf liefert im Treffer keinen', () async {
      final service = await dienst();
      final orte = PlaceService(datenbank);
      await orte.create(name: 'Keller Regal');

      await service.learn(
        value: 'ort-l1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Keller Regal',
      );

      final treffer = await service.resolve('ort-l1', source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.flow, isNull);
    });

    test('ein Schild auf einen Bienenstand führt nicht ins Leere', () async {
      // Stände sind keine Zeilen in `places`. Ein Schild darauf ist
      // trotzdem gültig: Es zeigt, welche Völker dort stehen.
      final service = await dienst();

      await service.learn(
        value: 'ort-s1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Reihe 2',
      );

      final treffer = await service.resolve('ort-s1', source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Reihe 2');
      expect(treffer.flow, isNull);
    });

    test('das Fach am Schild kommt im Treffer mit', () async {
      final service = await dienst();
      final orte = PlaceService(datenbank);
      await orte.create(name: 'Keller Regal');

      await service.learn(
        value: 'ort-f3',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Keller Regal',
        number: 3,
      );

      final treffer = await service.resolve('ort-f3', source: ScanSources.qr);
      expect(treffer.number, 3);
      expect(treffer.placeLabel, PlaceName.numbered('Keller Regal', 3));
    });

    test('ein anderer Code als Ort merkt kein Fach', () async {
      final service = await dienst();

      final zeile = await service.learn(
        value: 'fremd-42',
        source: ScanSources.qr,
        kind: ScanKinds.bucket,
        target: 'b1',
        number: 3,
      );

      expect(zeile.targetNumber, isNull,
          reason: 'das Fach gehört nur an den Ort');
      final gespeichert = await datenbank.getScanCode('fremd-42');
      expect(gespeichert!.targetNumber, isNull);
    });

    test('setTarget hängt ein Schild auf einen anderen Ort um', () async {
      final service = await dienst();
      final orte = PlaceService(datenbank);
      await orte.create(name: 'Keller Regal');
      await orte.create(name: 'Wärmeschrank', flow: PlaceFlows.warmer);

      final vorher = await service.learn(
        value: 'ort-alt',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Keller Regal',
        number: 2,
      );

      final nachher = await service.setTarget('ort-alt', 'Wärmeschrank');

      expect(nachher!.target, 'Wärmeschrank');
      expect(nachher.targetNumber, isNull,
          reason: 'das Fach des alten Ortes gilt am neuen nicht');
      // Derselbe Aufkleber: Kennung und Anlagedatum bleiben.
      expect(nachher.id, vorher.id);
      expect(nachher.createdAt, vorher.createdAt);

      final treffer = await service.resolve('ort-alt', source: ScanSources.qr);
      expect(treffer.flow, PlaceFlows.warmer);
    });

    test('setTarget nimmt auch das neue Fach mit', () async {
      final service = await dienst();
      final orte = PlaceService(datenbank);
      await orte.create(name: 'Keller Regal');
      await service.learn(
        value: 'ort-alt',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Keller Regal',
      );

      final nachher =
          await service.setTarget('ort-alt', 'Keller Regal', number: 5);

      expect(nachher!.targetNumber, 5);
      final treffer = await service.resolve('ort-alt', source: ScanSources.qr);
      expect(treffer.number, 5);
    });

    test('setTarget fasst nichts an, was kein Ort ist', () async {
      final service = await dienst();
      await service.learn(
        value: 'eimer-1',
        source: ScanSources.qr,
        kind: ScanKinds.bucket,
        target: 'b1',
      );

      expect(await service.setTarget('eimer-1', 'Keller Regal'), isNull);
      expect(await service.setTarget('gibt-es-nicht', 'Keller Regal'), isNull);
      final gespeichert = await datenbank.getScanCode('eimer-1');
      expect(gespeichert!.target, 'b1');
    });

    test('setTarget nimmt kein leeres Ziel an', () async {
      // Ein Schild ohne Ziel wäre Papier: Es würde beim Scannen nichts
      // öffnen und läge trotzdem in der Liste.
      final service = await dienst();
      await service.learn(
        value: 'ort-alt',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Keller Regal',
      );

      expect(await service.setTarget('ort-alt', '   '), isNull);
      final gespeichert = await datenbank.getScanCode('ort-alt');
      expect(gespeichert!.target, 'Keller Regal');
    });

    test('ein unbekannter Ablauf am Ort führt den Scan nicht ins Leere',
        () async {
      // Eine Zeile aus einer späteren Fassung: Der Ort bleibt lesbar, der
      // Scan zeigt sein Blatt statt eines Ablaufs, den es hier nicht gibt.
      final service = await dienst();
      final db = await datenbank.database;
      await db.insert('places', {
        'id': 'p-x',
        'name': 'Kühlraum',
        'stores': 1,
        'flow': 'kuehlraum',
        'sort_order': 0,
        'created_at': DateTime(2026, 12, 3).toIso8601String(),
      });

      await service.learn(
        value: 'ort-x1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Kühlraum',
      );

      final treffer = await service.resolve('ort-x1', source: ScanSources.qr);
      expect(treffer.place, 'Kühlraum');
      expect(treffer.flow, isNull);
    });
  });
}
