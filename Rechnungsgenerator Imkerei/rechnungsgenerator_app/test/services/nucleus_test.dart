import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Die Ablegerarten an der Maßnahme: Felder, Anzeige, Migration und die
/// Abfragen über die Spendervölker.
///
/// Ein Ableger hat keine eigene Zeile für seine Spender. Jedes Spendervolk
/// bekommt eine Maßnahme, und alle zeigen über `target_hive_id` auf den
/// Ableger. Diese Tests prüfen, dass die Spalten dafür da sind, sauber
/// gelesen und geschrieben werden und beim Löschen des Ablegers stehen
/// bleiben, wo sie hingehören.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  HiveActionModel aktion({
    String id = 'm1',
    String hiveId = 'spender',
    String type = HiveActionTypes.nucleus,
    int? framesTaken,
    String? nucleusKind,
    String? targetHiveId,
    DateTime? createdAt,
  }) =>
      HiveActionModel(
        id: id,
        hiveId: hiveId,
        date: DateTime(2026, 5, 12),
        type: type,
        framesTaken: framesTaken,
        nucleusKind: nucleusKind,
        targetHiveId: targetHiveId,
        createdAt: createdAt ?? DateTime(2026, 5, 12, 9, 30),
      );

  /// Eine Datenbank im Stand der aktuellen Version, im Speicher und an den
  /// Dienst gereicht. Nach dem Test wieder abgehängt.
  Future<Database> frisch() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: DatabaseService.schemaVersion),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  group('Felder an der Maßnahme', () {
    test('toMap und fromMap tragen Ablegerart und Ziel hin und zurück', () {
      final original = aktion(
        framesTaken: 3,
        nucleusKind: NucleusKinds.flyer,
        targetHiveId: 'ableger-1',
      );

      final zurueck = HiveActionModel.fromMap(original.toMap());

      expect(zurueck.nucleusKind, NucleusKinds.flyer);
      expect(zurueck.targetHiveId, 'ableger-1');
      expect(zurueck.framesTaken, 3);
    });

    test('fehlen die Spalten in der Zeile, kommt null heraus und nichts wirft',
        () {
      // Eine Zeile wie vor Build 83: die Spalten gibt es nicht.
      final alt = aktion(framesTaken: 2).toMap()
        ..remove('nucleus_kind')
        ..remove('target_hive_id');

      late HiveActionModel zurueck;
      expect(() => zurueck = HiveActionModel.fromMap(alt), returnsNormally);

      expect(zurueck.nucleusKind, isNull);
      expect(zurueck.targetHiveId, isNull);
      expect(zurueck.framesTaken, 2, reason: 'die übrigen Felder bleiben');
    });

    test('copyWith übernimmt Ablegerart und Ziel', () {
      final leer = aktion();

      final gefuellt = leer.copyWith(
        nucleusKind: NucleusKinds.broodling,
        targetHiveId: 'ableger-2',
      );

      expect(gefuellt.nucleusKind, NucleusKinds.broodling);
      expect(gefuellt.targetHiveId, 'ableger-2');
      expect(gefuellt.id, leer.id, reason: 'die übrigen Felder bleiben gleich');
    });
  });

  group('Zusammenfassung', () {
    test('nennt die Ablegerart mit ihrer Beschriftung vor der Wabenzahl', () {
      final m = aktion(
        framesTaken: 3,
        nucleusKind: NucleusKinds.brood,
      );

      final text = m.summary;

      expect(text, contains('Brutableger'));
      expect(
        text.indexOf('Brutableger'),
        lessThan(text.indexOf('3 Waben abgegeben')),
        reason: 'erst was gemacht wurde, dann wie viel',
      );
    });

    test('ohne Art steht die Ablegerart nicht in der Zusammenfassung', () {
      final m = aktion(framesTaken: 3);

      expect(m.summary, '3 Waben abgegeben');
    });
  });

  group('NucleusKinds.labelOf', () {
    test('liefert die Beschriftung zu einem bekannten Schlüssel', () {
      expect(NucleusKinds.labelOf(NucleusKinds.shakenSwarm),
          'Fegling (Kunstschwarm)');
    });

    test('gibt einen unbekannten Schlüssel unverändert zurück', () {
      expect(NucleusKinds.labelOf('gibtsnicht'), 'gibtsnicht');
    });
  });

  group('Migration auf v38', () {
    test('addNucleusColumns ergänzt die Spalten, die alte Zeile bleibt',
        () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 37),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);
      // Stand 37: die beiden Spalten gibt es noch nicht.
      await db.execute('ALTER TABLE hive_actions DROP COLUMN nucleus_kind');
      await db.execute('ALTER TABLE hive_actions DROP COLUMN target_hive_id');

      await db.insert('hive_actions', {
        'id': 'alt',
        'hive_id': 'spender',
        'date': DateTime(2026, 5, 12).toIso8601String(),
        'type': HiveActionTypes.nucleus,
        'frames_taken': 3,
        'note': 'Ableger aus der Zeit davor',
        'created_at': DateTime(2026, 5, 12, 9, 30).toIso8601String(),
      });
      final vorher = (await db.query(
        'hive_actions',
        where: 'id = ?',
        whereArgs: ['alt'],
      ))
          .single;

      await DatabaseService.addNucleusColumns(db);

      final spalten = [
        for (final s in await db.rawQuery('PRAGMA table_info(hive_actions)'))
          s['name'],
      ];
      expect(spalten, containsAll(['nucleus_kind', 'target_hive_id']));

      final nachher = (await db.query(
        'hive_actions',
        where: 'id = ?',
        whereArgs: ['alt'],
      ))
          .single;
      expect(
        nachher,
        {...vorher, 'nucleus_kind': null, 'target_hive_id': null},
        reason: 'die alte Zeile bleibt, nur die neuen Felder sind leer',
      );
    });

    test('ein zweiter Lauf wirft nicht', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 38),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);

      await expectLater(
        DatabaseService.addNucleusColumns(db),
        completes,
      );
    });
  });

  group('getNucleusDonors', () {
    test('liefert nur Maßnahmen mit passendem Ziel, nach created_at', () async {
      final db = await frisch();
      // Absichtlich zuerst das spätere eintragen: die Reihenfolge kommt
      // aus created_at und nicht aus der Einfügung.
      await datenbank.insertHiveAction(aktion(
        id: 'spät',
        hiveId: 'spender-b',
        framesTaken: 1,
        targetHiveId: 'ableger',
        createdAt: DateTime(2026, 5, 12, 11),
      ));
      await datenbank.insertHiveAction(aktion(
        id: 'früh',
        hiveId: 'spender-a',
        framesTaken: 4,
        targetHiveId: 'ableger',
        createdAt: DateTime(2026, 5, 12, 9),
      ));
      await datenbank.insertHiveAction(aktion(
        id: 'fremd',
        hiveId: 'spender-c',
        framesTaken: 2,
        targetHiveId: 'anderer-ableger',
        createdAt: DateTime(2026, 5, 12, 10),
      ));
      expect(await db.query('hive_actions'), hasLength(3));

      final spender = await datenbank.getNucleusDonors('ableger');

      expect([for (final s in spender) s.id], ['früh', 'spät']);
      expect([for (final s in spender) s.framesTaken], [4, 1]);
    });

    test('ein Volk ohne Spender bekommt eine leere Liste', () async {
      await frisch();
      await datenbank.insertHiveAction(aktion(
        id: 'andere',
        hiveId: 'spender',
        framesTaken: 2,
      ));

      expect(await datenbank.getNucleusDonors('kein-ableger'), isEmpty);
    });
  });

  group('insertNucleus', () {
    HiveModel ableger() => HiveModel(
          id: 'ableger',
          number: 7,
          kind: HiveKinds.nucleus,
          qrId: 'hive-ableger',
          motherId: 'spender-a',
          location: 'Zuhause',
          createdAt: DateTime(2026, 5, 12, 9, 30),
        );

    test('Volk und Maßnahmen stehen danach zusammen da', () async {
      final db = await frisch();

      await datenbank.insertNucleus(ableger(), [
        aktion(id: 's1', hiveId: 'spender-a', framesTaken: 3,
            targetHiveId: 'ableger'),
        aktion(id: 's2', hiveId: 'spender-b', framesTaken: 2,
            targetHiveId: 'ableger'),
      ]);

      expect(await db.query('hives'), hasLength(1));
      expect(await datenbank.getNucleusDonors('ableger'), hasLength(2));
    });

    test('scheitert eine Maßnahme, bleibt auch das Volk draußen', () async {
      final db = await frisch();
      // Die Maßnahmen-Tabelle ist weg: Der Einfügeversuch bricht ab,
      // nachdem der Ableger schon geschrieben wäre. Ohne Transaktion stünde
      // er hinterher allein da — ein Volk, aus dem angeblich nichts
      // weggenommen wurde.
      await db.execute('DROP TABLE hive_actions');

      await expectLater(
        datenbank.insertNucleus(ableger(), [
          aktion(id: 's1', hiveId: 'spender-a', framesTaken: 3,
              targetHiveId: 'ableger'),
        ]),
        throwsA(anything),
      );

      expect(await db.query('hives'), isEmpty,
          reason: 'der Ableger ist zurückgenommen');
    });
  });

  group('deleteHive', () {
    test('der gelöschte Ableger lässt die Spenderzeilen stehen, Ziel leer',
        () async {
      final db = await frisch();
      await datenbank.insertHiveAction(aktion(
        id: 's1',
        hiveId: 'spender-a',
        framesTaken: 4,
        targetHiveId: 'ableger',
        createdAt: DateTime(2026, 5, 12, 9),
      ));
      await datenbank.insertHiveAction(aktion(
        id: 's2',
        hiveId: 'spender-b',
        framesTaken: 1,
        targetHiveId: 'ableger',
        createdAt: DateTime(2026, 5, 12, 10),
      ));
      final vorher = await datenbank.getAllHiveActions();

      await datenbank.deleteHive('ableger');

      final nachher = await datenbank.getAllHiveActions();
      expect(nachher, hasLength(vorher.length),
          reason: 'die Maßnahmen der Spendervölker bleiben alle');
      final a = nachher.singleWhere((m) => m.id == 's1');
      final b = nachher.singleWhere((m) => m.id == 's2');
      expect(a.framesTaken, 4, reason: 'die Waben sind wirklich hinaus');
      expect(b.framesTaken, 1);
      expect(a.targetHiveId, isNull);
      expect(b.targetHiveId, isNull);
      expect(await db.query('hives'), isEmpty,
          reason: 'das Volk selbst ist weg');
    });
  });
}
