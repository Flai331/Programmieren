// Dieser Test braucht die Testhaken der Lupe und des Vorgabenspeichers.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'package:beebrain/screens/magnifier_screen.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/lens_info_service.dart';
import 'package:beebrain/services/personalization_service.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Lupe — was an ihr ohne Kamera prüfbar ist.
///
/// Geprüft wird die Oberfläche: die Absagen samt ihrem Satz und dem Knopf
/// „Nochmal“, die Linsenwahl mit ihrer Merkfunktion, der Zoomschieber und
/// die Knöpfe „Fokus halten“ und „Einfrieren“ mit ihren Hinweisen.
///
/// **Das Bild selbst ist nicht prüfbar.** Die Test-Naht ersetzt das Starten
/// der Kamera; es entsteht dabei keine `CameraController`-Instanz, also kein
/// Vorschaubild und keine echte Steuerung von Fokus, Zoom oder Licht. Ob
/// die Linse am Ende scharf stellt, sagt ausschließlich das Gerät. Das ist
/// bewusst ausgelassen und wird hier nicht behauptet.
///
/// Mit der Naht gibt es zudem **keine Kamerasteuerung**: Fokus-, Einfrier-,
/// Zoom- und Lichtknopf tun dann nichts. Genau das wird hier geprüft — dass
/// sie nichts vortäuschen.
///
/// Gespeichert wird nichts außer der gemerkten Linse; die läuft über den
/// Vorgabenspeicher in einer Test-Datenbank im Speicher.
void main() {
  const hinten1 = CameraDescription(
    name: 'hinten1',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 90,
  );
  const hinten2 = CameraDescription(
    name: 'hinten2',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 90,
  );
  const hinten3 = CameraDescription(
    name: 'hinten3',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 90,
  );
  const vorn = CameraDescription(
    name: 'vorn',
    lensDirection: CameraLensDirection.front,
    sensorOrientation: 270,
  );

  final dienst = PersonalizationService();
  late Database db;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 7),
    );
    await DatabaseService.createPersonalizationTables(db);
    dienst.databaseOverride = db;
    dienst.resetForTests();
  });

  tearDown(() async {
    MagnifierScreen.kamerasOverride = null;
    MagnifierScreen.startOverride = null;
    MagnifierScreen.zoomBereichOverride = null;
    LensInfoService.holenOverride = null;
    dienst.databaseOverride = null;
    dienst.resetForTests();
    await db.close();
  });

  /// Wartet, bis [fertig] wahr ist — mit echter Zeit, nicht mit einer festen
  /// Wartezeit, die auf dem CI-Läufer zu kurz wäre.
  Future<void> wartenBis(
    WidgetTester tester,
    bool Function() fertig, {
    String warum = '',
  }) async {
    for (var i = 0; i < 150; i++) {
      if (fertig()) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    fail('Die Lupe ist nicht fertig geworden$warum');
  }

  /// Die Lupe aufmachen und warten, bis sie entweder läuft oder eine
  /// Absage zeigt.
  Future<void> oeffne(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: MagnifierScreen()));
    await wartenBis(
      tester,
      () =>
          find.byType(CircularProgressIndicator).evaluate().isEmpty,
    );
  }

  /// Ist die Linse mit diesem Namen auf dem Chip gewählt?
  bool gewaehlt(WidgetTester tester, String name) =>
      tester.widgetList<ChoiceChip>(find.widgetWithText(ChoiceChip, name))
          .any((c) => c.selected);

  /// Der Bildschirm im Hochformat eines Handys, mit Aufräumen am Ende.
  void bildschirmGross(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Wenn keine Kamera da ist', () {
    testWidgets('ohne Kamera steht der Satz dazu', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [];

      await oeffne(tester);

      expect(
        find.text(MagnifierScreen.absageText(MagnifierScreen.keineKamera)),
        findsOneWidget,
        reason: 'Ohne Kamera muss der Satz aus absageText dastehen.',
      );
    });

    testWidgets('und ein Knopf „Nochmal“ ist da', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [];

      await oeffne(tester);

      expect(find.text('Nochmal'), findsOneWidget,
          reason: 'Die Absage braucht einen Weg zurück, sonst steht der '
              'Imker vor einer toten Seite.');
    });

    testWidgets('„Nochmal“ versucht es wirklich noch einmal', (tester) async {
      bildschirmGross(tester);
      var aufrufe = 0;
      MagnifierScreen.kamerasOverride = () async {
        aufrufe++;
        return [];
      };

      await oeffne(tester);
      expect(aufrufe, 1, reason: 'Der erste Start fragt die Kameras ab.');

      await tester.tap(find.text('Nochmal'));
      await wartenBis(tester, () => aufrufe >= 2,
          warum: ' (der zweite Start fehlt)');

      expect(aufrufe, 2,
          reason: 'Nochmal muss die Kameras erneut abfragen, sonst bleibt '
              'die Absage stehen, auch wenn die Kamera inzwischen frei ist.');
    });

    test('jede Absage hat ihren eigenen Satz', () {
      final saetze = [
        MagnifierScreen.absageText(MagnifierScreen.keineKamera),
        MagnifierScreen.absageText('CameraAccessDenied'),
        MagnifierScreen.absageText('CameraPermissionsRequestOngoing'),
        MagnifierScreen.absageText('cameraNotFound'),
        MagnifierScreen.absageText('irgendwasNeues'),
      ];

      for (final satz in saetze) {
        expect(satz.trim(), isNotEmpty,
            reason: 'Keine Absage darf ohne Satz dastehen.');
      }
      for (var a = 0; a < saetze.length; a++) {
        for (var b = a + 1; b < saetze.length; b++) {
          expect(saetze[a], isNot(saetze[b]),
              reason: 'Absage $a und $b haben denselben Satz; dann weiß der '
                  'Imker nicht, was er tun soll.');
        }
      }
    });

    testWidgets('eine verweigerte Berechtigung sagt, wo man sie freigibt',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => 'CameraAccessDenied';

      await oeffne(tester);

      expect(find.textContaining('Berechtigungen'), findsOneWidget,
          reason: 'Der Satz muss den Weg in die Einstellungen nennen.');
    });
  });

  group('Die Linsenwahl', () {
    testWidgets('bei einer einzigen Rückkamera steht keine Wahl',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.byType(ChoiceChip), findsNothing,
          reason: 'Eine einzige Linse braucht keine Auswahl.');
      expect(find.textContaining('Welche Linse am nächsten scharf wird'),
          findsNothing,
          reason: 'Der Satz zum Durchprobieren gehört nur zur Wahl.');
    });

    testWidgets('bei dreien stehen drei Chips', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2, hinten3];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.byType(ChoiceChip), findsNWidgets(3));
      expect(find.text('Linse 1'), findsOneWidget);
      expect(find.text('Linse 2'), findsOneWidget);
      expect(find.text('Linse 3'), findsOneWidget);
    });

    testWidgets('und der Satz dazu sagt, dass Android nicht verrät, welche',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.textContaining('sagt Android nicht'), findsOneWidget,
          reason: 'Ohne diesen Satz sucht der Imker nach einer Beschriftung, '
              'die es nicht gibt.');
    });

    testWidgets('die erste ist von Anfang an gewählt', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2, hinten3];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Linse 1'))
            .selected,
        isTrue,
        reason: 'Ohne gemerkte Linse fängt die Lupe mit der ersten an.',
      );
    });

    testWidgets('nur Rückkameras stehen zur Wahl', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride =
          () async => [hinten1, vorn, hinten2];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.byType(ChoiceChip), findsNWidgets(2),
          reason: 'Die Frontkamera gehört nicht zur Makro-Wahl.');
    });

    testWidgets('gibt es gar keine Rückkamera, wird die vorhandene genommen',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [vorn];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.text('Einfrieren'), findsOneWidget,
          reason: 'Mit nur einer Frontkamera läuft die Lupe trotzdem, statt '
              'eine Absage zu zeigen.');
      expect(find.text(MagnifierScreen.absageText(MagnifierScreen.keineKamera)),
          findsNothing);
    });

    testWidgets('eine andere Linse wählen schaltet um', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2, hinten3];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);
      await tester.tap(find.text('Linse 2'));
      await wartenBis(tester, () => gewaehlt(tester, 'Linse 2'),
          warum: ' (Linse 2 ist nicht ausgewählt)');

      expect(gewaehlt(tester, 'Linse 2'), isTrue);
      expect(gewaehlt(tester, 'Linse 1'), isFalse,
          reason: 'Nur eine Linse ist gewählt, nicht beide.');
    });

    testWidgets('die gewählte Linse wird gemerkt', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2, hinten3];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);
      await tester.tap(find.text('Linse 2'));
      await wartenBis(tester, () => dienst.text(AppTexts.magnifierCamera, '')
          == 'hinten2',
          warum: ' (die Wahl wurde nicht gemerkt)');

      expect(dienst.text(AppTexts.magnifierCamera, ''), 'hinten2',
          reason: 'Die Kennung der gewählten Linse muss unter dem '
              'Schlüssel stehen.');
    });

    testWidgets('beim Aufmachen wird die gemerkte genommen', (tester) async {
      bildschirmGross(tester);
      await tester.runAsync(() =>
          dienst.setText(AppTexts.magnifierCamera, 'hinten3'));
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2, hinten3];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(gewaehlt(tester, 'Linse 3'), isTrue,
          reason: 'Die gemerkte Linse ist beim nächsten Öffnen die gewählte.');
    });

    testWidgets(
        'eine gemerkte Linse, die es nicht mehr gibt, fällt still auf die erste '
        'zurück', (tester) async {
      bildschirmGross(tester);
      await tester.runAsync(() =>
          dienst.setText(AppTexts.magnifierCamera, 'verloren'));
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(gewaehlt(tester, 'Linse 1'), isTrue,
          reason: 'Fehlt die gemerkte Linse, fängt die Lupe mit der ersten '
              'an.');
      expect(find.textContaining('Kamera'), findsNothing,
          reason: 'Eine verlorene Linse ist keine Meldung wert.');
      expect(find.textContaining('nicht mehr'), findsNothing);
    });
  });

  group('Zoom', () {
    testWidgets('meldet das Gerät einen Bereich, steht ein Schieber da',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;
      MagnifierScreen.zoomBereichOverride = () async => (min: 1.0, max: 8.0);

      await oeffne(tester);

      final schieber = tester.widget<Slider>(find.byType(Slider));
      expect(schieber.min, 1);
      expect(schieber.max, 8);
    });

    testWidgets('und er fängt am unteren Ende an', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;
      MagnifierScreen.zoomBereichOverride = () async => (min: 1.0, max: 8.0);

      await oeffne(tester);

      expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
      expect(find.text('1.0×'), findsOneWidget,
          reason: 'Neben dem Schieber steht die aktuelle Zahl.');
    });

    testWidgets('meldet das Gerät keinen Bereich, steht kein Schieber',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;
      MagnifierScreen.zoomBereichOverride = () async => (min: 1.0, max: 1.0);

      await oeffne(tester);

      expect(find.byType(Slider), findsNothing,
          reason: 'Ein Schieber, der nichts tut, ist ein leeres Versprechen.');
      expect(find.text('Dieses Gerät meldet keinen Zoombereich.'),
          findsOneWidget);
    });
  });

  group('Die Beschriftungen sagen, was der Knopf tut', () {
    test('Der Fokus-Knopf', () {
      expect(MagnifierScreen.fokusText(false), 'Fokus halten',
          reason: 'Ist der Fokus frei, sagt der Knopf, dass er ihn hält.');
      expect(MagnifierScreen.fokusText(true), 'Fokus frei',
          reason: 'Ist der Fokus festgehalten, sagt der Knopf, dass er ihn '
              'freigibt, und nicht, dass er gehalten wird.');
    });

    test('Der Knopf fürs Anhalten', () {
      expect(MagnifierScreen.bildText(false), 'Einfrieren',
          reason: 'Läuft das Bild, sagt der Knopf, dass er es anhält.');
      expect(MagnifierScreen.bildText(true), 'Weiter',
          reason: 'Steht das Bild, sagt der Knopf, dass es weitergeht.');
    });

    test('Der Hinweis zum Fokus verschwindet beim Freigeben', () {
      expect(MagnifierScreen.fokusHinweis(true), 'Fokus festgehalten',
          reason: 'Solange der Fokus festgehalten wird, soll es dastehen – '
              'sonst wundert man sich, warum das Bild nicht nachführt.');
      expect(MagnifierScreen.fokusHinweis(false), isNull,
          reason: 'Ist der Fokus wieder frei, muss der Satz weg. Ein '
              '„Fokus festgehalten“ über einem Bild, das längst wieder '
              'nachführt, ist ein Satz, der nicht stimmt.');
    });

    test('Der Hinweis zum angehaltenen Bild verschwindet beim Weiterlaufen',
        () {
      expect(MagnifierScreen.bildHinweis(true), 'Bild steht still',
          reason: 'Ein angehaltenes Bild sieht aus wie eine hängende App – '
              'der Satz sagt, dass es Absicht war.');
      expect(MagnifierScreen.bildHinweis(false), isNull,
          reason: 'Läuft das Bild wieder, muss der Satz weg.');
    });
  });

  group('Ohne Kamerasteuerung wird nichts vorgetäuscht', () {
    // Mit der Test-Naht gibt es keine CameraController-Instanz. Die Knöpfe
    // tun dann nichts, und genau das wird hier geprüft: Ein Knopf, der
    // Vollzug meldet, ohne etwas zu tun, ist schlimmer als ein grauer.

    testWidgets('„Fokus halten“ meldet nichts, wenn es nichts zu halten gibt',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);
      await tester.tap(find.text('Fokus halten'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Fokus halten'), findsOneWidget,
          reason: 'Ohne Steuerung wurde nichts festgehalten, also muss der '
              'Knopf weiterhin „Fokus halten“ heißen.');
      expect(find.text('Fokus festgehalten'), findsNothing,
          reason: 'Der Hinweis „Fokus festgehalten“ wäre eine Meldung über '
              'einen Vollzug, den es nicht gab.');
    });

    testWidgets('„Einfrieren“ meldet nichts, wenn es nichts anzuhalten gibt',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);
      await tester.tap(find.text('Einfrieren'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Einfrieren'), findsOneWidget,
          reason: 'Ohne Steuerung wurde das Bild nicht angehalten, also muss '
              'der Knopf weiterhin „Einfrieren“ heißen.');
      expect(find.text('Bild steht still'), findsNothing,
          reason: '„Bild steht still“ wäre gelogen: Es läuft weiter.');
    });

    testWidgets('und das Licht geht nicht an', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);
      await tester.tap(find.byIcon(Icons.flashlight_off));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byIcon(Icons.flashlight_off), findsOneWidget,
          reason: 'Ohne Steuerung brennt kein Licht, also darf das Symbol nicht '
              'auf „an“ springen.');
      expect(find.byIcon(Icons.flashlight_on), findsNothing);
    });

    testWidgets('der Zoomschieber bleibt stehen', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;
      MagnifierScreen.zoomBereichOverride = () async => (min: 1.0, max: 8.0);

      await oeffne(tester);
      tester.widget<Slider>(find.byType(Slider)).onChanged!(4.0);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('1.0×'), findsOneWidget,
          reason: 'Ohne Kamerasteuerung gibt es keinen Zoom; die Zahl darf'
              ' nicht auf 4 springen.');
      expect(find.text('4.0×'), findsNothing);
      expect(tester.widget<Slider>(find.byType(Slider)).value, 1,
          reason: 'Der Schieber steht auf dem Anfangswert, weil nichts'
              ' gesetzt wurde.');
    });
  });

  group('Fokus halten und einfrieren', () {
    testWidgets('beide Knöpfe stehen da', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.text('Fokus halten'), findsOneWidget);
      expect(find.text('Einfrieren'), findsOneWidget);
    });

    testWidgets('beim Umschalten der Linse bleibt gemerkt, welche gewählt ist',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;

      await oeffne(tester);
      await tester.tap(find.text('Linse 2'));
      await wartenBis(
        tester,
        () => gewaehlt(tester, 'Linse 2') &&
            find.text('Einfrieren').evaluate().isNotEmpty,
        warum: ' (die Lupe läuft nach dem Umschalten nicht wieder)',
      );

      expect(gewaehlt(tester, 'Linse 2'), isTrue,
          reason: 'Die gewählte Linse bleibt beim Neuaufbau gewählt.');
      expect(find.text('Fokus halten'), findsOneWidget);
      expect(find.text('Einfrieren'), findsOneWidget);
      // Ob dabei das Licht brennt, lässt sich mit der Naht nicht prüfen:
      // ohne Steuerung gibt es keine Lampe, die man einschalten könnte.
    });
  });

  group('Die Knoepfe liegen nicht unter der Android-Leiste', () {
    /// Die Lupe mit einem Rand unten aufmachen, wie ihn Android für seine
    /// Navigationsleiste meldet.
    Future<void> oeffneMitRand(WidgetTester tester, double unten) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(bottom: unten)),
            child: const MagnifierScreen(),
          ),
        ),
      );
      await wartenBis(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );
    }

    testWidgets('der Rand unten bleibt unter den Knoepfen frei',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      const rand = 48.0;
      await oeffneMitRand(tester, rand);

      // 2400 physische Punkte bei Faktor 1 – siehe bildschirmGross.
      const hoehe = 2400.0;
      for (final beschriftung in ['Fokus halten', 'Einfrieren']) {
        final kasten = tester.getRect(find.text(beschriftung));
        expect(
          kasten.bottom,
          lessThanOrEqualTo(hoehe - rand),
          reason: '„$beschriftung“ ragt in den Rand hinein, den Android '
              'für seine Navigationsleiste meldet – am Gerät liegt der Knopf '
              'dann halb unter den Systemknopfen und ist nicht zu treffen.',
        );
      }
    });

    testWidgets('eingerückt wird genau der gemeldete Rand, kein fester Wert',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1];
      MagnifierScreen.startOverride = () async => null;

      await oeffneMitRand(tester, 0);
      final ohne = tester.getRect(find.text('Einfrieren')).bottom;

      await oeffneMitRand(tester, 48);
      final mit = tester.getRect(find.text('Einfrieren')).bottom;

      // Der Unterschied ist genau der gemeldete Rand. Ein fester
      // Mindestabstand würde hier kleiner herauskommen – und auf einem
      // Gerät mit Gestensteuerung, das gar keinen Rand meldet, Platz
      // fressen, den es nicht zu verschenken gibt.
      expect(ohne - mit, closeTo(48, 0.5),
          reason: 'Die Leiste rückt um genau das ein, was Android meldet.');
    });
  });

  group('Die Linsen beim Namen', () {
    /// Android meldet für diese Kennungen die Angaben [info].
    void linsenMelden(Map<String, LensInfo> info) {
      LensInfoService.holenOverride = () async => info;
    }

    testWidgets('die Linse mit der kleinsten Naheinstellgrenze heißt Makro',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;
      linsenMelden({
        'hinten1': const LensInfo(naheCm: 4),
        'hinten2': const LensInfo(naheCm: 12),
      });

      await oeffne(tester);

      expect(find.text('Makro (4 cm)'), findsOneWidget,
          reason: 'Die Linse, die am nächsten scharf stellt, muss als Makro '
              'erkennbar sein.');
    });

    testWidgets('die andere Linse heißt nach ihrer Zahl, nicht Makro',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;
      linsenMelden({
        'hinten1': const LensInfo(naheCm: 4),
        'hinten2': const LensInfo(naheCm: 12),
      });

      await oeffne(tester);

      expect(find.text('12 cm'), findsOneWidget,
          reason: 'Eine Linse mit gemessener Zahl heißt nach der Zahl.');
      expect(find.textContaining('Makro (12'), findsNothing,
          reason: 'Nur die Linse mit der kleinsten Grenze ist Makro. Hieße '
              'die zweite auch so, wäre das eine falsche Auskunft.');
    });

    testWidgets(
        'eine Linse ohne Zahl heißt weiter nach ihrer Stelle, und die anderen '
        'springen nicht', (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2, hinten3];
      MagnifierScreen.startOverride = () async => null;
      linsenMelden({
        'hinten1': const LensInfo(naheCm: 4),
        'hinten3': const LensInfo(naheCm: 12),
      });

      await oeffne(tester);

      expect(find.text('Makro (4 cm)'), findsOneWidget);
      expect(find.text('12 cm'), findsOneWidget,
          reason: 'Die dritte Linse hat eine Zahl und heißt nach ihr.');
      expect(find.text('Linse 2'), findsOneWidget,
          reason: 'Die zweite Linse hat keine Zahl und heißt darum Linse 2. '
              'Ihre Stelle bleibt, damit die Nummern nicht springen.');
      expect(find.text('Linse 3'), findsNothing,
          reason: 'Die dritte Linse hat eine Zahl; „Linse 3“ wäre veraltet.');
    });

    testWidgets(
        'kommt zu keiner Linse etwas, bleibt alles wie vorher – auch der Satz',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;
      linsenMelden({});

      await oeffne(tester);

      expect(find.text('Linse 1'), findsOneWidget);
      expect(find.text('Linse 2'), findsOneWidget);
      expect(find.textContaining('Makro'), findsNothing,
          reason: 'Ohne eine gemessene Zahl gibt es kein Makro, auch nicht '
              'geraten.');
      expect(
        find.text('Welche Linse am nächsten scharf wird, sagt Android nicht – '
            'probier einmal durch. Die App merkt sich deine.'),
        findsOneWidget,
        reason: 'Weiß die App von keiner Linse etwas, muss der alte Satz '
            'stehen, Wort für Wort.',
      );
    });

    testWidgets(
        'eine Brennweite ohne Naheinstellgrenze zählt als nichts bekannt',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;
      linsenMelden({
        'hinten1': const LensInfo(brennweiteMm: 2.2),
        'hinten2': const LensInfo(brennweiteMm: 5.1),
      });

      await oeffne(tester);

      expect(find.text('Linse 1'), findsOneWidget,
          reason: 'Eine Brennweite sagt nichts über die Entfernung; die Linse '
              'darf nicht nach einer Zahl heißen, die es nicht gibt.');
      expect(find.textContaining('sagt Android nicht'), findsOneWidget,
          reason: 'Ohne Naheinstellgrenze stimmt der alte Satz noch.');
    });

    testWidgets(
        'kommt zu mindestens einer Linse eine Zahl, steht der neue Satz da',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;
      linsenMelden({'hinten1': const LensInfo(naheCm: 4)});

      await oeffne(tester);

      expect(find.textContaining('Die Zahl ist die nächste Entfernung'),
          findsOneWidget,
          reason: 'Sobald Android eine Zahl nennt, muss der Satz erklären, '
              'was sie bedeutet.');
      expect(find.textContaining('sagt Android nicht'), findsNothing,
          reason: 'Der alte Satz sagt, Android verrate nichts – das stimmt '
              'dann nicht mehr.');
    });

    testWidgets('ohne Angaben aus dem Kanal bleibt die Lupe benutzbar',
        (tester) async {
      bildschirmGross(tester);
      MagnifierScreen.kamerasOverride = () async => [hinten1, hinten2];
      MagnifierScreen.startOverride = () async => null;
      // Die Naht schweigt: so wie der Dienst außerhalb von Android.
      LensInfoService.holenOverride = () async => const {};

      await oeffne(tester);

      expect(find.byType(ChoiceChip), findsNWidgets(2),
          reason: 'Fehlen die Angaben, muss die Wahl trotzdem da sein.');
    });
  });

  group('Die Beschriftung einer Linse', () {
    test('ohne Zahl heißt sie nach ihrer Stelle', () {
      expect(MagnifierScreen.linseText(2, null, makro: false), 'Linse 3',
          reason: 'Die Stelle zählt ab eins, auch ohne Zahl.');
    });

    test('mit Zahl wird auf ganze Zentimeter gerundet', () {
      expect(
        MagnifierScreen.linseText(0, const LensInfo(naheCm: 3.6), makro: false),
        '4 cm',
        reason: 'Der Chip zeigt ganze Zentimeter, nicht Nachkommastellen.',
      );
    });

    test('die kleinste gemessene Grenze ist Makro, bei Gleichstand die erste',
        () {
      final kameras = [hinten1, hinten2, hinten3];
      expect(
        MagnifierScreen.makroStelle(kameras, {
          'hinten1': const LensInfo(naheCm: 9),
          'hinten2': const LensInfo(naheCm: 4),
          'hinten3': const LensInfo(naheCm: 4),
        }),
        1,
        reason: 'Makro ist die mit der kleinsten Zahl. Bei Gleichstand bleibt '
            'es bei der ersten, damit es nur eine Makro-Linse gibt.',
      );
    });

    test('ohne jede Zahl gibt es kein Makro', () {
      expect(
        MagnifierScreen.makroStelle([hinten1, hinten2], {
          'hinten1': const LensInfo(brennweiteMm: 2.2),
        }),
        isNull,
        reason: 'Ohne gemessene Grenze darf keine Linse Makro heißen.',
      );
    });
  });
}
