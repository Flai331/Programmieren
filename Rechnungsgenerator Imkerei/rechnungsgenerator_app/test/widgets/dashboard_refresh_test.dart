import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Ziehen zum Neuladen auf dem Start-Bildschirm.
///
/// Bis Build 51 gab `onRefresh` sofort nach: Die Pfeil-Funktion dahinter
/// setzte nur die neue Future ein und war damit fertig. Der Ring am Finger
/// schnappte also zurück und sagte „fertig", während noch gerechnet wurde —
/// und wer danach auf neue Zahlen sah, sah die alten.
///
/// Geprüft wird beides: dass der Ring liegen bleibt, solange gelesen wird,
/// und dass danach wirklich der neue Stand dasteht.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final jetzt = DateTime(2026, 11, 20, 9);

  HiveModel volk(int nummer) => HiveModel(
        id: 'v$nummer',
        number: nummer,
        kind: HiveKinds.production,
        qrId: 'hive-v$nummer',
        location: 'Hausstand',
        status: 'aktiv',
        createdAt: jetzt,
      );

  Future<void> seede(WidgetTester tester) async {
    await tester.runAsync(() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 1));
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
      await datenbank.insertHive(volk(1));
    });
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

  Future<void> oeffne(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: DashboardScreen()));
    await tester.pump();
    await wartenAuf(tester, find.text('Völker'),
        warum: 'die Zahlen des ersten Ladens');
  }

  /// Am Finger ziehen und loslassen – ohne danach echte Zeit laufen zu
  /// lassen. So steht das Lesen noch, wenn die Prüfung hinsieht.
  Future<void> ziehenUndLoslassen(WidgetTester tester) async {
    final griff = await tester
        .startGesture(tester.getCenter(find.byType(RefreshIndicator)));
    for (var i = 0; i < 12; i++) {
      await griff.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await griff.up();
    // Vier Sekunden Uhrzeit, aber keine echte Zeitscheibe: Das Lesen aus
    // der Datenbank kommt in dieser Spanne nicht voran, der Ring dagegen
    // hat Zeit für seine ganze Bewegung. Mit nur 400 ms steckte er noch
    // im Zurückschnappen, und ein `onRefresh`, das sofort nachgibt, wäre
    // dabei nicht aufgefallen.
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('der Ring bleibt liegen, solange gelesen wird',
      (tester) async {
    await seede(tester);
    await oeffne(tester);

    await ziehenUndLoslassen(tester);

    // Echte Zeitscheiben hat es seit dem Loslassen nicht gegeben, also
    // kann die Datenbank nicht geantwortet haben. Wäre `onRefresh` schon
    // zurück, hätte der Ring sich längst verabschiedet.
    expect(find.byType(RefreshProgressIndicator), findsOneWidget,
        reason: 'ein Ring, der vor den Zahlen zurückschnappt, sagt '
            '„fertig", wenn nichts fertig ist');
  });

  testWidgets('nach dem Ziehen steht der neue Stand da', (tester) async {
    await seede(tester);
    await oeffne(tester);

    expect(find.text('1'), findsWidgets, reason: 'ein Volk ist da');

    // Ein zweites Volk kommt dazu, ohne dass der Bildschirm es weiß.
    await tester.runAsync(() => datenbank.insertHive(volk(2)));

    await ziehenUndLoslassen(tester);
    await wartenAuf(tester, find.text('2'),
        warum: 'die neue Völkerzahl nach dem Neuladen');

    // Und der Ring ist weg: Das Lesen ist durch.
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });
}
