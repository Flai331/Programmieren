import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/honey_stock_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Das Honiglager, wenn alle Eimer leer sind.
///
/// Geprüft wird, was der Imker liest, wenn die Liste leer dasteht. Bis
/// Build 51 stand dort „Kein Eimer in diesem Zustand", obwohl gar kein
/// Zustand gewählt war, und der Imker suchte den Fehler bei sich. Jetzt
/// sagt der Satz den wahren Grund, und der Knopf „Leere zeigen" holt die
/// ausgeblendeten Eimer zurück. Die Zahl „Eimer mit Inhalt" zählt nur,
/// was Inhalt hat – „Leere zeigen" füllt die Liste, nicht die Zahl.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();

  HoneyBucketModel eimer({
    required String id,
    required String code,
    required int number,
    String variety = HoneyVarieties.summer,
    String state = HoneyStates.empty,
    double filledKg = 25,
  }) =>
      HoneyBucketModel(
        id: id,
        code: code,
        number: number,
        variety: variety,
        harvestDate: DateTime(2026, 7, 14),
        bucketSizeKg: 25,
        filledKg: filledKg,
        state: state,
        createdAt: DateTime(2026, 7, 14, 18),
      );

  group('Der Satz sagt den wahren Grund', () {
    test('zu tun gefiltert: alle Eimer ruhen', () {
      expect(HoneyStockScreen.noMatchesText(onlyOpen: true),
          contains('Nichts zu tun'));
    });

    test('ein Zustand gefiltert: kein Eimer darin', () {
      expect(
          HoneyStockScreen.noMatchesText(
              onlyOpen: false, state: HoneyStates.readyToBottle),
          'Kein Eimer in diesem Zustand');
    });

    test('ohne Filter liegt es an den ausgeblendeten leeren', () {
      // Ohne Filter ist die Auswahl die ganze Liste, also kann nur das
      // Ausblenden der leeren Eimer schuld sein.
      final text = HoneyStockScreen.noMatchesText(onlyOpen: false);
      expect(text, contains('Alle Eimer sind leer'));
      expect(text, contains('Leere zeigen'));
    });
  });

  group('Am Bildschirm', () {
    Future<Database> seede() async {
      final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
          options: OpenDatabaseOptions(version: 25));
      addTearDown(() async {
        datenbank.databaseForTests = null;
        await db.close();
      });
      await datenbank.createSchemaForTests(db);
      datenbank.databaseForTests = db;

      // Beide Eimer sind leer – `isEmpty` hängt am Zustand, nicht an
      // den Kilo.
      await datenbank.insertHoneyBucket(
          eimer(id: 'b1', code: 'SO-26-042', number: 42));
      await datenbank.insertHoneyBucket(eimer(
          id: 'b2',
          code: 'RA-26-041',
          number: 41,
          variety: HoneyVarieties.rape));
      return db;
    }

    Future<void> oeffne(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(700, 1800);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const MaterialApp(home: HoneyStockScreen()));
      // Der Bildschirm liest erst die Eimer – das braucht echte Zeitscheiben.
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('alle Eimer leer: der Satz nennt den Grund und bietet den Weg',
        (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      expect(find.textContaining('Alle Eimer sind leer'), findsOneWidget);
      expect(find.text('Kein Eimer in diesem Zustand'), findsNothing,
          reason: 'es war kein Zustand gewählt');
      // Auf den Widget-Typ geprüft und nicht nur auf den Text: Der
      // Filter-Chip oben heißt genauso. Ohne den Typ wäre der Satz auch
      // dann noch „grün", wenn unter ihm kein Knopf mehr stünde — und
      // genau der ist der Weg heraus.
      expect(find.widgetWithText(TextButton, 'Leere zeigen'), findsOneWidget,
          reason: 'unter dem Satz muss der Knopf stehen, den er nennt');
      expect(find.textContaining('SO-26-042'), findsNothing,
          reason: 'leere Eimer sind ausgeblendet');
      expect(find.textContaining('RA-26-041'), findsNothing,
          reason: 'leere Eimer sind ausgeblendet');
    });

    testWidgets('„Leere zeigen" holt die Eimer zurück', (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      // Der Knopf unter dem Satz, nicht der Chip oben: geprüft wird der
      // Weg, den der Satz anbietet.
      await tester.tap(find.widgetWithText(TextButton, 'Leere zeigen'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.textContaining('SO-26-042'), findsOneWidget);
      expect(find.textContaining('RA-26-041'), findsOneWidget);
      expect(find.textContaining('Alle Eimer sind leer'), findsNothing);
    });

    testWidgets('Ziehen am Finger nimmt die Liste nicht vom Schirm',
        (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      // Erst die Eimer sichtbar machen, damit es etwas gibt, was
      // verschwinden könnte.
      await tester.tap(find.widgetWithText(TextButton, 'Leere zeigen'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('SO-26-042'), findsOneWidget);

      final griff = await tester
          .startGesture(tester.getCenter(find.byType(RefreshIndicator)));
      for (var i = 0; i < 12; i++) {
        await griff.moveBy(const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await griff.up();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }

      // Echte Zeitscheiben hat es nicht gegeben, das Lesen steht also
      // noch. Vorher setzte `_load` dabei `_loading` – dann nahm ein
      // Vollbild-Spinner die ganze Liste weg, und es sah aus wie ein
      // Absturz.
      expect(find.textContaining('SO-26-042'), findsOneWidget,
          reason: 'die Liste bleibt stehen, während neu gelesen wird');
    });

    testWidgets('die Zahl sagt, dass sie den Inhalt zählt', (tester) async {
      await tester.runAsync(seede);
      await oeffne(tester);

      expect(find.text('Eimer mit Inhalt'), findsOneWidget,
          reason: 'mit „Leere zeigen" stehen mehr Eimer in der Liste, als '
              'eine Zahl namens „Eimer" versprechen würde');
    });
  });
}
