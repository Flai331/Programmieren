import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Schritt auf v21 — auf einer Datenbank, die schon Daten trägt.
///
/// Dazu kommt eine Tabelle: `stored_files` für die Dateien, die der Imker
/// selbst hinterlegt. Angefasst wird nichts.
///
/// Auf seinem Gerät liegt die Datenbank mit allem drin. Ein Schritt, der
/// eine bestehende Zeile anfasst oder beim zweiten Durchlauf abbricht,
/// wäre dort nicht zu bemerken und nicht zurückzunehmen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  /// Eine Datenbank im Stand v20 — mit einer Einnahme, die bleiben muss.
  Future<Database> v20() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 20));
    addTearDown(db.close);
    await db.execute(DatabaseService.cashEntriesTableSql);
    await db.insert('cash_entries', {
      'id': 'e1',
      'date': DateTime(2026, 7, 4).toIso8601String(),
      'amount': 182.5,
      'source': CashSources.cash,
      'note': 'Markt Samstag',
      'created_at': DateTime(2026, 7, 4, 19).toIso8601String(),
    });
    return db;
  }

  Future<bool> gibtEs(Database db, String tabelle) async {
    final reihen = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        [tabelle]);
    return reihen.isNotEmpty;
  }

  Future<Set<String>> spalten(Database db, String tabelle) async {
    final reihen = await db.rawQuery('PRAGMA table_info($tabelle)');
    return reihen.map((r) => r['name'] as String).toSet();
  }

  test('vorher fehlt die Tabelle – sonst prüft der Test nichts', () async {
    final db = await v20();
    expect(await gibtEs(db, 'stored_files'), isFalse);
  });

  test('stored_files entsteht, und zwar leer', () async {
    final db = await v20();

    await DatabaseService().upgradeForTests(db, 20);

    expect(await gibtEs(db, 'stored_files'), isTrue);
    expect(await spalten(db, 'stored_files'), {
      'id',
      'name',
      'folder',
      'file_name',
      'mime',
      'size_bytes',
      'note',
      'created_at',
    });
    expect(await db.query('stored_files'), isEmpty,
        reason: 'niemand hat je eine Datei hinterlegt');
  });

  test('was vorher da war, bleibt stehen', () async {
    final db = await v20();

    await DatabaseService().upgradeForTests(db, 20);

    final eintrag =
        CashEntryModel.fromMap((await db.query('cash_entries')).single);
    expect(eintrag.amount, 182.5);
    expect(eintrag.note, 'Markt Samstag');
  });

  test('eine Datei lässt sich danach schreiben und lesen', () async {
    final db = await v20();
    await DatabaseService().upgradeForTests(db, 20);

    final datei = StoredFileModel(
      id: 'd1',
      name: 'Preisliste 2027.pdf',
      folder: FileFolders.printTemplates,
      fileName: 'abc-123.pdf',
      mime: 'application/pdf',
      sizeBytes: 4096,
      note: 'von Etikettendruck Müller',
      createdAt: DateTime(2026, 11, 2),
    );
    await db.insert('stored_files', datei.toMap());

    final gelesen =
        StoredFileModel.fromMap((await db.query('stored_files')).single);
    expect(gelesen.name, 'Preisliste 2027.pdf');
    expect(gelesen.folder, 'Druckvorlagen');
    expect(gelesen.fileName, 'abc-123.pdf');
    expect(gelesen.sizeBytes, 4096);
  });

  test('zweimal heraufziehen tut nichts', () async {
    // CREATE TABLE ohne IF NOT EXISTS bricht beim zweiten Mal ab – das
    // stünde auf seinem Gerät mitten im Start.
    final db = await v20();

    await DatabaseService().upgradeForTests(db, 20);
    await db.insert('stored_files', {
      'id': 'd1',
      'name': 'a.pdf',
      'folder': 'Sonstiges',
      'file_name': 'abc.pdf',
      'size_bytes': 1,
      'created_at': DateTime(2026, 11, 2).toIso8601String(),
    });
    await DatabaseService().upgradeForTests(db, 20);

    expect(await db.query('stored_files'), hasLength(1),
        reason: 'der zweite Durchlauf hat die Datei nicht weggeworfen');
  });

  test('ein Gerät von ganz früher kommt in einem Zug mit', () async {
    // Wer die App seit v12 nicht geöffnet hat, läuft alle Schritte auf
    // einmal durch. Die Ablage muss am Ende auch dann dastehen.
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 12));
    addTearDown(db.close);

    await DatabaseService().upgradeForTests(db, 12);

    expect(await gibtEs(db, 'stored_files'), isTrue);
  });
}
