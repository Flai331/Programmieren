import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../modelle.dart';
import '../pdf_raetsel.dart';

/// Die Rätselseite in der App: dieselbe Seite wie im Ausdruck, als Bild.
/// Antippen öffnet sie groß zum Zoomen.
class RaetselVorschau extends StatefulWidget {
  const RaetselVorschau({super.key, required this.ausgabe, required this.einstellungen});
  final Ausgabe ausgabe;
  final Einstellungen einstellungen;

  @override
  State<RaetselVorschau> createState() => _RaetselVorschauState();
}

final _zwischenspeicher = <String, Future<Uint8List>>{};

class _RaetselVorschauState extends State<RaetselVorschau> {
  late Future<Uint8List> _bild = _laden();

  Future<Uint8List> _laden() => _zwischenspeicher.putIfAbsent('${widget.ausgabe.dateiname}|${widget.einstellungen.titel}', () async {
        final pdf = await raetselPdf(widget.ausgabe, widget.einstellungen);
        final seite = await Printing.raster(pdf, dpi: 160).first;
        return seite.toPng();
      });

  @override
  void didUpdateWidget(RaetselVorschau alt) {
    super.didUpdateWidget(alt);
    if (alt.ausgabe.dateiname != widget.ausgabe.dateiname) _bild = _laden();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Rätsel & Kurzweil',
            textAlign: TextAlign.center, style: TextStyle(fontFamily: 'FellSC', fontSize: 21, letterSpacing: 1.2)),
        const Text('Schachaufgabe · Comic · Kriminalrätsel – zum Vergrößern antippen',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        FutureBuilder<Uint8List>(
          future: _bild,
          builder: (context, snap) {
            if (snap.hasError) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Die Rätselseite lässt sich hier nicht anzeigen – sie ist aber im PDF und im Ausdruck.',
                    textAlign: TextAlign.center),
              );
            }
            if (!snap.hasData) {
              // bewusst ohne Lade-Animation (die Seite ist nach 1–2 Sekunden da)
              return const SizedBox(height: 120, child: Center(child: Text('Rätselseite wird gesetzt …')));
            }
            return GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: const Text('Rätsel & Kurzweil')),
                  backgroundColor: Colors.white,
                  body: InteractiveViewer(maxScale: 5, child: Center(child: Image.memory(snap.data!))),
                ),
              )),
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: Colors.black26)),
                child: Image.memory(snap.data!, fit: BoxFit.fitWidth),
              ),
            );
          },
        ),
      ]),
    );
  }
}
