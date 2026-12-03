/// Ein Ort und der Platz darauf, als ein Name.
///
/// Ein Volk steht am „Hausstand" auf „Reihe 2", ein Eimer im „Keller" in
/// „Regal 1". Zwei Angaben, eine Zeile – und die steht an drei Stellen auf
/// dem Bildschirm, am Volk, am Eimer und auf dem Etikett. Darum wird sie
/// einmal gebildet: Wer den Trenner ändert, ändert ihn überall.
class PlaceName {
  const PlaceName._();

  /// Der Trenner zwischen Ort und Platz.
  static const String trenner = ' · ';

  /// „Keller · Regal 1". Fehlt eine Angabe, bleibt die andere allein
  /// stehen; fehlen beide, kommt ein leerer Text – nicht der Trenner und
  /// nicht ein Strich, denn was dann hinzuschreiben ist, weiß nur das
  /// Feld, an dem es fehlt.
  static String join(String? ort, String? platz) => [ort, platz]
      .map((teil) => (teil ?? '').trim())
      .where((teil) => teil.isNotEmpty)
      .join(trenner);
}
