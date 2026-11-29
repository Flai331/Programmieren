import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'modelle.dart';
import 'pdf_raetsel.dart';
import 'seiten/alte_zeitung.dart' show roemisch;

/// DIN-A4-Zeitungsblatt im Stil um 1890: Fraktur-Kopf und drei Spalten,
/// in denen der Text von Spalte zu Spalte weiterläuft.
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
          text: pw.TextSpan(style: stil, children: [
            if (einzug) pw.WidgetSpan(child: pw.SizedBox(width: 9, height: 1)),
            pw.TextSpan(text: text),
          ]),
        ),
      );
}

/// Unteilbarer Block (Überschrift, Linie, Kasten).
class _Fest extends _Block {
  _Fest(this.bau, {this.mitNaechstem = false});
  final pw.Widget Function() bau;

  /// Nicht allein am Spaltenende stehen lassen (Überschriften)
  final bool mitNaechstem;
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

Future<Uint8List> alteZeitungAlsPdf(Ausgabe a, Einstellungen e) async {
  final s = await ladeAlteSchriften();
  final format = PdfPageFormat.a4;
  final breite = format.width - 2 * _rand;
  final spaltenBreite = (breite - (_spalten - 1) * _abstand) / _spalten;
  final hoeheGesamt = format.height - 2 * _rand;

  final text = pw.TextStyle(font: s.normal, fontSize: 9, lineSpacing: 1.2, color: _tinte);
  final kursiv = text.copyWith(font: s.kursiv);
  final datum = DateTime.parse(a.datum);
  final i = a.inhalt;
  final auf = (i['aufmacher'] as Map?) ?? {};

  // Messkontext: Widgets lassen sich darin vorab auslegen
  final messDoc = PdfDocument();
  final mess = pw.Context(document: messDoc).inheritFromAll([pw.ThemeData.withFont(base: s.normal)]);
  double hoehe(pw.Widget w, double b) {
    w.layout(mess, pw.BoxConstraints(maxWidth: b));
    return w.box!.height;
  }

  // ----------------------------------------------------------------- Kopf
  pw.Widget kopf() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(children: [
          pw.Expanded(child: pw.Text('No. ${roemisch(a.nummer)}', style: pw.TextStyle(font: s.kapitaelchen, fontSize: 9))),
          pw.Text('Preis: eine Tasse Kaffee', style: pw.TextStyle(font: s.kapitaelchen, fontSize: 9)),
        ]),
        pw.Center(child: pw.Text(e.titel, style: pw.TextStyle(font: s.fraktur, fontSize: 54, color: _tinte))),
        if (e.leser.isNotEmpty)
          pw.Center(child: pw.Text('Eigens gedruckt für ${e.leser}', style: kursiv.copyWith(fontSize: 9.5))),
        pw.SizedBox(height: 5),
        _doppellinie(dick: true),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
          child: pw.Center(
            child: pw.Text('${langesDatum(datum)}   ·   ${a.info}', style: pw.TextStyle(font: s.kapitaelchen, fontSize: 10)),
          ),
        ),
        _doppellinie(),
        if ((i['gruss'] ?? '').toString().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6),
            child: pw.Center(child: pw.Text(i['gruss'].toString(), style: kursiv.copyWith(fontSize: 10.5))),
          ),
        pw.SizedBox(height: 8),
        pw.Center(
          child: pw.Text((auf['titel'] ?? '').toString(),
              textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.fett, fontSize: 21, color: _tinte)),
        ),
        if ((auf['unterzeile'] ?? '').toString().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2),
            child: pw.Center(
              child: pw.Text(auf['unterzeile'].toString(), textAlign: pw.TextAlign.center, style: kursiv.copyWith(fontSize: 11.5)),
            ),
          ),
        pw.SizedBox(height: 4),
        _zierlinie(breite: 110),
        pw.SizedBox(height: 6),
        _doppellinie(),
        pw.SizedBox(height: 6),
      ]);

  pw.Widget laufkopf() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Expanded(child: pw.Text(langesDatum(datum), style: pw.TextStyle(font: s.kapitaelchen, fontSize: 8.5))),
          pw.Text(e.titel, style: pw.TextStyle(font: s.fraktur, fontSize: 18, color: _tinte)),
          pw.Expanded(
            child: pw.Text('No. ${roemisch(a.nummer)}',
                textAlign: pw.TextAlign.right, style: pw.TextStyle(font: s.kapitaelchen, fontSize: 8.5)),
          ),
        ]),
        pw.SizedBox(height: 2),
        _doppellinie(),
        pw.SizedBox(height: 6),
      ]);

  // Der Hinweis "ohne KI" steht in der Fußzeile der letzten Seite – früher
  // landete er manchmal allein auf einer eigenen Seite.
  pw.Widget fuss(int seite, {bool letzte = false}) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Text(letzte && a.ohneKi ? 'Ohne Zusammenfassung durch die KI gesetzt.' : '',
                style: kursiv.copyWith(fontSize: 7, color: _blass)),
          ),
          pw.Text('— $seite —', style: pw.TextStyle(font: s.kapitaelchen, fontSize: 8, color: _blass)),
          pw.Expanded(child: pw.SizedBox()),
        ]),
      );

  // ----------------------------------------------------------------- Inhalt als Blöcke
  final bloecke = <_Block>[];
  void absaetze(Object? roh) {
    for (final z in (roh ?? '').toString().split('\n').where((z) => z.trim().isNotEmpty)) {
      bloecke.add(_Absatz(z.trim(), text));
    }
  }

  void quelle(Map art) {
    final namen = ((art['quellen'] as List?) ?? []).join(', ');
    if (namen.isNotEmpty) {
      bloecke.add(_Absatz('(Nach $namen.)', kursiv.copyWith(fontSize: 8, color: _blass),
          einzug: false, ausrichtung: pw.TextAlign.right, abstand: 2));
    }
  }

  void rubrik(String name) => bloecke.add(_Fest(
        () => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, bottom: 5),
          child: pw.Column(children: [
            _doppellinie(),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
              child: pw.Text(name, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.kapitaelchen, fontSize: 12.5)),
            ),
            _doppellinie(),
          ]),
        ),
        mitNaechstem: true,
      ));

  void titel(Object? t) => bloecke.add(_Fest(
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

  void zier() => bloecke.add(_Fest(() => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 3), child: _zierlinie())));

  // Witterung als Kasten oben in der ersten Spalte
  final w = a.wetter;
  final tage = ((w?['tage'] as List?) ?? []).cast<Map>();
  if (tage.isNotEmpty) {
    bloecke.add(_Fest(() => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 7),
          padding: const pw.EdgeInsets.fromLTRB(5, 3, 5, 4),
          decoration: pw.BoxDecoration(border: pw.Border.all(width: .9, color: _tinte)),
          child: pw.Column(children: [
            pw.Text('Witterung zu ${w?['ort'] ?? ''}', style: pw.TextStyle(font: s.kapitaelchen, fontSize: 10)),
            pw.SizedBox(height: 2),
            for (final t in tage)
              pw.Text('${t['name']}: ${t['text']}, ${t['max']}°/${t['min']}°, Regen ${t['regen']} %',
                  textAlign: pw.TextAlign.center, style: text.copyWith(fontSize: 8.2)),
            pw.Text('Sonne ${tage.first['aufgang']} bis ${tage.first['untergang']}',
                style: kursiv.copyWith(fontSize: 8, color: _blass)),
          ]),
        )));
  }

  if (a.hinweis != null) {
    bloecke.add(_Absatz('Anmerkung der Redaktion: ${a.hinweis}', kursiv, einzug: false));
  }
  absaetze(auf['text']);
  quelle(auf);
  for (final r in ((i['rubriken'] as List?) ?? []).cast<Map>()) {
    rubrik((r['name'] ?? '').toString());
    final artikel = ((r['artikel'] as List?) ?? []).cast<Map>();
    for (var n = 0; n < artikel.length; n++) {
      if (n > 0) zier();
      titel(artikel[n]['titel']);
      absaetze(artikel[n]['text']);
      quelle(artikel[n]);
    }
  }
  final kurz = ((i['kurz_notiert'] as List?) ?? []).cast<Object?>();
  if (kurz.isNotEmpty) {
    rubrik('Vermischtes');
    for (final k in kurz) {
      bloecke.add(_Absatz('— $k', text));
    }
  }
  final gut = i['gute_nachricht'] as Map?;
  if (gut != null && (gut['titel'] ?? '').toString().isNotEmpty) {
    rubrik('Erfreuliches');
    titel(gut['titel']);
    absaetze(gut['text']);
    quelle(gut);
  }

  // Füllmaterial: weitere Schlagzeilen, bis die Mindestseitenzahl voll ist
  final benutzt = <Object?>{};
  void merke(Object? ids) => benutzt.addAll((ids as List?) ?? const []);
  merke(auf['ids']);
  for (final r in ((i['rubriken'] as List?) ?? []).cast<Map>()) {
    for (final art in ((r['artikel'] as List?) ?? []).cast<Map>()) {
      merke(art['ids']);
    }
  }
  merke((gut ?? const {})['ids']);
  final fueller = <_Block>[];
  final uebrig = a.meldungen.where((m) => !benutzt.contains(m['id'])).toList();
  if (uebrig.isNotEmpty) {
    fueller.add(_Fest(
      () => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 5),
        child: pw.Column(children: [
          _doppellinie(),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
            child: pw.Text('In aller Kürze', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.kapitaelchen, fontSize: 12.5)),
          ),
          _doppellinie(),
        ]),
      ),
      mitNaechstem: true,
    ));
    for (final m in uebrig) {
      final t = '— ${m['titel']} ';
      final q = '(${m['quelle']})';
      fueller.add(_Fest(() => pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.5),
            child: pw.RichText(
              textAlign: pw.TextAlign.left,
              text: pw.TextSpan(style: text.copyWith(fontSize: 8.5), children: [
                pw.TextSpan(text: t),
                pw.TextSpan(text: q, style: kursiv.copyWith(fontSize: 7.5, color: _blass)),
              ]),
            ),
          )));
    }
  }

  // ----------------------------------------------------------------- Spaltenfluss
  final fussHoehe = hoehe(fuss(1), breite);
  final ersteHoehe = hoeheGesamt - hoehe(kopf(), breite) - fussHoehe;
  final weitereHoehe = hoeheGesamt - hoehe(laufkopf(), breite) - fussHoehe;
  final zeile = text.fontSize! * 1.25 + text.lineSpacing!;

  final seiten = <List<List<pw.Widget Function()>>>[];
  void neueSeite() => seiten.add(List.generate(_spalten, (_) => <pw.Widget Function()>[]));
  neueSeite();
  var spalte = 0;
  var rest = ersteHoehe;

  void naechsteSpalte() {
    spalte++;
    if (spalte == _spalten) {
      neueSeite();
      spalte = 0;
    }
    rest = weitereHoehe;
    if (seiten.length == 1) rest = ersteHoehe;
  }

  bool spalteLeer() => seiten.last[spalte].isEmpty;
  void setze(pw.Widget Function() bau, double h) {
    seiten.last[spalte].add(bau);
    rest -= h;
  }

  final ziel = math.max(mindestSeiten, a.seiten);
  final hauptBloecke = bloecke.length;
  bloecke.addAll(fueller);
  var seitenVorFueller = 0;
  for (var k = 0; k < bloecke.length; k++) {
    if (k == hauptBloecke) {
      seitenVorFueller = seiten.length;
      if (seiten.length > ziel) break; // Zeitung ist schon lang genug
    }
    if (k >= hauptBloecke && seiten.length > ziel) break;
    final b = bloecke[k];
    switch (b) {
      case _Fest():
        final h = hoehe(b.bau(), spaltenBreite);
        var noetig = h;
        if (b.mitNaechstem && k + 1 < bloecke.length) {
          final n = bloecke[k + 1];
          noetig += n is _Absatz ? math.min(hoehe(n.bau(), spaltenBreite), 3 * zeile) : hoehe((n as _Fest).bau(), spaltenBreite);
        }
        if (noetig > rest && !spalteLeer()) naechsteSpalte();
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

  if (bloecke.length == hauptBloecke) seitenVorFueller = seiten.length;
  // Füllmaterial, das auf eine Seite über dem Ziel gerutscht ist, wieder weg
  while (seiten.length > math.max(ziel, seitenVorFueller)) {
    seiten.removeLast();
  }
  while (seiten.length > 1 && seiten.last.every((sp) => sp.isEmpty)) {
    seiten.removeLast();
  }
  // Mindestumfang: notfalls leere Seiten mit Raum für Notizen
  while (seiten.length < ziel) {
    seiten.add(List.generate(_spalten, (_) => <pw.Widget Function()>[]));
  }
  pw.Widget notizen() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Text('Notizen', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: s.kapitaelchen, fontSize: 11)),
        for (var z = 0; z < (ersteHoehe / 22).floor() - 2; z++)
          pw.Container(height: 22, decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(width: .3, color: _blass)))),
      ]);
  for (final sp in seiten) {
    for (final spalte in sp) {
      if (spalte.isEmpty) spalte.add(notizen);
    }
  }

  // ----------------------------------------------------------------- Seiten bauen
  final doc = pw.Document(title: '${e.titel} ${a.datum}', author: e.titel);
  for (var p = 0; p < seiten.length; p++) {
    final spaltenInhalt = seiten[p];
    doc.addPage(pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(_rand),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        p == 0 ? kopf() : laufkopf(),
        pw.Expanded(
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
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
                  children: [for (final bau in spaltenInhalt[c]) bau()],
                ),
              ),
            ],
          ]),
        ),
        fuss(p + 1),
      ]),
    ));
  }
  // Letzte Seite: Rätsel & Kurzweil
  doc.addPage(raetselPage(a, e, s, kopf: laufkopf(), fuss: fuss(seiten.length + 1, letzte: true)));
  return doc.save();
}
