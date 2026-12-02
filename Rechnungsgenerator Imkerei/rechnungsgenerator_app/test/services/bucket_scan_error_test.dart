import 'package:beebrain/services/bucket_scan_service.dart';
import 'package:beebrain/services/code_scan_service.dart';
import 'package:beebrain/services/frame_reader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// „Nichts gefunden" und „lief gar nicht" sind zwei verschiedene Dinge.
///
/// Bis Build 39 sahen sie gleich aus: Der Dienst fing jeden Fehler weg
/// und gab eine leere Lesung zurück, und auf dem Bildschirm stand für
/// beides „Auf dem Bild war kein Text zu finden". Damit war von außen
/// nicht zu entscheiden, ob die Handschrift zu schwierig war oder ob die
/// Erkennung gar nicht erst anlief – und genau diese Frage stand im Raum.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kanal = MethodChannel('google_mlkit_text_recognizer');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Die Erkennung antwortet, wie [antwort] es sagt – oder wirft.
  void erkennungAntwortet(Future<Object?> Function(MethodCall) antwort) {
    messenger.setMockMethodCallHandler(kanal, antwort);
  }

  tearDown(() => messenger.setMockMethodCallHandler(kanal, null));

  group('Der Dienst sagt, woran es lag', () {
    test('Bricht die Erkennung weg, steht der Grund in der Lesung', () {
      erkennungAntwortet((_) async {
        throw PlatformException(code: 'error', message: 'kein Bauteil');
      });

      return BucketScanService().read('/tmp/eimer.jpg').then((lesung) {
        expect(lesung.didNotRun, isTrue);
        expect(lesung.error, contains('kein Bauteil'));
        expect(lesung.isEmpty, isTrue,
            reason: 'ohne Erkennung gibt es auch nichts zu lesen');
      });
    });

    test('Ein Bild ohne Text ist kein Fehler', () async {
      erkennungAntwortet((_) async => {'text': '', 'blocks': <Object>[]});

      final lesung = await BucketScanService().read('/tmp/leer.jpg');
      expect(lesung.isEmpty, isTrue);
      expect(lesung.didNotRun, isFalse,
          reason: 'hier hilft besseres Licht – beim Fehlschlag nicht');
      expect(lesung.error, isNull);
    });

    test('Dasselbe gilt für das Bild aus dem Strom', () {
      erkennungAntwortet((_) async {
        throw PlatformException(code: 'error', message: 'weg');
      });

      return BucketScanService()
          .readFrame(
            bytes: Uint8List(4),
            metadata: CodeScanService.metadataFor(
              width: 4,
              height: 1,
              rotationDegrees: 0,
              bytesPerRow: 4,
            )!,
          )
          .then((lesung) => expect(lesung.didNotRun, isTrue));
    });
  });

  group('Die zwei Lagen tragen zwei Sätze', () {
    test('Ohne Text im Bild: der Satz vom Bild', () {
      final satz = BucketScanReading.empty();
      expect(satz.didNotRun, isFalse);
    });

    test('Ein Fehlschlag im Sucher nennt die Erkennung, nicht das Bild', () {
      final leser = BucketCodeFrameReader(codes: const ['FR-26-002']);
      final folge =
          leser.entscheide(const BucketScanReading.failed('PlatformException'));
      expect(folge.hinweis, contains('Texterkennung'));
    });
  });
}
