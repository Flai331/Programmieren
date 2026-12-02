import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/models.dart';
import 'pdf_fonts.dart';

/// Ein Etikett: ein Code und was im Klartext dabeisteht.
///
/// **Der Klartext ist Pflicht.** Ein Aufkleber, den nur ein Handy lesen
/// kann, ist im Keller nichts wert: Bei schlechtem Licht, mit klebrigen
/// Händen oder bei leerem Akku muss dastehen, was drin ist. Darum nimmt
/// [LabelSpec] einen leeren [title] nicht an — das ist keine Kleinigkeit,
/// die sich später nachrüsten lässt, sondern der Unterschied zwischen einem
/// Etikett und einem Muster.
class LabelSpec {
  /// Was der QR-Code trägt. Beim Eimer sein Code, beim Volk die `qr_id`,
  /// beim Ort der erzeugte Wert.
  final String value;

  /// Die große Zeile — beim Eimer der Code, beim Volk die Bezeichnung,
  /// beim Ort der Name.
  final String title;

  /// Die kleine Zeile darunter. Darf leer sein: Beim Ort gibt es nichts
  /// weiter zu sagen als seinen Namen.
  final String subtitle;

  LabelSpec({
    required this.value,
    required this.title,
    this.subtitle = '',
  }) {
    if (value.trim().isEmpty) {
      throw ArgumentError.value(value, 'value', 'Ein Etikett ohne Code');
    }
    if (title.trim().isEmpty) {
      throw ArgumentError.value(
          title,
          'title',
          'Ein Etikett ohne Klartext. Was nur ein Handy lesen kann, '
              'ist im Keller nichts wert.');
    }
  }

  /// Das Etikett eines Eimers: der Code groß, Sorte und Jahr klein.
  ///
  /// Der QR-Code trägt denselben Code, der mit Permanentmarker auf dem
  /// Deckel steht — gespeichert werden muss dafür nichts.
  factory LabelSpec.forBucket(HoneyBucketModel bucket) => LabelSpec(
        value: bucket.code,
        title: bucket.code,
        subtitle: '${bucket.varietyLabel} · ${bucket.harvestDate.year}',
      );

  /// Das Etikett eines Volkes. Der QR-Code trägt die `qr_id` — dieselbe,
  /// die auch auf der Stockkarte steht.
  ///
  /// Keine zweite Zeile: `displayLabel` trägt Nummer und Ort schon
  /// („#7 · Hausstand"), und den Ort zweimal zu drucken sagt nichts
  /// doppelt so gut.
  factory LabelSpec.forHive(HiveModel hive) => LabelSpec(
        value: hive.qrId,
        title: hive.displayLabel,
      );

  /// Das Etikett eines Ortes.
  ///
  /// Hier wird der Wert **mitgegeben**, nicht abgeleitet: Einen Ort gibt es
  /// in der Datenbank nicht, also trägt er keine Kennung, die man drucken
  /// könnte. Der Wert wird beim Drucken erzeugt und über `ScanService.learn`
  /// auf den Namen gelegt.
  factory LabelSpec.forPlace(String name, String value) => LabelSpec(
        value: value,
        title: name,
      );
}

/// Etiketten auf A4 drucken.
///
/// Zwei Spalten, fünf Zeilen, 105 × 59 mm je Etikett — groß genug, dass der
/// Code im Kellerlicht und aus einem halben Meter gelesen wird, und klein
/// genug, dass zehn Eimer auf ein Blatt gehen. Das entspricht den gängigen
/// Bogen mit zehn Etiketten; geschnitten wird an den Hilfslinien.
///
/// Gebaut wie `PdfHiveService`: dieselben Schriften aus dem Paket, derselbe
/// Weg hinaus über `pdf.save()` und `SharePlus`.
class PdfLabelService {
  static final PdfLabelService _instance = PdfLabelService._internal();
  PdfLabelService._internal();
  factory PdfLabelService() => _instance;

  static const _peach = PdfColor(0.992, 0.627, 0.522);

  /// Etiketten je Blatt: zwei Spalten, fünf Zeilen.
  static const int columns = 2;
  static const int rows = 5;
  static const int perSheet = columns * rows;

  /// Wie viele Blätter [anzahl] Etiketten brauchen.
  ///
  /// Aufgerundet, und darum mit `+ perSheet - 1`: Elf Etiketten sind zwei
  /// Blätter, nicht eins. Rein, damit die Grenze zwischen zehn und elf
  /// ohne PDF prüfbar ist.
  static int sheetsFor(int anzahl) =>
      anzahl <= 0 ? 0 : (anzahl + perSheet - 1) ~/ perSheet;

  /// Die Etiketten blattweise aufteilen, in der gegebenen Reihenfolge.
  ///
  /// Das letzte Blatt bleibt unvollständig, statt aufgefüllt zu werden: Ein
  /// erfundenes elftes Etikett wäre ein Aufkleber, der auf nichts zeigt.
  static List<List<LabelSpec>> chunk(List<LabelSpec> etiketten) {
    final blaetter = <List<LabelSpec>>[];
    for (var i = 0; i < etiketten.length; i += perSheet) {
      final ende =
          i + perSheet < etiketten.length ? i + perSheet : etiketten.length;
      blaetter.add(etiketten.sublist(i, ende));
    }
    return blaetter;
  }

  /// Der Etikettenbogen. Ohne Etiketten kommt ein Dokument ohne Seite
  /// zurück — kein leeres Blatt, das niemand bestellt hat.
  Future<pw.Document> labelSheet(List<LabelSpec> etiketten) async {
    final base = await PdfFonts.regular();
    final bold = await PdfFonts.bold();

    final doc = pw.Document();
    for (final blatt in chunk(etiketten)) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(5 * PdfPageFormat.mm),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              for (var zeile = 0; zeile < rows; zeile++)
                pw.Expanded(
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      for (var spalte = 0; spalte < columns; spalte++)
                        pw.Expanded(
                          child: _etikett(
                            base,
                            bold,
                            _an(blatt, zeile * columns + spalte),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return doc;
  }

  /// Das Etikett an dieser Stelle — oder null, wo das Blatt ausgeht.
  static LabelSpec? _an(List<LabelSpec> blatt, int i) =>
      i < blatt.length ? blatt[i] : null;

  /// Ein Feld auf dem Bogen. Leere Felder bleiben leer, behalten aber ihren
  /// Platz: Sonst rutschen die übrigen Etiketten aus dem Raster, und der
  /// Bogen passt nicht mehr zum Aufkleberpapier.
  pw.Widget _etikett(pw.Font base, pw.Font bold, LabelSpec? spec) {
    if (spec == null) return pw.SizedBox();
    return pw.Container(
      margin: const pw.EdgeInsets.all(1 * PdfPageFormat.mm),
      padding: const pw.EdgeInsets.all(3 * PdfPageFormat.mm),
      decoration: pw.BoxDecoration(
        // Eine dünne Hilfslinie: Wer von Hand schneidet, braucht sie, und
        // auf vorgestanztem Papier fällt sie nicht auf.
        border: pw.Border.all(color: PdfColors.grey300, width: 0.3),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(),
            data: spec.value,
            width: 30 * PdfPageFormat.mm,
            height: 30 * PdfPageFormat.mm,
            drawText: false,
          ),
          pw.SizedBox(width: 4 * PdfPageFormat.mm),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text(
                  spec.title,
                  style: pw.TextStyle(font: bold, fontSize: 18),
                  maxLines: 2,
                ),
                if (spec.subtitle.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 1.5 * PdfPageFormat.mm),
                  pw.Text(
                    spec.subtitle,
                    style: pw.TextStyle(
                        font: base, fontSize: 10, color: PdfColors.grey700),
                    maxLines: 2,
                  ),
                ],
                pw.SizedBox(height: 2 * PdfPageFormat.mm),
                // Der Wert klein mit: Lässt sich der Code nicht lesen, kann
                // man ihn abtippen. Das ist der letzte Ausweg, und er soll
                // dastehen.
                pw.Text(
                  spec.value,
                  style: pw.TextStyle(
                      font: base, fontSize: 6, color: _peach),
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
