import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../utils/bucket_code.dart';
import '../utils/feedback_service.dart';

/// Was eine Kamera-Lesung ergeben hat.
class BucketScanReading {
  /// Der ganze erkannte Text, Zeile für Zeile verbunden. Nur zum Anzeigen,
  /// wenn nichts getroffen wurde – damit der Imker sieht, was die Kamera
  /// gelesen hat, statt nur „nicht erkannt" zu lesen.
  final String rawText;

  /// Die Bruchstücke, geordnet von der aussichtsreichsten Zusammensetzung
  /// zur dürftigsten. Siehe [BucketCode.fragments].
  final List<String> fragments;

  /// Woran die Erkennung **selbst** gescheitert ist – nicht „kein Text im
  /// Bild", sondern „die Erkennung lief nicht".
  ///
  /// Die Unterscheidung ist teuer bezahlt worden: Bis Build 39 fing [read]
  /// jeden Fehler weg und gab eine leere Lesung zurück. Auf dem Bildschirm
  /// stand dann „Auf dem Bild war kein Text zu finden" – für **beides**.
  /// Ein Foto mit zu schwieriger Handschrift und eine Erkennung, die gar
  /// nicht erst anlief, sahen gleich aus. Damit war von außen nicht zu
  /// entscheiden, woran es liegt, und genau diese Frage stand im Raum.
  ///
  /// Zwei Krankheiten, zwei Sätze. `CodeScanReading.error` macht es beim
  /// QR-Leser seit jeher so; hier zieht es nach.
  final String? error;

  /// Hat die Erkennung überhaupt etwas gefunden?
  bool get isEmpty => fragments.isEmpty;

  /// Lief die Erkennung gar nicht? Dann liegt es nicht am Bild.
  bool get didNotRun => error != null;

  const BucketScanReading({
    required this.rawText,
    required this.fragments,
    this.error,
  });

  const BucketScanReading.empty()
      : rawText = '',
        fragments = const [],
        error = null;

  /// Die Erkennung lief nicht.
  const BucketScanReading.failed(String grund)
      : rawText = '',
        fragments = const [],
        error = grund;
}

/// Handschrift vom Eimer lesen.
///
/// Die einzige Stelle der App, die die Texterkennung anfasst. Das ist
/// Absicht: Die native Abhängigkeit (ML Kit) steckt in diesem einen
/// Dienst, und der Abgleich dahinter ([BucketCode.matchAny]) ist reines
/// Dart. Bricht die Erkennung weg, bleibt das Lager vollständig
/// benutzbar – der Code lässt sich immer eintippen.
///
/// Erkannt wird mit dem lateinischen Modell, das im Paket steckt. Es
/// braucht kein Netz, und das ist hier der Punkt: Im Honigraum oder im
/// Keller gibt es keins.
class BucketScanService {
  /// Nur das lateinische Modell liegt dem Paket bei; die anderen Schriften
  /// sind `compileOnly` und wären zur Laufzeit nicht da.
  final TextRecognizer _recognizer =
      TextRecognizer(script: TextRecognitionScript.latin);

  /// Ein Foto lesen und in Bruchstücke zerlegen.
  ///
  /// Wirft nicht: Eine fehlgeschlagene Erkennung ist kein Fehler, den der
  /// Imker ausbaden soll – sie führt zur Tastatur.
  Future<BucketScanReading> read(String imagePath) async {
    try {
      final erkannt =
          await _recognizer.processImage(InputImage.fromFilePath(imagePath));

      final zeilen = _zeilenAus(erkannt);
      final bruchstuecke = BucketCode.fragments(zeilen);
      FeedbackService.logEvent('Eimer-Code gelesen', details: {
        'Zeilen': zeilen.length.toString(),
        'Bruchstücke': bruchstuecke.length.toString(),
      });
      return BucketScanReading(
        rawText: erkannt.text.trim(),
        fragments: bruchstuecke,
      );
    } catch (e, s) {
      FeedbackService.logError('Texterkennung fehlgeschlagen: $e',
          context: 'BucketScanService.read', stackTrace: s);
      return BucketScanReading.failed('$e');
    }
  }

  /// Ein einzelnes Bild aus dem **Kamerastrom** lesen.
  ///
  /// Zwilling zu [read], und aus demselben Grund wie bei
  /// `CodeScanService.readFrame` ein zweiter Eingang statt eines zweiten
  /// Dienstes: Beide landen bei demselben `TextRecognizer`, und die
  /// nativen Regeln für R8 sind für diesen einen Weg geschrieben.
  ///
  /// [bytes] ist die NV21-Ebene, wie `camera` sie bei
  /// `ImageFormatGroup.nv21` liefert – ein Puffer, nicht drei.
  /// [metadata] kommt aus `CodeScanService.metadataFor`; dort steht auch,
  /// warum das Format nicht aus dem Bild selbst gelesen wird.
  ///
  /// Wirft nicht: Ein Fehlschlag mitten im Strom darf den Sucher nicht
  /// mitnehmen.
  Future<BucketScanReading> readFrame({
    required Uint8List bytes,
    required InputImageMetadata metadata,
  }) async {
    try {
      final erkannt = await _recognizer.processImage(
        InputImage.fromBytes(bytes: bytes, metadata: metadata),
      );
      return BucketScanReading(
        rawText: erkannt.text.trim(),
        fragments: BucketCode.fragments(_zeilenAus(erkannt)),
      );
    } catch (e) {
      // **Kein Protokolleintrag.** Im Strom käme er fünfmal je Sekunde
      // und verstopfte das Protokoll, in dem der eine Fehlschlag vom Foto
      // stehen soll. Der Sucher zeigt es stattdessen in seiner
      // Hinweiszeile – dort, wo der Imker ohnehin hinsieht.
      return BucketScanReading.failed('$e');
    }
  }

  /// Von der Baumstruktur der Erkennung bleibt, was der Abgleich braucht:
  /// je Zeile die einzelnen Stücke.
  ///
  /// Ein handgeschriebenes `FR-26-002` kommt je nach Schrift als ein Stück
  /// an, als zwei oder als drei – darum zählt die Gliederung, nicht der
  /// Fließtext. **Eine** Stelle für Foto und Strom: Hätte jeder seine
  /// eigene Schleife, hieße „ein Stück" dort irgendwann etwas anderes als
  /// hier, und der Abgleich bekäme je nach Weg anderes Futter.
  static List<List<String>> _zeilenAus(RecognizedText erkannt) {
    final zeilen = <List<String>>[];
    for (final block in erkannt.blocks) {
      for (final zeile in block.lines) {
        final stuecke = <String>[];
        for (final element in zeile.elements) {
          final text = element.text.trim();
          if (text.isNotEmpty) stuecke.add(text);
        }
        // Rückfall auf die ganze Zeile: Kommt die Erkennung ohne
        // Gliederung zurück, ist der Zeilentext alles, was es gibt.
        if (stuecke.isEmpty && zeile.text.trim().isNotEmpty) {
          stuecke.add(zeile.text.trim());
        }
        if (stuecke.isNotEmpty) zeilen.add(stuecke);
      }
    }
    return zeilen;
  }

  /// Die Erkennung freigeben. Sie hält natives Gerät – ein offener
  /// Erkenner nach dem Verlassen des Bildschirms wäre ein Leck.
  Future<void> dispose() async {
    try {
      await _recognizer.close();
    } catch (_) {
      // Beim Aufräumen ist ein Fehlschlag ohne Folgen.
    }
  }
}
