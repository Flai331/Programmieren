import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'modelle.dart';
import 'raetsel.dart';
import 'silben.dart';
import 'schach.dart';

/// Rätselseite als letzte DIN-A4-Seite: Comicstreifen, Schachaufgabe,
/// Kriminalrätsel und die Auflösungen kopfstehend am Fuß der Seite.

const tinteRaetsel = PdfColor.fromInt(0xFF15120F);
const _tinte = tinteRaetsel;
const _blass = PdfColor.fromInt(0xFF4A4238);
const _papier = PdfColors.white;
const _dunkel = PdfColor.fromInt(0xFFBDB6A8);

class AlteSchriften {
  AlteSchriften(this.fraktur, this.normal, this.fett, this.kursiv, this.kapitaelchen, this.figuren, this.titel);
  final pw.Font fraktur, normal, fett, kursiv, kapitaelchen, figuren;

  /// Schmale, kräftige Überschriftenschrift (League Gothic, nach der Alternate Gothic von 1903)
  final pw.Font titel;
}

Future<AlteSchriften> ladeAlteSchriften() async {
  Future<pw.Font> f(String datei) async => pw.Font.ttf(await rootBundle.load('fonts/$datei'));
  return AlteSchriften(
    await f('UnifrakturMaguntia-Book.ttf'),
    await f('OldStandard-Regular.ttf'),
    await f('OldStandard-Bold.ttf'),
    await f('OldStandard-Italic.ttf'),
    await f('IMFeENsc28P.ttf'),
    await f('Schachfiguren.ttf'),
    await f('LeagueGothic-Regular.ttf'),
  );
}

pw.Widget doppellinie({bool dick = false}) => pw.Column(children: [
      pw.Container(height: dick ? 1.8 : .7, color: _tinte),
      pw.SizedBox(height: 1.6),
      pw.Container(height: .45, color: _tinte),
    ]);

/// Misst Widgets vorab (Höhe bei gegebener Breite).
class Messer {
  Messer(pw.Font basis)
      : _ctx = pw.Context(document: PdfDocument()).inheritFromAll([pw.ThemeData.withFont(base: basis)]);
  final pw.Context _ctx;

  double hoehe(pw.Widget w, double breite) {
    w.layout(_ctx, pw.BoxConstraints(maxWidth: breite));
    return w.box!.height;
  }

  /// Größte Schrift aus [groessen], bei der der Inhalt in [maxHoehe] passt.
  pw.Widget passend(pw.Widget Function(double groesse) bau, double breite, double maxHoehe,
      {List<double> groessen = const [9, 8.6, 8.2, 7.8, 7.4, 7, 6.6, 6.2, 5.8, 5.4]}) {
    for (final g in groessen) {
      final w = bau(g);
      if (hoehe(w, breite) <= maxHoehe) return bau(g);
    }
    return bau(groessen.last);
  }
}

/// Inhalt der Rätselseite (ohne Seitenrand). [kopf] ist der Laufkopf der Zeitung.
pw.Widget raetselSeite(RaetselInhalt r, AlteSchriften s, {required pw.Widget kopf, required pw.Widget fuss}) {
  final format = PdfPageFormat.a4;
  const rand = 28.0;
  final breite = format.width - 2 * rand;
  final messer = Messer(s.normal);
  final kopfH = messer.hoehe(kopf, breite) + messer.hoehe(fuss, breite);

  final text = pw.TextStyle(font: s.normal, fontSize: 9, lineSpacing: 1.2, color: _tinte);
  final kursiv = text.copyWith(font: s.kursiv);
  pw.Widget ueberschrift(String t, {double groesse = 12.5}) => pw.Text(t,
      textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.kapitaelchen, fontSize: groesse, color: _tinte));

  // ----------------------------------------------------------------- Comic
  const bildAbstand = 7.0;
  final bildBreite = (breite - 3 * bildAbstand) / 4;
  const bildHoehe = 238.0;
  final comic = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
    pw.Center(
      child: pw.RichText(
        textAlign: pw.TextAlign.center,
        text: pw.TextSpan(children: [
          pw.TextSpan(
              text: 'Inspektor Grübel & Wachtmeister Plump  ', style: pw.TextStyle(font: s.kapitaelchen, fontSize: 11)),
          pw.TextSpan(text: '»${r.comic.titel}«', style: kursiv.copyWith(fontSize: 10.5)),
        ]),
      ),
    ),
    pw.SizedBox(height: 4),
    pw.Row(children: [
      for (var i = 0; i < r.comic.bilder.length; i++) ...[
        if (i > 0) pw.SizedBox(width: bildAbstand),
        comicBild(r.comic.bilder[i], s, messer, bildBreite, bildHoehe, i + 1),
      ],
    ]),
  ]);

  // ----------------------------------------------------------------- Schach
  const feld = 26.0;
  final schach = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
    ueberschrift('Schachaufgabe'),
    pw.SizedBox(height: 4),
    schachbrett(r.schach, s, feld),
    pw.SizedBox(height: 5),
    pw.Text(r.schach.aufgabe, textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 10)),
    pw.SizedBox(height: 2),
    pw.Text(r.schach.quelle, textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 7.5, color: _blass)),
  ]);
  final schachBreite = feld * 8 + 16;

  // ----------------------------------------------------------------- Auflösungen (kopfstehend)
  final krimiBreite = breite - schachBreite - 14;
  pw.Widget aufloesungen(double g) => pw.Container(
        width: breite,
        padding: const pw.EdgeInsets.fromLTRB(6, 3, 6, 4),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: .6, color: _tinte)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Text('Auflösungen',
              textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.kapitaelchen, fontSize: g + 1.5)),
          pw.RichText(
            text: pw.TextSpan(style: text.copyWith(fontSize: g), children: [
              pw.TextSpan(text: 'Schach: ', style: pw.TextStyle(font: s.fett)),
              pw.TextSpan(text: '${r.schach.loesung}    '),
              pw.TextSpan(text: 'Kriminalrätsel: ', style: pw.TextStyle(font: s.fett)),
              pw.TextSpan(text: r.krimi.loesung),
            ]),
          ),
        ]),
      );
  final loesung = messer.passend(aufloesungen, breite, 62, groessen: const [8, 7.5, 7, 6.5, 6]);
  final loesungH = messer.hoehe(loesung, breite);

  // ----------------------------------------------------------------- Kriminalrätsel
  final banner = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
    doppellinie(),
    pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5), child: ueberschrift('Rätsel & Kurzweil', groesse: 15)),
    doppellinie(),
    pw.SizedBox(height: 6),
  ]);
  final comicH = messer.hoehe(comic, breite);
  final krimiMax = format.height - 2 * rand - kopfH - messer.hoehe(banner, breite) - comicH - 16 - loesungH - 14;
  pw.Widget krimi(double g) {
    final t = text.copyWith(fontSize: g);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      ueberschrift('Kriminalrätsel'),
      if (r.krimi.titel.isNotEmpty)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 2, bottom: 3),
          child: pw.Text(r.krimi.titel.toUpperCase(),
              textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.fett, fontSize: g, letterSpacing: .5)),
        ),
      for (final z in r.krimi.text.split('\n').where((z) => z.trim().isNotEmpty))
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 3),
          child: pw.RichText(
            textAlign: pw.TextAlign.justify,
            hyphenation: trenne,
            text: pw.TextSpan(style: t, children: [
              pw.WidgetSpan(child: pw.SizedBox(width: 9, height: 1)),
              pw.TextSpan(text: z.trim()),
            ]),
          ),
        ),
      pw.SizedBox(height: 3),
      pw.Text(r.krimi.frage, textAlign: pw.TextAlign.center, style: t.copyWith(font: s.fett)),
    ]);
  }

  return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
    kopf,
    banner,
    comic,
    pw.SizedBox(height: 8),
    doppellinie(),
    pw.SizedBox(height: 8),
    pw.Expanded(
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(width: schachBreite, child: schach),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6.75),
          child: pw.Container(width: .5, height: krimiMax, color: _tinte),
        ),
        pw.Expanded(
            child: messer.passend(krimi, krimiBreite, krimiMax,
                groessen: const [11, 10.5, 10, 9.5, 9, 8.6, 8.2, 7.8, 7.4, 7, 6.6])),
      ]),
    ),
    pw.SizedBox(height: 6),
    pw.Center(
        child: pw.Text('Die Auflösungen stehen auf dem Kopf.', style: kursiv.copyWith(fontSize: 7.5, color: _blass))),
    pw.SizedBox(height: 2),
    pw.Transform.rotateBox(angle: math.pi, child: loesung),
    fuss,
  ]);
}

/// Schachbrett mit Koordinaten; Weiß steht immer unten.
pw.Widget schachbrett(Schachaufgabe a, AlteSchriften s, double feld) {
  final reihen = a.reihen;
  final klein = pw.TextStyle(font: s.normal, fontSize: 6.5, color: _blass);
  return pw.Column(mainAxisSize: pw.MainAxisSize.min, children: [
    pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
      pw.Column(children: [
        for (var r = 0; r < 8; r++)
          pw.SizedBox(width: 8, height: feld, child: pw.Center(child: pw.Text('${8 - r}', style: klein))),
      ]),
      pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2, color: _tinte)),
        child: pw.Column(children: [
          for (var r = 0; r < 8; r++)
            pw.Row(children: [
              for (var c = 0; c < 8; c++)
                pw.Container(
                  width: feld,
                  height: feld,
                  color: (r + c).isOdd ? _dunkel : _papier,
                  alignment: pw.Alignment.center,
                  child: reihen[r][c] == ' '
                      ? null
                      : pw.Text(figurZeichen[reihen[r][c]] ?? '',
                          style: pw.TextStyle(font: s.figuren, fontSize: feld * .82, color: _tinte)),
                ),
            ]),
        ]),
      ),
    ]),
    pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
      pw.SizedBox(width: 8),
      for (final b in 'abcdefgh'.split('')) pw.SizedBox(width: feld, child: pw.Center(child: pw.Text(b, style: klein))),
    ]),
  ]);
}

// --------------------------------------------------------------------------- Comic

pw.Widget comicBild(ComicBild b, AlteSchriften s, Messer messer, double breite, double hoehe, int nr) {
  const figurHoehe = 120.0;
  const k = figurHoehe / 72; // Figuren sind für 72 pt Höhe gezeichnet
  final innen = breite - 8;
  final reihenfolge = [
    if (b.zuerst == 'wachtmeister') ('w', b.wachtmeister) else ('i', b.inspektor),
    if (b.zuerst == 'wachtmeister') ('i', b.inspektor) else ('w', b.wachtmeister),
  ].where((e) => e.$2.isNotEmpty).toList();

  pw.Widget blasen(double g) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(children: [
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 1),
            decoration: pw.BoxDecoration(color: _tinte),
            child: pw.Text('$nr', style: pw.TextStyle(font: s.fett, fontSize: 7, color: _papier)),
          ),
          pw.SizedBox(width: 3),
          pw.Expanded(
            child:
                pw.Text(b.szene, maxLines: 1, style: pw.TextStyle(font: s.kapitaelchen, fontSize: 7.5, color: _blass)),
          ),
        ]),
        pw.SizedBox(height: 3),
        for (final (wer, satz) in reihenfolge) _blase(satz, wer == 'i', s, g, innen),
      ]);

  final inhalt =
      messer.passend(blasen, innen, hoehe - figurHoehe - 6, groessen: const [8.5, 8, 7.6, 7.2, 6.8, 6.4, 6, 5.6, 5.2]);

  return pw.Container(
    width: breite,
    height: hoehe,
    decoration: pw.BoxDecoration(border: pw.Border.all(width: 1, color: _tinte), color: _papier),
    child: pw.Stack(children: [
      pw.Positioned(
        left: 0,
        bottom: 0,
        child: pw.SizedBox(
          width: breite - 2,
          height: figurHoehe,
          child: pw.Align(
            alignment: pw.Alignment.bottomLeft,
            child: pw.Transform.scale(
              scale: k,
              alignment: pw.Alignment.bottomLeft,
              child: pw.CustomPaint(
                size: PdfPoint((breite - 2) / k, 72),
                painter: (c, groesse) {
                  c.setLineCap(PdfLineCap.round);
                  c.setLineJoin(PdfLineJoin.round);
                  // Boden
                  c
                    ..setStrokeColor(_blass)
                    ..setLineWidth(.5)
                    ..moveTo(3, 3)
                    ..lineTo(groesse.x - 3, 3)
                    ..strokePath();
                  zeichneInspektor(c, groesse.x * .27, b.stimmung, spricht: b.inspektor.isNotEmpty);
                  zeichneWachtmeister(c, groesse.x * .73, b.stimmung, spricht: b.wachtmeister.isNotEmpty);
                },
              ),
            ),
          ),
        ),
      ),
      pw.Positioned(left: 4, top: 3, child: pw.SizedBox(width: innen, child: inhalt)),
    ]),
  );
}

pw.Widget _blase(String satz, bool links, AlteSchriften s, double g, double breite) {
  final b = breite * .9;
  return pw.Column(crossAxisAlignment: links ? pw.CrossAxisAlignment.start : pw.CrossAxisAlignment.end, children: [
    pw.Container(
      width: b,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
      decoration: pw.BoxDecoration(
        color: _papier,
        border: pw.Border.all(width: .8, color: _tinte),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Text(satz,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(font: s.normal, fontSize: g, lineSpacing: .6, color: _tinte)),
    ),
    // Zipfel der Sprechblase zur sprechenden Figur
    pw.Padding(
      padding: pw.EdgeInsets.only(left: links ? b * .22 : 0, right: links ? 0 : b * .22),
      child: pw.CustomPaint(
        size: const PdfPoint(10, 6),
        painter: (c, gr) {
          c
            ..setFillColor(_papier)
            ..setStrokeColor(_tinte)
            ..setLineWidth(.8)
            ..moveTo(links ? 1 : 9, gr.y + .6)
            ..lineTo(links ? 3 : 7, 0)
            ..lineTo(links ? 8 : 2, gr.y + .6)
            ..fillPath()
            ..moveTo(links ? 1 : 9, gr.y + .2)
            ..lineTo(links ? 3 : 7, 0)
            ..lineTo(links ? 8 : 2, gr.y + .2)
            ..strokePath();
        },
      ),
    ),
    pw.SizedBox(height: 2),
  ]);
}

void _mund(PdfGraphics c, double x, double y, String stimmung, {required bool rechts}) {
  final r = rechts ? 1.0 : -1.0;
  c.setLineWidth(.7);
  switch (stimmung) {
    case 'froh':
      c
        ..moveTo(x - 2 * r, y + .6)
        ..curveTo(x - 1 * r, y - 1.6, x + 1.5 * r, y - 1.6, x + 2.5 * r, y + .8)
        ..strokePath();
    case 'staunend':
      c
        ..drawEllipse(x, y - .2, 1.1, 1.4)
        ..fillPath();
    case 'aergerlich':
      c
        ..moveTo(x - 2 * r, y - .8)
        ..curveTo(x - 1 * r, y + .6, x + 1 * r, y + .6, x + 2.2 * r, y - .8)
        ..strokePath();
    default:
      c
        ..moveTo(x - 1.5 * r, y)
        ..lineTo(x + 1.8 * r, y)
        ..strokePath();
  }
}

void _brauen(PdfGraphics c, double x, double y, String stimmung, {required bool rechts}) {
  final r = rechts ? 1.0 : -1.0;
  c.setLineWidth(.7);
  switch (stimmung) {
    case 'aergerlich':
      c
        ..moveTo(x - 2 * r, y + 1.4)
        ..lineTo(x + 2 * r, y - .2)
        ..strokePath();
    case 'staunend':
      c
        ..moveTo(x - 2 * r, y + 1.2)
        ..curveTo(x - 1 * r, y + 2.6, x + 1 * r, y + 2.6, x + 2 * r, y + 1.4)
        ..strokePath();
    default:
      c
        ..moveTo(x - 1.8 * r, y + 1)
        ..lineTo(x + 1.8 * r, y + 1)
        ..strokePath();
  }
}

/// Inspektor Grübel: lang und schmal, Pelerinenmantel, Jagdmütze, Pfeife. Schaut nach rechts.
void zeichneInspektor(PdfGraphics c, double x, String stimmung, {bool spricht = true}) {
  const y0 = 3.0;
  c
    ..setStrokeColor(_tinte)
    ..setFillColor(_tinte)
    ..setLineWidth(1.3)
    // Beine und Schuhe
    ..moveTo(x - 3, y0)
    ..lineTo(x - 2.5, 24)
    ..moveTo(x + 3, y0)
    ..lineTo(x + 2.5, 24)
    ..moveTo(x - 3, y0)
    ..lineTo(x + .5, y0)
    ..moveTo(x + 3, y0)
    ..lineTo(x + 6.5, y0)
    ..strokePath();
  // Mantel
  c
    ..setFillColor(_papier)
    ..setLineWidth(.9)
    ..moveTo(x - 9, 20)
    ..lineTo(x + 9, 20)
    ..lineTo(x + 5.5, 50)
    ..lineTo(x - 5.5, 50)
    ..closePath()
    ..fillAndStrokePath();
  // Pelerine (Umhang über den Schultern)
  c
    ..moveTo(x - 11, 36)
    ..curveTo(x - 6, 34, x + 6, 34, x + 11, 36)
    ..lineTo(x + 6, 50)
    ..lineTo(x - 6, 50)
    ..closePath()
    ..fillAndStrokePath();
  // Knöpfe
  c.setFillColor(_tinte);
  for (final k in [24.0, 29.0]) {
    c
      ..drawEllipse(x + 1, k, .7, .7)
      ..fillPath();
  }
  // Arm
  c.setLineWidth(1.1);
  switch (stimmung) {
    case 'froh': // erhobener Zeigefinger
      c
        ..moveTo(x + 7, 42)
        ..lineTo(x + 12, 50)
        ..lineTo(x + 12.5, 55)
        ..strokePath();
    case 'staunend':
      c
        ..moveTo(x + 7, 42)
        ..lineTo(x + 14, 47)
        ..moveTo(x - 7, 42)
        ..lineTo(x - 14, 47)
        ..strokePath();
    case 'aergerlich': // Hände in die Hüften
      c
        ..moveTo(x + 8, 38)
        ..lineTo(x + 13, 31)
        ..lineTo(x + 7, 27)
        ..strokePath();
    default: // Lupe in der Hand
      c
        ..moveTo(x + 8, 38)
        ..lineTo(x + 13, 32)
        ..lineTo(x + 15.5, 35)
        ..strokePath()
        ..setLineWidth(.8)
        ..drawEllipse(x + 17.5, 37.5, 2.6, 2.6)
        ..strokePath();
  }
  // Kopf
  c
    ..setFillColor(_papier)
    ..setLineWidth(.9)
    ..drawEllipse(x, 57, 6.5, 7)
    ..fillAndStrokePath();
  // lange Nase
  c
    ..moveTo(x + 5.8, 58)
    ..lineTo(x + 9.5, 54.5)
    ..lineTo(x + 6, 54)
    ..strokePath();
  // Auge und Brauen
  c
    ..setFillColor(_tinte)
    ..drawEllipse(x + 3, 58.8, .8, .9)
    ..fillPath();
  _brauen(c, x + 3, 60.2, stimmung, rechts: true);
  _mund(c, x + 3.3, 52, stimmung, rechts: true);
  // Pfeife (nicht beim Sprechen mit offenem Mund)
  if (!spricht && stimmung != 'staunend') {
    c
      ..setLineWidth(.8)
      ..moveTo(x + 5, 51.6)
      ..lineTo(x + 9, 50.5)
      ..strokePath()
      ..drawRect(x + 8.6, 50.2, 2.4, 3.6)
      ..fillPath();
  }
  // Jagdmütze mit Schirmen vorn und hinten
  c
    ..setFillColor(_tinte)
    ..moveTo(x - 7, 60.5)
    ..curveTo(x - 6.5, 69.5, x + 6.5, 69.5, x + 7, 60.5)
    ..closePath()
    ..fillPath()
    ..setLineWidth(1.4)
    ..moveTo(x + 6, 60.8)
    ..lineTo(x + 10.5, 59.5)
    ..moveTo(x - 6, 60.8)
    ..lineTo(x - 10.5, 59.5)
    ..strokePath()
    ..setLineWidth(.7)
    ..moveTo(x, 67.2)
    ..lineTo(x + 1.5, 69.5)
    ..strokePath();
}

/// Wachtmeister Plump: rund, Helm, Schnurrbart, Uniformknöpfe. Schaut nach links.
void zeichneWachtmeister(PdfGraphics c, double x, String stimmung, {bool spricht = true}) {
  const y0 = 3.0;
  c
    ..setStrokeColor(_tinte)
    ..setFillColor(_tinte)
    ..setLineWidth(1.6)
    ..moveTo(x - 4.5, y0)
    ..lineTo(x - 4.5, 15)
    ..moveTo(x + 4.5, y0)
    ..lineTo(x + 4.5, 15)
    ..moveTo(x - 4.5, y0)
    ..lineTo(x - 8.5, y0)
    ..moveTo(x + 4.5, y0)
    ..lineTo(x + .5, y0)
    ..strokePath();
  // Arme (hinter dem Bauch)
  c.setLineWidth(1.3);
  switch (stimmung) {
    case 'froh': // winkt
      c
        ..moveTo(x - 11, 36)
        ..lineTo(x - 17, 44)
        ..lineTo(x - 18, 49)
        ..strokePath();
    case 'staunend': // beide Hände hoch
      c
        ..moveTo(x - 11, 36)
        ..lineTo(x - 18, 46)
        ..moveTo(x + 11, 36)
        ..lineTo(x + 18, 46)
        ..strokePath();
    case 'aergerlich': // kratzt sich am Helm
      c
        ..moveTo(x + 11, 36)
        ..lineTo(x + 15, 48)
        ..lineTo(x + 9, 57)
        ..strokePath();
    default:
      c
        ..moveTo(x - 12, 34)
        ..lineTo(x - 16, 22)
        ..moveTo(x + 12, 34)
        ..lineTo(x + 16, 22)
        ..strokePath();
  }
  // Bauch
  c
    ..setFillColor(_papier)
    ..setLineWidth(.9)
    ..drawEllipse(x, 29, 13.5, 15.5)
    ..fillAndStrokePath()
    ..setLineWidth(1.4)
    ..moveTo(x - 13.2, 25)
    ..lineTo(x + 13.2, 25)
    ..strokePath();
  c.setFillColor(_tinte);
  for (final k in [37.0, 31.5, 20.0]) {
    c
      ..drawEllipse(x - 1.5, k, .9, .9)
      ..fillPath();
  }
  // Kopf
  c
    ..setFillColor(_papier)
    ..setLineWidth(.9)
    ..drawEllipse(x, 50, 7.5, 7)
    ..fillAndStrokePath();
  // Knollennase, Auge, Brauen
  c
    ..drawEllipse(x - 7.2, 49, 1.9, 1.7)
    ..fillAndStrokePath()
    ..setFillColor(_tinte)
    ..drawEllipse(x - 3.5, 51.3, .8, .9)
    ..fillPath();
  _brauen(c, x - 3.5, 52.6, stimmung, rechts: false);
  // Schnurrbart
  c
    ..drawEllipse(x - 6.5, 46.4, 2.8, 1.1)
    ..fillPath()
    ..drawEllipse(x - 2.6, 46.4, 2.8, 1.1)
    ..fillPath();
  _mund(c, x - 4.3, 44, stimmung, rechts: false);
  // Helm mit Knauf und Abzeichen
  c
    ..moveTo(x - 8.2, 53.5)
    ..curveTo(x - 8, 67, x + 8, 67, x + 8.2, 53.5)
    ..closePath()
    ..fillPath()
    ..drawEllipse(x, 65.6, 1.4, 1.2)
    ..fillPath()
    ..setLineWidth(1.6)
    ..moveTo(x - 10, 53.5)
    ..lineTo(x + 10, 53.5)
    ..strokePath()
    ..setFillColor(_papier)
    ..drawEllipse(x - 1, 58.5, 1.7, 1.9)
    ..fillPath();
}

/// Nur die Rätselseite als PDF (für die Anzeige in der App und den Stil "modern").
Future<Uint8List> raetselPdf(Ausgabe a, Einstellungen e, {AlteSchriften? schriften}) async {
  final s = schriften ?? await ladeAlteSchriften();
  final doc = pw.Document(title: 'Rätsel ${a.datum}');
  doc.addPage(raetselPage(a, e, s, seite: null));
  return doc.save();
}

/// Rätselseite als pw.Page – mit einfachem Laufkopf.
pw.Page raetselPage(Ausgabe a, Einstellungen e, AlteSchriften s, {int? seite, pw.Widget? kopf, pw.Widget? fuss}) {
  final datum = DateTime.parse(a.datum);
  final r = raetselInhalt(a.inhalt, datum);
  kopf ??= pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      pw.Expanded(child: pw.Text(langesDatum(datum), style: pw.TextStyle(font: s.kapitaelchen, fontSize: 8.5))),
      pw.Text(e.titel, style: pw.TextStyle(font: s.fraktur, fontSize: 18, color: _tinte)),
      pw.Expanded(child: pw.SizedBox()),
    ]),
    pw.SizedBox(height: 2),
    doppellinie(),
    pw.SizedBox(height: 6),
  ]);
  fuss ??= pw.Padding(
    padding: const pw.EdgeInsets.only(top: 4),
    child: pw.Center(
      child: pw.Text(seite == null ? '' : '— $seite —',
          style: pw.TextStyle(font: s.kapitaelchen, fontSize: 8, color: _blass)),
    ),
  );
  return pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(28),
    build: (_) => raetselSeite(r, s, kopf: kopf!, fuss: fuss!),
  );
}
