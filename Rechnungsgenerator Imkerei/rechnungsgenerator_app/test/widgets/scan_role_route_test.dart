import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/bottling_screen.dart';
import 'package:beebrain/screens/melitherm_screen.dart';
import 'package:beebrain/screens/place_screen.dart';
import 'package:beebrain/screens/scan_screen.dart';
import 'package:beebrain/screens/shelf_screen.dart';
import 'package:beebrain/screens/warmer_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/nfc_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Wohin ein Ort-Aufkleber führt.
///
/// Die Rolle steht am Code, und sie entscheidet, welcher Bildschirm aufgeht.
/// Das war bis Build 52 nirgends geprüft: Eine Rolle ließ sich hinzufügen,
/// ohne dass jemand sie an die Weiche hängte, und der Aufkleber landete
/// stillschweigend auf der Ortsliste — ein Versprechen, das ins Leere führt.
/// Hier steht für **jede** Rolle, wo sie hinführt, und dass ein Code ohne
/// Rolle weiterhin die Ortsliste zeigt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const nummer = '04:4B:42:FA:33:1F:90';
  const ort = 'Regal 2';

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seede(String? rolle) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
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

    await ScanService().learn(
      value: nummer,
      source: ScanSources.nfc,
      kind: ScanKinds.place,
      target: ort,
      role: rolle,
    );
  }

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

  Future<void> scanne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    NfcService.stateOverride = NfcState.bereit;
    NfcService.readingOverride = const NfcChipReading(
      id: nummer,
      techniken: ['android.nfc.tech.IsoDep', 'android.nfc.tech.NfcA'],
    );
    await tester.pumpWidget(const MaterialApp(home: ScanScreen()));
    await tester.pump();
    await tester.tap(find.text('NFC lesen'));
  }

  tearDown(() {
    NfcService.stateOverride = null;
    NfcService.readingOverride = null;
  });

  /// Jede Rolle und der Bildschirm, den sie aufmacht. Kommt eine Rolle
  /// dazu, ohne dass sie hier steht, fällt der letzte Test darunter.
  final weiche = <String?, Type>{
    null: PlaceScreen,
    ScanRoles.warmer: WarmerScreen,
    ScanRoles.melitherm: MelithermScreen,
    ScanRoles.bottling: BottlingScreen,
    ScanRoles.shelf: ShelfScreen,
  };

  for (final eintrag in weiche.entries) {
    final rolle = eintrag.key;
    testWidgets(
        '„${ScanRoles.label(rolle)}" führt zu ${eintrag.value}',
        (tester) async {
      await tester.runAsync(() => seede(rolle));
      await scanne(tester);
      await wartenAuf(tester, find.byType(eintrag.value),
          warum: 'der Bildschirm der Rolle ${rolle ?? "ohne"}');

      // Und nirgendwo anders hin: Die Ortsliste ist der Rückfall, und ein
      // Rückfall, der auch bei einer bekannten Rolle greift, wäre keiner.
      for (final anderer in weiche.values) {
        if (anderer == eintrag.value) continue;
        expect(find.byType(anderer), findsNothing,
            reason: 'der Aufkleber führt an genau eine Stelle');
      }
    });
  }

  testWidgets('jede Rolle hat eine Weiche', (tester) async {
    for (final rolle in ScanRoles.all) {
      expect(weiche.containsKey(rolle), isTrue,
          reason: 'die Rolle „$rolle" ist nirgends geprüft — entweder führt '
              'sie ins Leere, oder dieser Test ist nicht nachgezogen');
    }
  });
}
