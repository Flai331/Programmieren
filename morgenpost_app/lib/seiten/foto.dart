import 'dart:io';

import 'package:flutter/material.dart';

/// Foto zum Artikel in der App-Ansicht (Pfad steht in `art['bild']`).
class ArtikelFoto extends StatelessWidget {
  const ArtikelFoto(this.art, {super.key, this.rahmen = Colors.black});
  final Map art;
  final Color rahmen;

  static bool hat(Map art) {
    final p = art['bild'];
    return p is String && p.isNotEmpty && File(p).existsSync();
  }

  @override
  Widget build(BuildContext context) {
    if (!hat(art)) return const SizedBox.shrink();
    final quelle = (art['bild_quelle'] ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: rahmen, width: 2)),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Image.file(File(art['bild'] as String), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
        ),
        if (quelle.isNotEmpty)
          Text('Foto: $quelle',
              textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: rahmen.withValues(alpha: .7))),
      ]),
    );
  }
}
