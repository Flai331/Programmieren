import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/camera_scan_screen.dart';
import 'package:beebrain/screens/honey_stock_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/frame_reader.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Der Eimer-Code aus dem Sucher — und was die App sagt, wenn es nicht
/// klappt.
///
/// Die Kamera kommt nicht vor. Geprüft ist die Verdrahtung (führt der
/// Knopf in den Sucher, und führt das Gelesene zum Eimer) und der
/// Wortlaut. **Ob ML Kit die Handschrift trifft, sagt ausschließlich das
/// Gerät, und hier wird es nicht behauptet.**
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  const kamera = CameraDescription(
    name: 'hinten',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 90,
  );

  final datenbank = DatabaseService();
  final einstellungen = PersonalizationService();

  Future<void> seede() async {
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
      code: 'FR-26-002',
      number: 2,
      variety: HoneyVarieties.spring,
      harvestDate: DateTime(2026, 5, 20),
      bucketSizeKg: 25,
      filledKg: 25,
      state: HoneyStates.readyToBottle,
      location: 'Keller Regal B3',
      createdAt: DateTime(2026, 5, 20, 18),
    ));
  }

  tearDown(() {
    CameraScanScreen.trefferOverride = null;
    CameraScanScreen.kameraOverride = null;
    CameraScanScreen.startOverride = null;
  });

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

  Future<void> oeffneLager(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: HoneyStockScreen()));
    await wartenAuf(tester, find.byTooltip('Code im Sucher lesen'),
        warum: 'der Sucher-Knopf im Honiglager');
  }

  group('Vom Knopf in den Sucher', () {
    testWidgets('Der Sucher-Knopf macht den Sucher auf', (tester) async {
      await tester.runAsync(seede);
      // Keine Kamera im Gerät: Dann steht im Sucher die Absage — und
      // dass sie überhaupt dasteht, beweist, dass er aufgegangen ist.
      CameraScanScreen.kameraOverride = () async => null;
      await oeffneLager(tester);

      await tester.tap(find.byTooltip('Code im Sucher lesen'));
      await wartenAuf(tester, find.textContaining('keine Kamera'),
          warum: 'der Sucher');

      // Und zwar der Sucher für den **Eimer-Code**, nicht der für QR:
      // Beide sehen gleich aus, und der Titel ist das Einzige, woran
      // sich ohne Kamera erkennen lässt, welcher Leser dranhängt.
      expect(find.text('Eimer-Code lesen'), findsOneWidget);
    });

    testWidgets('Ein gelesener Code öffnet den Eimer', (tester) async {
      await tester.runAsync(seede);
      CameraScanScreen.trefferOverride = 'FR-26-002';
      await oeffneLager(tester);

      await tester.tap(find.byTooltip('Code im Sucher lesen'));
      // Kein zweiter Weg: Der Code geht durch denselben Abgleich wie
      // eine getippte Eingabe — und landet, weil er aus der Kamera kommt,
      // bei denselben Griffen wie eine Foto-Lesung. Wer den Eimer in der
      // Hand hält, will ihm einen Platz geben oder ihn abfüllen, nicht
      // erst einen Bildschirm lesen.
      await wartenAuf(tester, find.text('Lagerplatz setzen'),
          warum: 'die Griffe zum erkannten Eimer');

      expect(find.text('FR-26-002'), findsOneWidget);
      expect(find.text('Abfüllen'), findsOneWidget);
    });

    testWidgets('Das Foto bleibt daneben stehen', (tester) async {
      // Es ist nicht der Notnagel, sondern der Weg für den Code, der im
      // Strom nicht scharf werden will: Beim Standbild kann man zweimal
      // zielen.
      await tester.runAsync(seede);
      await oeffneLager(tester);

      expect(find.byTooltip('Code abfotografieren'), findsOneWidget);
      expect(find.byTooltip('Code eingeben'), findsOneWidget);
    });
  });

  group('Beim Foto steht der richtige Satz da', () {
    const bilder = MethodChannel('plugins.flutter.io/image_picker');
    const erkennung = MethodChannel('google_mlkit_text_recognizer');
    final bote =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      bote.setMockMethodCallHandler(bilder, null);
      bote.setMockMethodCallHandler(erkennung, null);
    });

    testWidgets('Läuft die Erkennung nicht, sagt die App genau das',
        (tester) async {
      // Der ganze Weg, den der Imker geht: knipsen, warten, lesen. Bis
      // Build 39 stand hier „Auf dem Bild war kein Text zu finden" –
      // und schickte ihn mit besserem Licht zurück in den Keller,
      // während in Wahrheit gar nichts lief.
      await tester.runAsync(seede);
      bote.setMockMethodCallHandler(bilder, (_) async => '/tmp/eimer.jpg');
      bote.setMockMethodCallHandler(erkennung, (_) async {
        throw PlatformException(code: 'error', message: 'kein Bauteil');
      });
      await oeffneLager(tester);

      await tester.tap(find.byTooltip('Code abfotografieren'));
      await wartenAuf(tester, find.text('Kein Code erkannt'),
          warum: 'das Fenster zum Fehlschlag');

      expect(find.textContaining('ließ sich nicht starten'), findsOneWidget);
      expect(find.textContaining('kein Text zu finden'), findsNothing);
      // Und kein Ratschlag, der nicht hilft: Besseres Licht ändert
      // nichts an einer Erkennung, die nicht anläuft.
      expect(find.textContaining('Licht von vorn'), findsNothing);
    });

    testWidgets('Ein Bild ohne Text bleibt ein Bild ohne Text',
        (tester) async {
      await tester.runAsync(seede);
      bote.setMockMethodCallHandler(bilder, (_) async => '/tmp/leer.jpg');
      bote.setMockMethodCallHandler(
          erkennung, (_) async => {'text': '', 'blocks': <Object>[]});
      await oeffneLager(tester);

      await tester.tap(find.byTooltip('Code abfotografieren'));
      await wartenAuf(tester, find.text('Kein Code erkannt'));

      expect(find.textContaining('kein Text zu finden'), findsOneWidget);
      expect(find.textContaining('ließ sich nicht starten'), findsNothing);
    });
  });

  group('Der Sucher sagt, was er sucht', () {
    testWidgets('Beim Eimer-Code steht das im Balken und im Bild',
        (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => null; // läuft

      await tester.pumpWidget(MaterialApp(
        home: CameraScanScreen(
          leser: () => BucketCodeFrameReader(codes: const ['FR-26-002']),
        ),
      ));
      await wartenAuf(tester, find.text('Eimer-Code lesen'),
          warum: 'der Titel des Eimer-Lesers');

      expect(find.textContaining('Code ins Bild'), findsOneWidget,
          reason: 'die Aufforderung kommt vom Leser, nicht vom Bildschirm');
    });

    testWidgets('Ohne Leser bleibt es der QR-Sucher wie bisher',
        (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => null;

      await tester.pumpWidget(const MaterialApp(home: CameraScanScreen()));
      await wartenAuf(tester, find.text('Scannen'), warum: 'der QR-Titel');

      expect(find.text('Code hinhalten'), findsOneWidget);
    });
  });

  group('Was der Sucher mit einer Lesung macht', () {
    /// Den Sucher aufmachen und den Griff an seinen Zustand geben.
    ///
    /// Die Kamera läuft nur zum Schein: Was hier geprüft wird, ist der
    /// Weg **nach** der Lesung, und der hängt nicht am Bild.
    Future<(CameraScanScreenState, List<String?>)> sucher(
        WidgetTester tester) async {
      final zurueck = <String?>[];
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => null;

      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => ElevatedButton(
            onPressed: () async {
              zurueck.add(await Navigator.of(ctx).push<String>(
                MaterialPageRoute(
                  builder: (_) => CameraScanScreen(
                    leser: () =>
                        BucketCodeFrameReader(codes: const ['FR-26-002']),
                  ),
                ),
              ));
            },
            child: const Text('auf'),
          ),
        ),
      ));
      await tester.tap(find.text('auf'));
      await wartenAuf(tester, find.text('Eimer-Code lesen'),
          warum: 'der Sucher');
      return (
        tester.state<CameraScanScreenState>(find.byType(CameraScanScreen)),
        zurueck,
      );
    }

    testWidgets('Ein Hinweis steht da, und der Sucher bleibt offen',
        (tester) async {
      final (stand, zurueck) = await sucher(tester);

      await stand.lesungFuerTest(
          const FrameOutcome.sagt('Gelesen: FR-26-OO2 — kein Eimer dazu'));
      await tester.pump();

      expect(find.textContaining('kein Eimer dazu'), findsOneWidget);
      expect(find.text('Eimer-Code lesen'), findsOneWidget,
          reason: 'ein Hinweis ist kein Grund zuzumachen');
      expect(zurueck, isEmpty);
    });

    testWidgets('Ohne Hinweis steht wieder die Aufforderung da',
        (tester) async {
      final (stand, _) = await sucher(tester);

      await stand.lesungFuerTest(const FrameOutcome.sagt('irgendwas'));
      await tester.pump();
      await stand.lesungFuerTest(const FrameOutcome.weiterSuchen());
      await tester.pump();

      expect(find.textContaining('Code ins Bild'), findsOneWidget);
      expect(find.text('irgendwas'), findsNothing);
    });

    testWidgets('Erst beim Einrasten geht er zu – mit dem Wert',
        (tester) async {
      // Der Fehler, den dieser Test fängt: ein Sucher, der auf **jede**
      // Lesung einrastet. Er gäbe dann `null` zurück, und der Imker
      // stünde vor einem Bildschirm, der zugeht und nichts tut.
      final (stand, zurueck) = await sucher(tester);

      await stand.lesungFuerTest(const FrameOutcome.weiterSuchen());
      await tester.pump();
      expect(zurueck, isEmpty);

      await stand.lesungFuerTest(const FrameOutcome.nehmen('FR-26-002'));
      await tester.pumpAndSettle();

      expect(zurueck, ['FR-26-002']);
      expect(find.text('Eimer-Code lesen'), findsNothing);
    });
  });

  group('Drei Lagen, drei Sätze', () {
    test('Kein Text im Bild', () {
      expect(
        HoneyStockScreen.scanFailedText(gelesen: ''),
        contains('kein Text zu finden'),
      );
    });

    test('Text gelesen, aber kein Eimer dazu', () {
      final satz = HoneyStockScreen.scanFailedText(gelesen: 'FR-26-OO2');
      expect(satz, contains('FR-26-OO2'));
      expect(satz, contains('kein vergebener'));
    });

    test('Die Erkennung lief gar nicht — und das liegt nicht am Bild', () {
      // Der Satz, der bis Build 39 fehlte. „Kein Text zu finden" schickte
      // den Imker auf die Suche nach besserem Licht, während in
      // Wahrheit gar nichts lief.
      final satz = HoneyStockScreen.scanFailedText(
          gelesen: '', fehler: 'PlatformException');
      expect(satz, contains('ließ sich nicht starten'));
      expect(satz, isNot(contains('kein Text zu finden')));
    });

    test('Der Fehlschlag schlägt den gelesenen Text', () {
      // Lief die Erkennung nicht, ist alles, was „gelesen" wurde, kein
      // Beleg für irgendetwas.
      expect(
        HoneyStockScreen.scanFailedText(gelesen: 'Rest', fehler: 'weg'),
        isNot(contains('Rest')),
      );
    });
  });
}
