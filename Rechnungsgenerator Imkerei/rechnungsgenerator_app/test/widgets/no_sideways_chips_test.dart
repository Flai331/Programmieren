import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Chips stehen nie in einer Leiste, die seitwärts geschoben wird.
///
/// Wer die Systemschrift am Handy vergrößert, hat bis Build 52 **weniger**
/// gesehen statt mehr: Die Filter- und Zustands-Chips lagen in einem
/// `SingleChildScrollView(scrollDirection: Axis.horizontal)`, und was nicht
/// mehr ins Bild passte, lag rechts dahinter. Ein Filter, den man nicht
/// findet, sieht aus wie einer, den es nicht gibt.
///
/// Die Regel steht hier und nicht sechsmal als Widget-Test an sechs
/// Bildschirmen: Sie gilt für alle, auch für die, die es noch nicht gibt.
/// Umgebrochen wird mit `Wrap` — dann stehen alle Chips im Bild, notfalls
/// in zwei Zeilen.
///
/// Fotostreifen sind davon ausgenommen und bleiben waagerecht: Bilder haben
/// eine feste Größe, wachsen nicht mit der Schrift und lassen sich nicht
/// sinnvoll umbrechen. Sie laufen über `ListView`, nicht über
/// `SingleChildScrollView` — daran unterscheidet dieser Test sie.
void main() {
  /// Jede Dart-Datei unter `lib/`.
  List<File> quellen() {
    final wurzel = Directory('lib');
    expect(wurzel.existsSync(), isTrue,
        reason: 'der Test läuft aus dem Wurzelverzeichnis der App');
    return wurzel
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList(growable: false);
  }

  test('keine Leiste in lib/ wird seitwärts geschoben', () {
    final treffer = <String>[];

    for (final datei in quellen()) {
      final zeilen = datei.readAsLinesSync();
      for (var i = 0; i < zeilen.length; i++) {
        if (!zeilen[i].contains('scrollDirection: Axis.horizontal')) continue;

        // Wer ist der Scroller? Er steht ein paar Zeilen darüber.
        final von = i - 6 < 0 ? 0 : i - 6;
        final kopf = zeilen.sublist(von, i + 1).join('\n');
        if (kopf.contains('SingleChildScrollView')) {
          treffer.add('${datei.path}:${i + 1}');
        }
      }
    }

    expect(treffer, isEmpty,
        reason: 'Diese Leisten schieben seitwärts statt umzubrechen. Bei '
            'großer Systemschrift liegt ihr Ende außerhalb des Bildes. '
            'Wird hier eine Leiste mit Chips gebraucht, nimm `Wrap` mit '
            '`spacing` und `runSpacing` — siehe `_filterChips` in '
            'honey_stock_screen.dart. Ein Fotostreifen darf waagerecht '
            'bleiben, aber über `ListView`, nicht so: $treffer');
  });

  test('eine Reihe von Chips aus einer Schleife steht in einem Wrap', () {
    // Eine `Row` steht fest auf einer Zeile: Was nicht hineinpasst, läuft
    // über den Rand, und bei großer Systemschrift passt schnell nichts
    // mehr hinein. Ein einzelner Chip neben einem Knopf ist in Ordnung —
    // gemeint ist die Leiste, die aus einer Schleife entsteht und deren
    // Länge niemand vorher kennt.
    final treffer = <String>[];

    for (final datei in quellen()) {
      final zeilen = datei.readAsLinesSync();
      for (var i = 0; i < zeilen.length; i++) {
        if (!RegExp(r'\bRow\(').hasMatch(zeilen[i])) continue;

        final bis = i + 20 > zeilen.length ? zeilen.length : i + 20;
        final rumpf = zeilen.sublist(i + 1, bis).join('\n');
        final schleife = RegExp(r'\n?\s*for \(').firstMatch(rumpf);
        if (schleife == null) continue;
        if (!RegExp(r'\b(Choice|Filter|Action)Chip\(').hasMatch(rumpf)) {
          continue;
        }
        // Steht zwischen der `Row` und der Schleife schon ein `Wrap`, dann
        // bricht die Leiste bereits um und die `Row` hält nur etwas
        // daneben — das ist in Ordnung und kein Treffer.
        if (rumpf.substring(0, schleife.start).contains('Wrap(')) continue;

        treffer.add('${datei.path}:${i + 1}');
      }
    }

    expect(treffer, isEmpty,
        reason: 'Hier entsteht eine Chip-Leiste aus einer Schleife in einer '
            '`Row`. Die steht fest auf einer Zeile und läuft bei großer '
            'Schrift über den Rand. Nimm `Wrap` mit `spacing` und '
            '`runSpacing`: $treffer');
  });

  test('die waagerechten Streifen, die bleiben dürfen, tragen keine Chips',
      () {
    for (final datei in quellen()) {
      final zeilen = datei.readAsLinesSync();
      for (var i = 0; i < zeilen.length; i++) {
        if (!zeilen[i].contains('scrollDirection: Axis.horizontal')) continue;

        // Was in den nächsten Zeilen steht, ist der Inhalt des Streifens.
        final bis = i + 30 > zeilen.length ? zeilen.length : i + 30;
        final rumpf = zeilen.sublist(i, bis).join('\n');
        for (final art in ['ChoiceChip(', 'FilterChip(', 'ActionChip(']) {
          expect(rumpf.contains(art), isFalse,
              reason: '${datei.path}:${i + 1} schiebt $art seitwärts aus dem '
                  'Bild — Chips gehören in ein `Wrap`');
        }
      }
    }
  });
}
