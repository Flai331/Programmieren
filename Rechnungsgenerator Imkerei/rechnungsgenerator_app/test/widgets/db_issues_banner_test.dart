import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/dashboard_screen.dart';
import 'package:beebrain/screens/db_issues_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:beebrain/utils/db_read_issues.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Streifen auf dem Start-Bildschirm, wenn beim Lesen etwas schiefging.
///
/// Darauf kommt es an: Eine leere Liste sah vorher genauso aus wie „es ist
/// nichts da". Jetzt sagt der Streifen den Unterschied, und von dort führt
/// ein Weg zu den Einzelheiten — sonst wüsste der Imker nur, dass etwas
/// nicht stimmt, aber nicht was.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  /// Dieser Satz steht **nur** im Streifen. „Beim Lesen aus der Datenbank"
  /// käme auch im Leertext der Seite dahinter vor, und dann prüfte der Test
  /// nicht, was er prüfen soll.
  const streifen = 'vielleicht nicht vollständig';

  setUp(DbReadIssues.clear);
  tearDown(DbReadIssues.clear);

  /// Eine Datenbank im Speicher. [kaputterEimer] legt eine Eimer-Zeile ohne
  /// Anlagedatum an — die lässt sich nicht lesen, und genau darum geht es.
  Future<void> seede(WidgetTester tester,
      {bool kaputterEimer = false}) async {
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

      if (kaputterEimer) {
        await db.insert('honey_buckets', {
          'id': 'eimer-kaputt',
          'code': 'SO-26-042',
          'number': 42,
          'variety': HoneyVarieties.summer,
          'harvest_date': '2026-07-20T00:00:00.000',
          'filled_kg': 25.0,
          'state': HoneyStates.extracted,
          'created_at': null,
        });
      }
    });
  }

  Future<void> wartenAuf(WidgetTester tester, Finder ziel,
      {String? warum}) async {
    for (var i = 0; i < 150; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
      if (ziel.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 400));
        return;
      }
    }
    fail('nicht aufgetaucht: ${warum ?? ziel.toString()}');
  }

  /// Warten, bis etwas **weg** ist — nach dem Zurückgehen läuft noch die
  /// Bewegung der Seite.
  Future<void> wartenBisWeg(WidgetTester tester, Finder ziel,
      {String? warum}) async {
    for (var i = 0; i < 150; i++) {
      if (ziel.evaluate().isEmpty) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('nicht verschwunden: ${warum ?? ziel.toString()}');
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

  testWidgets('ohne Lesefehler steht kein Streifen da', (tester) async {
    await seede(tester);
    await oeffne(tester);

    expect(find.textContaining(streifen), findsNothing,
        reason: 'ein Streifen ohne Anlass ist ein falscher Alarm — danach '
            'glaubt ihm keiner mehr');
    expect(find.textContaining('Beim Lesen aus der Datenbank'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('eine unleserliche Zeile bringt den Streifen', (tester) async {
    await seede(tester, kaputterEimer: true);
    await oeffne(tester);
    await wartenAuf(tester, find.textContaining(streifen),
        warum: 'der Streifen nach dem Lesefehler');

    expect(find.textContaining('Beim Lesen aus der Datenbank'),
        findsOneWidget,
        reason: 'der Satz sagt, was der Imker davon hat: die Liste, die er '
            'gerade ansieht, ist möglicherweise nicht ganz');
    expect(tester.takeException(), isNull);
  });

  testWidgets('der Streifen führt auf die Seite mit den Einzelheiten',
      (tester) async {
    await seede(tester, kaputterEimer: true);
    await oeffne(tester);
    await wartenAuf(tester, find.textContaining(streifen));

    await tester.tap(find.textContaining(streifen));
    await wartenAuf(tester, find.byType(DbIssuesScreen),
        warum: 'die Seite mit den Einzelheiten');

    expect(find.textContaining('honey_buckets'), findsWidgets,
        reason: 'welche Liste betroffen war');
    expect(find.textContaining('eimer-kaputt'), findsOneWidget,
        reason: 'die Kennung der Zeile — ohne sie ist sie nicht zu finden');
    expect(tester.takeException(), isNull);
  });

  testWidgets('abhaken nimmt den Streifen weg', (tester) async {
    await seede(tester, kaputterEimer: true);
    await oeffne(tester);
    await wartenAuf(tester, find.textContaining(streifen));

    await tester.tap(find.textContaining(streifen));
    await wartenAuf(tester, find.text('Abhaken'));
    await tester.tap(find.text('Abhaken'));
    await wartenBisWeg(tester, find.byType(DbIssuesScreen),
        warum: 'die Seite nach dem Abhaken');

    expect(find.textContaining(streifen), findsNothing,
        reason: 'gesehen ist gesehen. Beim nächsten Laden kommt er wieder, '
            'weil die Zeile dieselbe bleibt — aber nicht sofort, sonst '
            'wäre der Knopf ein Versprechen, das nicht hält');
    expect(DbReadIssues.count.value, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('beim nächsten Lesen meldet sich der Fehler wieder',
      (tester) async {
    await seede(tester, kaputterEimer: true);
    await oeffne(tester);
    await wartenAuf(tester, find.textContaining(streifen));

    DbReadIssues.clear();
    await tester.pump();
    expect(find.textContaining(streifen), findsNothing);

    // Dieselbe Zeile ist noch kaputt: Wer wieder liest, bekommt wieder
    // einen Vermerk. Sonst wäre der Streifen einmal abzuhaken und danach
    // für immer still.
    await tester.runAsync(datenbank.getAllHoneyBuckets);
    await tester.pump();

    expect(find.textContaining(streifen), findsOneWidget);
  });

  testWidgets('die Seite ohne Vermerke sagt, dass nichts vorliegt',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DbIssuesScreen()));
    await tester.pump();

    expect(find.textContaining('Nichts vermerkt'), findsOneWidget);
    expect(find.text('Abhaken'), findsNothing,
        reason: 'ein Knopf, der nichts zu tun hat, verspricht etwas '
            'Falsches');
    expect(tester.takeException(), isNull);
  });
}
