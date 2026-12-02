import 'package:beebrain/services/code_scan_service.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

/// Was am Bild aus dem Kamerastrom ohne Kamera prüfbar ist.
///
/// Das ist mehr, als es aussieht: Die zwei Fehler, die den Sucher
/// lautlos nutzlos machen – ein falsch angegebenes Bildformat und eine
/// falsche Drehung –, stecken beide in reinen Funktionen.
void main() {
  group('Das Format steht fest auf NV21', () {
    test('Auch wenn das Bild selbst „yuv420" behauptet', () {
      // Genau das ist der Fall: camera_android_camerax sagt in seiner
      // README, gestromte Bilder trügen weiter `yuv420`, und
      // überschreibt das Format im Quelltext derselben Fassung auf
      // `nv21`. Darum wird hier nicht ins Bild gesehen.
      final m = CodeScanService.metadataFor(
        width: 1280,
        height: 720,
        rotationDegrees: 90,
        bytesPerRow: 1280,
      );

      expect(m, isNotNull);
      expect(m!.format, InputImageFormat.nv21);
    });

    test('Breite, Höhe und bytesPerRow kommen durch', () {
      final m = CodeScanService.metadataFor(
        width: 1280,
        height: 720,
        rotationDegrees: 0,
        bytesPerRow: 1280,
      )!;

      expect(m.size.width, 1280);
      expect(m.size.height, 720);
      expect(m.bytesPerRow, 1280);
      expect(m.rotation, InputImageRotation.rotation0deg);
    });

    test('Eine unmögliche Drehung gibt gar keine Kennzeichen', () {
      expect(
        CodeScanService.metadataFor(
            width: 1280, height: 720, rotationDegrees: 45, bytesPerRow: 1280),
        isNull,
      );
    });
  });

  group('Drehung in Grad zu ML Kits Stufen', () {
    test('Die vier, die es gibt', () {
      expect(CodeScanService.rotationFrom(0), InputImageRotation.rotation0deg);
      expect(CodeScanService.rotationFrom(90), InputImageRotation.rotation90deg);
      expect(
          CodeScanService.rotationFrom(180), InputImageRotation.rotation180deg);
      expect(
          CodeScanService.rotationFrom(270), InputImageRotation.rotation270deg);
    });

    test('Alles andere wird nicht gerundet', () {
      // 45 auf 0 zu runden würde einen Fehler weiter vorn verstecken.
      for (final grad in [45, 1, 89, 91, 271, 360, -90, 10000]) {
        expect(CodeScanService.rotationFrom(grad), isNull,
            reason: '$grad ist keine Kameradrehung');
      }
    });
  });

  group('Wie das Bild gedreht werden muss', () {
    test('Rückkamera, Handy aufrecht: die Sensordrehung allein', () {
      expect(
        CodeScanService.rotationDegreesFor(
          sensorOrientation: 90,
          deviceOrientation: DeviceOrientation.portraitUp,
          frontLens: false,
        ),
        90,
      );
    });

    test('Rückkamera, Handy gekippt: die Drehungen heben sich auf', () {
      expect(
        CodeScanService.rotationDegreesFor(
          sensorOrientation: 90,
          deviceOrientation: DeviceOrientation.landscapeLeft,
          frontLens: false,
        ),
        0,
      );
      expect(
        CodeScanService.rotationDegreesFor(
          sensorOrientation: 90,
          deviceOrientation: DeviceOrientation.landscapeRight,
          frontLens: false,
        ),
        180,
      );
    });

    test('Frontkamera: sie addieren sich', () {
      // Das Bild ist dort spiegelbildlich — darum plus statt minus.
      expect(
        CodeScanService.rotationDegreesFor(
          sensorOrientation: 90,
          deviceOrientation: DeviceOrientation.landscapeLeft,
          frontLens: true,
        ),
        180,
      );
    });

    test('Das Ergebnis bleibt im Kreis', () {
      for (final sensor in [0, 90, 180, 270]) {
        for (final lage in DeviceOrientation.values) {
          for (final front in [true, false]) {
            final grad = CodeScanService.rotationDegreesFor(
              sensorOrientation: sensor,
              deviceOrientation: lage,
              frontLens: front,
            );
            expect(grad, isNotNull);
            expect(CodeScanService.rotationFrom(grad!), isNotNull,
                reason: 'sensor=$sensor lage=$lage front=$front gab $grad — '
                    'und das wäre für ML Kit keine Drehung');
          }
        }
      }
    });

    test('Ein unmöglicher Sensorwert wird nicht hingebogen', () {
      expect(
        CodeScanService.rotationDegreesFor(
          sensorOrientation: 45,
          deviceOrientation: DeviceOrientation.portraitUp,
          frontLens: false,
        ),
        isNull,
      );
    });
  });
}
