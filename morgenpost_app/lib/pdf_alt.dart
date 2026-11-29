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
  _Fest(this.bau, {this.mitNaechstem = false, this.marke});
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

  pw.Widget ohr(List<pw.Widget> inhalt) => pw.Container(
        width: 112,
        padding: const pw.EdgeInsets.fromLTRB(4, 3, 4, 3),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: .7, color: _tinte)),
        child: pw.Column(mainAxisSize: pw.MainAxisSize.min, children: inhalt),
      );

  pw.Widget kopf() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          ohr([
            pw.Text(tage.isEmpty ? 'Für den Leser' : 'Witterung', style: kap.copyWith(fontSize: 8.5)),
            pw.SizedBox(height: 1),
            if (tage.isEmpty)
              pw.Text(e.leser.isEmpty ? 'Eine Zeitung für eine Person.' : 'Eigens gedruckt für ${e.leser}.',
                  textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 7.2))
            else ...[
              for (final t in tage.take(2))
                pw.Text('${t['name']}: ${t['text']}, ${t['max']}°/${t['min']}°',
                    textAlign: pw.TextAlign.center, style: text.copyWith(fontSize: 7, lineSpacing: .4)),
              pw.Text('${w?['ort'] ?? ''} · Sonne ${tage.first['aufgang']}–${tage.first['untergang']}',
                  textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 6.6, color: _blass)),
            ],
          ]),
          pw.Expanded(
            child: pw.Column(children: [
              pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                child: pw.Text(e.titel, style: pw.TextStyle(font: s.fraktur, fontSize: 46, color: _tinte)),
              ),
              if (e.leser.isNotEmpty && tage.isNotEmpty)
                pw.Text('Eigens gedruckt für ${e.leser}', style: kursiv.copyWith(fontSize: 8.5)),
            ]),
          ),
          ohr([
            pw.Text('Nr. ${a.nummer}', style: kap.copyWith(fontSize: 9.5)),
            pw.Text(ausgabeArt(a.erstellt), style: kap.copyWith(fontSize: 7.5)),
            pw.Text('Bezugspreis: eine Tasse Kaffee', textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 6.8)),
            pw.Text('Hierzu als Beilage: Börsenschule und Rätselseite.',
                textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 6.3, color: _blass)),
          ]),
        ]),
        pw.SizedBox(height: 4),
        _doppellinie(dick: true),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
          child: pw.Row(children: [
            pw.Expanded(child: pw.Text('${math.max(1, datum.year - 2025)}. Jahrgang', style: kap.copyWith(fontSize: 8.5))),
            pw.Text(datumszeile(datum), style: kap.copyWith(fontSize: 10)),
            pw.Expanded(child: pw.Text(a.info, textAlign: pw.TextAlign.right, style: kap.copyWith(fontSize: 8.5))),
          ]),
        ),
        _doppellinie(),
        pw.SizedBox(height: 6),
      ]);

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
            child: pw.Text(letzte && a.ohneKi ? 'Ohne Zusammenfassung durch die KI gesetzt.' : '',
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

  pw.Widget kurzeLinie() => pw.Center(child: pw.Container(width: 34, height: .6, color: _tinte, margin: const pw.EdgeInsets.symmetric(vertical: 2.5)));

  // Inhaltsverzeichnis wie in den Zeitungen um 1890 – Seitenzahlen aus dem ersten Satzlauf
  pw.Widget verzeichnis(List<String> eintraege, Map<String, int> seitenVon) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 7),
        padding: const pw.EdgeInsets.fromLTRB(5, 3, 5, 4),
        decoration: pw.BoxDecoration(border: pw.Border.all(width: .9, color: _tinte)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Text('Inhalt dieser Ausgabe', textAlign: pw.TextAlign.center, style: kap.copyWith(fontSize: 10)),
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
            child: pw.Center(
              child: pw.Text((t ?? '').toString().toUpperCase(),
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(font: s.fett, fontSize: 9, letterSpacing: .5, lineSpacing: 1, color: _tinte)),
            ),
          ),
          mitNaechstem: true,
        ));
    void zier() => ziel.add(_Fest(() => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: _zierlinie())));

    // --- Titelseite: Verzeichnis, Anmerkung, Gruß, Leitartikel
    ziel.add(_Fest(() => verzeichnis(eintraege, seitenVon)));
    if (a.hinweis != null) ziel.add(_Absatz('Anmerkung der Redaktion: ${a.hinweis}', kursiv, einzug: false));
    if ((i['gruss'] ?? '').toString().isNotEmpty) {
      ziel.add(_Absatz(i['gruss'].toString(), kursiv.copyWith(fontSize: 8.6), einzug: false, ausrichtung: pw.TextAlign.center, abstand: 5));
    }
    // Überschrift des Leitartikels: eine Spalte breit, gestaffelt wie um 1890
    ziel.add(_Fest(
      () => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
        child: pw.Column(children: [
          _doppellinie(),
          pw.SizedBox(height: 4),
          pw.Text((auf['titel'] ?? '').toString().toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: s.fett, fontSize: 11.5, letterSpacing: .4, lineSpacing: 1.2, color: _tinte)),
          if ((auf['unterzeile'] ?? '').toString().isNotEmpty) ...[
            kurzeLinie(),
            pw.Text(auf['unterzeile'].toString(), textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 9.2)),
          ],
          pw.SizedBox(height: 3),
          _zierlinie(breite: 70),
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
  final mindest = math.max(mindestSeiten, a.seiten);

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
    double hoeheFuer(_Seite p) =>
        (identical(p, seiten.first) ? ersteHoehe - (band?.gesamt ?? 0) : weitereHoehe) -
        (p.banner == null ? 0 : hoehe(p.banner!(), breite));
    var rest = ersteHoehe;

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
      rest = hoeheFuer(seiten.last);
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
            rest = hoeheFuer(seiten.last);
          case _Fest():
            final h = hoehe(b.bau(), spaltenBreite);
            var noetig = h;
            if (b.mitNaechstem && k + 1 < liste.length) {
              final n = liste[k + 1];
              noetig += n is _Absatz
                  ? math.min(hoehe(n.bau(), spaltenBreite), 3 * zeile)
                  : n is _Fest
                      ? hoehe(n.bau(), spaltenBreite)
                      : 0;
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
      rest = hoeheFuer(seiten.first);
      if (band == null) {
        haupt.addAll(unten);
      } else {
        gefunden[erfreulichName] = 1;
      }
    }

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

  pw.Widget spaltenReihe(List<List<pw.Widget Function()>> spalten) =>
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        for (var c = 0; c < _spalten; c++) ...[
          if (c > 0)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: _abstand / 2 - .25),
              child: pw.Container(width: .5, color: _tinte),
            ),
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
        pw.Expanded(child: spaltenReihe(seite.spalten)),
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
