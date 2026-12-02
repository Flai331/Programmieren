import 'package:beebrain/screens/camera_scan_screen.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Sucher — was an ihm ohne Kamera prüfbar ist.
///
/// Das ist die Oberfläche: die drei Absagen samt ihrem Ausweg, die
/// Hinweiszeile und die Knöpfe. **Nicht** geprüft ist, ob ML Kit mit dem
/// Strom mitkommt oder ob die Taschenlampe im Keller reicht — das sagt
/// das Gerät, und hier wird es nicht behauptet.
void main() {
  const kamera = CameraDescription(
    name: 'hinten',
    lensDirection: CameraLensDirection.back,
    sensorOrientation: 90,
  );

  tearDown(() {
    CameraScanScreen.kameraOverride = null;
    CameraScanScreen.startOverride = null;
  });

  Future<void> oeffne(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: CameraScanScreen()));
    // Das Starten ist asynchron; `pumpAndSettle` taugt nicht, solange
    // der Kreis sich dreht.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 10));
    }
  }

  group('Die drei Absagen nennen jede ihren Ausweg', () {
    testWidgets('Keine Kamera im Gerät: NFC bleibt', (tester) async {
      CameraScanScreen.kameraOverride = () async => null;

      await oeffne(tester);

      expect(find.textContaining('keine Kamera'), findsOneWidget);
      expect(find.textContaining('NFC'), findsWidgets,
          reason: 'Eine Absage ohne Ausweg lässt den Imker im Keller stehen.');
      expect(find.text('Zu Foto und NFC'), findsOneWidget);
    });

    testWidgets('Zugriff abgelehnt: der Weg in die Einstellungen steht da',
        (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => 'CameraAccessDenied';

      await oeffne(tester);

      expect(find.textContaining('darf nicht an die Kamera'), findsOneWidget);
      expect(find.textContaining('Berechtigungen'), findsOneWidget);
    });

    testWidgets('Kamera belegt: die andere App wird genannt', (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => 'cameraNotFound';

      await oeffne(tester);

      expect(find.textContaining('andere App'), findsOneWidget);
    });

    testWidgets('Ein unbekannter Fehler bekommt den allgemeinen Satz',
        (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => 'irgendwasNeues';

      await oeffne(tester);

      expect(find.textContaining('lässt sich nicht starten'), findsOneWidget);
      expect(find.textContaining('Foto und NFC gehen weiter'), findsOneWidget);
    });
  });

  group('Läuft der Sucher', () {
    testWidgets('steht die Hinweiszeile da, und der Weg zurück', (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.text('Code hinhalten'), findsOneWidget);
      expect(find.text('Zurück für Foto oder NFC'), findsOneWidget);
    });

    testWidgets('gibt es Licht und Bild-festhalten', (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.byIcon(Icons.flashlight_off), findsOneWidget);
      expect(find.byIcon(Icons.pause), findsOneWidget);

      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byIcon(Icons.play_arrow), findsOneWidget,
          reason: 'Festgehalten heißt: der Knopf bietet jetzt „Weiter" an.');
    });

    testWidgets('und keine Absage', (tester) async {
      CameraScanScreen.kameraOverride = () async => kamera;
      CameraScanScreen.startOverride = () async => null;

      await oeffne(tester);

      expect(find.text('Zu Foto und NFC'), findsNothing);
    });
  });

  group('Die Sätze selbst', () {
    test('Jede Absage hat ihren eigenen Satz', () {
      final saetze = {
        for (final code in [
          CameraScanScreen.keineKamera,
          'CameraAccessDenied',
          'CameraPermissionsRequestOngoing',
          'cameraNotFound',
          null,
        ])
          code: CameraScanScreen.absageText(code)
      };

      expect(saetze.values.toSet().length, saetze.length,
          reason: 'Zwei verschiedene Absagen mit demselben Satz sind eine '
              'Absage zu wenig.');
      for (final satz in saetze.values) {
        expect(satz.trim(), isNotEmpty);
      }
    });

    test('Die drei Arten „abgelehnt" sagen dasselbe', () {
      // Android unterscheidet sie, der Imker nicht: Er muss in die
      // Einstellungen, und das steht in allen drei Fällen da.
      final einer = CameraScanScreen.absageText('CameraAccessDenied');
      expect(CameraScanScreen.absageText('CameraAccessDeniedWithoutPrompt'),
          einer);
      expect(CameraScanScreen.absageText('CameraAccessRestricted'), einer);
    });
  });
}
