import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/widgets/name_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Auswahl hinter einem Freitextfeld – am Bildschirm.
///
/// Was der Dienst kann, steht in `name_list_test`. Hier steht, dass man es
/// mit dem Finger erreicht: tippen legt an, der Stift benennt überall um,
/// und der Mülleimer bleibt zu, solange ein Volk den Namen trägt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 5, 2, 9);

  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    return db;
  }

  Future<void> volk(String id, String ort) =>
      datenbank.insertHive(HiveModel(
        id: id,
        number: int.parse(id.substring(1)),
        qrId: 'hive-$id',
        location: ort,
        createdAt: jetzt,
      ));

  Future<void> schild(Database db, String ort) => db.insert('scan_codes', {
        'id': 'c-$ort',
        'value': 'beebrain:ort:$ort',
        'source': 'qr',
        'kind': ScanKinds.place,
        'target': ort,
        'created_at': jetzt.toIso8601String(),
      });

  /// Wartet, bis etwas da ist – und lässt danach die Animation auslaufen.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: ${warum ?? finder.toString()}');
  }

  /// Ein Bildschirm mit nichts als dem Feld. Der gewählte Name steht
  /// darunter, damit der Test ihn ohne Blick in die Daten sieht.
  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    String? gewaehlt;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(
        builder: (ctx, setLocal) => Scaffold(
          body: Column(
            children: [
              NamePickerField(
                feld: NameFields.hiveLocation,
                wert: gewaehlt,
                decoration: const InputDecoration(labelText: 'Standort'),
                onChanged: (wert) => setLocal(() => gewaehlt = wert),
              ),
              Text('gewählt: ${gewaehlt ?? '—'}'),
            ],
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  /// Die Auswahl aufmachen und warten, bis die Namen da sind.
  Future<void> auswahlAuf(WidgetTester tester) async {
    await tester.tap(find.text('Standort'));
    await wartenAuf(
        tester, find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        warum: 'die Auswahl');
  }

  testWidgets('ein neuer Name wird getippt und übernommen', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await auswahlAuf(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'Suchen oder neu tippen'), 'Wiesenweg');
    await tester.pump();
    await tester.tap(find.text('„Wiesenweg" übernehmen'));
    await wartenAuf(tester, find.text('gewählt: Wiesenweg'),
        warum: 'der neue Name im Feld');
  });

  testWidgets('ein vorhandener Name steht in der Liste', (tester) async {
    await tester.runAsync(seede);
    await tester.runAsync(() => volk('v1', 'Hausstand'));
    await oeffne(tester);
    await auswahlAuf(tester);

    await wartenAuf(tester, find.text('Hausstand'), warum: 'der Ort des Volkes');
    // Schon vorhanden heißt: kein „übernehmen" mehr, nur die Zeile.
    await tester.enterText(
        find.widgetWithText(TextField, 'Suchen oder neu tippen'), 'hausstand');
    await tester.pump();
    expect(find.text('„hausstand" übernehmen'), findsNothing,
        reason: 'Groß und klein ist derselbe Ort');

    await tester.tap(find.text('Hausstand'));
    await wartenAuf(tester, find.text('gewählt: Hausstand'));
  });

  testWidgets('der Stift benennt das Volk und das Schild um',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await tester.runAsync(() => volk('v1', 'Hausstand'));
    await tester.runAsync(() => schild(db, 'Hausstand'));
    await oeffne(tester);
    await auswahlAuf(tester);
    await wartenAuf(tester, find.text('Hausstand'));

    await tester.tap(find.byTooltip('Umbenennen'));
    await wartenAuf(tester, find.text('Umbenennen'), warum: 'der Dialog');
    await tester.enterText(
        find.widgetWithText(TextField, 'Standort'), 'Stand am Haus');
    await tester.tap(find.widgetWithText(TextButton, 'Übernehmen'));

    // Vorher steht da, was es trifft: ein Volk und ein Schild.
    await wartenAuf(tester, find.text('Überall umbenennen?'),
        warum: 'die Rückfrage');
    expect(find.textContaining('1 Volk'), findsOneWidget);
    expect(find.textContaining('1 Schild'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Umbenennen'));

    await wartenAuf(tester, find.text('Stand am Haus'),
        warum: 'der neue Name in der Liste');

    final voelker = await tester.runAsync(() => db.query('hives'));
    expect(voelker!.single['location'], 'Stand am Haus');
    final schilder = await tester.runAsync(() => db.query('scan_codes'));
    expect(schilder!.single['target'], 'Stand am Haus',
        reason: 'das gedruckte Schild zeigt sonst ins Leere');
  });

  testWidgets('der Mülleimer bleibt zu, solange ein Volk dort steht',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await tester.runAsync(() => volk('v1', 'Hausstand'));
    await oeffne(tester);
    await auswahlAuf(tester);
    await wartenAuf(tester, find.text('Hausstand'));

    await tester.tap(find.byTooltip('Löschen'));
    await wartenAuf(tester, find.textContaining('steht noch an'),
        warum: 'der Hinweis');
    expect(find.textContaining('1 Volk'), findsOneWidget);
    await tester.tap(find.text('Verstanden'));
    await tester.pump(const Duration(milliseconds: 400));

    final voelker = await tester.runAsync(() => db.query('hives'));
    expect(voelker!.single['location'], 'Hausstand',
        reason: 'ein Volk verliert seinen Standort nicht beim Aufräumen');
  });

  testWidgets('einen Namen, den nur ein Schild trägt, nimmt der Mülleimer',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await tester.runAsync(() => schild(db, 'Wärmeschrank'));
    await oeffne(tester);
    await auswahlAuf(tester);
    await wartenAuf(tester, find.text('Wärmeschrank'));

    await tester.tap(find.byTooltip('Löschen'));
    await wartenAuf(tester, find.text('Löschen?'), warum: 'die Rückfrage');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Löschen'));
    await wartenAuf(tester, find.textContaining('Noch keinen Namen vergeben'),
        warum: 'die leere Liste');

    final schilder = await tester.runAsync(() => db.query('scan_codes'));
    expect(schilder, isEmpty, reason: 'nur das Schild war da, und es geht weg');
  });
}
