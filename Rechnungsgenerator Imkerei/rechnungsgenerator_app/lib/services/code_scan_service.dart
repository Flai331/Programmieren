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
/// Gelesen wird von einem **Standbild**, nicht aus einem Kamerastrom.
/// Das ist Absicht: Dasselbe Verfahren trägt in dieser App schon die
/// Handschrift-Erkennung, es braucht keine eigene Kameraoberfläche, und
/// ein Foto lässt sich auch bei Kellerlicht zweimal machen. Ein Strom
/// wäre flüssiger – aber erst, wenn das hier trägt.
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
      final codes = <String>[];
      for (final code in gefunden) {
        final wert = code.rawValue?.trim();
        if (wert != null && wert.isNotEmpty) codes.add(wert);
      }
      return CodeScanReading(codes: codes);
    } catch (e) {
      return CodeScanReading.failed('$e');
    }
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
