import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v41 — die Schadensmeldung bekommt einen Termin.
///
/// Geprüft wird an einer Datenbank im Stand v40: `repairs` steht, nur ohne
/// `due_at`. Nach dem Hochziehen muss die Spalte da sein, die alten Zeilen
/// müssen unangetastet und ohne Termin dastehen — und ein zweiter Lauf darf
/// nicht stolpern.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 12, 20, 9);

  /// Eine Datenbank im Stand v40: alle Tabellen da, nur `repairs` ohne
  /// `due_at`.
  Future<Database> v40() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 40),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    // Die Spalte wieder wegnehmen – die Tabelle entsteht oben schon im
    // neuen Stand.
    await db.execute('ALTER TABLE repairs DROP COLUMN due_at');
    return db;
  }

  Future<void> schaden(Database db, String id) async {
    await db.insert('repairs', {
      'id': id,
      'item_id': 'p1',
      'quantity': 2.0,
      'place': 'Keller',
      'problem': 'Loch in der Beute',
      'reported_at': jetzt.toIso8601String(),
      'created_at': jetzt.toIso8601String(),
    });
  }

  Future<List<String>> spalten(Database db) async {
    final reihen = await db.rawQuery('PRAGMA table_info(repairs)');
    return [for (final r in reihen) r['name'] as String];
  }

  group('Die Spalte für den Termin', () {
    test('fehlt im Stand v40', () async {
      final db = await v40();
      expect(await spalten(db), isNot(contains('due_at')));
    });

    test('kommt beim Hochziehen dazu', () async {
      final db = await v40();

      await DatabaseService().upgradeForTests(db, 40);

      expect(await spalten(db), contains('due_at'));
    });

    test('eine alte Zeile steht danach ohne Termin da', () async {
      final db = await v40();
      await schaden(db, 'r1');

      await DatabaseService().upgradeForTests(db, 40);

      final reihe = (await db.query('repairs')).single;
      expect(reihe['due_at'], isNull,
          reason: 'einen Termin, den niemand gesetzt hat, erfindet die App '
              'nicht');
      expect(reihe['problem'], 'Loch in der Beute');
      expect(reihe['place'], 'Keller');
    });

    test('ein zweiter Lauf stolpert nicht', () async {
      final db = await v40();
      await schaden(db, 'r1');
      await DatabaseService().upgradeForTests(db, 40);

      await DatabaseService.addRepairDueColumn(db);

      expect(await spalten(db), contains('due_at'));
      expect((await db.query('repairs')).single['id'], 'r1');
    });

    test('ein Termin lässt sich danach schreiben und lesen', () async {
      final db = await v40();
      await schaden(db, 'r1');
      await DatabaseService().upgradeForTests(db, 40);

      await db.update('repairs', {'due_at': DateTime(2027, 4, 3).toIso8601String()},
          where: 'id = ?', whereArgs: ['r1']);

      expect((await db.query('repairs')).single['due_at'],
          DateTime(2027, 4, 3).toIso8601String());
    });
  });
}
