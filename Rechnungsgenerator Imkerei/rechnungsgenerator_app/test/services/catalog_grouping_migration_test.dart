import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v42 — die Verzeichniseinträge bekommen eine Gruppe.
///
/// Ohne die Spalte `grouping` wüsste die App nach dem Update nicht mehr, in
/// welcher Überschrift ein Bildschirm steht. Geprüft wird an einer
/// Datenbank im Stand v41, in der die Spalte fehlt: Nach dem Hochziehen muss
/// sie da sein, und was vorher drinstand, muss unverändert dastehen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Eine Datenbank im Stand v41: alles da, nur `grouping` nicht.
  Future<Database> v41() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 41),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    await db.execute('ALTER TABLE catalog_entries DROP COLUMN grouping');
    return db;
  }

  Future<List<String>> spalten(Database db) async => [
        for (final zeile in await db.rawQuery(
            'PRAGMA table_info(catalog_entries)'))
          zeile['name'] as String,
      ];

  test('die Spalte fehlt vorher', () async {
    final db = await v41();
    expect(await spalten(db), isNot(contains('grouping')));
  });

  test('der Schritt legt sie an', () async {
    final db = await v41();

    await DatabaseService().upgradeForTests(db, 41);

    expect(await spalten(db), contains('grouping'));
  });

  test('was vorher drinstand, bleibt', () async {
    final db = await v41();
    await db.insert('catalog_entries', {
      'catalog': Catalogs.honeyVariety,
      'entry_key': 'LZ',
      'label': 'Lindenzeit',
      'sort_order': 3,
      'archived': 0,
      'built_in': 0,
    });

    await DatabaseService().upgradeForTests(db, 41);

    final zeilen = await db.query('catalog_entries',
        where: 'entry_key = ?', whereArgs: ['LZ']);
    expect(zeilen, hasLength(1));
    expect(zeilen.first['label'], 'Lindenzeit');
    expect(zeilen.first['sort_order'], 3);
    // Eine Honigsorte steht in keiner Gruppe – sie steht in ihrer Liste.
    expect(zeilen.first['grouping'], isNull);
  });

  test('zweimal hochziehen schadet nicht', () async {
    final db = await v41();

    await DatabaseService().upgradeForTests(db, 41);
    await DatabaseService.addCatalogGroupingColumn(db);

    expect(await spalten(db),
        containsAll(['grouping', 'label', 'sort_order', 'archived']));
  });

  test('danach lässt sich eine Gruppe schreiben und lesen', () async {
    final db = await v41();
    await DatabaseService().upgradeForTests(db, 41);

    await db.insert('catalog_entries', {
      'catalog': Catalogs.screen,
      'entry_key': 'honiglager',
      'label': 'Honiglager',
      'sort_order': 0,
      'grouping': ScreenGroups.bar,
      'archived': 0,
      'built_in': 1,
    });

    final zeilen = await db.query('catalog_entries',
        where: 'catalog = ?', whereArgs: [Catalogs.screen]);
    expect(zeilen.first['grouping'], ScreenGroups.bar);
  });
}
