import 'absturz.dart';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'boerse.dart';
import 'modelle.dart';
import 'pdf_alt.dart';
import 'pdf_raetsel.dart';

class _Schriften {
  _Schriften(this.serif, this.serifFett, this.serifKursiv, this.sans, this.sansFett, this.eingebettet);
  final pw.Font serif, serifFett, serifKursiv, sans, sansFett;

  /// false = nur Standardschriften (kein Internet) -> Sonderzeichen ersetzen
  final bool eingebettet;
}

Future<_Schriften> _schriften() async {
  try {
    return _Schriften(
      await PdfGoogleFonts.notoSerifRegular(),
      await PdfGoogleFonts.notoSerifBold(),
      await PdfGoogleFonts.notoSerifItalic(),
      await PdfGoogleFonts.notoSansRegular(),
      await PdfGoogleFonts.notoSansBold(),
      true,
    );
  } catch (_) {
    // ohne Internet: mitgelieferte Schrift (hat alle Umlaute und Anführungszeichen)
    try {
      Future<pw.Font> f(String d) async => pw.Font.ttf(await rootBundle.load('fonts/$d'));
      final normal = await f('OldStandard-Regular.ttf');
      final fett = await f('OldStandard-Bold.ttf');
      return _Schriften(normal, fett, await f('OldStandard-Italic.ttf'), normal, fett, true);
    } catch (_) {
      return _Schriften(pw.Font.times(), pw.Font.timesBold(), pw.Font.timesItalic(), pw.Font.helvetica(),
          pw.Font.helveticaBold(), false);
    }
  }
}

const _ersatz = {
  '„': '"', '“': '"', '”': '"', '‚': "'", '‘': "'", '’': "'", '–': '-', '—': '-', '…': '...',
  '€': 'EUR', '☀': '', '☕': '', '•': '-',
};

/// Erstellt die Ausgabe als DIN-A4-PDF im eingestellten Stil.
Future<Uint8List> ausgabeAlsPdf(Ausgabe a, Einstellungen e) =>
    mitSchritt('Bauen des PDFs (Nr. ${a.nummer})', () => e.stil == 'alt' ? alteZeitungAlsPdf(a, e) : modernesPdf(a, e));

/// Schlichtes, einspaltiges PDF (Stil "modern").
Future<Uint8List> modernesPdf(Ausgabe a, Einstellungen e) async {
  final s = await _schriften();
  String t(Object? v) {
    var x = (v ?? '').toString();
    if (!s.eingebettet) {
      _ersatz.forEach((k, w) => x = x.replaceAll(k, w));
      x = String.fromCharCodes(x.runes.where((r) => r < 256));
    }
    return x;
  }

  final text = pw.TextStyle(font: s.serif, fontSize: 10.2, lineSpacing: 1.5);
  final klein = pw.TextStyle(font: s.sans, fontSize: 7.5, color: PdfColors.grey700);
  final datum = DateTime.parse(a.datum);
  final inhalt = a.inhalt;
  final auf = (inhalt['aufmacher'] as Map?) ?? {};
  final rubriken = (inhalt['rubriken'] as List?) ?? [];
  final kurz = ((inhalt['kurz_notiert'] as List?) ?? []).cast<Object?>();
  final gut = inhalt['gute_nachricht'] as Map?;

  List<pw.Widget> absaetze(Object? roh) => t(roh)
      .split('\n')
      .where((z) => z.trim().isNotEmpty)
      .map((z) => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(z.trim(), style: text, textAlign: pw.TextAlign.justify),
          ))
      .toList();

  pw.Widget wetterBox() {
    final w = a.wetter;
    if (w == null) return pw.SizedBox();
    final tage = (w['tage'] as List).cast<Map>();
    return pw.Container(
      width: 150,
      margin: const pw.EdgeInsets.only(left: 10),
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(border: pw.Border.all(width: .8)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(t('WETTER ${w['ort']}'.toUpperCase()), style: pw.TextStyle(font: s.sansFett, fontSize: 8)),
        pw.SizedBox(height: 3),
        for (final d in tage)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Text(t('${d['name']}: ${d['text']}, ${d['max']}° / ${d['min']}°, Regen ${d['regen']} %'),
                style: pw.TextStyle(font: s.sans, fontSize: 8)),
          ),
        pw.Text(t('Sonne ${tage.first['aufgang']} – ${tage.first['untergang']}'),
            style: pw.TextStyle(font: s.sans, fontSize: 7.5)),
      ]),
    );
  }

  pw.Widget rubrikKopf(String name) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 10, bottom: 6),
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(width: 1.6), bottom: pw.BorderSide(width: .4)),
        ),
        child: pw.Text(t(name.toUpperCase()), style: pw.TextStyle(font: s.sansFett, fontSize: 9.5, letterSpacing: 1)),
      );

  final doc = pw.Document(title: '${e.titel} ${a.datum}');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.copyWith(
        marginLeft: 36, marginRight: 36, marginTop: 32, marginBottom: 36),
    footer: (ctx) => pw.Center(
      child: pw.Text(t('${e.titel} · ${datum.day}.${datum.month}.${datum.year} · Seite ${ctx.pageNumber} von ${ctx.pagesCount}'),
          style: klein),
    ),
    build: (ctx) => [
      pw.Center(child: pw.Text(t(e.titel), style: pw.TextStyle(font: s.serifFett, fontSize: 30))),
      pw.Container(
        margin: const pw.EdgeInsets.only(top: 4, bottom: 8),
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(width: 2), bottom: pw.BorderSide(width: .6)),
        ),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(t(langesDatum(datum)), style: pw.TextStyle(font: s.sans, fontSize: 8)),
          if (e.leser.isNotEmpty) pw.Text(t('Ausgabe für ${e.leser}'), style: pw.TextStyle(font: s.sans, fontSize: 8)),
          pw.Text(t(a.info), style: pw.TextStyle(font: s.sans, fontSize: 8)),
        ]),
      ),
      if ((inhalt['gruss'] ?? '').toString().isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Text(t(inhalt['gruss']), style: pw.TextStyle(font: s.serifKursiv, fontSize: 10)),
        ),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(t(auf['titel']), style: pw.TextStyle(font: s.serifFett, fontSize: 19)),
            if ((auf['unterzeile'] ?? '').toString().isNotEmpty)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
                child: pw.Text(t(auf['unterzeile']), style: pw.TextStyle(font: s.sans, fontSize: 11)),
              ),
          ]),
        ),
        wetterBox(),
      ]),
      pw.SizedBox(height: 4),
      ...absaetze(auf['text']),
      if (((auf['quellen'] as List?) ?? []).isNotEmpty)
        pw.Text(t('Quellen: ${(auf['quellen'] as List).join(', ')}'), style: klein),
      for (final r in rubriken.cast<Map>()) ...[
        rubrikKopf((r['name'] ?? '').toString()),
        for (final art in ((r['artikel'] as List?) ?? []).cast<Map>()) ...[
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2),
            child: pw.Text(t(art['titel']), style: pw.TextStyle(font: s.sansFett, fontSize: 10.5)),
          ),
          ...absaetze(art['text']),
          if (((art['quellen'] as List?) ?? []).isNotEmpty)
            pw.Text(t((art['quellen'] as List).join(', ')), style: klein),
          pw.SizedBox(height: 7),
        ],
      ],
      if (kurz.isNotEmpty) ...[
        rubrikKopf('Kurz notiert'),
        for (final k in kurz)
          pw.Bullet(text: t(k), style: pw.TextStyle(font: s.sans, fontSize: 9), bulletSize: 3),
      ],
      if (gut != null && (gut['titel'] ?? '').toString().isNotEmpty) ...[
        rubrikKopf('Die gute Nachricht'),
        pw.Text(t(gut['titel']), style: pw.TextStyle(font: s.sansFett, fontSize: 10)),
        ...absaetze(gut['text']),
      ],
      ...() {
        final b = boersenstunde(inhalt, a.nummer);
        return <pw.Widget>[
          pw.NewPage(),
          pw.Center(child: pw.Text(t('Die kleine Börsenschule'), style: pw.TextStyle(font: s.serifFett, fontSize: 22))),
          pw.Center(child: pw.Text(t('Lektion ${b.nr} von ${lehrplan.length}: ${b.titel}'), style: pw.TextStyle(font: s.sans, fontSize: 11))),
          pw.SizedBox(height: 8),
          ...absaetze(b.text),
          if (b.beispiel.isNotEmpty) ...[rubrikKopf('Ein Beispiel'), ...absaetze(b.beispiel)],
          if (b.merke.isNotEmpty)
            pw.Container(
              margin: const pw.EdgeInsets.symmetric(vertical: 6),
              padding: const pw.EdgeInsets.all(6),
              decoration: pw.BoxDecoration(border: pw.Border.all(width: 1)),
              child: pw.Text(t('Merke: ${b.merke}'), style: pw.TextStyle(font: s.serifKursiv, fontSize: 10)),
            ),
          if (b.begriffe.isNotEmpty) ...[
            rubrikKopf('Kleines Börsenlexikon'),
            for (final (begriff, erklaerung) in b.begriffe)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.RichText(
                  text: pw.TextSpan(style: text, children: [
                    pw.TextSpan(text: t('$begriff. '), style: pw.TextStyle(font: s.serifFett)),
                    pw.TextSpan(text: t(erklaerung)),
                  ]),
                ),
              ),
          ],
          if (b.ausblick.isNotEmpty) ...[
            rubrikKopf('Demnächst in der Börsenschule'),
            for (final l in b.ausblick) ...[
              pw.Text(t(l.titel), style: pw.TextStyle(font: s.sansFett, fontSize: 10)),
              ...absaetze(l.kurz),
            ],
          ],
          pw.Text(t(boerseHinweis), style: klein),
        ];
      }(),
      if (a.ohneKi)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 10),
          child: pw.Text('Diese Ausgabe wurde ohne KI-Zusammenfassung erstellt.', style: klein),
        ),
    ],
  ));
  try {
    doc.addPage(raetselPage(a, e, await ladeAlteSchriften()));
  } catch (_) {
    // ohne mitgelieferte Schriften keine Rätselseite
  }
  return doc.save();
}

Future<void> drucken(Ausgabe a, Einstellungen e) =>
    Printing.layoutPdf(onLayout: (_) => ausgabeAlsPdf(a, e), name: 'Morgenpost ${a.datum}', format: PdfPageFormat.a4);

Future<void> teilen(Ausgabe a, Einstellungen e) async =>
    Printing.sharePdf(bytes: await ausgabeAlsPdf(a, e), filename: 'Morgenpost-${a.datum}.pdf');
