import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/season_bundle_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/services/season_service.dart';
import 'package:beebrain/services/warmer_alarms.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Weg am Stichtag: wegnehmen – und was dabei an die Kotlin-Seite geht.
///
/// Was die Weckzeit *rechnet*, steht in `test/services/season_alarms_test`.
/// Hier geht es allein darum, dass der Bildschirm sie auch wirklich ruft:
/// Ohne das Abnehmen meldete sich ein Stichtag, den es nicht mehr gibt.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final alarme = WarmerAlarms();
  final gerufen = <MethodCall>[];

  Future<void> seede({YearDay? tag}) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 1));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(WarmerAlarms.channel, null);
      alarme.available = false;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;
    einstellungen.databaseOverride = db;
    await einstellungen.load();
    await SeasonService().setDay('fruehjahr', tag);

    gerufen.clear();
    alarme.available = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(WarmerAlarms.channel, (ruf) async {
      gerufen.add(ruf);
      return true;
    });
  }

  /// Warten, bis etwas auf dem Bildschirm auftaucht – der Bildschirm lädt
  /// seine Lagerbestände aus der Datenbank, und die braucht echte Zeit.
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

  /// Der Gang, wie der Bildschirm ihn bekommt – ohne Völker, denn geprüft
  /// wird allein die Stichtagszeile.
  SeasonBundleStatus gang() => SeasonBundleStatus(
        bundle: SeasonBundleCatalog.byId('fruehjahr')!,
        tasks: const [],
      );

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

  testWidgets('ein weggenommener Stichtag nimmt die Weckzeit mit',
      (tester) async {
    await tester.runAsync(() => seede(tag: YearDay(month: 3, day: 15)));
    await oeffne(tester);
    await wartenAuf(tester, find.text('15. März'), warum: 'der Stichtag');

    await tester.tap(find.text('15. März'));
    await wartenAuf(tester, find.text('Wegnehmen'), warum: 'die Rückfrage');

    await tester.tap(find.text('Wegnehmen'));
    await wartenAuf(tester, find.text('Stichtag setzen'),
        warum: 'die leere Zeile');

    expect(SeasonService.dayOf('fruehjahr'), isNull);
    expect(gerufen.map((r) => r.method), contains('cancel'),
        reason: 'Sonst meldete sich ein Stichtag, den es nicht mehr gibt');
    final abgenommen = gerufen.firstWhere((r) => r.method == 'cancel');
    expect((abgenommen.arguments as Map)['bucketId'], 'fruehjahr');
    expect((abgenommen.arguments as Map)['kinds'], ['stichtag']);
  });

  testWidgets('ohne Stichtag steht kein Versprechen da', (tester) async {
    await tester.runAsync(() => seede());
    await oeffne(tester);
    await wartenAuf(tester, find.text('Stichtag setzen'),
        warum: 'die leere Zeile');

    expect(find.textContaining('Meldung am Stichtag'), findsNothing,
        reason: 'Ohne Tag gibt es nichts zu melden');
  });
}
