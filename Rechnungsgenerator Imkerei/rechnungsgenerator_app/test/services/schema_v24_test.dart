import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v24 — auf einer Datenbank, in der die Nummern noch
/// über alle Völker liefen.
///
/// Neu: die Tabelle `place_shorts` (ein Kürzel je Aufstellungsort) und die
/// Umnummerierung, nach der jeder Stand wieder bei 1 anfängt. Der Imker
/// hat „jetzt neu nummerieren" gewählt — die gedruckten Etiketten mit der
/// alten Nummer gehören danach neu gedruckt, die Chips hängen an der
/// QR-Kennung und bleiben richtig.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final jetzt = DateTime(2026, 11, 2, 9);

  /// Eine Datenbank im Stand v23: Völker mit durchlaufenden Nummern.
  ///
  /// Zwei Stände, dazwischen gemischt angelegt — so sieht es auf dem Gerät
  /// aus, wenn der Imker zwischen Hausstand und Feldweg hin und her
  /// gearbeitet hat.
  Future<Database> v23() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 23));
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
    Future<void> volk(String id, int nummer, String ort, String platz,
        {int tag = 1}) async {
      await db.insert('hives', {
        'id': id,
        'number': nummer,
        'qr_id': 'qr-$id',
        'location': ort,
        'position': platz,
        'status': 'aktiv',
        'created_at': jetzt.add(Duration(days: tag)).toIso8601String(),
      });
    }

    await volk('h1', 1, 'Zuhause', 'Wirtschaftsstand');
    await volk('h2', 2, 'Feldweg', 'Wirtschaftsstand', tag: 2);
    await volk('h3', 3, 'Zuhause', 'Wirtschaftsstand', tag: 3);
    await volk('h4', 4, 'Zuhause', 'Ablegerstand', tag: 4);
    await volk('h5', 5, 'feldweg', ' Wirtschaftsstand ', tag: 5);
    return db;
  }

  Future<Map<String, int?>> nummern(Database db) async {
    final reihen = await db.query('hives', columns: ['id', 'number']);
    return {
      for (final r in reihen) r['id'] as String: r['number'] as int?,
    };
  }

  Future<Set<String>> tabellen(Database db) async {
    final reihen = await db
        .rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'");
    return reihen.map((r) => r['name'] as String).toSet();
  }

  test('vorher gibt es die Kürzel nicht – sonst prüft der Test nichts',
      () async {
    final db = await v23();
    expect(await tabellen(db), isNot(contains('place_shorts')));
    expect((await nummern(db)).values, [1, 2, 3, 4, 5]);
  });

  test('jeder Stand fängt wieder bei 1 an', () async {
    final db = await v23();

    await DatabaseService().upgradeForTests(db, 23);

    expect(await nummern(db), {
      'h1': 1, // Zuhause · Wirtschaftsstand
      'h2': 1, // Feldweg · Wirtschaftsstand
      'h3': 2, // Zuhause · Wirtschaftsstand
      'h4': 1, // Zuhause · Ablegerstand
      'h5': 2, // derselbe Feldweg, nur anders getippt
    });
  });

  test('die Reihenfolge am Stand bleibt die bisherige', () async {
    // Das Volk, das gestern die 1 war, steht nicht plötzlich hinter der 2.
    final db = await v23();

    await DatabaseService().upgradeForTests(db, 23);

    final danach = await nummern(db);
    expect(danach['h1']! < danach['h3']!, isTrue);
    expect(danach['h2']! < danach['h5']!, isTrue);
  });

  test('Völker ohne Ort zählen untereinander', () async {
    final db = await v23();
    await db.insert('hives', {
      'id': 'h6',
      'number': 6,
      'qr_id': 'qr-h6',
      'created_at': jetzt.add(const Duration(days: 6)).toIso8601String(),
    });
    await db.insert('hives', {
      'id': 'h7',
      'number': 7,
      'qr_id': 'qr-h7',
      'location': '  ',
      'created_at': jetzt.add(const Duration(days: 7)).toIso8601String(),
    });

    await DatabaseService().upgradeForTests(db, 23);

    final danach = await nummern(db);
    expect(danach['h6'], 1);
    expect(danach['h7'], 2, reason: 'Leerzeichen sind kein eigener Stand');
  });

  test('die Tabelle der Kürzel entsteht und ist leer', () async {
    final db = await v23();

    await DatabaseService().upgradeForTests(db, 23);

    expect(await tabellen(db), contains('place_shorts'));
    expect(await db.query('place_shorts'), isEmpty,
        reason: 'geraten wird nicht – die Kürzel tippt der Imker ein');
  });

  test('zweimal heraufziehen ändert die Nummern nicht', () async {
    final db = await v23();

    await DatabaseService().upgradeForTests(db, 23);
    final nachEinmal = await nummern(db);
    await DatabaseService().upgradeForTests(db, 23);

    expect(await nummern(db), nachEinmal);
  });

  test('ein eingetipptes Kürzel übersteht den zweiten Durchlauf', () async {
    final db = await v23();
    await DatabaseService().upgradeForTests(db, 23);
    await db.insert('place_shorts', {'name': 'Wirtschaftsstand', 'short': 'WS'});

    await DatabaseService().upgradeForTests(db, 23);

    expect((await db.query('place_shorts')).single['short'], 'WS');
  });

  test('ohne Völker-Tabelle läuft der Schritt durch', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 23));
    addTearDown(db.close);

    await DatabaseService().upgradeForTests(db, 23);

    expect(await tabellen(db), contains('place_shorts'));
  });

  test('ein frisch angelegtes Schema hat die Tabelle gleich', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(db.close);

    await DatabaseService().createSchemaForTests(db);

    expect(await tabellen(db), contains('place_shorts'));
  });
}
