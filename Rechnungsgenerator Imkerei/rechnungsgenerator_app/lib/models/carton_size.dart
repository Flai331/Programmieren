import 'jar_size.dart';

/// Wieviele Gläser einer Größe in einen Karton gehen.
///
/// Der Imker verkauft in Gläsern, bestellt und liefert aber in Kartons –
/// „sieben Kartons" ist die Zahl, mit der er planen kann, und „84 Gläser"
/// die, die er zählen muss. Darum stehen beide Zahlen nebeneinander.
///
/// Die Zahl hängt an der **Glasgröße**, nicht am Karton: ein Karton für
/// 1-kg-Gläser fasst weniger Stück als einer für 250-g-Gläser. Welche
/// Glasgrößen es gibt, steht nirgends fest ([JarSizes] lebt davon, was
/// benutzt wird), darum ist das hier eine Zuordnung und keine Liste neben
/// einer anderen Liste.
///
/// Eingestellt wird sie als **ein** Text (`AppTexts.cartonSizes`), zum
/// Beispiel `'250:20, 500:12, 1000:6'`, und von
/// `PersonalizationService` hierher geschoben – dasselbe Muster wie
/// [OrderInvoiceDeadline] und [BucketRemainder]. Nicht als drei Zahlen:
/// drei Einstellungen für drei Größen wären vier, sobald eine vierte Größe
/// dazukommt.
class CartonSizes {
  /// Was ohne Zutun gilt: 250 g → 20, 500 g → 12, 1 kg → 6.
  static const Map<int, int> standard = {250: 20, 500: 12, 1000: 6};

  /// Die kleinste sinnvolle Kartongröße. Ein Karton mit einem Glas ist
  /// kein Karton, aber auch kein Unsinn – manche Geschenkgläser kommen so.
  static const int min = 1;

  /// Die größte. Mehr als 200 Gläser hebt niemand.
  static const int max = 200;

  static Map<int, int> _je = Map.of(standard);

  /// Wieviele Gläser dieser Größe in einen Karton gehen – `null`, wenn für
  /// die Größe keine Zahl hinterlegt ist.
  ///
  /// **Geraten wird nicht.** Es wäre leicht, aus einem Kartongewicht eine
  /// Zahl zu rechnen (sechs Kilo je Karton macht 24 Gläser à 250 g), aber
  /// die Kartons kommen vom Lieferanten und nicht aus einer Formel. Ohne
  /// Zahl steht die Menge nur in Gläsern da, und das ist richtig: eine
  /// gerechnete Kartonzahl sähe aus wie eine gezählte.
  static int? per(int jarSizeG) => _je[jarSizeG];

  /// Die Einstellung übernehmen: `'250:20, 500:12, 1000:6'`.
  ///
  /// **Ein leeres Feld bedeutet die Vorgabe, ein ausgefülltes genau das,
  /// was darin lesbar ist** – auch wenn das nichts ist. Beides zu
  /// vermischen wäre bequem und falsch: Fiele ein kaputter Eintrag still
  /// auf [standard] zurück, stünde danach eine Kartonzahl da, die der
  /// Imker nie eingetragen hat, und sein Tippfehler bliebe unentdeckt. So
  /// sieht er stattdessen, dass die Zahl fehlt, und weiß, wo er suchen
  /// muss.
  ///
  /// Einzelne unsinnige Paare fallen **einzeln** heraus und nehmen die
  /// anderen nicht mit: Wer sich bei einer Größe vertippt, soll nicht alle
  /// verlieren.
  static void apply(String? text) {
    if (text == null || text.trim().isEmpty) {
      _je = Map.of(standard);
      return;
    }
    _je = parse(text);
  }

  /// Den Einstellungstext lesen. Rein, damit die Regel ohne Datenbank
  /// prüfbar ist.
  ///
  /// Trennzeichen sind Komma, Semikolon und Zeilenumbruch – wer die Zahlen
  /// untereinander schreibt, soll nicht am Komma scheitern. Eine Größe
  /// zweimal: die **letzte** gilt, wie bei einer Zuordnung üblich.
  static Map<int, int> parse(String? text) {
    final paare = <int, int>{};
    if (text == null) return paare;
    for (final stueck in text.split(RegExp(r'[,;\n]'))) {
      final teile = stueck.split(':');
      if (teile.length != 2) continue;
      final groesse = int.tryParse(teile[0].trim());
      final anzahl = int.tryParse(teile[1].trim());
      if (groesse == null || anzahl == null) continue;
      if (groesse < JarSizes.min || groesse > JarSizes.max) continue;
      if (anzahl < min || anzahl > max) continue;
      paare[groesse] = anzahl;
    }
    return paare;
  }

  /// Wie die Einstellung geschrieben wird – damit das Feld in den
  /// Einstellungen dasselbe Format zeigt, das es liest.
  static String get asText =>
      (_je.keys.toList()..sort()).map((g) => '$g:${_je[g]}').join(', ');

  /// Volle Kartons und Rest: „4 Kartons + 1" für 49 Gläser bei 12 je
  /// Karton. `null`, wenn für die Größe keine Kartonzahl hinterlegt ist
  /// oder gar keine Gläser da sind.
  ///
  /// **Nicht gerundet, in keine Richtung.** 49 Gläser sind keine 4 Kartons
  /// (dann fehlte eines) und keine 5 (dann wäre einer fast leer). Beide
  /// Zahlen zu runden hieße, beim Packen zu merken, dass die Auskunft
  /// nicht stimmte.
  static String? label(int jars, int jarSizeG) {
    final jeKarton = per(jarSizeG);
    if (jeKarton == null || jars <= 0) return null;
    final voll = jars ~/ jeKarton;
    final rest = jars % jeKarton;
    if (voll == 0) return null;
    final kartons = voll == 1 ? '1 Karton' : '$voll Kartons';
    return rest == 0 ? kartons : '$kartons + $rest';
  }

  static void useDefaults() => _je = Map.of(standard);
}
