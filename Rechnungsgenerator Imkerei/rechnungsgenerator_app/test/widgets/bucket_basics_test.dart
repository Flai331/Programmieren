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

    // Der Imker des anderen Eimers und die eigene Imkerei stehen als
    // Vorschläge da – getippt werden muss der Name nicht.
    expect(find.widgetWithText(ActionChip, 'Imkerei Otte'), findsOneWidget,
        reason: 'die eigene Imkerei steht oben');
    expect(find.widgetWithText(ActionChip, 'Imkerei Degen'), findsOneWidget,
        reason: 'der Imker aus dem anderen Eimer');

    await tester.tap(find.text('Gekauft'));
    await tester.pump();
    // Das Datum heißt jetzt anders – noch im Blatt, vor dem Speichern.
    expect(find.textContaining('Kaufdatum: 14.07.2026'), findsOneWidget);

    await tester.tap(find.widgetWithText(ActionChip, 'Imkerei Degen'));
    await tester.pump();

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
    expect(eimer.filledKg, 25, reason: 'die Einwaage rührt das Blatt nicht an');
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

    await tester.enterText(
        find.widgetWithText(TextField, 'Was ist das für Honig?'),
        'Reste vom Abfüllen');
    await tester.pump();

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
}
