import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/company_model.dart';
import '../utils/app_utils.dart';
import 'pdf_fonts.dart';
import 'season_service.dart';
import 'stock_service.dart';

// ═══════════════════════════════════════════════════════════════
//  PACKLISTE — der Zettel fürs Auto, DIN A4 hoch
// ═══════════════════════════════════════════════════════════════

/// Die Packliste eines Gangs oder einer einzelnen Arbeit zum Ausdrucken.
///
/// Hochformat und nicht quer wie das Wanderbuch: Dieser Zettel wird
/// abgehakt, nicht gelesen. Darum links ein leeres Kästchen zum Ankreuzen
/// und eine Zeilenhöhe, in die ein Haken mit dem Kugelschreiber passt.
///
/// **Was im Auto schon liegt, steht trotzdem drauf** — aber angehakt. Ein
/// Posten, der auf dem Papier fehlt, weil er in der App abgehakt war, ist
/// am Stand nicht mehr nachzuschlagen.
class PdfPackListService {
  static final PdfPackListService _instance = PdfPackListService._internal();
  PdfPackListService._internal();
  factory PdfPackListService() => _instance;

  static const _peach = PdfColor(0.992, 0.627, 0.522);
  static const _rot = PdfColor(1.0, 0.42, 0.48);

  /// [title] ist der Gang oder die Arbeit („Frühjahrsdurchsicht"),
  /// [subtitle] die Zeile darunter, die sagt, wofür gerechnet wurde („Für 6
  /// offene Arbeiten · Erledigtes ist nicht dabei"). [packed] sind die
  /// Schlüssel ([PackListEntry.key]) der Posten, die schon im Auto liegen.
  Future<pw.Document> build({
    required String title,
    required String subtitle,
    required List<StockCoverage> coverage,
    List<BundleChoreStatus> chores = const [],
    Set<String> packed = const {},
    CompanyModel? company,
    DateTime? printedAt,
  }) async {
    final base = await PdfFonts.regular();
    final bold = await PdfFonts.bold();
    final tag = DateFormat('dd.MM.yyyy');
    final gedruckt = printedAt ?? DateTime.now();
    final fehlt = coverage.where((c) => c.isShort).toList(growable: false);

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16 * PdfPageFormat.mm),
        header: (ctx) => ctx.pageNumber == 1
            ? _kopf(base, bold, company, title, subtitle,
                tag.format(gedruckt))
            : pw.SizedBox(height: 0),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Seite ${ctx.pageNumber} von ${ctx.pagesCount}',
            style: pw.TextStyle(font: base, fontSize: 8, color: PdfColors.grey),
          ),
        ),
        build: (ctx) => [
          if (coverage.isEmpty)
            pw.Text('Kein Material – es muss nichts mit.',
                style: pw.TextStyle(font: base, fontSize: 11))
          else
            pw.TableHelper.fromTextArray(
              headers: const ['', 'Posten', 'Menge', 'Im Lager'],
              data: [
                for (final c in coverage)
                  [
                    packed.contains(c.entry.key) ? 'X' : '',
                    c.label,
                    c.entry.quantityLabel,
                    c.isUnknown ? '' : c.stockLabel,
                  ],
              ],
              border: pw.TableBorder.all(width: 0.4, color: PdfColors.grey400),
              headerStyle: pw.TextStyle(font: bold, fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              cellStyle: pw.TextStyle(font: base, fontSize: 10),
              cellHeight: 9 * PdfPageFormat.mm,
              cellAlignment: pw.Alignment.centerLeft,
              cellAlignments: {0: pw.Alignment.center},
              columnWidths: {
                0: const pw.FixedColumnWidth(10 * PdfPageFormat.mm),
                1: const pw.FlexColumnWidth(3),
                2: const pw.FixedColumnWidth(26 * PdfPageFormat.mm),
                3: const pw.FlexColumnWidth(2),
              },
            ),
          if (chores.isNotEmpty) ...[
            pw.SizedBox(height: 6 * PdfPageFormat.mm),
            pw.Text('Eigene Schritte',
                style: pw.TextStyle(font: bold, fontSize: 11, color: _peach)),
            pw.SizedBox(height: 2 * PdfPageFormat.mm),
            pw.TableHelper.fromTextArray(
              headers: const ['', 'Was zu tun ist', 'Hinweis'],
              data: [
                for (final c in chores)
                  [
                    c.isDone ? 'X' : '',
                    c.chore.title,
                    c.chore.hint,
                  ],
              ],
              border: pw.TableBorder.all(width: 0.4, color: PdfColors.grey400),
              headerStyle: pw.TextStyle(font: bold, fontSize: 9),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
              cellStyle: pw.TextStyle(font: base, fontSize: 10),
              cellHeight: 9 * PdfPageFormat.mm,
              cellAlignment: pw.Alignment.centerLeft,
              cellAlignments: {0: pw.Alignment.center},
              columnWidths: {
                0: const pw.FixedColumnWidth(10 * PdfPageFormat.mm),
                1: const pw.FlexColumnWidth(3),
                2: const pw.FlexColumnWidth(2.4),
              },
            ),
          ],
          if (fehlt.isNotEmpty) ...[
            pw.SizedBox(height: 6 * PdfPageFormat.mm),
            pw.Text('Das reicht nicht:',
                style: pw.TextStyle(font: bold, fontSize: 11, color: _rot)),
            pw.SizedBox(height: 2 * PdfPageFormat.mm),
            for (final c in fehlt)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Text(
                  '${c.label}: '
                  '${AppUtils.formatQuantity(c.missing, c.balance!.unit)} '
                  'fehlen',
                  style: pw.TextStyle(font: base, fontSize: 10),
                ),
              ),
          ],
          pw.SizedBox(height: 6 * PdfPageFormat.mm),
          pw.Text(
            'Ein X steht für das, was in der App schon abgehakt war. Eine '
            'leere Spalte „Im Lager“ heißt: Der Posten wird im Lager nicht '
            'geführt – das ist keine Fehlmenge.',
            style:
                pw.TextStyle(font: base, fontSize: 8, color: PdfColors.grey700),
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
    String titel,
    String unterzeile,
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
                  pw.Text('PACKLISTE',
                      style:
                          pw.TextStyle(font: bold, fontSize: 9, color: _peach)),
                  pw.SizedBox(height: 2),
                  pw.Text(titel,
                      style: pw.TextStyle(font: bold, fontSize: 16)),
                  if (unterzeile.trim().isNotEmpty)
                    pw.Text(unterzeile.trim(),
                        style: pw.TextStyle(font: base, fontSize: 9)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Gedruckt am $gedruckt',
                      style: pw.TextStyle(font: base, fontSize: 9)),
                  if ((firma?.name ?? '').trim().isNotEmpty)
                    pw.Text(firma!.name.trim(),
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
