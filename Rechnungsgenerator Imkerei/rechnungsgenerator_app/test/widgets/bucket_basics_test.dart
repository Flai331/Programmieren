import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Blatt „Stammdaten ändern" am Eimer.
///
/// Der Beweis dieser Stufe: die Herkunft lässt sich nachträglich setzen, und
/// der Code auf dem Eimer bleibt dabei stehen. Er ist mit Permanentmarker im
/// Keller aufgeschrieben – ein Code, der sich beim Ändern des Datums
/// mitverschiebt, passt nicht mehr zu dem, was in der Hand liegt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  /// Ein Eimer, wie er aus der Zeit vor der Herkunft stammt: `origin` leer.
  Future<Database> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 12));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();

    // Eine Firma: ihr Name ist der oberste Imker-Vorschlag. Die Pflichtfelder
    // stehen mit, sonst liest das Modell die Zeile nicht.
    await db.insert('companies', {
      'id': 'firma-1',
      'name': 'Imkerei Otte',
      'email': 'post@example.org',
      'street': 'Dorfstraße 1',
      'city': 'Beispieldorf',
      'zipcode': '12345',
      'phone': '0123 456',
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
    });

    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 7, 14, 18),
    ));
    // Ein zweiter Eimer mit Imker – dessen Name muss als Vorschlag kommen.
    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'b2',
      code: 'RA-26-041',
      number: 41,
      variety: HoneyVarieties.rape,
      origin: HoneyOrigins.bought,
      beekeeper: 'Imkerei Degen',
      harvestDate: DateTime(2026, 5, 2),
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      createdAt: DateTime(2026, 5, 2),
    ));
    return db;
  }

  /// Wartet, bis etwas da ist – und lässt danach die Animation auslaufen.
  ///
  /// Ohne das Auslaufen steht der Bildschirm noch schräg im Seitenwechsel:
  /// gefunden wird der Knopf dann schon, getroffen aber nicht, weil er noch
  /// hundert Pixel neben seinem Platz liegt.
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

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(MaterialApp(
      navigatorKey: schluessel,
      home: const Scaffold(body: Text('Honiglager')),
    ));
    schluessel.currentState!.push(MaterialPageRoute(
      builder: (_) => const HoneyBucketScreen(bucketId: 'b1'),
    ));

    await wartenAuf(tester, find.text('Stammdaten ändern'),
        warum: 'der Weg zu den Stammdaten');
  }

  testWidgets('der Kopf nennt die Herkunft, nicht nur das Datum',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    // Ein Eimer ohne Eintrag ist einer, den der Imker selbst geschleudert
    // hat – das Feld hieß früher „Schleuderdatum".
    expect(find.text('Geschleudert · 14.07.2026'), findsOneWidget);
    expect(find.text('Schleuderdatum'), findsOneWidget,
        reason: 'so heißt das Datum in der Stammdaten-Liste');
    expect(find.text('Kaufdatum'), findsNothing);
  });

  testWidgets('Herkunft und Imker ändern – der Code bleibt', (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    await tester.tap(find.text('Stammdaten ändern'));
    await wartenAuf(tester, find.text('Gekauft'), warum: 'das Blatt');

    await tester.tap(find.text('Gekauft'));
    await tester.pump();
    // Das Datum heißt jetzt anders – noch im Blatt, vor dem Speichern.
    expect(find.textContaining('Kaufdatum: 14.07.2026'), findsOneWidget);

    // Das Imker-Feld öffnet die Auswahl: der Imker des anderen Eimers steht
    // darin, und die eigene Imkerei auch – getippt werden muss nichts.
    await tester.tap(find.text('Imker'));
    await wartenAuf(tester, find.text('Imkerei Degen'),
        warum: 'die Namen aus den Eimern');
    expect(find.text('Imkerei Otte'), findsOneWidget,
        reason: 'die eigene Imkerei steht mit in der Auswahl');

    await tester.tap(find.text('Imkerei Degen'));
    await wartenAuf(tester, find.widgetWithText(ElevatedButton, 'Speichern'),
        warum: 'das Blatt nach der Auswahl');

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.text('Gekauft von Imkerei Degen · 14.07.2026'),
        warum: 'die neue Kopfzeile');

    final reihe = await tester
        .runAsync(() => db.query('honey_buckets', where: 'id = ?',
            whereArgs: ['b1']));
    final eimer = HoneyBucketModel.fromMap(reihe!.single);
    expect(eimer.origin, HoneyOrigins.bought);
    expect(eimer.beekeeper, 'Imkerei Degen');
    expect(eimer.code, 'SO-26-042',
        reason: 'der Code steht mit Stift auf dem Eimer im Keller');
    expect(eimer.filledKg, 25,
        reason: 'im Feld stand dieselbe Zahl – also ändert sich nichts');
    expect(eimer.variety, HoneyVarieties.summer);
  });

  testWidgets('bei Sonstiges fragt das Blatt nach dem freien Namen',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await oeffne(tester);

    await tester.tap(find.text('Stammdaten ändern'));
    await wartenAuf(tester, find.text('Sonstiges'), warum: 'das Blatt');

    expect(find.text('Was ist das für Honig?'), findsNothing,
        reason: 'solange die Herkunft nicht „Sonstiges" ist, kein Feld');

    await tester.tap(find.text('Sonstiges'));
    await tester.pump();
    expect(find.text('Was ist das für Honig?'), findsOneWidget);

    // Auch der freie Name kommt aus der Auswahl: was auf keine Zeile passt,
    // steht darunter zum Übernehmen.
    await tester.tap(find.text('Was ist das für Honig?'));
    await wartenAuf(tester, find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        warum: 'die Auswahl');
    await tester.enterText(
        find.widgetWithText(TextField, 'Suchen oder neu tippen'),
        'Reste vom Abfüllen');
    await tester.pump();
    await tester.tap(find.text('„Reste vom Abfüllen" übernehmen'));
    await wartenAuf(tester, find.widgetWithText(ElevatedButton, 'Speichern'),
        warum: 'das Blatt nach der Auswahl');

    await tester.tap(find.widgetWithText(ElevatedButton, 'Speichern'));
    await wartenAuf(tester, find.textContaining('Reste vom Abfüllen'),
        warum: 'der freie Name im Kopf');

    final reihe = await tester.runAsync(() =>
        db.query('honey_buckets', where: 'id = ?', whereArgs: ['b1']));
    final eimer = HoneyBucketModel.fromMap(reihe!.single);
    expect(eimer.originKey, HoneyOrigins.other);
    expect(eimer.originName, 'Reste vom Abfüllen');
    expect(eimer.originLabel, 'Reste vom Abfüllen',
        reason: '„Sonstiges" allein sagt nichts über den Eimer');
  });

  // ── Das Gewicht ─────────────────────────────────────────────────
  //
  // Sein Satz: „Ich will nachträglich noch was am Gewicht usw. eines Eimers
  // ändern." Der Eimer stand mit Tara auf der Waage – und die Zahl stand
  // danach für immer falsch da.

  /// 20 kg aus dem Eimer in Gläser, damit die Grenze eine ist.
  Future<void> abgefuellt(WidgetTester tester, Database db) async {
    await tester.runAsync(() => db.insert('honey_bucket_events', {
          'id': 'a1',
          'bucket_id': 'b1',
          'date': DateTime(2026, 8, 1).toIso8601String(),
          'kind': HoneyEventKinds.bottling,
          'removed_kg': 20.0,
          'jar_count': 40,
          'created_at': DateTime(2026, 8, 1).toIso8601String(),
        }));
  }

  testWidgets('die drei Zahlen stehen im Blatt, mit den Werten des Eimers',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    await tester.tap(find.text('Stammdaten ändern'));
    await wartenAuf(tester, find.text('Gewicht'), warum: 'das Blatt');

    expect(find.text('Einwaage (kg)'), findsOneWidget);
    expect(find.text('Gebinde (kg)'), findsOneWidget);
    expect(find.text('Wassergehalt (%)'), findsOneWidget);
    // Einwaage und Gebinde stehen beide auf 25 – vorbelegt, nicht leer.
    expect(find.widgetWithText(TextField, '25'), findsNWidgets(2));
  });

  testWidgets('die Einwaage berichtigen – der Inhalt zieht mit',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await abgefuellt(tester, db);
    await oeffne(tester);

    await tester.tap(find.text('Stammdaten ändern'));
    await wartenAuf(tester, find.text('Gewicht'), warum: 'das Blatt');

    final feld = find.widgetWithText(TextField, 'Einwaage (kg)');
    await tester.ensureVisible(feld);
    await tester.enterText(feld, '23,4');
    await tester.pump();

    // Die Zeile, die diesen Abschnitt verantwortbar macht: was die neue
    // Zahl für den Inhalt bedeutet, noch vor dem Speichern.
    expect(find.textContaining('Schon heraus: 20 kg'), findsOneWidget);
    expect(find.textContaining('mit 3,4 kg gerechnet'), findsOneWidget);

    final speichern = find.widgetWithText(ElevatedButton, 'Speichern');
    await tester.ensureVisible(speichern);
    await tester.tap(speichern);
    await wartenAuf(tester, find.text('23,4 kg'),
        warum: 'die neue Einwaage in der Honig-Liste');

    final reihe = await tester.runAsync(() =>
        db.query('honey_buckets', where: 'id = ?', whereArgs: ['b1']));
    expect(HoneyBucketModel.fromMap(reihe!.single).filledKg, 23.4);

    // Und es steht im Verlauf, mit alter und neuer Zahl.
    final zeilen = await tester.runAsync(() => db.query(
        'honey_bucket_events',
        where: 'kind = ?',
        whereArgs: [HoneyEventKinds.correction]));
    expect(zeilen!.single['note'], contains('25 kg'));
    expect(zeilen.single['note'], contains('23,4 kg'));
  });

  testWidgets('eine zu kleine Einwaage wird abgewiesen, ohne zuzuklappen',
      (tester) async {
    final db = await tester.runAsync(seede) as Database;
    await abgefuellt(tester, db);
    await oeffne(tester);

    await tester.tap(find.text('Stammdaten ändern'));
    await wartenAuf(tester, find.text('Gewicht'), warum: 'das Blatt');

    final feld = find.widgetWithText(TextField, 'Einwaage (kg)');
    await tester.ensureVisible(feld);
    await tester.enterText(feld, '10');
    await tester.pump();

    final speichern = find.widgetWithText(ElevatedButton, 'Speichern');
    await tester.ensureVisible(speichern);
    await tester.tap(speichern);
    await tester.pump(const Duration(milliseconds: 400));

    // Der Satz steht am Feld, und das Blatt bleibt offen: Wer sich
    // vertippt hat, soll die Zahl ändern können und nicht von vorn
    // anfangen müssen.
    expect(find.textContaining('Weniger kann die Einwaage nicht'),
        findsOneWidget);
    expect(find.text('Gewicht'), findsOneWidget,
        reason: 'das Blatt ist noch offen');

    final reihe = await tester.runAsync(() =>
        db.query('honey_buckets', where: 'id = ?', whereArgs: ['b1']));
    expect(HoneyBucketModel.fromMap(reihe!.single).filledKg, 25,
        reason: 'abgewiesen heißt: nichts geschrieben');
  });
}
