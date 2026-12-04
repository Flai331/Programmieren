import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/nfc_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:beebrain/widgets/chip_write_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Knopf „Chip beschreiben" – was er sagt, und wann er nichts sagt.
///
/// Geprüft wird hier **nicht**, ob ein Chip sich beschreiben lässt: Das
/// entscheidet der Chip. Geprüft wird, dass jede der vier Antworten beim
/// Imker als eigener Satz ankommt, dass ohne NFC nicht erst gefragt wird,
/// und dass der Weg „Nummer merken" wirklich eine Zeile anlegt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const nummer = '04:4B:42:FA:33:1F:90';

  final datenbank = DatabaseService();
  final scan = ScanService();

  Future<Database> datenbankMitEimer() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 19));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    // Der Eimer muss es wirklich geben: Eine gelernte Zeile auf ein
    // gelöschtes Ziel meldet beim Scannen „unbekannt" — so ist es
    // gewollt, und so prüft es sich nur mit Ziel.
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

  setUp(() {
    NfcService.stateOverride = null;
    NfcService.writeOverride = null;
    NfcService.readingOverride = null;
  });

  tearDown(() {
    NfcService.stateOverride = null;
    NfcService.writeOverride = null;
    NfcService.readingOverride = null;
  });

  /// Warten, bis etwas da ist. `pumpAndSettle` taugt nicht: Solange
  /// geschrieben wird, dreht sich ein `CircularProgressIndicator`, und
  /// eine laufende Animation kommt nie zur Ruhe.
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

  Future<void> oeffne(
    WidgetTester tester, {
    int Function()? zaehler,
    Future<String> Function()? wert,
  }) async {
    var gemeldet = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: ChipWriteButton(
            resolveValue: wert ?? () async => 'SO-26-042',
            kind: ScanKinds.bucket,
            target: 'b1',
            label: 'Eimer SO-26-042',
            accent: const Color(0xFFfda085),
            onChanged: () => gemeldet++,
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(gemeldet, 0, reason: 'Vor dem Antippen passiert nichts.');
  }

  Future<void> tippeKnopf(WidgetTester tester) async {
    await tester.tap(find.text('Chip beschreiben'));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  group('Ohne NFC wird nicht erst gefragt', () {
    testWidgets('Kein NFC: der QR-Code wird genannt, keine Rückfrage',
        (tester) async {
      NfcService.stateOverride = NfcState.fehlt;
      await oeffne(tester);

      await tippeKnopf(tester);

      expect(find.textContaining('kein NFC'), findsOneWidget);
      expect(find.text('Chip beschreiben?'), findsNothing,
          reason: 'Eine Rückfrage, auf die nur „geht nicht" folgt, '
              'ist eine verlorene Handbewegung.');
    });

    testWidgets('NFC ist aus: der Weg zum Anmachen steht da', (tester) async {
      NfcService.stateOverride = NfcState.aus;
      await oeffne(tester);

      await tippeKnopf(tester);

      expect(find.textContaining('NFC ist aus'), findsOneWidget);
      expect(find.text('Chip beschreiben?'), findsNothing);
    });
  });

  group('Mit NFC: erst fragen, dann schreiben', () {
    testWidgets('Abbrechen schreibt nicht', (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.geschrieben;
      await oeffne(tester);

      await tippeKnopf(tester);
      expect(find.text('Chip beschreiben?'), findsOneWidget);
      // Der Wert steht in der Rückfrage: Sonst beschreibt man den
      // falschen Chip und merkt es erst im Keller.
      expect(find.textContaining('SO-26-042'), findsWidgets);

      await tester.tap(find.text('Abbrechen'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('✓'), findsNothing);
    });

    testWidgets('Geschrieben: der Wert steht in der Meldung', (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.geschrieben;
      await oeffne(tester);

      await tippeKnopf(tester);
      await tester.tap(find.text('Beschreiben'));

      await wartenAuf(tester, find.textContaining('✓ Chip beschrieben'),
          warum: 'die Meldung mit dem Wert');
      expect(find.textContaining('SO-26-042'), findsWidgets);
    });

    testWidgets('Zu klein: ein größerer Chip, nicht ein kürzerer Code',
        (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.zuKlein;
      await oeffne(tester);

      await tippeKnopf(tester);
      await tester.tap(find.text('Beschreiben'));

      await wartenAuf(tester, find.textContaining('zu wenig Platz'),
          warum: 'die Meldung über den Platz');
    });

    testWidgets('Kein Chip angelegt ist kein Fehlschlag', (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.keinChip;
      await oeffne(tester);

      await tippeKnopf(tester);
      await tester.tap(find.text('Beschreiben'));

      await wartenAuf(tester, find.textContaining('Kein Chip angelegt'),
          warum: 'die Meldung, dass nichts angelegt wurde');
      // Kein „✓" und kein „ging nicht": nur nochmal.
      expect(find.textContaining('✓'), findsNothing);
    });
  });

  group('Was schiefgeht, bevor ein Chip anliegt', () {
    // Beides endete bis Build 51 in einer geworfenen Ausnahme, die
    // niemand fing: Der Knopf hörte auf zu drehen, und es stand nichts
    // da. Ein Knopf, der still zurückfällt, ist schlimmer als einer, der
    // sagt, was war.

    testWidgets('ohne Kennung wird nicht gefragt, sondern gesagt',
        (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.geschrieben;
      // Ein Ort ohne Namen gibt keine Kennung her.
      await oeffne(tester, wert: () async => '   ');

      await tippeKnopf(tester);

      expect(find.textContaining('keine Kennung'), findsOneWidget);
      expect(find.text('Chip beschreiben?'), findsNothing,
          reason: 'Ohne Kennung gibt es nichts zu bestätigen.');
    });

    testWidgets('scheitert das Anlegen der Kennung, steht der Grund da',
        (tester) async {
      NfcService.stateOverride = NfcState.bereit;
      await oeffne(tester,
          wert: () async => throw Exception('Datenbank zu'));

      await tippeKnopf(tester);

      expect(find.textContaining('ließ sich nicht anlegen'), findsOneWidget);
      expect(find.textContaining('Datenbank zu'), findsOneWidget,
          reason: 'Der Grund gehört dazu – sonst ist es eine Klage.');
      expect(find.text('Chip beschreiben?'), findsNothing);
    });
  });

  group('Lässt sich der Chip nicht beschreiben, geht der andere Weg',
      () {
    testWidgets('Nummer merken legt die Zeile an', (tester) async {
      await tester.runAsync(datenbankMitEimer);
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.nichtMoeglich;
      // Sein Chip: IsoDep und NfcA, kein NDEF, kein Inhalt.
      NfcService.readingOverride = const NfcChipReading(
        id: nummer,
        techniken: ['android.nfc.tech.IsoDep', 'android.nfc.tech.NfcA'],
      );
      await oeffne(tester);

      await tippeKnopf(tester);
      await tester.tap(find.text('Beschreiben'));
      await wartenAuf(
          tester, find.text('Dieser Chip lässt sich nicht beschreiben'),
          warum: 'das Angebot, die Nummer zu merken');

      await tester.tap(find.text('Nummer merken'));
      await wartenAuf(tester, find.textContaining('✓ Gemerkt'),
          warum: 'die Meldung über die gemerkte Nummer');
      expect(find.textContaining(nummer), findsWidgets);

      // Und zwar wirklich: Beim nächsten Scan trifft die Nummer.
      final treffer = await tester
          .runAsync(() => scan.resolve(nummer, source: ScanSources.nfc));
      expect(treffer!.kind, ScanKinds.bucket);
      expect(treffer.isUnknown, isFalse);
    });

    testWidgets('Abbrechen merkt nichts', (tester) async {
      await tester.runAsync(datenbankMitEimer);
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.nichtMoeglich;
      await oeffne(tester);

      await tippeKnopf(tester);
      await tester.tap(find.text('Beschreiben'));
      await wartenAuf(
          tester, find.text('Dieser Chip lässt sich nicht beschreiben'));

      await tester.tap(find.text('Abbrechen'));
      await tester.pump(const Duration(milliseconds: 400));

      final codes = await tester
          .runAsync(() => scan.codesFor(ScanKinds.bucket, 'b1'));
      expect(codes, isEmpty);
    });

    testWidgets('Ein Chip ohne Nummer wird nicht erfunden', (tester) async {
      await tester.runAsync(datenbankMitEimer);
      NfcService.stateOverride = NfcState.bereit;
      NfcService.writeOverride = NfcWriteResult.nichtMoeglich;
      NfcService.readingOverride =
          const NfcChipReading(id: '  ', techniken: []);
      await oeffne(tester);

      await tippeKnopf(tester);
      await tester.tap(find.text('Beschreiben'));
      await wartenAuf(
          tester, find.text('Dieser Chip lässt sich nicht beschreiben'));

      await tester.tap(find.text('Nummer merken'));
      await wartenAuf(tester, find.textContaining('keine Nummer her'),
          warum: 'die Meldung, dass nichts zu merken ist');

      final codes = await tester
          .runAsync(() => scan.codesFor(ScanKinds.bucket, 'b1'));
      expect(codes, isEmpty);
    });
  });
}
