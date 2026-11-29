import 'package:flutter/material.dart';

import '../modelle.dart';
import 'boerse_ansicht.dart';
import 'raetsel_ansicht.dart';

/// Zeitungsblatt im Stil um 1890: Fraktur-Kopf, Kapitälchen, feine Linien,
/// Blocksatz in einer klassischen Antiqua auf vergilbtem Papier.
const papier = Color(0xFFF3EAD3);
const tinte = Color(0xFF231F1A);
const blass = Color(0xFF5C5246);

const _text = TextStyle(fontFamily: 'OldStandard', fontSize: 16.5, height: 1.42, color: tinte);
const _kapitaelchen = TextStyle(fontFamily: 'FellSC', color: tinte);

/// Römische Zahl für die Ausgabennummer ("No. XXXVII").
String roemisch(int n) {
  if (n <= 0) return '$n';
  const werte = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
  const zeichen = ['M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
  final b = StringBuffer();
  var r = n;
  for (var i = 0; i < werte.length; i++) {
    while (r >= werte[i]) {
      b.write(zeichen[i]);
      r -= werte[i];
    }
  }
  return b.toString();
}

/// Zierlinie: Strich – Raute – Strich
class Zierlinie extends StatelessWidget {
  const Zierlinie({super.key, this.breite = 90});
  final double breite;

  @override
  Widget build(BuildContext context) => Center(
        child: SizedBox(width: breite, height: 12, child: CustomPaint(painter: _ZierMaler())),
      );
}

class _ZierMaler extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = tinte
      ..strokeWidth = .8;
    final m = s.height / 2;
    c.drawLine(Offset(0, m), Offset(s.width / 2 - 8, m), p);
    c.drawLine(Offset(s.width / 2 + 8, m), Offset(s.width, m), p);
    final raute = Path()
      ..moveTo(s.width / 2, m - 4)
      ..lineTo(s.width / 2 + 4, m)
      ..lineTo(s.width / 2, m + 4)
      ..lineTo(s.width / 2 - 4, m)
      ..close();
    c.drawPath(raute, p..style = PaintingStyle.fill);
    c.drawCircle(Offset(s.width / 2 - 11, m), 1.3, p);
    c.drawCircle(Offset(s.width / 2 + 11, m), 1.3, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Doppellinie extends StatelessWidget {
  const _Doppellinie({this.dick = false});
  final bool dick;

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(height: dick ? 2.2 : .8, color: tinte),
        const SizedBox(height: 2),
        Container(height: .6, color: tinte),
      ]);
}

class AlteZeitungAnsicht extends StatelessWidget {
  const AlteZeitungAnsicht({
    super.key,
    required this.ausgabe,
    required this.einstellungen,
    required this.onQuellen,
    this.fussnote,
  });

  final Ausgabe ausgabe;
  final Einstellungen einstellungen;
  final void Function(Map art) onQuellen;
  final String? fussnote;

  @override
  Widget build(BuildContext context) {
    final i = ausgabe.inhalt;
    final auf = (i['aufmacher'] as Map?) ?? {};
    final rubriken = ((i['rubriken'] as List?) ?? []).cast<Map>();
    final kurz = ((i['kurz_notiert'] as List?) ?? []).cast<Object?>();
    final gut = i['gute_nachricht'] as Map?;
    final d = ausgabe.erstellt;

    List<Widget> absaetze(Object? text) {
      final teile = (text ?? '').toString().split('\n').where((z) => z.trim().isNotEmpty).toList();
      return [
        for (final z in teile)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(' ${z.trim()}', style: _text, textAlign: TextAlign.justify),
          ),
      ];
    }

    Widget quelle(Map art) {
      final namen = ((art['quellen'] as List?) ?? []).join(', ');
      if (namen.isEmpty) return const SizedBox();
      return Align(
        alignment: Alignment.centerRight,
        child: InkWell(
          onTap: () => onQuellen(art),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text('(Nach $namen.)',
                style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 13, color: blass)),
          ),
        ),
      );
    }

    Widget rubrikKopf(String name) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Column(children: [
            const _Doppellinie(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(name, textAlign: TextAlign.center, style: _kapitaelchen.copyWith(fontSize: 21, letterSpacing: 1.2)),
            ),
            const _Doppellinie(),
          ]),
        );

    Widget artikelTitel(Object? t) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text((t ?? '').toString().toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontFamily: 'OldStandard', fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: .9, height: 1.25, color: tinte)),
        );

    final w = ausgabe.wetter;
    final tage = ((w?['tage'] as List?) ?? []).cast<Map>();

    return Container(
      color: papier,
      child: DefaultTextStyle(
        style: _text,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 36),
          children: [
            // ---------------------------------------------------- Kopf
            Row(children: [
              Expanded(child: Text('No. ${roemisch(ausgabe.nummer)}', style: _kapitaelchen.copyWith(fontSize: 13))),
              Text('Preis: eine Tasse Kaffee', style: _kapitaelchen.copyWith(fontSize: 13)),
            ]),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(einstellungen.titel,
                  style: const TextStyle(fontFamily: 'Fraktur', fontSize: 50, height: 1.15, color: tinte)),
            ),
            if (einstellungen.leser.isNotEmpty)
              Text('Eigens gedruckt für ${einstellungen.leser}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 13, color: tinte)),
            const SizedBox(height: 6),
            const _Doppellinie(dick: true),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '${langesDatum(d)}  ·  ${ausgabe.info}',
                textAlign: TextAlign.center,
                style: _kapitaelchen.copyWith(fontSize: 13.5),
              ),
            ),
            const _Doppellinie(),
            if (ausgabe.hinweis != null)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(border: Border.all(color: tinte, width: .8)),
                child: Text('Anmerkung der Redaktion: ${ausgabe.hinweis}',
                    style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 14, color: tinte)),
              ),
            if ((i['gruss'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(i['gruss'].toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 15.5, color: tinte)),
              ),
            // ---------------------------------------------------- Witterung
            if (tage.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                decoration: BoxDecoration(border: Border.all(color: tinte, width: 1.2)),
                child: Column(children: [
                  Text('Witterung zu ${w?['ort'] ?? ''}', style: _kapitaelchen.copyWith(fontSize: 16)),
                  const SizedBox(height: 4),
                  for (final t in tage)
                    Text('${t['name']}: ${t['text']}, ${t['max']}° bis ${t['min']}°, Regen ${t['regen']} vom Hundert.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: 'OldStandard', fontSize: 14, color: tinte)),
                  Text('Sonnenaufgang ${tage.first['aufgang']}, Untergang ${tage.first['untergang']}.',
                      style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 13, color: blass)),
                ]),
              ),
            // ---------------------------------------------------- Aufmacher
            const SizedBox(height: 16),
            Text((auf['titel'] ?? '').toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'OldStandard', fontWeight: FontWeight.w700, fontSize: 25, height: 1.15, color: tinte)),
            if ((auf['unterzeile'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(auf['unterzeile'].toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 16, color: tinte)),
              ),
            const SizedBox(height: 6),
            const Zierlinie(),
            const SizedBox(height: 6),
            ...absaetze(auf['text']),
            quelle(auf),
            // ---------------------------------------------------- Rubriken
            for (final r in rubriken) ...[
              rubrikKopf((r['name'] ?? '').toString()),
              for (final (n, art) in ((r['artikel'] as List?) ?? []).cast<Map>().indexed) ...[
                if (n > 0) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Zierlinie(breite: 60)),
                artikelTitel(art['titel']),
                ...absaetze(art['text']),
                quelle(art),
              ],
            ],
            if (kurz.isNotEmpty) ...[
              rubrikKopf('Vermischtes'),
              for (final k in kurz)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(' — ${k.toString()}', style: _text, textAlign: TextAlign.justify),
                ),
            ],
            if (gut != null && (gut['titel'] ?? '').toString().isNotEmpty) ...[
              rubrikKopf('Erfreuliches'),
              artikelTitel(gut['titel']),
              ...absaetze(gut['text']),
              quelle(gut),
            ],
            BoerseAnsicht(ausgabe: ausgabe),
            RaetselVorschau(ausgabe: ausgabe, einstellungen: einstellungen),
            const SizedBox(height: 18),
            const _Doppellinie(),
            if (fussnote != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(fussnote!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'OldStandard', fontStyle: FontStyle.italic, fontSize: 13, color: blass)),
              ),
          ],
        ),
      ),
    );
  }
}
