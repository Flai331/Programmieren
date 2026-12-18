import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Die Herkunftsspalten am Umzug (Schema v39) – Migration und Rundlauf.
///
/// Nur die **Herkunft** bekommt Spalten. Wohin ein Volk gefahren ist, steht
/// am Volk selbst und in der Herkunft des nächsten Umzugs; eine Zielspalte
/// wäre dieselbe Angabe ein zweites Mal.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  group('Migration auf v39', () {
    test('addMoveColumns ergänzt die Spalten, die alte Zeile bleibt',
        () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 38),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);
      // Stand 38: die drei Spalten gibt es noch nicht.
      await db.execute('ALTER TABLE hive_actions DROP COLUMN from_location');
      await db.execute('ALTER TABLE hive_actions DROP COLUMN from_position');
      await db.execute('ALTER TABLE hive_actions DROP COLUMN from_number');

      await db.insert('hive_actions', {
        'id': 'alt',
        'hive_id': 'v1',
        'date': DateTime(2026, 5, 12).toIso8601String(),
        'type': HiveActionTypes.moved,
        // So sah ein Umzug in Build 84 aus: die Herkunft stand im Text.
        'note': 'Von „1 WS Zuhause" nach Heidkamp · Reihe 2',
        'created_at': DateTime(2026, 5, 12, 9, 30).toIso8601String(),
      });
      final vorher = (await db.query(
        'hive_actions',
        where: 'id = ?',
        whereArgs: ['alt'],
      ))
          .single;

      await DatabaseService.addMoveColumns(db);

      final spalten = [
        for (final s in await db.rawQuery('PRAGMA table_info(hive_actions)'))
          s['name'],
      ];
      expect(spalten,
          containsAll(['from_location', 'from_position', 'from_number']));

      final nachher = (await db.query(
        'hive_actions',
        where: 'id = ?',
        whereArgs: ['alt'],
      ))
          .single;
      expect(
        nachher,
        {
          ...vorher,
          'from_location': null,
          'from_position': null,
          'from_number': null,
        },
        reason: 'die alte Zeile bleibt, nur die neuen Felder sind leer',
      );
    });

    test('eine alte Zeile hat darum keine Herkunft', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 39),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);

      await db.insert('hive_actions', {
        'id': 'alt',
        'hive_id': 'v1',
        'date': DateTime(2026, 5, 12).toIso8601String(),
        'type': HiveActionTypes.moved,
        'note': 'Von „1 WS Zuhause" nach Heidkamp',
        'created_at': DateTime(2026, 5, 12, 9, 30).toIso8601String(),
      });

      final gelesen = HiveActionModel.fromMap((await db.query('hive_actions',
              where: 'id = ?', whereArgs: ['alt']))
          .single);
      // Der Satz wird **nicht** zerlegt: Was für Menschen geschrieben ist,
      // wird nicht zu Daten zurückgeraten.
      expect(gelesen.origin, isNull);
      expect(gelesen.note, contains('Zuhause'));
    });

    test('ein zweiter Lauf wirft nicht', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 39),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);

      await expectLater(DatabaseService.addMoveColumns(db), completes);
    });
  });

  group('Rundlauf durch die Datenbank', () {
    test('Herkunft wird geschrieben und wieder gelesen', () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 39),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);

      final umzug = HiveActionModel(
        id: 'u1',
        hiveId: 'v1',
        date: DateTime(2026, 5, 12),
        type: HiveActionTypes.moved,
        fromLocation: 'Zuhause',
        fromPosition: 'Reihe 1',
        fromNumber: 3,
        note: 'mit dem Hänger',
        createdAt: DateTime(2026, 5, 12, 9, 30),
      );
      await db.insert('hive_actions', umzug.toMap());

      final gelesen = HiveActionModel.fromMap((await db.query('hive_actions',
              where: 'id = ?', whereArgs: ['u1']))
          .single);
      expect(gelesen.fromLocation, 'Zuhause');
      expect(gelesen.fromPosition, 'Reihe 1');
      expect(gelesen.fromNumber, 3);
      expect(gelesen.origin!.label, 'Zuhause · Reihe 1 · Nr. 3');
      expect(gelesen.note, 'mit dem Hänger');
    });

    test('„ohne Stand" bleibt „ohne Stand" und wird nicht zu „keine Angabe"',
        () async {
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 39),
      );
      addTearDown(() => db.close());
      await datenbank.createSchemaForTests(db);

      await db.insert(
          'hive_actions',
          HiveActionModel(
            id: 'u2',
            hiveId: 'v1',
            date: DateTime(2026, 5, 12),
            type: HiveActionTypes.moved,
            fromLocation: '',
            fromPosition: '',
            createdAt: DateTime(2026, 5, 12),
          ).toMap());

      final gelesen = HiveActionModel.fromMap((await db.query('hive_actions',
              where: 'id = ?', whereArgs: ['u2']))
          .single);
      expect(gelesen.origin, isNotNull);
      expect(gelesen.origin!.label, 'ohne Stand');
    });

    test('copyWith nimmt die Herkunft mit', () {
      final umzug = HiveActionModel(
        id: 'u3',
        hiveId: 'v1',
        date: DateTime(2026, 5, 12),
        type: HiveActionTypes.moved,
        fromLocation: 'Zuhause',
        fromNumber: 2,
        createdAt: DateTime(2026, 5, 12),
      );
      final kopie = umzug.copyWith(note: 'nachgetragen');
      expect(kopie.fromLocation, 'Zuhause');
      expect(kopie.fromNumber, 2);
    });
  });
}
