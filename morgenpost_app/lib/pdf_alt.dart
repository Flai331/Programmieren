import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'boerse.dart';
import 'modelle.dart';
import 'pdf_raetsel.dart';
import 'seiten/alte_zeitung.dart' show roemisch;
import 'silben.dart';

/// DIN-A4-Zeitungsblatt im Stil um 1890: Titelseite mit Fraktur-Kopf,
/// „Ohren“ links und rechts, Datumszeile und Inhaltsverzeichnis; Überschriften
/// sind wie damals nur eine Spalte breit. Der Text läuft in drei Spalten von
/// Spalte zu Spalte weiter. Danach folgen die Börsenschule und die Rätselseite.
///
/// Das pdf-Paket kann keinen Spaltenfluss, deshalb wird hier selbst gesetzt:
/// Jeder Block wird vorab gemessen, Absätze werden bei Bedarf wortweise
/// geteilt und in der nächsten Spalte fortgesetzt.

const _tinte = PdfColor.fromInt(0xFF15120F);
const _blass = PdfColor.fromInt(0xFF4A4238);

const _rand = 28.0;
const _spalten = 3;
const _abstand = 12.0;

/// Ein Stück Inhalt im Spaltenfluss.
sealed class _Block {}

/// Fließtext – darf zwischen Spalten geteilt werden.
class _Absatz extends _Block {
  _Absatz(this.text, this.stil, {this.einzug = true, this.ausrichtung = pw.TextAlign.justify, this.abstand = 3});
  final String text;
  final pw.TextStyle stil;
  final bool einzug;
  final pw.TextAlign ausrichtung;
  final double abstand;

  pw.Widget bau() => pw.Padding(
        padding: pw.EdgeInsets.only(bottom: abstand),
        child: pw.RichText(
          textAlign: ausrichtung,
          hyphenation: ausrichtung == pw.TextAlign.justify ? trenne : null,
          text: pw.TextSpan(style: stil, children: [
            if (einzug) pw.WidgetSpan(child: pw.SizedBox(width: 9, height: 1)),
            pw.TextSpan(text: text),
          ]),
        ),
      );
}

/// Unteilbarer Block (Überschrift, Linie, Kasten).
class _Fest extends _Block {
  _Fest(this.bau, {this.mitNaechstem = false, this.marke, this.foto = false});

  /// Foto: zählt nicht zum Mindestumfang an Text
  final bool foto;
  final pw.Widget Function() bau;

  /// Nicht allein am Spaltenende stehen lassen (Überschriften)
  final bool mitNaechstem;

  /// Name für das Inhaltsverzeichnis: Auf welcher Seite steht dieser Block?
  final String? marke;
}

/// Beginnt eine neue Seite; [banner] steht dann über allen drei Spalten.
class _Umbruch extends _Block {
  _Umbruch({this.banner});
  final pw.Widget Function()? banner;
}

/// Feuilleton unter dem Strich auf der Titelseite
class _Band {
  _Band(this.spalten, this.hoehe, this.gesamt);
  final List<List<pw.Widget Function()>> spalten;
  final double hoehe;

  /// mit Strich und Rubrikname
  final double gesamt;
}

/// Feuilleton passt nicht in die versuchte Höhe
class _Voll implements Exception {
  const _Voll();
}

class _Seite {
  _Seite({this.banner}) : spalten = List.generate(_spalten, (_) => <pw.Widget Function()>[]);
  final List<List<pw.Widget Function()>> spalten;
  final pw.Widget Function()? banner;
  bool get leer => spalten.every((sp) => sp.isEmpty);
}

// ------------------------------------------------------------------ Zierband im Kopf
const _bandH = 66.0, _bandOben = 4.0, _bandBogen = 7.0, _bandDicke = 44.0;

/// Geschwungenes Band mit Schwalbenschwanz-Enden (wie die Titelbänder um 1890).
/// PDF-Koordinaten: y zeigt nach oben.
void _malBand(PdfGraphics c, double w, double h) {
  const e = 40.0, d = 10.0, ende = 16.0;
  final oben = h - _bandOben;
  final xl = e, xr = w - e;
  final k = _bandBogen * 4 / 3;

  void kante(double y, {required bool hin}) {
    final (a, b) = hin ? (xl, xr) : (xr, xl);
    c.curveTo(a + (b - a) / 3, y - k, b - (b - a) / 3, y - k, b, y);
  }

  // Enden hinter dem Band: etwas tiefer und nach außen, mit Kerbe
  for (final links in [true, false]) {
    final s = links ? 1.0 : -1.0;
    final x0 = links ? 0.0 : w;
    final innen = links ? xl + ende : xr - ende;
    final t = oben - d;
    c
      ..setStrokeColor(_tinte)
      ..setFillColor(PdfColors.white)
      ..setLineWidth(1)
      ..moveTo(innen, t)
      ..lineTo(x0, t)
      ..lineTo(x0 + s * 12, t - _bandDicke / 2)
      ..lineTo(x0, t - _bandDicke)
      ..lineTo(innen, t - _bandDicke)
      ..closePath()
      ..fillAndStrokePath();
    // Schraffur auf dem Ende (Schatten)
    c.setLineWidth(.35);
    for (var x = 4.0; x < ende + e - 6; x += 3) {
      final xx = x0 + s * (x + 8);
      c
        ..moveTo(xx, t - 3)
        ..lineTo(xx, t - _bandDicke + 3);
    }
    c.strokePath();
    // Umschlag (dunkles Dreieck zwischen Band und Ende)
    final xb = links ? xl : xr;
    c
      ..setFillColor(_tinte)
      ..moveTo(xb, oben - _bandDicke)
      ..lineTo(innen, oben - _bandDicke)
      ..lineTo(innen, t - _bandDicke)
      ..closePath()
      ..fillPath();
  }
  // Das Band selbst
  c
    ..setFillColor(PdfColors.white)
    ..setStrokeColor(_tinte)
    ..setLineWidth(1.3)
    ..moveTo(xl, oben);
  kante(oben, hin: true);
  c.lineTo(xr, oben - _bandDicke);
  kante(oben - _bandDicke, hin: false);
  c
    ..closePath()
    ..fillAndStrokePath();
  // feine Innenlinie
  c
    ..setLineWidth(.45)
    ..moveTo(xl + 4, oben - 3);
  c.curveTo(xl + 4 + (xr - xl - 8) / 3, oben - 3 - k, xr - 4 - (xr - xl - 8) / 3, oben - 3 - k, xr - 4, oben - 3);
  c
    ..moveTo(xl + 4, oben - _bandDicke + 3)
    ..curveTo(xl + 4 + (xr - xl - 8) / 3, oben - _bandDicke + 3 - k, xr - 4 - (xr - xl - 8) / 3,
        oben - _bandDicke + 3 - k, xr - 4, oben - _bandDicke + 3)
    ..strokePath();
}

/// Schnörkel-Linie neben der Zeile über dem Band
pw.Widget _schnoerkel({required bool links}) => pw.SizedBox(
      height: 14,
      child: pw.CustomPaint(
        painter: (c, g) {
          final w = g.x, m = g.y / 2;
          double x(double v) => links ? v : w - v;
          c
            ..setStrokeColor(_tinte)
            ..setFillColor(_tinte)
            ..setLineWidth(.7)
            ..moveTo(x(18), m)
            ..lineTo(x(w - 40), m)
            ..strokePath()
            // Ranke zum Text hin
            ..setLineWidth(.8)
            ..moveTo(x(w - 40), m)
            ..curveTo(x(w - 30), m + 7, x(w - 18), m + 6, x(w - 14), m + 1)
            ..curveTo(x(w - 11), m - 3, x(w - 16), m - 6, x(w - 19), m - 3)
            ..moveTo(x(w - 40), m)
            ..curveTo(x(w - 30), m - 7, x(w - 22), m - 5, x(w - 24), m - 1)
            ..strokePath()
            ..drawEllipse(x(w - 19), m - 2.6, 1.3, 1.3)
            ..fillPath()
            // Raute am äußeren Ende
            ..moveTo(x(8), m)
            ..lineTo(x(13), m + 3)
            ..lineTo(x(18), m)
            ..lineTo(x(13), m - 3)
            ..closePath()
            ..fillPath();
        },
      ),
    );

pw.Widget _doppellinie({bool dick = false}) => pw.Column(children: [
      pw.Container(height: dick ? 1.8 : .7, color: _tinte),
      pw.SizedBox(height: 1.6),
      pw.Container(height: .45, color: _tinte),
    ]);

pw.Widget _zierlinie({double breite = 60}) => pw.Center(
      child: pw.SizedBox(
        width: breite,
        height: 9,
        child: pw.CustomPaint(
          size: PdfPoint(breite, 9),
          painter: (c, s) {
            final m = s.y / 2;
            final x = s.x / 2;
            c
              ..setStrokeColor(_tinte)
              ..setFillColor(_tinte)
              ..setLineWidth(.6)
              ..moveTo(0, m)
              ..lineTo(x - 7, m)
              ..moveTo(x + 7, m)
              ..lineTo(s.x, m)
              ..strokePath()
              ..moveTo(x, m + 3)
              ..lineTo(x + 3, m)
              ..lineTo(x, m - 3)
              ..lineTo(x - 3, m)
              ..closePath()
              ..fillPath()
              ..drawEllipse(x - 9.5, m, 1, 1)
              ..drawEllipse(x + 9.5, m, 1, 1)
              ..fillPath();
          },
        ),
      ),
    );

/// Wie damals im Zeitungskopf: „Sonntag, den 29. November 2026.“
String datumszeile(DateTime d) => '${wochentage[d.weekday - 1]}, den ${d.day}. ${monate[d.month - 1]} ${d.year}.';

/// Morgen-, Mittag- oder Abend-Ausgabe – je nach Uhrzeit der Ausgabe.
String ausgabeArt(DateTime t) => t.hour < 11 ? 'Morgen-Ausgabe' : t.hour < 15 ? 'Mittag-Ausgabe' : 'Abend-Ausgabe';

Future<Uint8List> alteZeitungAlsPdf(Ausgabe a, Einstellungen e) async {
  final s = await ladeAlteSchriften();
  final format = PdfPageFormat.a4;
  final breite = format.width - 2 * _rand;
  final spaltenBreite = (breite - (_spalten - 1) * _abstand) / _spalten;
  final hoeheGesamt = format.height - 2 * _rand;

  final text = pw.TextStyle(font: s.normal, fontSize: 9, lineSpacing: 1.2, color: _tinte);
  final kursiv = text.copyWith(font: s.kursiv);
  final kap = pw.TextStyle(font: s.kapitaelchen, color: _tinte);
  final datum = DateTime.parse(a.datum);
  final i = a.inhalt;
  final auf = (i['aufmacher'] as Map?) ?? {};
  final boerse = boersenstunde(i, a.nummer);

  // Messkontext: Widgets lassen sich darin vorab auslegen
  final messDoc = PdfDocument();
  final mess = pw.Context(document: messDoc).inheritFromAll([pw.ThemeData.withFont(base: s.normal)]);
  double hoehe(pw.Widget w, double b) {
    w.layout(mess, pw.BoxConstraints(maxWidth: b));
    return w.box!.height;
  }

  // ----------------------------------------------------------------- Titelkopf
  final w = a.wetter;
  final tage = ((w?['tage'] as List?) ?? []).cast<Map>();

  pw.Widget kopf() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        // Zeile über dem Band zwischen zwei Schnörkeln
        pw.Row(children: [
          pw.Expanded(child: _schnoerkel(links: true)),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6),
            child: pw.Column(children: [
              pw.Text(ausgabeArt(a.erstellt).toUpperCase(), style: kap.copyWith(fontSize: 9, letterSpacing: 1.5)),
              pw.Text(
                  [if (e.leser.isNotEmpty) 'Eigens gedruckt für ${e.leser}', 'Bezugspreis: eine Tasse Kaffee'].join('  ·  '),
                  style: kursiv.copyWith(fontSize: 7.5)),
            ]),
          ),
          pw.Expanded(child: _schnoerkel(links: false)),
        ]),
        pw.SizedBox(height: 1),
        // Das Zierband mit dem Titel
        pw.SizedBox(
          height: _bandH,
          child: pw.Stack(children: [
            pw.Positioned.fill(child: pw.CustomPaint(painter: (c, g) => _malBand(c, g.x, g.y))),
            pw.Positioned(
              left: 70,
              right: 70,
              top: _bandOben + _bandBogen * .6,
              child: pw.SizedBox(
                height: _bandDicke,
                child: pw.Center(
                  child: pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    child: pw.Text(e.titel, style: pw.TextStyle(font: s.fraktur, fontSize: 40, color: _tinte)),
                  ),
                ),
              ),
            ),
          ]),
        ),
        pw.SizedBox(height: 3),
        _doppellinie(dick: true),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text('${math.max(1, datum.year - 2025)}. Jahrgang', style: kap.copyWith(fontSize: 9))),
            pw.Text(datumszeile(datum), style: kap.copyWith(fontSize: 10)),
            pw.Expanded(child: pw.Text('Nr. ${a.nummer}', textAlign: pw.TextAlign.right, style: kap.copyWith(fontSize: 9.5))),
          ]),
        ),
        _doppellinie(),
        pw.SizedBox(height: 6),
      ]);

  /// Kasten mit gepunktetem Doppelrahmen – wie die Anzeigen von damals
  pw.Widget kasten(pw.Widget kind) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 7),
        padding: const pw.EdgeInsets.all(2),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: 1, color: _tinte, style: pw.BorderStyle.dotted)),
        child: pw.Container(
          padding: const pw.EdgeInsets.fromLTRB(5, 3, 5, 4),
          decoration: pw.BoxDecoration(border: pw.Border.all(width: .5, color: _tinte)),
          child: kind,
        ),
      );

  pw.Widget wetterKasten() => kasten(pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('Witterung', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.titel, fontSize: 15, letterSpacing: .6)),
        pw.Text('${w?['ort'] ?? ''}', textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 7.5)),
        pw.SizedBox(height: 2),
        for (final t in tage.take(3))
          pw.RichText(
            text: pw.TextSpan(style: text.copyWith(fontSize: 8, lineSpacing: .6), children: [
              pw.TextSpan(text: '${t['name']}: ', style: pw.TextStyle(font: s.fett)),
              pw.TextSpan(text: '${t['text']}, ${t['max']}° / ${t['min']}°'),
            ]),
          ),
        pw.SizedBox(height: 2),
        pw.Text('Sonnenaufgang ${tage.first['aufgang']}, Untergang ${tage.first['untergang']} Uhr.',
            textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 7.2, color: _blass)),
      ]));

  pw.Widget laufkopf() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Expanded(child: pw.Text(langesDatum(datum), style: kap.copyWith(fontSize: 8.5))),
          pw.Text(e.titel, style: pw.TextStyle(font: s.fraktur, fontSize: 18, color: _tinte)),
          pw.Expanded(
            child: pw.Text('Nr. ${a.nummer}', textAlign: pw.TextAlign.right, style: kap.copyWith(fontSize: 8.5)),
          ),
        ]),
        pw.SizedBox(height: 2),
        _doppellinie(),
        pw.SizedBox(height: 6),
      ]);

  // Der Hinweis "ohne KI" steht in der Fußzeile der letzten Seite.
  pw.Widget fuss(int seite, {bool letzte = false}) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Text(
                seite == 1 ? a.info : letzte && a.ohneKi ? 'Ohne Zusammenfassung durch die KI gesetzt.' : '',
                style: kursiv.copyWith(fontSize: 7, color: _blass)),
          ),
          pw.Text('— $seite —', style: kap.copyWith(fontSize: 8, color: _blass)),
          pw.Expanded(child: pw.SizedBox()),
        ]),
      );

  // ----------------------------------------------------------------- Bausteine
  /// „Unter dem Strich“: Linie über die ganze Breite, darunter das Feuilleton.
  pw.Widget strich(String name) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 3, bottom: 4),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Container(height: 1.1, color: _tinte),
          pw.SizedBox(height: 4),
          pw.Text(name, textAlign: pw.TextAlign.center, style: kap.copyWith(fontSize: 12.5, letterSpacing: 1)),
        ]),
      );

  pw.Widget rubrikKopf(String name) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 5),
        child: pw.Column(children: [
          _doppellinie(),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
            child: pw.Text(name, textAlign: pw.TextAlign.center, style: kap.copyWith(fontSize: 12.5)),
          ),
          _doppellinie(),
        ]),
      );


  // Inhaltsverzeichnis wie in den Zeitungen um 1890 – Seitenzahlen aus dem ersten Satzlauf
  pw.Widget verzeichnis(List<String> eintraege, Map<String, int> seitenVon) => kasten(
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Text('Inhalt dieser Ausgabe', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.titel, fontSize: 15, letterSpacing: .6)),
          pw.SizedBox(height: 2),
          for (final n in eintraege)
            pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
              pw.Text(n, style: text.copyWith(fontSize: 8)),
              pw.Expanded(
                child: pw.Container(
                  margin: const pw.EdgeInsets.fromLTRB(2, 0, 2, 2.2),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(width: .5, color: _blass, style: pw.BorderStyle.dotted)),
                  ),
                ),
              ),
              pw.Text(seitenVon[n] == null ? '–' : 'S. ${seitenVon[n]}', style: text.copyWith(fontSize: 8)),
            ]),
        ]),
      );

  // Füllmaterial: weitere Schlagzeilen, bis die Mindestseitenzahl voll ist
  final benutzt = <Object?>{};
  void merke(Object? ids) => benutzt.addAll((ids as List?) ?? const []);
  merke(auf['ids']);
  for (final r in ((i['rubriken'] as List?) ?? []).cast<Map>()) {
    for (final art in ((r['artikel'] as List?) ?? []).cast<Map>()) {
      merke(art['ids']);
    }
  }
  final gut = i['gute_nachricht'] as Map?;
  merke((gut ?? const {})['ids']);
  final uebrig = a.meldungen.where((m) => !benutzt.contains(m['id'])).toList();
  final kurz = ((i['kurz_notiert'] as List?) ?? []).cast<Object?>();
  final rubriken = ((i['rubriken'] as List?) ?? []).cast<Map>();

  const leitartikel = 'Leitartikel';
  const fuellName = 'In aller Kürze';
  const boerseName = 'Die kleine Börsenschule';
  const raetselName = 'Rätsel & Kurzweil';
  const erfreulichName = 'Erfreuliches';
  final eintraege = [
    leitartikel,
    for (final r in rubriken) (r['name'] ?? '').toString(),
    if (kurz.isNotEmpty) 'Vermischtes',
    if (gut != null && (gut['titel'] ?? '').toString().isNotEmpty) erfreulichName,
    if (uebrig.isNotEmpty) fuellName,
    boerseName,
    raetselName,
  ];

  // ----------------------------------------------------------------- Inhalt als Blöcke
  // ----------------------------------------------------------------- Fotos
  pw.MemoryImage? ladeFoto(Object? pfad) {
    if (pfad is! String || pfad.isEmpty) return null;
    try {
      final f = File(pfad);
      return f.existsSync() ? pw.MemoryImage(f.readAsBytesSync()) : null;
    } catch (_) {
      return null;
    }
  }

  /// Foto mit kräftigem schwarzem Rahmen, darunter die Herkunft
  pw.Widget fotoKasten(pw.MemoryImage f, double b, Object? quelle, {double dick = 1.4}) {
    final innen = b - 2 * (dick + 1.2);
    final h = innen * (f.height ?? 2) / (f.width ?? 3);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 1, bottom: 5),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Container(
          padding: const pw.EdgeInsets.all(1.2),
          decoration: pw.BoxDecoration(border: pw.Border.all(width: dick, color: _tinte)),
          child: pw.Image(f, width: innen, height: h, fit: pw.BoxFit.cover),
        ),
        if (quelle != null && quelle.toString().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 1.5),
            child: pw.Text('Foto: $quelle', textAlign: pw.TextAlign.right, style: kursiv.copyWith(fontSize: 6.5, color: _blass)),
          ),
      ]),
    );
  }

  final bildBreite = 2 * spaltenBreite + _abstand;
  final aufFoto = ladeFoto(auf['bild']);
  final aufBild = aufFoto == null ? null : fotoKasten(aufFoto, bildBreite, auf['bild_quelle'], dick: 2.2);
  final aufBildH = aufBild == null ? 0.0 : hoehe(aufBild, bildBreite);

  (List<_Block>, List<_Block>, List<_Block>, List<_Block>) bloeckeBauen(Map<String, int> seitenVon) {
    var ziel = <_Block>[];
    void absaetze(Object? roh, {pw.TextStyle? stil}) {
      for (final z in (roh ?? '').toString().split('\n').where((z) => z.trim().isNotEmpty)) {
        ziel.add(_Absatz(z.trim(), stil ?? text));
      }
    }

    void quelle(Map art) {
      final namen = ((art['quellen'] as List?) ?? []).join(', ');
      if (namen.isNotEmpty) {
        ziel.add(_Absatz('(Nach $namen.)', kursiv.copyWith(fontSize: 8, color: _blass),
            einzug: false, ausrichtung: pw.TextAlign.right, abstand: 2));
      }
    }

    void rubrik(String name) => ziel.add(_Fest(() => rubrikKopf(name), mitNaechstem: true, marke: name));
    void titel(Object? t) => ziel.add(_Fest(
          () => pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2, bottom: 3),
            child: pw.Text((t ?? '').toString().toUpperCase(),
                style: pw.TextStyle(font: s.titel, fontSize: 14.5, letterSpacing: .3, lineSpacing: -2.5, color: _tinte)),
          ),
          mitNaechstem: true,
        ));
    void zier() => ziel.add(_Fest(() => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: _zierlinie())));

    // --- Titelseite: Anmerkung, Gruß, Leitartikel (Verzeichnis und Witterung stehen oben rechts)
    if (a.hinweis != null) ziel.add(_Absatz('Anmerkung der Redaktion: ${a.hinweis}', kursiv, einzug: false));
    if ((i['gruss'] ?? '').toString().isNotEmpty) {
      ziel.add(_Absatz(i['gruss'].toString(), kursiv.copyWith(fontSize: 8.6), einzug: false, ausrichtung: pw.TextAlign.center, abstand: 5));
    }
    // Überschrift des Leitartikels: eine Spalte breit, gestaffelt wie um 1890
    ziel.add(_Fest(
      () => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Text((auf['titel'] ?? '').toString().toUpperCase(),
              style: pw.TextStyle(font: s.titel, fontSize: 23, letterSpacing: .3, lineSpacing: -4, color: _tinte)),
          if ((auf['unterzeile'] ?? '').toString().isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(auf['unterzeile'].toString(), style: kursiv.copyWith(fontSize: 9.5)),
          ],
          pw.SizedBox(height: 3),
          pw.Container(height: .6, color: _tinte),
        ]),
      ),
      mitNaechstem: true,
      marke: leitartikel,
    ));
    absaetze(auf['text']);
    quelle(auf);

    for (final r in rubriken) {
      rubrik((r['name'] ?? '').toString());
      final artikel = ((r['artikel'] as List?) ?? []).cast<Map>();
      for (var n = 0; n < artikel.length; n++) {
        if (n > 0) zier();
        titel(artikel[n]['titel']);
        final f = ladeFoto(artikel[n]['bild']);
        if (f != null) {
          final q = artikel[n]['bild_quelle'];
          ziel.add(_Fest(() => fotoKasten(f, spaltenBreite, q), mitNaechstem: true, foto: true));
        }
        absaetze(artikel[n]['text']);
        quelle(artikel[n]);
      }
    }
    if (kurz.isNotEmpty) {
      rubrik('Vermischtes');
      for (final k in kurz) {
        ziel.add(_Absatz('— $k', text));
      }
    }
    final haupt = ziel;

    // --- Feuilleton „unter dem Strich“ (unten auf der Titelseite); erstes Element ist der Rubrikkopf
    // für den Fall, dass es dort keinen Platz hat und im Fluss weiterläuft.
    final unten = ziel = <_Block>[];
    if (gut != null && (gut['titel'] ?? '').toString().isNotEmpty) {
      rubrik(erfreulichName);
      titel(gut['titel']);
      absaetze(gut['text']);
      quelle(gut);
    }

    // --- Füllmaterial
    final fueller = ziel = <_Block>[];
    if (uebrig.isNotEmpty) {
      rubrik(fuellName);
      for (final m in uebrig) {
        ziel.add(_Fest(() => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2.5),
              child: pw.RichText(
                text: pw.TextSpan(style: text.copyWith(fontSize: 8.5), children: [
                  pw.TextSpan(text: '— ${m['titel']} '),
                  pw.TextSpan(text: '(${m['quelle']})', style: kursiv.copyWith(fontSize: 7.5, color: _blass)),
                ]),
              ),
            )));
      }
    }

    // --- Börsenschule (eigene Seite mit Banner über alle Spalten)
    final bo = ziel = <_Block>[];
    ziel.add(_Umbruch(
      banner: () => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 8),
        child: pw.Column(children: [
          pw.Text(boerseName, style: pw.TextStyle(font: s.fraktur, fontSize: 26, color: _tinte)),
          pw.Text('Lektion ${roemisch(boerse.nr)} von ${roemisch(lehrplan.length)}: ${boerse.titel}',
              textAlign: pw.TextAlign.center, style: kap.copyWith(fontSize: 12)),
          pw.SizedBox(height: 3),
          _doppellinie(),
        ]),
      ),
    ));
    ziel.add(_Fest(() => pw.SizedBox(), marke: boerseName));
    absaetze(boerse.text);
    if (boerse.beispiel.isNotEmpty) {
      titel('Ein Beispiel');
      absaetze(boerse.beispiel);
    }
    if (boerse.merke.isNotEmpty) {
      ziel.add(_Fest(() => pw.Container(
            margin: const pw.EdgeInsets.symmetric(vertical: 5),
            padding: const pw.EdgeInsets.fromLTRB(6, 4, 6, 5),
            decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.1, color: _tinte)),
            child: pw.Column(children: [
              pw.Text('Merke', style: kap.copyWith(fontSize: 11)),
              pw.Text(boerse.merke, textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 9.5)),
            ]),
          )));
    }
    if (boerse.begriffe.isNotEmpty) {
      ziel.add(_Fest(() => rubrikKopf('Kleines Börsenlexikon'), mitNaechstem: true));
      for (final (begriff, erklaerung) in boerse.begriffe) {
        ziel.add(_Fest(() => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.RichText(
                textAlign: pw.TextAlign.justify,
                hyphenation: trenne,
                text: pw.TextSpan(style: text, children: [
                  pw.TextSpan(text: '$begriff. ', style: pw.TextStyle(font: s.fett)),
                  pw.TextSpan(text: erklaerung),
                ]),
              ),
            )));
      }
    }
    if (!boerse.ausKi) {
      ziel.add(_Absatz('Mit eingeschalteter KI wird jede Lektion ausführlich erklärt, mit Beispiel und Lexikon.',
          kursiv.copyWith(fontSize: 8), einzug: false));
    }
    if (boerse.ausblick.isNotEmpty) {
      ziel.add(_Fest(() => rubrikKopf('Demnächst in der Börsenschule'), mitNaechstem: true));
      for (final l in boerse.ausblick) {
        titel(l.titel);
        absaetze(l.kurz);
      }
    }
    ziel.add(_Absatz(boerseHinweis, kursiv.copyWith(fontSize: 7.5, color: _blass), einzug: false, ausrichtung: pw.TextAlign.center));
    return (haupt, fueller, bo, unten);
  }

  // ----------------------------------------------------------------- Spaltenfluss
  final fussHoehe = hoehe(fuss(1), breite);
  final ersteHoehe = hoeheGesamt - hoehe(kopf(), breite) - fussHoehe;
  final weitereHoehe = hoeheGesamt - hoehe(laufkopf(), breite) - fussHoehe;
  final zeile = text.fontSize! * 1.25 + text.lineSpacing!;
  final mindestText = math.max(mindestSeiten, a.seiten);

  pw.Widget notizen() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('Notizen', textAlign: pw.TextAlign.center, style: kap.copyWith(fontSize: 11)),
        for (var z = 0; z < (ersteHoehe / 22).floor() - 2; z++)
          pw.Container(height: 22, decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .3, color: _blass)))),
      ]);

  (List<_Seite>, Map<String, int>, _Band?) setzen(Map<String, int> seitenVon) {
    final (haupt, fueller, bo, unten) = bloeckeBauen(seitenVon);
    final seiten = <_Seite>[_Seite()];
    final gefunden = <String, int>{};
    var spalte = 0;
    _Band? band;
    // Im Band-Modus wird in die drei Spalten unter dem Strich gesetzt (feste Höhe).
    List<List<pw.Widget Function()>>? bandSpalten;
    var bandHoehe = 0.0;
    // Oben rechts auf der Titelseite: Inhaltsverzeichnis und Witterung (wie die Anzeigenkästen damals)
    final vorab = <pw.Widget Function()>[
      () => verzeichnis(eintraege, seitenVon),
      if (tage.isNotEmpty) wetterKasten,
    ];
    final vorabH = vorab.fold(0.0, (h, b) => h + hoehe(b(), spaltenBreite));
    seiten.first.spalten[_spalten - 1].addAll(vorab);
    double hoeheFuer(_Seite p, int sp) =>
        (identical(p, seiten.first)
            ? ersteHoehe - (band?.gesamt ?? 0) - (sp == _spalten - 1 ? vorabH : aufBildH)
            : weitereHoehe) -
        (p.banner == null ? 0 : hoehe(p.banner!(), breite));
    var rest = 0.0;

    // Fotos kommen zum Text dazu: ihre Fläche wird auf den Mindestumfang aufgeschlagen
    final fotoFlaeche = aufBildH * 2 +
        haupt.whereType<_Fest>().where((b) => b.foto).fold(0.0, (h, b) => h + hoehe(b.bau(), spaltenBreite));
    final mindest = mindestText + (fotoFlaeche / (_spalten * weitereHoehe)).ceil();

    void naechsteSpalte() {
      if (bandSpalten != null) {
        spalte++;
        if (spalte == _spalten) throw const _Voll();
        rest = bandHoehe;
        return;
      }
      spalte++;
      if (spalte == _spalten) {
        seiten.add(_Seite());
        spalte = 0;
      }
      rest = hoeheFuer(seiten.last, spalte);
    }

    bool spalteLeer() => (bandSpalten ?? seiten.last.spalten)[spalte].isEmpty;
    void setze(pw.Widget Function() bau, double h) {
      (bandSpalten ?? seiten.last.spalten)[spalte].add(bau);
      rest -= h;
      if (bandSpalten != null && rest < -.5) throw const _Voll();
    }

    /// [nurBis]: Füllmaterial – nur so lange, wie die Seitenzahl nicht überschritten wird.
    void fliesse(List<_Block> liste, {int? nurBis}) {
      for (var k = 0; k < liste.length; k++) {
        final b = liste[k];
        switch (b) {
          case _Umbruch():
            if (!seiten.last.leer || seiten.last.banner != null) {
              seiten.add(_Seite(banner: b.banner));
            } else {
              seiten[seiten.length - 1] = _Seite(banner: b.banner);
            }
            spalte = 0;
            rest = hoeheFuer(seiten.last, spalte);
          case _Fest():
            final h = hoehe(b.bau(), spaltenBreite);
            var noetig = h;
            // Kette zusammenhalten: Rubrik + Überschrift + Foto + die ersten Zeilen Text
            var j = k;
            while (j + 1 < liste.length && (liste[j] as _Fest).mitNaechstem) {
              final n = liste[j + 1];
              if (n is _Absatz) {
                noetig += math.min(hoehe(n.bau(), spaltenBreite), 3 * zeile);
                break;
              }
              if (n is! _Fest) break;
              noetig += hoehe(n.bau(), spaltenBreite);
              j++;
            }
            if (noetig > rest && !spalteLeer()) {
              if (nurBis != null && spalte == _spalten - 1 && seiten.length >= nurBis) return;
              naechsteSpalte();
            }
            if (nurBis != null && seiten.length > nurBis) return;
            if (b.marke != null) gefunden.putIfAbsent(b.marke!, () => seiten.length);
            setze(b.bau, h);
          case _Absatz():
            var woerter = b.text.split(' ');
            var erster = true;
            // Stück aus den ersten n Wörtern: Einzug nur am Absatzanfang,
            // Abstand nur hinter dem letzten Stück.
            _Absatz stueck(int n, {required bool letztes}) => _Absatz(woerter.take(n).join(' '), b.stil,
                einzug: b.einzug && erster, ausrichtung: b.ausrichtung, abstand: letztes ? b.abstand : 0);
            while (woerter.isNotEmpty) {
              final ganz = stueck(woerter.length, letztes: true);
              final hg = hoehe(ganz.bau(), spaltenBreite);
              if (hg <= rest) {
                setze(ganz.bau, hg);
                break;
              }
              if (rest < 2 * zeile && !spalteLeer()) {
                naechsteSpalte();
                continue;
              }
              // größtes Stück suchen, das noch in die Spalte passt
              var lo = 1, hi = woerter.length - 1, best = 0;
              while (lo <= hi) {
                final mid = (lo + hi) ~/ 2;
                if (hoehe(stueck(mid, letztes: false).bau(), spaltenBreite) <= rest) {
                  best = mid;
                  lo = mid + 1;
                } else {
                  hi = mid - 1;
                }
              }
              if (best == 0) {
                if (!spalteLeer()) {
                  naechsteSpalte();
                  continue;
                }
                best = 1; // nie endlos warten
              }
              final teil = stueck(best, letztes: false);
              setze(teil.bau, hoehe(teil.bau(), spaltenBreite));
              woerter = woerter.sublist(best);
              erster = false;
              naechsteSpalte();
            }
        }
      }
    }

    // Feuilleton unter dem Strich: kleinste Höhe suchen, in der es in drei Spalten passt
    // (höchstens 40 % der Titelseite), sonst läuft es normal im Fluss mit.
    if (unten.length > 1) {
      final kopfH = hoehe(strich(erfreulichName), breite);
      for (var h = 5 * zeile; h <= ersteHoehe * .4; h += zeile / 2) {
        bandSpalten = List.generate(_spalten, (_) => <pw.Widget Function()>[]);
        bandHoehe = h;
        spalte = 0;
        rest = h;
        try {
          fliesse(unten.sublist(1));
          band = _Band(bandSpalten, h, h + kopfH);
          break;
        } on _Voll {
          continue;
        }
      }
      bandSpalten = null;
      spalte = 0;
      rest = hoeheFuer(seiten.first, 0);
      if (band == null) {
        haupt.addAll(unten);
      } else {
        gefunden[erfreulichName] = 1;
      }
    }

    spalte = 0;
    rest = hoeheFuer(seiten.first, 0);
    fliesse(haupt);
    if (seiten.length <= mindest) fliesse(fueller, nurBis: mindest);
    while (seiten.length > 1 && seiten.last.leer) {
      seiten.removeLast();
    }
    // Mindestumfang (zusammen mit der Börsenschule): notfalls Seiten mit Raum für Notizen
    while (seiten.length + 1 < mindest) {
      seiten.add(_Seite());
    }
    for (final p in seiten) {
      for (final sp in p.spalten) {
        if (sp.isEmpty) sp.add(notizen);
      }
    }
    spalte = _spalten - 1; // Börsenschule beginnt auf einer neuen Seite
    fliesse(bo);
    while (seiten.last.leer && seiten.last.banner == null) {
      seiten.removeLast();
    }
    gefunden[raetselName] = seiten.length + 1;
    return (seiten, gefunden, band);
  }

  // Zwei Satzläufe: der erste ermittelt die Seitenzahlen fürs Inhaltsverzeichnis
  final (_, seitenVon, _) = setzen(const {});
  final (seiten, _, band) = setzen(seitenVon);

  pw.Widget trenner() => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: _abstand / 2 - .25),
        child: pw.Container(width: .5, color: _tinte),
      );

  pw.Widget spaltenReihe(List<List<pw.Widget Function()>> spalten) =>
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        for (var c = 0; c < spalten.length; c++) ...[
          if (c > 0) trenner(),
          pw.SizedBox(
            width: spaltenBreite,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [for (final bau in spalten[c]) bau()],
            ),
          ),
        ],
      ]);

  // ----------------------------------------------------------------- Seiten bauen
  final doc = pw.Document(title: '${e.titel} ${a.datum}', author: e.titel);
  for (var p = 0; p < seiten.length; p++) {
    final seite = seiten[p];
    doc.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(_rand),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        p == 0 ? kopf() : laufkopf(),
        if (seite.banner != null) seite.banner!(),
        pw.Expanded(
          child: p == 0 && aufBild != null
              // Titelseite mit Aufmacherfoto über den ersten beiden Spalten
              ? pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                  pw.SizedBox(
                    width: bildBreite,
                    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                      aufBild,
                      pw.Expanded(child: spaltenReihe(seite.spalten.sublist(0, _spalten - 1))),
                    ]),
                  ),
                  trenner(),
                  pw.Expanded(child: spaltenReihe([seite.spalten.last])),
                ])
              : spaltenReihe(seite.spalten),
        ),
        if (p == 0 && band != null) ...[
          strich(erfreulichName),
          pw.SizedBox(height: band.hoehe, child: spaltenReihe(band.spalten)),
        ],
        fuss(p + 1),
      ]),
    ));
  }
  // Letzte Seite: Rätsel & Kurzweil
  doc.addPage(raetselPage(a, e, s, kopf: laufkopf(), fuss: fuss(seiten.length + 1, letzte: true)));
  return doc.save();
}
