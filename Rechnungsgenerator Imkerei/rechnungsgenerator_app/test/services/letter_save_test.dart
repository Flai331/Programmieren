import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Einen Brief speichern und wiederfinden.
///
/// Der Brief ließ sich nicht speichern: `toMap` legte zwei Dart-`bool` in
/// die Zeile, und sqflite nimmt nur Zahlen, Text und `null` – es brach mit
/// „Invalid argument: true" ab. Gelesen wurden dieselben Spalten als
/// `bool?`, was aus SQLite immer `null` ist: die Einstellung kam auch nie
/// zurück. Beide Richtungen stehen hier fest.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 12, 3, 10);

  Future<void> leereDatenbank() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
  }

  LetterModel brief({
    bool falzmarken = true,
    bool lochmarke = true,
    String ort = 'Soltau',
  }) =>
      LetterModel(
        id: 'b1',
        letterForm: 'B',
        location: ort,
        subject: 'Zur Honigprobe',
        body: 'Guten Tag,\n\nder Honig ist unterwegs.',
        showFoldMarks: falzmarken,
        showPunchMark: lochmarke,
        createdAt: jetzt,
      );

  test('speichern und wieder lesen', () async {
    await leereDatenbank();

    await datenbank.insertLetter(brief());

    final gelesen = await datenbank.getLetter('b1');
    expect(gelesen, isNotNull, reason: 'der Brief muss ankommen');
    expect(gelesen!.subject, 'Zur Honigprobe');
    expect(gelesen.location, 'Soltau');
    expect(gelesen.showFoldMarks, isTrue);
    expect(gelesen.showPunchMark, isTrue);
  });

  test('Falzmarken aus bleiben aus', () async {
    await leereDatenbank();

    await datenbank.insertLetter(brief(falzmarken: false, lochmarke: false));

    final gelesen = await datenbank.getLetter('b1');
    expect(gelesen!.showFoldMarks, isFalse,
        reason: 'wer die Marken abwählt, will sie nicht auf dem Ausdruck');
    expect(gelesen.showPunchMark, isFalse);
  });

  test('ändern und speichern', () async {
    await leereDatenbank();
    await datenbank.insertLetter(brief());

    await datenbank.updateLetter(
        brief(falzmarken: false, ort: 'Hamburg').copyWith(status: 'sent'));

    final gelesen = await datenbank.getLetter('b1');
    expect(gelesen!.showFoldMarks, isFalse);
    expect(gelesen.showPunchMark, isTrue);
    expect(gelesen.location, 'Hamburg');
    expect(gelesen.status, 'sent');
  });

  test('ein Brief aus der Zeit vor der Spalte hat die Marken an', () async {
    await leereDatenbank();
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(db.close);

    // Die Spalten fehlen in der Zeile ganz – wie bei einem alten Gerät.
    final roh = brief().toMap()
      ..remove('show_fold_marks')
      ..remove('show_punch_mark');
    final alt = LetterModel.fromMap(roh);

    expect(alt.showFoldMarks, isTrue,
        reason: 'Falzmarken waren immer an, also bleiben sie an');
    expect(alt.showPunchMark, isTrue);
  });

  test('in der Liste steht er auch', () async {
    await leereDatenbank();
    await datenbank.insertLetter(brief(falzmarken: false));

    final alle = await datenbank.getAllLetters();
    expect(alle, hasLength(1));
    expect(alle.single.showFoldMarks, isFalse);
  });
}
