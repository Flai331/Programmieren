import 'package:flutter/material.dart';

import '../boerse.dart';
import '../modelle.dart';

/// „Die kleine Börsenschule“ in der App (beide Stile).
class BoerseAnsicht extends StatelessWidget {
  const BoerseAnsicht({super.key, required this.ausgabe, this.alt = true});
  final Ausgabe ausgabe;
  final bool alt;

  @override
  Widget build(BuildContext context) {
    final b = boersenstunde(ausgabe.inhalt, ausgabe.nummer);
    final farbe = alt ? const Color(0xFF231F1A) : Theme.of(context).colorScheme.onSurface;
    final text = alt
        ? TextStyle(fontFamily: 'OldStandard', fontSize: 16.5, height: 1.42, color: farbe)
        : const TextStyle(fontSize: 16, height: 1.45);
    final fett = text.copyWith(fontWeight: FontWeight.w700);
    List<Widget> absaetze(String t) => [
          for (final z in t.split('\n').where((z) => z.trim().isNotEmpty))
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(z.trim(), style: text, textAlign: TextAlign.justify)),
        ];

    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(height: 1, color: farbe),
        const SizedBox(height: 8),
        Text('Die kleine Börsenschule',
            textAlign: TextAlign.center,
            style: alt
                ? TextStyle(fontFamily: 'Fraktur', fontSize: 30, color: farbe)
                : const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        Text('Lektion ${b.nr} von ${lehrplan.length}: ${b.titel}',
            textAlign: TextAlign.center,
            style: alt ? TextStyle(fontFamily: 'FellSC', fontSize: 17, color: farbe) : const TextStyle(fontSize: 16)),
        const SizedBox(height: 10),
        ...absaetze(b.text),
        if (b.beispiel.isNotEmpty) ...[
          Text('Ein Beispiel', style: fett),
          const SizedBox(height: 4),
          ...absaetze(b.beispiel),
        ],
        if (b.merke.isNotEmpty)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(border: Border.all(color: farbe, width: 1.2)),
            child: Text('Merke: ${b.merke}', style: text.copyWith(fontStyle: FontStyle.italic), textAlign: TextAlign.center),
          ),
        if (b.begriffe.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Kleines Börsenlexikon', style: fett),
          for (final (begriff, erklaerung) in b.begriffe)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text.rich(TextSpan(style: text, children: [
                TextSpan(text: '$begriff. ', style: fett),
                TextSpan(text: erklaerung),
              ])),
            ),
        ],
        if (b.ausblick.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Demnächst: ${b.ausblick.take(3).map((l) => l.titel).join(' · ')} …',
              style: text.copyWith(fontStyle: FontStyle.italic, fontSize: text.fontSize! - 2)),
        ],
        const SizedBox(height: 8),
        Text(boerseHinweis,
            textAlign: TextAlign.center, style: text.copyWith(fontSize: 12, fontStyle: FontStyle.italic, color: farbe.withValues(alpha: .7))),
      ]),
    );
  }
}
