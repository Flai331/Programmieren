import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Abstammung in der Datenbank: die Spalten von v29, ihre Nachrüstung
/// von v28, das Aufräumen beim Löschen und das Zurücklesen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 6, 1, 9);

  Future<Database> leer() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  /// Die Spaltennamen einer Tabelle, wie SQLite sie meldet.
  Future<Set<String>> spalten(Database db, String tabelle) async => {
    for (final s in await db.rawQuery('PRAGMA table_info($tabelle)'))
      s['name'] as String,
  };

  Future<void> volk(String id, int nummer, {String? mutter}) async {
    await datenbank.insertHive(
      HiveModel(
        id: id,
        number: nummer,
        qrId: 'qr-$id',
        motherId: mutter,
        createdAt: jetzt,
      ),
    );
  }

  Future<void> massnahme(
    String id,
    String volkId, {
    String type = HiveActionTypes.inspection,
    String? queenStep,
    int? framesTaken,
  }) async {
    await datenbank.insertHiveAction(
      HiveActionModel(
        id: id,
        hiveId: volkId,
        date: jetzt,
        type: type,
        queenStep: queenStep,
        framesTaken: framesTaken,
        createdAt: jetzt,
      ),
    );
  }

  group('Schema v29', () {
    test('nach createSchemaForTests hat hives die Spalte mother_id', () async {
      final db = await leer();

      expect(await spalten(db, 'hives'), contains('mother_id'));
    });

    test(
      'nach createSchemaForTests hat hive_actions queen_step und frames_taken',
      () async {
        final db = await leer();

        final s = await spalten(db, 'hive_actions');
        expect(s, contains('queen_step'));
        expect(s, contains('frames_taken'));
      },
    );

    test('die Wanderung von v28 legt die drei Spalten an', () async {
      // Eine Datenbank im Stand v28: die Tabellen ohne die drei neuen
      // Spalten, so wie sie vor Build 67 am Gerät lagen.
      final db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 28),
      );
      addTearDown(db.close);
      await db.execute('''
        CREATE TABLE hives (
          id TEXT PRIMARY KEY,
          number INTEGER,
          name TEXT,
          kind TEXT,
          qr_id TEXT UNIQUE,
          queen_year INTEGER,
          queen_origin TEXT,
          location TEXT,
          position TEXT,
          status TEXT DEFAULT 'aktiv',
          notes TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE hive_actions (
          id TEXT PRIMARY KEY,
          hive_id TEXT NOT NULL,
          date TEXT NOT NULL,
          type TEXT NOT NULL,
          note TEXT,
          brood_frames INTEGER,
          bee_frames INTEGER,
          temper INTEGER,
          queen_seen INTEGER,
          swarm_cells INTEGER,
          amount REAL,
          unit TEXT,
          treatment TEXT,
          photo_paths TEXT,
          season_task TEXT,
          created_at TEXT,
          updated_at TEXT
        )
      ''');
      await db.insert('hives', {
        'id': 'alt',
        'number': 1,
        'qr_id': 'qr-alt',
        'created_at': jetzt.toIso8601String(),
      });
      expect(await spalten(db, 'hives'), isNot(contains('mother_id')));
      expect(await spalten(db, 'hive_actions'), isNot(contains('queen_step')));

      await datenbank.addLineageColumns(db);

      expect(await spalten(db, 'hives'), contains('mother_id'));
      expect(await spalten(db, 'hive_actions'), contains('queen_step'));
      expect(await spalten(db, 'hive_actions'), contains('frames_taken'));

      // Das alte Volk bleibt unangetastet und hat kein Muttervolk.
      final alt = (await db.query(
        'hives',
        where: 'id = ?',
        whereArgs: ['alt'],
      )).single;
      expect(alt['mother_id'], isNull);
    });

    test('addLineageColumns ist mehrfach ausführbar', () async {
      final db = await leer();

      await datenbank.addLineageColumns(db);
      await datenbank.addLineageColumns(db);

      final hives = await spalten(db, 'hives');
      final actions = await spalten(db, 'hive_actions');
      expect(hives, contains('mother_id'));
      expect(actions, contains('queen_step'));
      expect(actions, contains('frames_taken'));
    });
  });

  group('deleteHive', () {
    test('die Maßnahmen des gelöschten Volkes sind weg', () async {
      await leer();
      await volk('m', 1);
      await massnahme('a1', 'm');
      await massnahme('a2', 'm');

      await datenbank.deleteHive('m');

      expect(await datenbank.getHiveActions('m'), isEmpty);
      expect(await datenbank.getHive('m'), isNull);
    });

    test(
      'ein Ableger des gelöschten Volkes BLEIBT, mit mother_id null',
      () async {
        await leer();
        await volk('m', 1);
        await volk('k', 2, mutter: 'm');

        await datenbank.deleteHive('m');

        final kind = await datenbank.getHive('k');
        expect(kind, isNotNull);
        expect(kind!.motherId, isNull);
      },
    );

    test('ein Ableger eines ANDEREN Volkes behält sein mother_id', () async {
      await leer();
      await volk('m1', 1);
      await volk('m2', 2);
      await volk('k', 3, mutter: 'm2');

      await datenbank.deleteHive('m1');

      expect((await datenbank.getHive('k'))!.motherId, 'm2');
    });
  });

  group('Abstammung durch die Datenbank', () {
    test('ein Volk mit motherId kommt mit demselben motherId zurück', () async {
      await leer();
      await volk('m', 1);
      await volk('k', 2, mutter: 'm');

      final alle = await datenbank.getAllHives();

      expect(alle.firstWhere((v) => v.id == 'k').motherId, 'm');
      expect(alle.firstWhere((v) => v.id == 'm').motherId, isNull);
    });

    test(
      'eine Maßnahme mit queenStep und framesTaken kommt unverändert zurück',
      () async {
        await leer();
        await volk('m', 1);
        await massnahme(
          'a1',
          'm',
          type: HiveActionTypes.queen,
          queenStep: QueenSteps.introduced,
        );
        await massnahme(
          'a2',
          'm',
          type: HiveActionTypes.nucleus,
          framesTaken: 3,
        );

        final aktionen = await datenbank.getHiveActions('m');

        final koenigin = aktionen.firstWhere((a) => a.id == 'a1');
        expect(koenigin.queenStep, QueenSteps.introduced);
        expect(koenigin.framesTaken, isNull);

        final ableger = aktionen.firstWhere((a) => a.id == 'a2');
        expect(ableger.framesTaken, 3);
        expect(ableger.queenStep, isNull);
      },
    );
  });
}
