import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/company_model.dart';
import '../utils/app_utils.dart';
import 'harvest_year_service.dart';
import 'pdf_fonts.dart';

// ═══════════════════════════════════════════════════════════════
//  ERNTEBILANZ — das Jahr zum Ausdrucken, DIN A4 hoch
// ═══════════════════════════════════════════════════════════════

/// Die Erntebilanz eines Jahres als PDF.
///
/// Gerechnet wird in [HarvestYearService]; hier steht nur, wie es auf dem
/// Blatt aussieht. Keine Zahl entsteht in dieser Datei.
class PdfHarvestService {
  static final PdfHarvestService _instance = PdfHarvestService._internal();
  PdfHarvestService._internal();
  factory PdfHarvestService() => _instance;

  static const _peach = PdfColor(0.992, 0.627, 0.522);

  Future<pw.Document> build({
    required HarvestYear year,
    CompanyModel? company,
    DateTime? printedAt,
  }) async {
    final base = await PdfFonts.regular();
    final bold = await PdfFonts.bold();
    final tag = DateFormat('dd.MM.yyyy');
    final gedruckt = printedAt ?? DateTime.now();

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16 * PdfPageFormat.mm),
        header: (ctx) => ctx.pageNumber == 1
            ? _kopf(base, bold, company, year.year, tag.format(gedruckt))
            : pw.SizedBox(height: 0),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Seite ${ctx.pageNumber} von ${ctx.pagesCount}',
            style: pw.TextStyle(font: base, fontSize: 8, color: PdfColors.grey),
          ),
        ),
        build: (ctx) => [
          if (year.isEmpty)
            pw.Text('In diesem Jahr ist an keinem Volk geerntet.',
                style: pw.TextStyle(font: base, fontSize: 11))
          else ...[
            _zahlen(base, bold, year),
            pw.SizedBox(height: 6 * PdfPageFormat.mm),
            _ueberschrift(bold, 'Je Stand'),
            pw.TableHelper.fromTextArray(
              headers: const [
                'Stand',
                'kg',
                'Völker',
                'Mal',
                'Vorjahr',
                'Unterschied',
              ],
              data: [
                for (final s in year.apiaries)
                  [
                    s.label,
                    _kg(s.kg),
                    '${s.hiveCount}',
                    '${s.times}',
                    s.previousKg == null ? '—' : _kg(s.previousKg!),
                    _unterschied(s.difference),
                  ],
              ],
              border:
                  pw.TableBorder.all(width: 0.4, color: PdfColors.grey400),
              headerStyle: pw.TextStyle(font: bold, fontSize: 9),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              cellStyle: pw.TextStyle(font: base, fontSize: 9),
              cellAlignment: pw.Alignment.centerRight,
              cellAlignments: {0: pw.Alignment.centerLeft},
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(1.4),
                2: const pw.FlexColumnWidth(1.2),
                3: const pw.FlexColumnWidth(1),
                4: const pw.FlexColumnWidth(1.4),
                5: const pw.FlexColumnWidth(1.8),
              },
            ),
            pw.SizedBox(height: 6 * PdfPageFormat.mm),
            _ueberschrift(bold, 'Je Volk'),
            pw.TableHelper.fromTextArray(
              headers: const [
                'Volk',
                'kg',
                'Mal',
                'Vorjahr',
                'Unterschied',
              ],
              data: [
                for (final z in year.rows)
                  [
                    z.hive.displayLabel,
                    z.harvested ? _kg(z.kg) : 'nicht geerntet',
                    z.harvested ? '${z.times}' : '',
                    z.previousKg == null ? '—' : _kg(z.previousKg!),
                    _unterschied(z.difference),
                  ],
              ],
              border:
                  pw.TableBorder.all(width: 0.4, color: PdfColors.grey400),
              headerStyle: pw.TextStyle(font: bold, fontSize: 9),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              cellStyle: pw.TextStyle(font: base, fontSize: 9),
              cellAlignment: pw.Alignment.centerRight,
              cellAlignments: {0: pw.Alignment.centerLeft},
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(1.6),
                2: const pw.FlexColumnWidth(1),
                3: const pw.FlexColumnWidth(1.4),
                4: const pw.FlexColumnWidth(1.8),
              },
            ),
          ],
          pw.SizedBox(height: 6 * PdfPageFormat.mm),
          pw.Text(
            'Jede Zahl steht an einer Maßnahme „Honigernte“ am Volk. Der '
            'Stand ist der, an dem das Volk am Erntetag stand – aus dem '
            'Wanderbuch abgelesen, nicht der Platz von heute.',
            style:
                pw.TextStyle(font: base, fontSize: 8, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    return doc;
  }

  /// Die Kopfzahlen: Summe, Schnitt, Spanne, und was nirgends mitzählt.
  pw.Widget _zahlen(pw.Font base, pw.Font bold, HarvestYear j) {
    final zeilen = <String>[
      '${_kg(j.kg)} kg aus ${j.harvestedCount} '
          '${j.harvestedCount == 1 ? 'Volk' : 'Völkern'}, '
          '${j.times}-mal geschleudert',
      'im Schnitt ${_kg(j.averageKg!)} kg je Volk · '
          'von ${_kg(j.weakestKg!)} kg bis ${_kg(j.bestKg!)} kg',
      if (j.previousKg != null)
        'Vorjahr ${_kg(j.previousKg!)} kg · ${_unterschiedSatz(j.difference!)}',
      if (j.notHarvestedCount > 0)
        '${j.notHarvestedCount} '
            '${j.notHarvestedCount == 1 ? 'Volk brachte' : 'Völker brachten'} '
            'in diesem Jahr nichts',
      if (j.unknownApiaryKg > 0)
        '${_kg(j.unknownApiaryKg)} kg ohne Stand in der Aufteilung: '
            'der nächste Umzug hat keine Herkunft',
      if (j.otherUnitCount > 0)
        '${j.otherUnitCount} ${j.otherUnitCount == 1 ? 'Ernte' : 'Ernten'} '
            'in einer anderen Einheit als Kilo – nirgends mitgezählt',
      if (j.withoutAmountCount > 0)
        '${j.withoutAmountCount} '
            '${j.withoutAmountCount == 1 ? 'Ernte' : 'Ernten'} ohne Menge – '
            'nirgends mitgezählt',
    ];
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Die erste Zeile ist die Summe und steht groß; der Vergleich geht
        // über den Platz in der Liste und nicht über den Text – zwei gleiche
        // Sätze wären sonst beide fett.
        for (var i = 0; i < zeilen.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Text(zeilen[i],
                style: pw.TextStyle(
                    font: i == 0 ? bold : base, fontSize: i == 0 ? 12 : 9)),
          ),
      ],
    );
  }

  pw.Widget _ueberschrift(pw.Font bold, String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Text(text, style: pw.TextStyle(font: bold, fontSize: 11)),
      );

  String _kg(double wert) => AppUtils.formatNumber(wert);

  /// „+ 12,5 kg" oder „− 8 kg"; ein Strich, wo es kein Vorjahr gibt.
  ///
  /// Gleich viel ist eine Auskunft und kein fehlender Unterschied.
  String _unterschied(double? wert) {
    if (wert == null) return '—';
    if (wert == 0) return 'gleich';
    final zeichen = wert > 0 ? '+' : '−';
    return '$zeichen ${_kg(wert.abs())} kg';
  }

  String _unterschiedSatz(double wert) {
    if (wert == 0) return 'gleich viel';
    return '${_kg(wert.abs())} kg ${wert > 0 ? 'mehr' : 'weniger'}';
  }

  pw.Widget _kopf(
    pw.Font base,
    pw.Font bold,
    CompanyModel? firma,
    int jahr,
    String gedruckt,
  ) =>
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('ERNTEBILANZ $jahr',
                      style:
                          pw.TextStyle(font: bold, fontSize: 9, color: _peach)),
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
                ],
              ),
              pw.Text('Gedruckt am $gedruckt',
                  style: pw.TextStyle(font: base, fontSize: 9)),
            ],
          ),
          pw.SizedBox(height: 4 * PdfPageFormat.mm),
          pw.Divider(thickness: 0.5, color: PdfColors.grey400),
          pw.SizedBox(height: 3 * PdfPageFormat.mm),
        ],
      );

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
