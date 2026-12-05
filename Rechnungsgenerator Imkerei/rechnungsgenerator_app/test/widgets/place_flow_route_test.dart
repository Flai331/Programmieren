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
import 'package:beebrain/services/place_service.dart';
import 'package:beebrain/services/scan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Wohin ein Ort-Aufkleber führt.
///
/// Die Weiche steht am **Ablauf des Ortes** (`places.flow`), nicht am
/// Aufkleber: Kleben zwei Schilder am Wärmeschrank, führen sie beide in
/// denselben Ablauf. Bis Build 62 stand die Rolle am Aufkleber; das war
/// falsch, weil zwei Schilder dann zwei verschiedene Dinge behaupten konnten.
/// Hier steht für **jeden** Ablauf, wohin er führt, und dass ein Ort ohne
/// Ablauf auf sein Blatt führt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const nummer = '04:4B:42:FA:33:1F:90';
  const ort = 'Regal 2';

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seede(String? ablauf) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: DatabaseService.schemaVersion));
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

    // Der Ablauf steht am Ort. Das Schild zeigt nur auf diesen Ort.
    final fehler = await PlaceService().create(
        name: ort, stores: PlaceFlows.canStore(ablauf), flow: ablauf);
    if (fehler != null) fail(fehler);

    await ScanService().learn(
      value: nummer,
      source: ScanSources.nfc,
      kind: ScanKinds.place,
      target: ort,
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

  /// Jeder Ablauf und der Bildschirm, den er aufmacht; dazu der Ort ohne
  /// Ablauf, der auf sein Blatt führt. Kommt ein Ablauf dazu, ohne dass er
  /// hier steht, fällt der letzte Test darunter.
  final weiche = <String?, Type>{
    null: PlaceScreen,
    PlaceFlows.warmer: WarmerScreen,
    PlaceFlows.melitherm: MelithermScreen,
    PlaceFlows.bottling: BottlingScreen,
    PlaceFlows.shelf: ShelfScreen,
  };

  for (final eintrag in weiche.entries) {
    final ablauf = eintrag.key;
    testWidgets(
        'Ort mit Ablauf „${PlaceFlows.label(ablauf)}" führt zu ${eintrag.value}',
        (tester) async {
      await tester.runAsync(() => seede(ablauf));
      await scanne(tester);
      await wartenAuf(tester, find.byType(eintrag.value),
          warum: 'der Bildschirm des Ablaufs ${ablauf ?? "ohne"}');

      // Und nirgendwo anders hin: Das Ort-Blatt ist der Rückfall, und ein
      // Rückfall, der auch bei einem bekannten Ablauf greift, wäre keiner.
      for (final anderer in weiche.values) {
        if (anderer == eintrag.value) continue;
        expect(find.byType(anderer), findsNothing,
            reason: 'das Schild führt an genau eine Stelle');
      }
    });
  }

  testWidgets('ändert der Ort seinen Ablauf, folgt das Schild – ohne dass es '
      'neu geklebt wird', (tester) async {
    await tester.runAsync(() => seede(null));
    await tester.runAsync(() async {
      final dienst = PlaceService();
      final gesucht = await dienst.byName(ort);
      final fehler =
          await dienst.update(gesucht!, stores: true, flow: PlaceFlows.warmer);
      expect(fehler, isNull);
    });

    await scanne(tester);
    await wartenAuf(tester, find.byType(WarmerScreen),
        warum: 'der Ort hat jetzt den Wärmeschrank als Ablauf');
  });

  testWidgets('jeder Ablauf hat eine Weiche', (tester) async {
    for (final ablauf in PlaceFlows.all) {
      expect(weiche.containsKey(ablauf), isTrue,
          reason: 'der Ablauf „$ablauf" ist nirgends geprüft — entweder führt '
              'er ins Leere, oder dieser Test ist nicht nachgezogen');
    }
  });
}
