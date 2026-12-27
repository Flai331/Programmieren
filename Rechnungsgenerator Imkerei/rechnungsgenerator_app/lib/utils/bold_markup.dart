import 'package:flutter/painting.dart';

/// Aus `**so**` fette Textstücke machen; alles andere bleibt, wie es ist.
///
/// Ein Sternpaar ohne Gegenstück bleibt als Text stehen. Verschluckte man
/// es, stünde da etwas anderes als im Ausdruck.
List<TextSpan> fetteTeile(String text, TextStyle grund) {
  final teile = text.split('**');
  // Gerade viele Teile heißt ungerade viele Sternpaare: Das letzte hat
  // keinen Partner und wird wieder an seinen Text gehängt.
  if (teile.length.isEven) {
    final rest = teile.removeLast();
    teile.last = '${teile.last}**$rest';
  }
  final fett = grund.copyWith(fontWeight: FontWeight.bold);
  return [
    for (var i = 0; i < teile.length; i++)
      if (teile[i].isNotEmpty)
        TextSpan(text: teile[i], style: i.isOdd ? fett : grund),
  ];
}
