import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';

/// Der Schritt auf v46 — die Leiste unten von neun Reitern auf sechs.
///
/// Die Werkseinstellung wird nur mit `INSERT OR IGNORE` nachgesät: Wer die
/// App schon hat, behält seine Zeilen und sähe von der neuen Ordnung
/// nichts. Dieser Schritt stellt sie einmalig um — aber nur, solange die
/// Leiste noch genau so dasteht wie ab Werk. Wer sie selbst angeordnet
/// hat, behält seine Anordnung.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Die neun Reiter, wie sie bis Build 132 ab Werk dastanden.
  const alteLeiste = <String>[
    'start',
    'voelker',
    'rechnungen',
    'kunden',
    'artikel',
    'vorlagen',
    'briefe',
    'statistik',
    'mehr',
  ];

  /// Eine Datenbank im Stand vor dem Schritt, mit den Bildschirmzeilen,
  /// die eine App von Build 132 hätte.
  Future<Database> vorher({
    List<String> leiste = alteLeiste,
    List<String> honigLager = const ['honiglager', 'lager', 'erntebilanz'],
    List<String> papier = const ['firmendaten', 'absender', 'dateien'],
  }) async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 45),
    );
    addTearDown(db.close);
    await DatabaseService().createSchemaForTests(db);
    await db.delete('catalog_entries',
        where: 'catalog = ?', whereArgs: [Catalogs.screen]);
    Future<void> setzen(List<String> schluessel, String gruppe) async {
      for (var i = 0; i < schluessel.length; i++) {
        await db.insert('catalog_entries', {
          'catalog': Catalogs.screen,
          'entry_key': schluessel[i],
          'label': schluessel[i],
          'sort_order': i,
          'grouping': gruppe,
          'archived': 0,
          'built_in': 1,
        });
      }
    }

    await setzen(leiste, ScreenGroups.bar);
    await setzen(honigLager, ScreenGroups.honeyStock);
    await setzen(papier, ScreenGroups.paper);
    return db;
  }

  /// Die Schlüssel einer Gruppe, in ihrer Reihenfolge.
  Future<List<String>> inGruppe(Database db, String gruppe) async => [
        for (final zeile in await db.query('catalog_entries',
            where: 'catalog = ? AND grouping = ?',
            whereArgs: [Catalogs.screen, gruppe],
            orderBy: 'sort_order'))
          zeile['entry_key'] as String,
      ];

  /// Schlüssel und Platz einer Gruppe, nach Platz sortiert.
  Future<List<String>> mitPlatz(Database db, String gruppe) async => [
        for (final zeile in await db.query('catalog_entries',
            where: 'catalog = ? AND grouping = ?',
            whereArgs: [Catalogs.screen, gruppe],
            orderBy: 'sort_order'))
          '${zeile['sort_order']} ${zeile['entry_key']}',
      ];

  test('jede der sechs trägt ihren eigenen Platz', () async {
    // Nur die Namen zu prüfen reicht nicht: Stünden zwei auf demselben
    // Platz, entschiede die Datenbank die Reihenfolge, nicht wir.
    final db = await vorher();

    await DatabaseService().upgradeForTests(db, 45);

    expect(await mitPlatz(db, ScreenGroups.bar), [
      '0 start',
      '1 voelker',
      '2 honiglager',
      '3 rechnungen',
      '4 kunden',
      '5 mehr',
    ]);
  });

  test('aus neun werden sechs, in der neuen Reihenfolge', () async {
    final db = await vorher();

    await DatabaseService().upgradeForTests(db, 45);

    expect(await inGruppe(db, ScreenGroups.bar), [
      'start',
      'voelker',
      'honiglager',
      'rechnungen',
      'kunden',
      'mehr',
    ]);
  });

  test('die vier stehen danach in ihren Gruppen', () async {
    final db = await vorher();

    await DatabaseService().upgradeForTests(db, 45);

    expect(await inGruppe(db, ScreenGroups.honeyStock),
        ['lager', 'erntebilanz', 'artikel', 'statistik']);
    expect(await inGruppe(db, ScreenGroups.paper),
        ['firmendaten', 'absender', 'dateien', 'vorlagen', 'briefe']);
  });

  test('eine eigene Sortierung in der Zielgruppe bleibt', () async {
    // „Erntebilanz" steht hier vor „Gläser und Material" – von Hand
    // getauscht. Die vier kommen ans Ende, nicht dazwischen.
    final db = await vorher(
        honigLager: const ['erntebilanz', 'honiglager', 'lager']);

    await DatabaseService().upgradeForTests(db, 45);

    expect(await inGruppe(db, ScreenGroups.honeyStock),
        ['erntebilanz', 'lager', 'artikel', 'statistik']);
  });

  test('wer die Leiste selbst angeordnet hat, behält sie', () async {
    // „Briefe" ist schon herausgezogen: acht statt neun.
    final db = await vorher(
      leiste: const [
        'start',
        'voelker',
        'rechnungen',
        'kunden',
        'artikel',
        'vorlagen',
        'statistik',
        'mehr',
      ],
    );

    await DatabaseService().upgradeForTests(db, 45);

    expect(await inGruppe(db, ScreenGroups.bar), [
      'start',
      'voelker',
      'rechnungen',
      'kunden',
      'artikel',
      'vorlagen',
      'statistik',
      'mehr',
    ]);
    expect(await inGruppe(db, ScreenGroups.honeyStock),
        ['honiglager', 'lager', 'erntebilanz']);
  });

  test('auch eine andere Reihenfolge derselben neun bleibt', () async {
    // Dieselben Namen, nur Kunden vor Rechnungen gezogen.
    final db = await vorher(
      leiste: const [
        'start',
        'voelker',
        'kunden',
        'rechnungen',
        'artikel',
        'vorlagen',
        'briefe',
        'statistik',
        'mehr',
      ],
    );

    await DatabaseService().upgradeForTests(db, 45);

    expect((await inGruppe(db, ScreenGroups.bar))[2], 'kunden');
    expect(await inGruppe(db, ScreenGroups.bar), hasLength(9));
  });

  test('zweimal hochziehen schadet nicht', () async {
    final db = await vorher();

    await DatabaseService().upgradeForTests(db, 45);
    // Beim zweiten Mal steht die Leiste schon auf sechs – die Bedingung
    // trifft nicht mehr zu, also bleibt alles, wie es ist.
    await DatabaseService.tidyBarToSix(db);

    expect(await inGruppe(db, ScreenGroups.bar), hasLength(6));
    expect(await inGruppe(db, ScreenGroups.honeyStock),
        ['lager', 'erntebilanz', 'artikel', 'statistik']);
  });

  test('die Spalte screen kommt in eine Tabelle ohne sie dazu', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    // Der Stand vor Build 137: dieselbe Tabelle, nur ohne screen.
    await db.execute('''
      CREATE TABLE device_test_marks (
        line TEXT PRIMARY KEY,
        checked INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        photos TEXT,
        changed_at TEXT
      )
    ''');

    await DatabaseService().addDeviceTestMarkScreen(db);

    expect(await markenSpalten(db), contains('screen'),
        reason: 'Ohne die Spalte bricht das Speichern der Zuordnung, und '
            'der Imker verliert seine Änderung still');
  });

  test('ein zweiter Lauf wirft nicht und legt nichts doppelt an', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    await db.execute('''
      CREATE TABLE device_test_marks (
        line TEXT PRIMARY KEY,
        checked INTEGER NOT NULL DEFAULT 0,
        note TEXT,
        photos TEXT,
        changed_at TEXT
      )
    ''');

    await DatabaseService().addDeviceTestMarkScreen(db);
    await expectLater(
        DatabaseService().addDeviceTestMarkScreen(db), completes,
        reason: 'Der Schritt läuft bei jedem Start der App, wenn er schon '
            'angewandt ist, darf er also nicht abbrechen');

    expect(
        (await markenSpalten(db)).where((s) => s == 'screen'), hasLength(1),
        reason: 'Eine Spalte doppelt kann SQLite nicht anlegen; eine '
            'zweite Zeile mit demselben Namen wäre ein Fehler im Schritt');
  });

  test('fehlt die Tabelle ganz, legt der Schritt sie an', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);

    await DatabaseService().addDeviceTestMarkScreen(db);

    expect(await DatabaseService.tableExists(db, 'device_test_marks'),
        isTrue,
        reason: 'Wer aus einer Sicherung ohne diese Tabelle kommt, muss '
            'die Haken trotzdem speichern können');
    expect(await markenSpalten(db), contains('screen'),
        reason: 'Die frisch angelegte Tabelle trägt die Spalte gleich mit, '
            'sonst wäre der nächste Schritt wieder nötig');
  });
}

// Die Spaltennamen von `device_test_marks`, in ihrer Reihenfolge.
Future<List<String>> markenSpalten(Database db) async => [
      for (final s in await db.rawQuery(
          "PRAGMA table_info('device_test_marks')"))
        s['name'] as String,
    ];
