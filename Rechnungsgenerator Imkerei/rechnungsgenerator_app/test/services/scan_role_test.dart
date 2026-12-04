import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/scan_service.dart';

/// Die Rolle eines Ort-Codes – vom Lernen bis zum Treffer.
///
/// Die Rolle sagt, was an einem Platz getan wird, etwa „Wärmeschrank": der
/// Aufkleber soll dann den Ablauf öffnen und nicht die Ortsliste. Sie gilt
/// **nur am Ort** und wird **beim Lernen** gesagt. Unbekanntes wird zu null,
/// damit ein Aufkleber den Scan nicht ins Leere führt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseService datenbank;

  Future<ScanService> dienst() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 25),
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

  group('ScanRoles', () {
    test('normalize: Unbekanntes ist keine Rolle', () {
      expect(ScanRoles.normalize('kuehlraum'), isNull);
    });

    test('normalize: Leeres ist keine Rolle', () {
      expect(ScanRoles.normalize(null), isNull);
      expect(ScanRoles.normalize(''), isNull);
      expect(ScanRoles.normalize('   '), isNull);
    });

    test('normalize: Rand-Leerzeichen fallen weg', () {
      expect(ScanRoles.normalize(' waermeschrank '), ScanRoles.warmer);
      expect(ScanRoles.normalize(' waermeschrank '), 'waermeschrank');
    });

    test('label: ohne Rolle der gewöhnliche Ort', () {
      expect(ScanRoles.label(null), 'gewöhnlicher Ort');
    });

    test('label: der Wärmeschrank hat seinen Namen', () {
      expect(ScanRoles.label(ScanRoles.warmer), 'Wärmeschrank');
    });

    test('label: das Melitherm hat seinen eigenen Namen', () {
      // Nicht „Wärmeschrank": am Aufkleber im Keller steht, was dort steht,
      // und beides nebeneinander zu verwechseln wäre der teure Fehler.
      expect(ScanRoles.label(ScanRoles.melitherm), 'Melitherm');
      expect(ScanRoles.label(ScanRoles.melitherm),
          isNot(ScanRoles.label(ScanRoles.warmer)));
    });

    test('normalize: das Melitherm ist eine Rolle', () {
      expect(ScanRoles.normalize(' melitherm '), ScanRoles.melitherm);
    });

    test('label: der Abfüllplatz hat seinen Namen', () {
      expect(ScanRoles.label(ScanRoles.bottling), 'Abfüllplatz');
    });

    test('normalize: der Abfüllplatz ist eine Rolle', () {
      expect(ScanRoles.normalize('abfuellen'), ScanRoles.bottling);
    });

    test('all führt jede Rolle, die es gibt', () {
      // Aus dieser Liste baut die Auswahl beim Lernen. Fehlt eine Rolle hier,
      // lässt sich ein Aufkleber gar nicht erst darauf einlernen – die Rolle
      // wäre im Code vorhanden und am Gerät unerreichbar.
      expect(ScanRoles.all, contains(ScanRoles.warmer));
      expect(ScanRoles.all, contains(ScanRoles.melitherm));
      expect(ScanRoles.all, contains(ScanRoles.bottling));
      for (final rolle in ScanRoles.all) {
        expect(ScanRoles.normalize(rolle), rolle);
        expect(ScanRoles.label(rolle), isNot('gewöhnlicher Ort'),
            reason: 'jede Rolle in all braucht ihre eigene Beschriftung');
      }
    });
  });

  group('ScanCodeModel', () {
    final jetzt = DateTime(2026, 12, 3, 9);

    ScanCodeModel zeile({String? role}) => ScanCodeModel(
          id: 'z1',
          value: 'ort-abcd1234',
          source: ScanSources.qr,
          kind: ScanKinds.place,
          target: 'Wärmeschrank 1',
          role: role,
          createdAt: jetzt,
        );

    test('toMap nimmt die Rolle mit, wenn sie gesetzt ist', () {
      final map = zeile(role: ScanRoles.warmer).toMap();

      expect(map['role'], 'waermeschrank');
    });

    test('toMap führt die Spalte auch ohne Rolle mit, als null', () {
      final map = zeile().toMap();

      expect(map.containsKey('role'), isTrue,
          reason: 'die Spalte steht immer in der Zeile');
      expect(map['role'], isNull);
    });

    test('fromMap liest die Rolle zurück', () {
      final gelesen = ScanCodeModel.fromMap(
          zeile(role: ScanRoles.warmer).toMap());

      expect(gelesen.role, ScanRoles.warmer);
    });

    test('fromMap liest eine fehlende Rolle als null', () {
      final map = zeile().toMap()..remove('role');
      final gelesen = ScanCodeModel.fromMap(map);

      expect(gelesen.role, isNull);
    });
  });

  group('Lernen und Treffer', () {
    test('ein Ort mit Rolle merkt die Rolle und liefert sie im Treffer',
        () async {
      final service = await dienst();

      await service.learn(
        value: 'ort-w1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Wärmeschrank 1',
        role: ScanRoles.warmer,
      );

      final gespeichert = await datenbank.getScanCode('ort-w1');
      expect(gespeichert!.role, ScanRoles.warmer);

      final treffer = await service.resolve('ort-w1', source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.place, 'Wärmeschrank 1');
      expect(treffer.role, ScanRoles.warmer);
    });

    test('ein Ort ohne Rolle liefert im Treffer keine', () async {
      final service = await dienst();

      await service.learn(
        value: 'ort-l1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Keller Regal B3',
      );

      final treffer = await service.resolve('ort-l1', source: ScanSources.qr);
      expect(treffer.kind, ScanKinds.place);
      expect(treffer.role, isNull);
    });

    test('ein anderer Code als Ort merkt keine Rolle', () async {
      final service = await dienst();

      final zeile = await service.learn(
        value: 'fremd-42',
        source: ScanSources.qr,
        kind: ScanKinds.bucket,
        target: 'b1',
        role: ScanRoles.warmer,
      );

      expect(zeile.role, isNull, reason: 'die Rolle gehört nur an den Ort');
      final gespeichert = await datenbank.getScanCode('fremd-42');
      expect(gespeichert!.role, isNull);
    });

    test('setRole gibt einem vorhandenen Ort-Code seine Rolle', () async {
      final service = await dienst();
      final vorher = await service.learn(
        value: 'ort-alt',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Wärmeschrank 1',
      );

      final nachher = await service.setRole('ort-alt', ScanRoles.warmer);

      expect(nachher!.role, ScanRoles.warmer);
      // Derselbe Aufkleber: Kennung und Anlagedatum bleiben.
      expect(nachher.id, vorher.id);
      expect(nachher.createdAt, vorher.createdAt);
      final treffer = await service.resolve('ort-alt', source: ScanSources.qr);
      expect(treffer.role, ScanRoles.warmer);
    });

    test('setRole nimmt die Rolle auch wieder weg', () async {
      final service = await dienst();
      await service.learn(
        value: 'ort-alt',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Wärmeschrank 1',
        role: ScanRoles.warmer,
      );

      final nachher = await service.setRole('ort-alt', null);

      expect(nachher!.role, isNull);
      final treffer = await service.resolve('ort-alt', source: ScanSources.qr);
      expect(treffer.role, isNull);
    });

    test('setRole fasst nichts an, was kein Ort ist', () async {
      final service = await dienst();
      await service.learn(
        value: 'eimer-1',
        source: ScanSources.qr,
        kind: ScanKinds.bucket,
        target: 'b1',
      );

      expect(await service.setRole('eimer-1', ScanRoles.warmer), isNull);
      expect(await service.setRole('gibt-es-nicht', ScanRoles.warmer), isNull);
      final gespeichert = await datenbank.getScanCode('eimer-1');
      expect(gespeichert!.role, isNull);
    });

    test('eine unbekannte Rolle wird beim Lernen verworfen', () async {
      final service = await dienst();

      final zeile = await service.learn(
        value: 'ort-x1',
        source: ScanSources.qr,
        kind: ScanKinds.place,
        target: 'Kühlraum',
        role: 'kuehlraum',
      );

      expect(zeile.role, isNull);
      final gespeichert = await datenbank.getScanCode('ort-x1');
      expect(gespeichert!.role, isNull);

      final treffer = await service.resolve('ort-x1', source: ScanSources.qr);
      expect(treffer.role, isNull);
    });
  });
}
