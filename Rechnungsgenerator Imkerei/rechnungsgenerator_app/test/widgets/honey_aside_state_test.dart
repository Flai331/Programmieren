import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_bucket_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Eimer, der nicht in Gläser geht – am Bildschirm.
///
/// Was hier bewiesen wird: Der Knopf nimmt den Freitext mit in den Verlauf.
/// An der Stelle der Hakenliste steht danach die Karte, denn es wartet kein
/// Schritt mehr. Und an der Stelle des Abfüll-Knopfes steht die Entnahme –
/// ein Weg aus dem Eimer, nicht zwei.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();
  final schluessel = GlobalKey<NavigatorState>();

  Future<Database> seede({
    String state = HoneyStates.readyToBottle,
    List<Map<String, Object?>> verlauf = const [],
  }) async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 15));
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
      state: state,
      createdAt: DateTime(2026, 7, 14, 18),
    ));
    for (var i = 0; i < verlauf.length; i++) {
      await db.insert('honey_bucket_events', {
        'id': 'e$i',
        'bucket_id': 'b1',
        ...verlauf[i],
      });
    }
    return db;
  }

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

  Future<void> oeffne(WidgetTester tester, Finder warten) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(700, 2200);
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
    await wartenAuf(tester, warten);
  }

  Future<void> tippe(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('der Knopf setzt den Zustand mit dem Freitext', (tester) async {
    await tester.runAsync(seede);
    await oeffne(tester, find.text('nicht zum Abfüllen'));

    await tippe(tester, find.text('nicht zum Abfüllen').last);
    expect(find.text('wofür?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Met für Degen');
    await tippe(tester, find.text('Übernehmen'));

    await wartenAuf(tester, find.textContaining('Met für Degen'),
        warum: 'der Freitext in der Karte');

    final gelesen = await tester.runAsync(
        () => DatabaseService().getHoneyBucket('b1'));
    expect(gelesen!.state, HoneyStates.otherUse);
    final zeilen =
        await tester.runAsync(() => DatabaseService().getHoneyEvents('b1'));
    expect(zeilen!.single.kind, HoneyEventKinds.state);
    expect(zeilen.single.note, 'Met für Degen');
  });

  testWidgets('die Hakenliste weicht der Karte, Abfüllen weicht der Entnahme',
      (tester) async {
    await tester.runAsync(() => seede(state: HoneyStates.feedHoney));
    await oeffne(tester, find.text('Entnahme buchen'));

    // Kein Haken mehr zum Antippen, auch nicht der nächste Schritt.
    expect(find.text('geimpft – täglich rühren'), findsNothing);
    expect(find.textContaining('Weiter zu'), findsNothing);
    // Und kein zweiter Weg aus dem Eimer.
    expect(find.text('Abfüllen'), findsNothing);
    expect(find.textContaining('zählt nicht mehr als abfüllbare Menge'),
        findsOneWidget);
  });

  testWidgets('„Zurück in die Kette" liest den Verlauf, nicht den ersten Haken',
      (tester) async {
    // Der Eimer war geimpft, bevor er zum Futterhonig wurde. Zurück muss er
    // dorthin – nicht auf „geschleudert", als wäre nie geimpft worden.
    await tester.runAsync(() => seede(
          state: HoneyStates.feedHoney,
          verlauf: [
            {
              'kind': HoneyEventKinds.state,
              'state': HoneyStates.seeded,
              'date': DateTime(2026, 7, 20).toIso8601String(),
              'created_at': DateTime(2026, 7, 20).toIso8601String(),
            },
            {
              'kind': HoneyEventKinds.state,
              'state': HoneyStates.feedHoney,
              'date': DateTime(2026, 8, 1).toIso8601String(),
              'created_at': DateTime(2026, 8, 1).toIso8601String(),
            },
          ],
        ));
    await oeffne(tester, find.textContaining('Zurück zu'));

    expect(find.text('Zurück zu „geimpft – täglich rühren"'), findsOneWidget);
    await tippe(tester, find.textContaining('Zurück zu'));
    await tippe(tester, find.text('Zurückstellen'));

    await wartenAuf(tester, find.textContaining('Weiter zu'),
        warum: 'die Hakenliste ist zurück');
    final gelesen = await tester.runAsync(
        () => DatabaseService().getHoneyBucket('b1'));
    expect(gelesen!.state, HoneyStates.seeded);
  });

  testWidgets('ohne Kettenzustand im Verlauf wird es der erste Haken',
      (tester) async {
    // Lieber behaupten, es sei noch nichts getan, als Arbeit als erledigt
    // ausgeben, die niemand getan hat.
    await tester.runAsync(() => seede(state: HoneyStates.otherUse));
    await oeffne(tester, find.textContaining('Zurück zu'));

    expect(find.text('Zurück zu „geschleudert / Melitherm"'), findsOneWidget);
  });

  testWidgets('eine Entnahme über den ganzen Rest macht den Eimer leer',
      (tester) async {
    await tester.runAsync(() => seede(state: HoneyStates.otherUse));
    await oeffne(tester, find.text('Entnahme buchen'));

    await tippe(tester, find.text('Entnahme buchen'));
    expect(find.textContaining('Im Eimer sind'), findsOneWidget);
    await tippe(tester, find.text('Buchen'));

    await wartenAuf(tester, find.textContaining('25 kg entnommen'),
        warum: 'die Rückmeldung');

    final gelesen = await tester.runAsync(
        () => DatabaseService().getHoneyBucket('b1'));
    expect(gelesen!.state, HoneyStates.empty);
    // Kein Knopf mehr: nichts mehr drin.
    expect(find.text('Entnahme buchen'), findsNothing);
    expect(find.text('Abfüllen'), findsNothing);
  });

  testWidgets('mehr als der Rest wird abgewiesen, nicht gekürzt',
      (tester) async {
    await tester.runAsync(() => seede(state: HoneyStates.otherUse));
    await oeffne(tester, find.text('Entnahme buchen'));

    await tippe(tester, find.text('Entnahme buchen'));
    await tester.enterText(find.byType(TextField).first, '30');
    await tippe(tester, find.text('Buchen'));

    await wartenAuf(tester, find.textContaining('nur noch 25 kg'),
        warum: 'die Abweisung mit dem Rest darin');
    final zeilen =
        await tester.runAsync(() => DatabaseService().getHoneyEvents('b1'));
    expect(zeilen, isEmpty, reason: 'nichts halb gebucht');
  });
}
