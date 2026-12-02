import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/camera_scan_screen.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/screens/scan_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Vom Sucher zum Blatt — **ein** Weg, nicht zwei.
///
/// Der Sucher liest nur. Was aus einem Code wird, entscheidet weiter das
/// Scan-Blatt: dieselbe Reihenfolge, dieselbe Rückfrage, dasselbe
/// Öffnen wie beim Foto und beim Chip. Diese Tests halten genau das
/// fest, denn es ist die Stelle, an der sich ein zweiter Weg
/// einschleichen würde — und ein zweiter Weg heißt irgendwann zwei
/// verschiedene Antworten auf denselben Code.
///
/// Die Kamera kommt nicht vor: Der Sucher gibt über eine Naht einen Code
/// zurück, als hätte er ihn gelesen.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 19));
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

    await datenbank.insertHoneyBucket(HoneyBucketModel(
      id: 'b1',
      code: 'SO-26-042',
      number: 42,
      variety: HoneyVarieties.summer,
      harvestDate: DateTime(2026, 7, 14),
      bucketSizeKg: 25,
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      location: 'Keller Regal B3',
      createdAt: DateTime(2026, 7, 14, 18),
    ));
  }

  tearDown(() {
    CameraScanScreen.trefferOverride = null;
    CameraScanScreen.kameraOverride = null;
    CameraScanScreen.startOverride = null;
  });

  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 150; i++) {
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

  Future<void> oeffne(WidgetTester tester, {bool sofort = false}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
        MaterialApp(home: ScanScreen(startInViewfinder: sofort)));
    await tester.pump();
  }

  testWidgets('Der Scan-Knopf springt gleich in den Sucher', (tester) async {
    await tester.runAsync(seede);
    // Keine Kamera im Gerät: Dann steht im Sucher die Absage — und dass
    // sie überhaupt da ist, beweist, dass er aufgegangen ist.
    CameraScanScreen.kameraOverride = () async => null;
    await oeffne(tester, sofort: true);

    await wartenAuf(tester, find.textContaining('keine Kamera'),
        warum: 'der Sucher');
  });

  testWidgets('„Scannen" auf dem Start-Bildschirm führt in den Sucher',
      (tester) async {
    await tester.runAsync(seede);
    // Der Weg, den der Imker wirklich geht: Start-Bildschirm, ein Druck.
    // Geprüft wird hier nicht das Blatt, sondern die Verdrahtung am
    // Knopf — ohne diesen Test bliebe unbemerkt, wenn „Scannen" wieder
    // nur das Blatt aufmacht.
    CameraScanScreen.kameraOverride = () async => null;
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await wartenAuf(tester, find.text('Scannen'), warum: 'der Scan-Knopf');

    await tester.tap(find.text('Scannen'));
    await wartenAuf(tester, find.textContaining('keine Kamera'),
        warum: 'der Sucher — nicht das Blatt');
  });

  testWidgets('Ohne diesen Knopf bleibt das Blatt stehen', (tester) async {
    await tester.runAsync(seede);
    CameraScanScreen.kameraOverride = () async => null;
    await oeffne(tester);

    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('keine Kamera'), findsNothing);
    expect(find.text('Kamera'), findsOneWidget,
        reason: 'Der Weg in den Sucher steht hier als Knopf.');
  });

  testWidgets('Ein gelesener Eimer-Code öffnet den Eimer', (tester) async {
    await tester.runAsync(seede);
    CameraScanScreen.trefferOverride = 'SO-26-042';
    await oeffne(tester, sofort: true);

    // Kein zweiter Weg: Das Blatt schlägt den Code mit derselben
    // Reihenfolge nach wie beim Foto und macht den Eimer auf.
    await wartenAuf(tester, find.text('Stammdaten ändern'),
        warum: 'der Eimer-Bildschirm');
  });

  testWidgets('Was gelesen wurde, steht im Wortlaut da', (tester) async {
    await tester.runAsync(seede);
    CameraScanScreen.trefferOverride = 'SO-26-042';
    await oeffne(tester, sofort: true);
    await wartenAuf(tester, find.text('Stammdaten ändern'));

    // Zurück auf das Blatt: Dort steht, was der Sucher gelesen hat.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.textContaining('Aus dem Sucher gelesen: SO-26-042'),
        findsOneWidget);
  });

  testWidgets('Ein unbekannter Code führt zur Rückfrage, nicht ins Leere',
      (tester) async {
    await tester.runAsync(seede);
    CameraScanScreen.trefferOverride = '22106048005278080651000410060019 00';
    await oeffne(tester, sofort: true);

    await wartenAuf(tester, find.text('Wozu gehört diese Nummer?'),
        warum: 'die Rückfrage — dieselbe wie beim Chip');
  });

  testWidgets('Und die Zuordnung aus dem Sucher gilt auch danach',
      (tester) async {
    await tester.runAsync(seede);
    CameraScanScreen.trefferOverride = 'fremder-aufkleber-7';
    await oeffne(tester, sofort: true);

    await wartenAuf(tester, find.text('Wozu gehört diese Nummer?'));
    await tester.tap(find.text('Eimer'));
    await wartenAuf(tester, find.text('Welcher Eimer?'));
    await tester.tap(find.text('SO-26-042'));
    await wartenAuf(tester, find.text('✓ Gemerkt: Eimer SO-26-042'));

    final treffer = await tester.runAsync(() => ScanService()
        .resolve('fremder-aufkleber-7', source: ScanSources.qr)) as ScanHit;
    expect(treffer.kind, ScanKinds.bucket);
    expect(treffer.bucket?.code, 'SO-26-042');
  });
}
