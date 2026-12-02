import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/scan_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/nfc_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Weg vom unbekannten Chip zum Eimer — einmal fragen, dann nie wieder.
///
/// Sein Chip ist fabrikneu: IsoDep und NfcA, kein NDEF, kein Inhalt. Lesbar
/// ist davon die Nummer `04:4B:42:FA:33:1F:90`, und die sagt für sich
/// genommen nichts. Genau dafür ist die Rückfrage da — und dafür, dass es
/// bei **einer** bleibt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const nummer = '04:4B:42:FA:33:1F:90';

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<Database> seede() async {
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
    return db;
  }

  /// Warten, bis etwas da ist. `pumpAndSettle` taugt nicht: Solange gelesen
  /// wird, dreht sich ein `CircularProgressIndicator`, und eine laufende
  /// Animation kommt nie zur Ruhe.
  Future<void> wartenAuf(WidgetTester tester, Finder finder,
      {String? warum}) async {
    for (var i = 0; i < 120; i++) {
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
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: ScanScreen()));
    await tester.pump();
  }

  /// Den Chip anlegen: NFC ist bereit, und die Naht liefert seine Lesung.
  void chipBereit() {
    NfcService.stateOverride = NfcState.bereit;
    NfcService.readingOverride = const NfcChipReading(
      id: nummer,
      techniken: ['android.nfc.tech.IsoDep', 'android.nfc.tech.NfcA'],
    );
  }

  tearDown(() {
    NfcService.stateOverride = null;
    NfcService.readingOverride = null;
  });

  testWidgets('eine unbekannte Nummer führt zur Rückfrage', (tester) async {
    await tester.runAsync(seede);
    chipBereit();
    await oeffne(tester);

    await tester.tap(find.text('NFC lesen'));
    await wartenAuf(tester, find.text('Wozu gehört diese Nummer?'),
        warum: 'die Rückfrage');

    // Die drei Wege stehen da, und die Nummer steht dabei: Wer zuordnet,
    // soll sehen, was er zuordnet.
    expect(find.text('Volk'), findsOneWidget);
    expect(find.text('Eimer'), findsOneWidget);
    expect(find.text('Ort'), findsOneWidget);
    expect(find.textContaining(nummer), findsWidgets);
  });

  testWidgets('nach der Zuordnung öffnet derselbe Scan direkt den Eimer',
      (tester) async {
    await tester.runAsync(seede);
    chipBereit();
    await oeffne(tester);

    await tester.tap(find.text('NFC lesen'));
    await wartenAuf(tester, find.text('Wozu gehört diese Nummer?'),
        warum: 'die Rückfrage');

    await tester.tap(find.text('Eimer'));
    await wartenAuf(tester, find.text('Welcher Eimer?'),
        warum: 'die Eimer-Auswahl');

    await tester.tap(find.text('SO-26-042'));
    // Zuerst die Bestätigung, dass es gemerkt ist …
    await wartenAuf(tester, find.text('✓ Gemerkt: Eimer SO-26-042'),
        warum: 'die Rückmeldung');
    // … und dann der Eimer selbst, ohne zweiten Scan.
    await wartenAuf(tester, find.text('Stammdaten ändern'),
        warum: 'der Eimer-Bildschirm');

    // Und die Zuordnung steht wirklich in der Datenbank, nicht nur im
    // Bildschirm: Der nächste Scan findet sie.
    final gelernt = await tester.runAsync(() => ScanService().resolve(
          nummer,
          source: ScanSources.nfc,
        )) as ScanHit;
    expect(gelernt.kind, ScanKinds.bucket);
    expect(gelernt.bucket?.code, 'SO-26-042');
  });

  testWidgets('ein zugeordneter Chip fragt beim zweiten Mal nicht mehr',
      (tester) async {
    await tester.runAsync(seede);
    // Die Zuordnung steht schon — so, wie sie nach dem ersten Scan dasteht.
    await tester.runAsync(() => ScanService().learn(
          value: nummer,
          source: ScanSources.nfc,
          kind: ScanKinds.bucket,
          target: 'b1',
        ));
    chipBereit();
    await oeffne(tester);

    await tester.tap(find.text('NFC lesen'));
    await wartenAuf(tester, find.text('Stammdaten ändern'),
        warum: 'der Eimer-Bildschirm, ohne Rückfrage');

    expect(find.text('Wozu gehört diese Nummer?'), findsNothing);
  });

  testWidgets('„Verknüpfung lösen" nimmt die Zuordnung wieder weg',
      (tester) async {
    await tester.runAsync(seede);
    final scan = ScanService();
    await tester.runAsync(() => scan.learn(
          value: nummer,
          source: ScanSources.nfc,
          kind: ScanKinds.bucket,
          target: 'b1',
        ));
    chipBereit();
    await oeffne(tester);

    await tester.tap(find.text('NFC lesen'));
    await wartenAuf(tester, find.text('Stammdaten ändern'),
        warum: 'der Eimer-Bildschirm');

    // Am Eimer steht, was auf ihn zeigt – und dort wird gelöst: Wer einen
    // Aufkleber abzieht, hat den Eimer vor sich, nicht den Scanner.
    await wartenAuf(tester, find.text('Darauf zeigen'),
        warum: 'die Karte mit den Codes');
    expect(find.text(nummer), findsOneWidget);

    await tester.tap(find.byTooltip('Verknüpfung lösen'));
    await wartenAuf(tester, find.text('Lösen'), warum: 'die Rückfrage');
    await tester.tap(find.text('Lösen'));
    await wartenAuf(tester, find.text('✓ Verknüpfung gelöst'),
        warum: 'die Rückmeldung');

    expect(find.text(nummer), findsNothing);
    final danach = await tester.runAsync(
            () => scan.resolve(nummer, source: ScanSources.nfc)) as ScanHit;
    expect(danach.isUnknown, isTrue);
  });
}
