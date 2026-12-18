import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/company_model.dart';
import '../models/move_log.dart';
import 'pdf_fonts.dart';

// ═══════════════════════════════════════════════════════════════
//  WANDERBUCH — die Umzüge zum Ausdrucken, DIN A4 quer
// ═══════════════════════════════════════════════════════════════

/// Das Wanderbuch als PDF.
///
/// **Der Kopf wird nicht erfunden.** Name und Anschrift kommen aus den
/// Betriebsdaten, die ohnehin auf jeder Rechnung stehen; alles andere, was
/// auf so einem Blatt verlangt sein kann — eine Registriernummer, eine
/// Veterinärnummer, ein Kreis —, steht in einer Zeile, die der Imker selbst
/// schreibt ([header]). Eine Nummer, die die App sich ausdenkt, wäre auf
/// einem Papier, das jemand liest, schlimmer als eine leere Zeile.
class PdfTravelLogService {
  static final PdfTravelLogService _instance = PdfTravelLogService._internal();
  PdfTravelLogService._internal();
  factory PdfTravelLogService() => _instance;

  static const _peach = PdfColor(0.992, 0.627, 0.522);

  /// [entries] in der Reihenfolge, in der sie auf dem Blatt stehen sollen.
  /// [filter] beschreibt, wonach gefiltert wurde („2026 · Heidkamp") und
  /// steht im Kopf: Ein Auszug, dem man nicht ansieht, dass er einer ist,
  /// liest sich wie das ganze Buch.
  Future<pw.Document> build({
    required List<MoveEntry> entries,
    CompanyModel? company,
    String header = '',
    String filter = '',
    DateTime? printedAt,
  }) async {
    final base = await PdfFonts.regular();
    final bold = await PdfFonts.bold();
    final tag = DateFormat('dd.MM.yyyy');
    final gedruckt = printedAt ?? DateTime.now();

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(14 * PdfPageFormat.mm),
        header: (ctx) => ctx.pageNumber == 1
            ? _kopf(base, bold, company, header, filter, tag.format(gedruckt))
            : pw.SizedBox(height: 0),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Seite ${ctx.pageNumber} von ${ctx.pagesCount}',
            style: pw.TextStyle(font: base, fontSize: 8, color: PdfColors.grey),
          ),
        ),
        build: (ctx) => [
          if (entries.isEmpty)
            pw.Text('Keine Umzüge eingetragen.',
                style: pw.TextStyle(font: base, fontSize: 11))
          else
            pw.TableHelper.fromTextArray(
              headers: const ['Datum', 'Volk', 'Von', 'Nach', 'Notiz'],
              data: [
                for (final e in entries)
                  [
                    tag.format(e.date),
                    e.hive.displayLabel,
                    e.from?.label ?? '—',
                    e.to?.label ?? '—',
                    e.note,
                  ],
              ],
              border: pw.TableBorder.all(
                  width: 0.4, color: PdfColors.grey400),
              headerStyle: pw.TextStyle(font: bold, fontSize: 9),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              cellStyle: pw.TextStyle(font: base, fontSize: 9),
              cellAlignment: pw.Alignment.centerLeft,
              columnWidths: {
                0: const pw.FixedColumnWidth(24 * PdfPageFormat.mm),
                1: const pw.FixedColumnWidth(34 * PdfPageFormat.mm),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(2),
                4: const pw.FlexColumnWidth(2.4),
              },
            ),
          pw.SizedBox(height: 6 * PdfPageFormat.mm),
          pw.Text(
            'Ein Strich bei „Von" oder „Nach" heißt: Dieser Platz steht nicht '
            'in der App. Umzüge, die vor dem Wanderbuch eingetragen wurden, '
            'haben ihre Herkunft nur als Notiz am Volk.',
            style: pw.TextStyle(font: base, fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    return doc;
  }

  pw.Widget _kopf(
    pw.Font base,
    pw.Font bold,
    CompanyModel? firma,
    String header,
    String filter,
    String gedruckt,
  ) {
    final zusatz = header.trim();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('WANDERBUCH',
                    style: pw.TextStyle(
                        font: bold, fontSize: 9, color: _peach)),
                pw.SizedBox(height: 2),
                pw.Text(
                  (firma?.name ?? '').trim().isEmpty
                      ? 'Imkerei'
                      : firma!.name.trim(),
                  style: pw.TextStyle(font: bold, fontSize: 16),
                ),
                if (firma != null && _anschrift(firma).isNotEmpty)
                  pw.Text(_anschrift(firma),
                      style: pw.TextStyle(font: base, fontSize: 9)),
                if (zusatz.isNotEmpty)
                  pw.Text(zusatz,
                      style: pw.TextStyle(font: base, fontSize: 9)),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text('Gedruckt am $gedruckt',
                    style: pw.TextStyle(font: base, fontSize: 9)),
                if (filter.trim().isNotEmpty)
                  pw.Text('Auszug: ${filter.trim()}',
                      style: pw.TextStyle(font: base, fontSize: 9)),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 4 * PdfPageFormat.mm),
        pw.Divider(thickness: 0.5, color: PdfColors.grey400),
        pw.SizedBox(height: 3 * PdfPageFormat.mm),
      ],
    );
  }

  String _anschrift(CompanyModel firma) {
    final teile = <String>[];
    if (firma.street.trim().isNotEmpty) teile.add(firma.street.trim());
    final ort = [firma.zipcode.trim(), firma.city.trim()]
        .where((t) => t.isNotEmpty)
        .join(' ');
    if (ort.isNotEmpty) teile.add(ort);
    return teile.join(' · ');
  }
}
