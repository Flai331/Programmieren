import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

/// Was auf einem Foto an Codes stand.
class CodeScanReading {
  /// Die gelesenen Inhalte, einer je Code. Mehr als einer ist kein
  /// Fehler: Auf einem Foto vom Regal können drei Eimer stehen.
  final List<String> codes;

  /// Woran die Erkennung selbst gescheitert ist – nicht „kein Code im
  /// Bild", sondern „die Erkennung lief nicht".
  ///
  /// Die Unterscheidung ist der Grund, warum dieser Dienst sie überhaupt
  /// weitergibt: Ein leeres Bild heißt „nochmal zielen", ein Fehler hier
  /// heißt „das Paket fehlt auf diesem Gerät". Zwei verschiedene
  /// Antworten, und der Imker soll die richtige bekommen.
  final String? error;

  /// Nichts gefunden – egal ob mangels Code oder mangels Erkennung.
  bool get isEmpty => codes.isEmpty;

  const CodeScanReading({required this.codes, this.error});

  const CodeScanReading.empty() : codes = const [], error = null;

  const CodeScanReading.failed(String grund) : codes = const [], error = grund;
}

/// QR-Codes von einem Foto lesen.
///
/// Die einzige Stelle der App, die die Code-Erkennung anfasst – dasselbe
/// Muster wie `BucketScanService` bei der Handschrift, und aus demselben
/// Grund: Die native Abhängigkeit (ML Kit) steckt in diesem einen Dienst.
/// Was danach mit dem gelesenen Text passiert, ist reines Dart und auch
/// ohne Kamera prüfbar.
///
/// Zwei Eingänge, eine Erkennung: [read] nimmt ein **Standbild** (das
/// Foto), [readFrame] ein einzelnes Bild aus dem **Kamerastrom** (den
/// Sucher). Beide landen bei demselben `BarcodeScanner`, und das ist der
/// Punkt: Die nativen Regeln für R8 sind für diesen einen Weg
/// geschrieben und an einem veröffentlichten Paket bewiesen.
///
/// Das Foto bleibt und ist kein Notnagel: Es ist der Weg für den Code,
/// der nicht scharf werden will – zweimal zielen geht beim Standbild,
/// im Strom nicht.
///
/// Erkannt wird ohne Netz. Im Honigraum gibt es keins.
class CodeScanService {
  /// Nur QR. Die Formate kosten Rechenzeit je Bild, und auf einem Eimer
  /// klebt kein EAN-13.
  final BarcodeScanner _scanner = BarcodeScanner(
    formats: const [BarcodeFormat.qrCode],
  );

  /// Ein Foto nach Codes durchsehen.
  ///
  /// Wirft nicht: Ein Fehlschlag kommt als [CodeScanReading.failed]
  /// zurück und ist damit anzeigbar, statt den Bildschirm mitzunehmen.
  Future<CodeScanReading> read(String imagePath) async {
    try {
      final gefunden = await _scanner.processImage(
        InputImage.fromFilePath(imagePath),
      );
      return CodeScanReading(codes: _werte(gefunden));
    } catch (e) {
      return CodeScanReading.failed('$e');
    }
  }

  /// Ein einzelnes Bild aus dem Kamerastrom nach Codes durchsehen.
  ///
  /// [bytes] ist die NV21-Ebene, wie `camera` sie bei
  /// `ImageFormatGroup.nv21` liefert – ein Puffer, nicht drei.
  /// [metadata] kommt aus [metadataFor]; dort steht, warum sie nicht aus
  /// dem Bild selbst gelesen wird.
  ///
  /// Wirft nicht, aus demselben Grund wie [read]: Ein Fehlschlag mitten
  /// im Strom darf den Sucher nicht mitnehmen.
  Future<CodeScanReading> readFrame({
    required Uint8List bytes,
    required InputImageMetadata metadata,
  }) async {
    try {
      final gefunden = await _scanner.processImage(
        InputImage.fromBytes(bytes: bytes, metadata: metadata),
      );
      return CodeScanReading(codes: _werte(gefunden));
    } catch (e) {
      return CodeScanReading.failed('$e');
    }
  }

  /// Die gelesenen Inhalte, getrimmt und ohne Leere.
  ///
  /// Eine Stelle für beide Eingänge: Hätte der Strom seine eigene
  /// Schleife, wäre „leerer Code" dort irgendwann etwas anderes als beim
  /// Foto.
  static List<String> _werte(List<Barcode> gefunden) {
    final codes = <String>[];
    for (final code in gefunden) {
      final wert = code.rawValue?.trim();
      if (wert != null && wert.isNotEmpty) codes.add(wert);
    }
    return codes;
  }

  /// Die Bildkennzeichen für ML Kit. Rein, und darum ohne Kamera prüfbar.
  ///
  /// Gibt `null`, wenn [rotationDegrees] keine Kameradrehung ist —
  /// geraten wird nicht.
  ///
  /// **Das Format steht hier fest auf NV21**, und zwar ausdrücklich
  /// *ohne* ins Bild zu sehen. Grund: Das Bild sagt darüber nicht
  /// verlässlich die Wahrheit. `camera_android_camerax` 0.7.6+3 sagt in
  /// seiner README
  ///
  ///   „streamed images will still have the `ImageFormatGroup.yuv420`
  ///    format, but their image data will be formatted in NV21"
  ///
  /// und tut in seinem Quelltext das Gegenteil — es überschreibt das
  /// Format auf `nv21` („CameraX still reports YUV_420_888 if the
  /// underlying format is NV21"). README und Code widersprechen sich
  /// also in **derselben** veröffentlichten Fassung. Wer dem Bild
  /// glaubt, glaubt einem Münzwurf, und ML Kit bekommt beim falschen
  /// Ausgang das falsche Format: kein Treffer, keine Fehlermeldung, nur
  /// nichts.
  ///
  /// Richtig ist NV21, weil der Sucher die Kamera mit
  /// `ImageFormatGroup.nv21` aufmacht. Was dort hineingeht, steht hier.
  static InputImageMetadata? metadataFor({
    required int width,
    required int height,
    required int rotationDegrees,
    required int bytesPerRow,
  }) {
    final drehung = rotationFrom(rotationDegrees);
    if (drehung == null) return null;
    return InputImageMetadata(
      size: Size(width.toDouble(), height.toDouble()),
      rotation: drehung,
      format: InputImageFormat.nv21,
      bytesPerRow: bytesPerRow,
    );
  }

  /// Drehung in Grad zu ML Kits Stufen.
  ///
  /// 0, 90, 180, 270 — alles andere ist keine Kameradrehung und wird
  /// nicht gerundet. Ein um 45 Grad gedrehtes Bild gibt es nicht; käme
  /// die Zahl trotzdem, wäre sie ein Fehler weiter vorn, und den auf die
  /// nächste Stufe zu runden hieße, ihn zu verstecken.
  @visibleForTesting
  static InputImageRotation? rotationFrom(int grad) => switch (grad) {
        0 => InputImageRotation.rotation0deg,
        90 => InputImageRotation.rotation90deg,
        180 => InputImageRotation.rotation180deg,
        270 => InputImageRotation.rotation270deg,
        _ => null,
      };

  /// Um wie viel Grad das Kamerabild gedreht werden muss, damit ML Kit es
  /// aufrecht sieht.
  ///
  /// Zwei Drehungen kommen zusammen: wie der Sensor im Gehäuse sitzt
  /// ([sensorOrientation], beim Handy meist 90) und wie der Imker das
  /// Handy hält ([deviceOrientation]). Bei der **Frontkamera** addieren
  /// sie sich, bei der rückwärtigen heben sie sich teilweise auf — das
  /// Bild ist dort spiegelbildlich.
  ///
  /// Ohne diese Rechnung liest ML Kit ein um 90 Grad gekipptes Bild.
  /// QR-Codes sind zwar in jeder Lage lesbar, aber nicht in jeder
  /// gleich gut, und bei schlechtem Licht entscheidet genau das.
  ///
  /// Rein: keine Kamera, kein Gerät, prüfbar.
  static int? rotationDegreesFor({
    required int sensorOrientation,
    required DeviceOrientation deviceOrientation,
    required bool frontLens,
  }) {
    if (rotationFrom(sensorOrientation) == null) return null;
    final gehalten = switch (deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    return frontLens
        ? (sensorOrientation + gehalten) % 360
        : (sensorOrientation - gehalten + 360) % 360;
  }

  /// Die Erkennung freigeben. Sie hält natives Gerät – ein offener
  /// Leser nach dem Verlassen des Bildschirms wäre ein Leck.
  Future<void> dispose() async {
    try {
      await _scanner.close();
    } catch (_) {
      // Beim Aufräumen ist ein Fehlschlag ohne Folgen.
    }
  }
}
