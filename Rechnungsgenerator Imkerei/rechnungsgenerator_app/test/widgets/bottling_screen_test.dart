import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/bottling_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Abfüllplatz am Aufkleber.
///
/// Was hier geprüft wird, ist die Auswahl: Welche Eimer darf der Imker
/// antippen, und in welcher Reihenfolge stehen sie da? Ein Eimer, der nicht
/// abzufüllen ist, soll gar nicht erst dastehen – ein Antippen, das nur
/// erklärt, warum nicht, ist am Abfüllplatz kein Angebot. Und der Eimer, der
/// an diesem Aufkleber steht, steht oben: den hat der Imker in der Hand.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  HoneyBucketModel eimer({
    required String id,
    required String code,
    required int number,
    String variety = HoneyVarieties.summer,
    String state = HoneyStates.readyToBottle,
    double filledKg = 25,
    String? location,
    String? position,
  }) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: number,
        variety: variety,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: filledKg,
        state: state,
        location: location,
        position: position,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  Future<Database> seede({bool mitEimern = true}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    if (!mitEimern) return db;

    // Steht im Keller – muss zum Abfüllen hergetragen werden.
    await datenbank.insertHoneyBucket(eimer(
        id: 'b1',
        code: 'SO-26-042',
        number: 42,
        location: 'Keller',
        position: 'Regal 1'));
    // Steht am Abfüllplatz selbst.
    await datenbank.insertHoneyBucket(eimer(
        id: 'b2',
        code: 'RA-26-041',
        number: 41,
        variety: HoneyVarieties.rape,
        location: 'Abfüllplatz'));
    // Futterhonig: geht nicht in Gläser.
    await datenbank.insertHoneyBucket(eimer(
        id: 'b3',
        code: 'LI-26-040',
        number: 40,
        state: HoneyStates.feedHoney));
    // Nichts drin: nichts abzufüllen.
    await datenbank.insertHoneyBucket(eimer(
        id: 'b4', code: 'AK-26-039', number: 39, filledKg: 0));
    return db;
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 1800);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
        const MaterialApp(home: BottlingScreen(place: 'Abfüllplatz')));
    // Der Bildschirm liest erst die Eimer – das braucht echte Zeitscheiben.
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('nur Eimer, aus denen abgefüllt werden kann', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.textContaining('SO-26-042'), findsOneWidget);
    expect(find.textContaining('RA-26-041'), findsOneWidget);
    expect(find.textContaining('LI-26-040'), findsNothing,
        reason: 'Futterhonig geht nicht in Gläser');
    expect(find.textContaining('AK-26-039'), findsNothing,
        reason: 'ein leerer Eimer hat nichts zu geben');
    expect(find.textContaining('2 Eimer haben noch Inhalt'), findsOneWidget);
  });

  testWidgets('der Eimer an diesem Aufkleber steht oben', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    final hier = tester.getTopLeft(find.textContaining('RA-26-041')).dy;
    final keller = tester.getTopLeft(find.textContaining('SO-26-042')).dy;
    expect(hier, lessThan(keller),
        reason: 'den Eimer am Platz hat der Imker in der Hand');
  });

  testWidgets('neben jedem Eimer steht, wo er steht', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);

    expect(find.text('25 kg von 25 kg · hier'), findsOneWidget,
        reason: 'beim Eimer am Platz genügt „hier"');
    expect(find.text('25 kg von 25 kg · steht: Keller · Regal 1'),
        findsOneWidget,
        reason: 'bei allen anderen steht der Platz dabei');
  });

  testWidgets('der Aufkleber darf am Regal hängen, nicht am Raum',
      (tester) async {
    await tester.runAsync(() async {
      await seede();
      // „Abfüllplatz" ist hier der Platz **im** Keller und nicht der Ort.
      // Beides zählt, wie überall am Eimer: beschriftet wird im Zweifel
      // der Platz, an dem der Aufkleber klebt.
      await datenbank.insertHoneyBucket(eimer(
          id: 'b5',
          code: 'BL-26-038',
          number: 38,
          location: 'Keller',
          position: 'Abfüllplatz'));
    });
    await oeffne(tester);

    expect(find.text('25 kg von 25 kg · hier'), findsNWidgets(2),
        reason: 'der Eimer am Platz steht genauso „hier"');
    final amPlatz = tester.getTopLeft(find.textContaining('BL-26-038')).dy;
    final keller = tester.getTopLeft(find.textContaining('SO-26-042')).dy;
    expect(amPlatz, lessThan(keller));
  });

  testWidgets('ohne Eimer verspricht der Bildschirm nichts', (tester) async {
    await tester.runAsync(() => seede(mitEimern: false));
    await oeffne(tester);

    expect(find.textContaining('Kein Eimer hat noch Honig drin'),
        findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });
}
