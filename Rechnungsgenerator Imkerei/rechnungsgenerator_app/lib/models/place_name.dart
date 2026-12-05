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

  /// „Keller Regal · 1" – der Ort und die Platznummer darin.
  ///
  /// Dieselbe Darstellung wie [join], nur mit einer Zahl: Der Trenner muss
  /// stehen bleiben, sonst wäre „Keller Regal 2" nicht vom Ort zu
  /// unterscheiden, der so heißt.
  static String numbered(String? ort, int? nummer) =>
      join(ort, nummer?.toString());

  /// Ist das derselbe Platz?
  ///
  /// Groß und klein geschrieben ist derselbe: Wer „keller" tippt und wer
  /// „Keller" tippt, meint dasselbe Regal. Leer ist kein Platz und trifft
  /// darum auch keinen – sonst stünde jeder ortlose Eimer an jedem Ort.
  static bool sameAs(String? wert, String? name) {
    final a = (wert ?? '').trim().toLowerCase();
    final b = (name ?? '').trim().toLowerCase();
    return a.isNotEmpty && a == b;
  }
}
