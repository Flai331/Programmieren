import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/season_bundle_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Haken an der Packliste bleibt stehen.
///
/// Bis Build 87 lag er nur im Kopf des Bildschirms: Wer den Gang verließ und
/// wiederkam, fing beim Packen von vorn an. Geprüft wird hier der Weg durch
/// die Oberfläche – dass das Antippen wirklich in die Datenbank geht und von
/// dort beim nächsten Öffnen wieder herauskommt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  final schritt = BundleChore(
    id: 'b1',
    bundleId: 'fruehjahr',
    title: 'Beuten reinigen',
    position: 0,
    createdAt: DateTime(2026, 2, 1),
    items: [
      const ChoreItem(
        id: 'p1',
        choreId: 'b1',
        name: 'Soda',
        quantity: 2,
        unit: 'kg',
      ),
    ],
  );

  Future<void> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      WarmerAlarms().available = false;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
    await datenbank.insertBundleChore(schritt);
    await datenbank.setChoreItems('b1', schritt.items);
  }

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

  /// Der Frühjahrsgang mit einem Volk und dem Schritt samt Material.
  SeasonBundleStatus gang() {
    final alle = SeasonService.buildStatuses(
      hives: [
        HiveModel(
          id: 'v1',
          qrId: 'qr-v1',
          status: 'aktiv',
          createdAt: DateTime(2026, 1, 1),
        ),
      ],
      actions: const [],
      reference: DateTime(2026, 4, 15),
    );
    return SeasonService.buildBundles(alle, chores: [schritt])
        .firstWhere((g) => g.bundle.id == 'fruehjahr');
  }

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1400, 4200);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
        MaterialApp(home: SeasonBundleScreen(status: gang())));
    await tester.pump();
  }

  /// Die Packlisten-Zeile des Postens – die mit dem Namen allein; am Schritt
  /// steht er als „Mit: Soda 2 kg".
  CheckboxListTile zeile(WidgetTester tester) => tester.widget<CheckboxListTile>(
        find.ancestor(
          of: find.text('Soda'),
          matching: find.byType(CheckboxListTile),
        ),
      );

  testWidgets('ein abgehakter Posten steht beim nächsten Öffnen noch an',
      (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await wartenAuf(tester, find.text('Soda'),
        warum: 'der Posten aus dem eigenen Schritt');

    expect(zeile(tester).value, isFalse);

    await tester.tap(find.text('Soda'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(zeile(tester).value, isTrue);
    final haken = await tester.runAsync(() => datenbank.getPackMarks());
    expect(haken, hasLength(1), reason: 'der Haken muss gespeichert sein');
    expect(haken!.single.scopeId, 'fruehjahr');
    expect(haken.single.itemKey, PackMark.keyFor('Soda', 'kg'));
    expect(haken.single.seasonYear, 2026);

    // Noch einmal öffnen: derselbe Bildschirm, frisch gebaut.
    await oeffne(tester);
    await wartenAuf(tester, find.text('Soda'), warum: 'der Posten erneut');

    expect(zeile(tester).value, isTrue,
        reason: 'beim Packen am nächsten Abend soll dastehen, was schon im '
            'Auto liegt');
  });

  testWidgets('den Haken wieder wegnehmen löscht ihn auch', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester);
    await wartenAuf(tester, find.text('Soda'), warum: 'der Posten');

    await tester.tap(find.text('Soda'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Soda'));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(zeile(tester).value, isFalse);
    expect(await tester.runAsync(() => datenbank.getPackMarks()), isEmpty);
  });
}
