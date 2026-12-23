import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v43 — die Arten, die schon an Völkern stehen, kommen ins
/// Verzeichnis.
///
/// Vor diesem Build war „Art" ein freies Feld: wer „Zuchtvolk" getippt hat,
/// hat es nirgends sonst stehen. Würde die Aussaat das übergehen, stünde die
/// Art zwar weiter am Volk, ließe sich aber nicht mehr umbenennen oder
/// einsortieren — und in der Völkerliste landete sie hinter allen anderen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<Database> v42() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 42),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    return db;
  }

  Future<void> volk(Database db, String id, String? art) =>
      db.insert('hives', {
        'id': id,
        'qr_id': 'qr-$id',
        'kind': art,
        'created_at': DateTime(2026, 1, 1).toIso8601String(),
      });

  Future<List<String>> arten(Database db) async => [
        for (final zeile in await db.query('catalog_entries',
            where: 'catalog = ?',
            whereArgs: [Catalogs.hiveKind],
            orderBy: 'sort_order'))
          zeile['entry_key'] as String,
      ];

  test('eine eigene Art landet im Verzeichnis', () async {
    final db = await v42();
    await volk(db, 'a', 'Zuchtvolk');

    await DatabaseService().upgradeForTests(db, 42);

    expect(await arten(db), ['Zuchtvolk']);
  });

  test('die Arten ab Werk kommen nicht als Zeile dazu', () async {
    // Sie stehen schon in der Werkseinstellung. Eine Zeile dazu hieße: zweimal
    // dieselbe Art in der Liste.
    final db = await v42();
    await volk(db, 'a', HiveKinds.production);
    await volk(db, 'b', HiveKinds.miniplus);

    await DatabaseService().upgradeForTests(db, 42);

    expect(await arten(db), isEmpty);
  });

  test('ein Volk ohne Art legt nichts an', () async {
    final db = await v42();
    await volk(db, 'a', null);
    await volk(db, 'b', '   ');

    await DatabaseService().upgradeForTests(db, 42);

    expect(await arten(db), isEmpty);
  });

  test('dieselbe Art an zwei Völkern wird eine Zeile', () async {
    final db = await v42();
    await volk(db, 'a', 'Zuchtvolk');
    await volk(db, 'b', 'Zuchtvolk');

    await DatabaseService().upgradeForTests(db, 42);

    expect(await arten(db), ['Zuchtvolk']);
  });

  test('zweimal hochziehen schadet nicht', () async {
    final db = await v42();
    await volk(db, 'a', 'Zuchtvolk');

    await DatabaseService().upgradeForTests(db, 42);
    await DatabaseService.seedHiveKindsFromHives(db);

    expect(await arten(db), ['Zuchtvolk']);
  });

  test('eine umbenannte Art bleibt beim zweiten Hochziehen stehen', () async {
    // Mit „überschreiben" statt „liegen lassen" verlöre der Imker genau
    // das, wofür die Zeile da ist: seinen Namen und seinen Platz.
    final db = await v42();
    await volk(db, 'a', 'Zuchtvolk');
    await DatabaseService().upgradeForTests(db, 42);
    await db.update('catalog_entries', {'label': 'Zuchtstamm', 'sort_order': 0},
        where: 'catalog = ? AND entry_key = ?',
        whereArgs: [Catalogs.hiveKind, 'Zuchtvolk']);

    await DatabaseService.seedHiveKindsFromHives(db);

    final zeile = (await db.query('catalog_entries',
            where: 'catalog = ? AND entry_key = ?',
            whereArgs: [Catalogs.hiveKind, 'Zuchtvolk']))
        .single;
    expect(zeile['label'], 'Zuchtstamm');
    expect(zeile['sort_order'], 0);
  });

  test('die eigene Art steht hinter den Arten ab Werk', () async {
    // Die Reihenfolge ist die der Völkerliste: erst die vier aus der
    // Skizze, dann was dazugekommen ist.
    final db = await v42();
    await volk(db, 'a', 'Zuchtvolk');

    await DatabaseService().upgradeForTests(db, 42);

    final zeilen = await db.query('catalog_entries',
        where: 'catalog = ?', whereArgs: [Catalogs.hiveKind]);
    expect(zeilen.single['sort_order'], HiveKinds.defaultAll.length);
  });
}
