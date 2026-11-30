/// Namen aus Freitext-Feldern zu einer Vorschlagsliste machen.
///
/// Zwei Felder in der App sind Freitext mit Vorschlägen: der Lieferant am
/// Einkauf und der Imker am Eimer. Beide brauchen dasselbe: bei einer
/// Handvoll Namen keine zweite Tabelle, die gepflegt werden will, sondern
/// die Namen, die schon in den Daten stehen – der häufigste zuerst.
///
/// Darum hier und nicht zweimal: dieselbe Rechnung gibt an beiden Stellen
/// dieselbe Reihenfolge, und wer sie ändert, ändert sie überall.
class NameSuggestions {
  const NameSuggestions._();

  /// Die Namen aus [rohe], der häufigste zuerst.
  ///
  /// Groß- und Kleinschreibung entscheidet nicht über zwei Einträge –
  /// geschrieben wird, wie der Benutzer es zuerst getippt hat. Leere
  /// Einträge fallen weg: ein Beleg ohne Namen ist kein Name.
  static List<String> ranked(Iterable<String?> rohe) {
    final anzahl = <String, int>{};
    final schreibweise = <String, String>{};
    for (final eintrag in rohe) {
      final name = eintrag?.trim() ?? '';
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      anzahl[key] = (anzahl[key] ?? 0) + 1;
      schreibweise.putIfAbsent(key, () => name);
    }
    final keys = anzahl.keys.toList()
      ..sort((a, b) {
        final haeufigkeit = anzahl[b]!.compareTo(anzahl[a]!);
        // Bei gleicher Häufigkeit alphabetisch, damit die Liste nicht bei
        // jedem Aufruf anders aussieht.
        return haeufigkeit != 0 ? haeufigkeit : a.compareTo(b);
      });
    return [for (final key in keys) schreibweise[key]!];
  }

  /// Die Namen, die zu einer Eingabe passen – Teiltreffer, Groß- und
  /// Kleinschreibung gleich. Bei leerer Eingabe alle.
  static List<String> matching(List<String> namen, String eingabe) {
    final suche = eingabe.trim().toLowerCase();
    if (suche.isEmpty) return namen;
    return [
      for (final name in namen)
        if (name.toLowerCase().contains(suche)) name,
    ];
  }

  /// Wie [ranked], aber [zuerst] steht oben – falls gesetzt und nicht schon
  /// in der Liste.
  ///
  /// Für den eigenen Namen: beim selbst geschleuderten Honig ist der Imker
  /// die eigene Imkerei, und die soll man nicht tippen müssen.
  static List<String> rankedWith(Iterable<String?> rohe, String? zuerst) {
    final liste = ranked(rohe);
    final eigen = (zuerst ?? '').trim();
    if (eigen.isEmpty) return liste;
    final rest = [
      for (final name in liste)
        if (name.toLowerCase() != eigen.toLowerCase()) name,
    ];
    return [eigen, ...rest];
  }
}
