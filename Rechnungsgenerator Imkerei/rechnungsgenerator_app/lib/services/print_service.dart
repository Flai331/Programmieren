import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../utils/app_utils.dart';

/// Was sich von einer Datei drucken lässt.
enum Printable {
  /// Druckt, wie es ist.
  pdf,

  /// Kommt erst auf eine Seite und dann in den Druck-Dialog.
  image,

  /// Nicht aus dieser App. Sie kann die Datei aufbewahren, zeigen, was sie
  /// über sie weiß, und sie an eine App weitergeben, die mehr kann.
  none,
}

/// Der Weg zum Drucker — einmal geschrieben für alle, die ihn gehen.
///
/// Unter Android druckt keine App selbst: Es kommt immer der Druck-Dialog
/// des Systems, in dem Drucker, Kopien und Papier stehen und in dem „Als
/// PDF speichern" auch ein Ziel ist. Direkt auf einen festen Drucker kann
/// das Paket auf Android nicht (`printing`, `PrintingJob.java`:
/// `directPrint = false`). Darum verspricht diese App das nicht und führt
/// auch keine eigene Druckerliste: Steht im Dialog kein Drucker, fehlt der
/// Dienst des Herstellers oder Mopria, und das ist außerhalb der App zu
/// richten.
///
/// Geworfen wird weiter: Was der Imker zu sehen bekommt, entscheidet der
/// Bildschirm, der gedruckt hat — dort steht der Platz für die Meldung.
/// Bricht er den Dialog ab, ist das kein Fehler und es kommt auch keine
/// Meldung.
class PrintService {
  /// Nach der Endung, nicht nach dem gemeldeten MIME-Typ: Die
  /// Dateiauswahl von Android meldet für vieles `application/octet-stream`
  /// — der Name trägt die Wahrheit.
  ///
  /// Ein Name ohne Punkt ist ausdrücklich [Printable.none] und hat keine
  /// Endung: [AppUtils.getFileExtension] zerlegt an `.` und nimmt das
  /// Letzte, gibt für „Preisliste" also den ganzen Namen zurück. Wer das
  /// nicht abfängt, hält eines Tages eine Datei namens „pdf" für ein PDF.
  static Printable kindOf(String fileName) {
    final name = fileName.trim();
    if (!name.contains('.')) return Printable.none;
    final endung = AppUtils.getFileExtension(name).toLowerCase();
    if (endung == 'pdf') return Printable.pdf;
    if (AppUtils.isImageFile(name)) return Printable.image;
    return Printable.none;
  }

  /// Der Satz, der an einer nicht druckbaren Datei steht — mit Endung und
  /// mit dem Weg, der bleibt.
  ///
  /// Bei einer druckbaren Datei ist er leer: Dort steht der Knopf selbst,
  /// und eine Erklärung daneben hätte nichts zu erklären.
  static String whyNot(String fileName) {
    if (kindOf(fileName) != Printable.none) return '';
    final endung = _endung(fileName);
    if (endung.isEmpty) {
      return 'Ohne Endung im Namen weiß die App nicht, was in der Datei '
          'steht, und kann sie darum nicht drucken. Mit „öffnen" geht sie '
          'an eine andere App.';
    }
    return 'Eine $endung-Datei kann diese App nicht drucken — sie druckt '
        'PDF und Bilder. Mit „öffnen" geht sie an eine App, die es kann.';
  }

  /// Die Endung in Großbuchstaben, oder leer, wenn der Name keine trägt.
  static String _endung(String fileName) {
    final name = fileName.trim();
    if (!name.contains('.')) return '';
    return AppUtils.getFileExtension(name).trim().toUpperCase();
  }

  /// Ein fertig gebautes Dokument in den Druck-Dialog. [name] steht dort
  /// und wird auch der Dateiname, wenn der Imker „Als PDF speichern"
  /// wählt — ohne ihn heißt alles „Document".
  Future<void> printDocument(pw.Document doc, {required String name}) async {
    await Printing.layoutPdf(onLayout: (_) => doc.save(), name: name);
  }

  /// Ein PDF, das schon als Bytes dasteht — eine hinterlegte Datei etwa.
  /// Es geht durch, wie es ist: kein Umbau, keine neue Seitengröße.
  Future<void> printPdfBytes(Uint8List bytes, {required String name}) async {
    await Printing.layoutPdf(onLayout: (_) => bytes, name: name);
  }

  /// Ein Bild. Der Druck-Dialog nimmt nur PDF, also kommt es erst auf eine
  /// Seite.
  Future<void> printImageBytes(Uint8List bytes,
      {required String name}) async {
    await printDocument(imageDocument(bytes), name: name);
  }

  /// Ein Bild mittig auf eine A4-Seite, mit Rand und unverzerrt.
  ///
  /// [pw.BoxFit.contain] hält die Kanten im Verhältnis: ein breites Foto
  /// wird nicht gestreckt, ein hohes nicht abgeschnitten. Wirft, wenn in
  /// den Bytes kein Bild steckt, das das Paket zerlegen kann.
  static pw.Document imageDocument(Uint8List bytes) {
    final bild = pw.MemoryImage(bytes);
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
      build: (_) => pw.Center(child: pw.Image(bild, fit: pw.BoxFit.contain)),
    ));
    return doc;
  }
}
