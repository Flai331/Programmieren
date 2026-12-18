import 'hive_model.dart';
import 'move_place.dart';
import 'place_short.dart';

/// Ein Volk zieht um: wohin, auf welche Nummer, und was davon im Verlauf
/// stehen bleibt.
///
/// Die Rechnung steht hier und nicht im Bildschirm, damit sie prüfbar ist:
/// Welche Nummer ein Volk am Zielplatz bekommt, hängt an den Nummern, die
/// dort schon vergeben sind — und das ist dieselbe Frage, egal ob ein Volk
/// umzieht oder zehn.
///
/// **Gespeichert wird nur die Spur.** Wo das Volk jetzt steht, steht am Volk;
/// wo es vorher stand, lässt sich danach nirgends mehr ablesen. Darum ist der
/// Umzug eine Maßnahme und keine abgeleitete Angabe.
class HiveMove {
  HiveMove._();

  /// Fortlaufende Nummern für [count] Völker, beginnend bei [first].
  ///
  /// [first] ist die nächste freie Nummer am Ziel. Die rechnet dieser Teil
  /// **nicht** selbst: Sie kommt aus `DatabaseService.getNextHiveNumber`,
  /// derselben Stelle, die auch beim Anlegen eines Volkes zählt. Zwei
  /// Rechnungen dafür wären zwei Vorschläge für denselben Platz.
  ///
  /// Keine Lücken auffüllen: Wer die 3 frei stehen lässt, hat sie meist
  /// freigelassen, weil dort nichts hin soll. Hinter die höchste zu setzen
  /// ist die Vergabe, die niemanden überrascht — und jede Zahl lässt sich im
  /// Blatt selbst überschreiben.
  static List<int> numbersFrom(int first, int count) =>
      [for (var i = 0; i < count; i++) first + i];

  /// Der Satz in der **Vorschau**: woher, wohin, welche Nummer.
  ///
  /// Steht im Blatt „Umsetzen" unter jedem Volk und sagt, was passieren wird.
  /// Gespeichert wird er **nicht**: Woher das Volk kam, steht nach dem
  /// Umsetzen in den eigenen Spalten der Maßnahme (`from_location` und
  /// Geschwister), und das Wanderbuch liest von dort — ein Satz, aus dem man
  /// einen Stand erst wieder herauslesen müsste, wäre keine Angabe, sondern
  /// ein Text.
  ///
  /// Beispiele:
  /// * „Von „1 WS Heidkamp" nach Zuhause · Reihe 1 · Nr. 4"
  /// * „Von „1 WS Heidkamp" nach Zuhause · Reihe 1" (Nummer unverändert)
  /// * „Von „3 Zuhause" weggenommen – steht jetzt ohne Stand"
  static String traceNote(
    HiveModel vorher, {
    String? location,
    String? position,
    int? number,
  }) {
    // Die Nummer nur, wenn sie sich ändert: „nach Zuhause · Reihe 1 · Nr. 3"
    // an einem Volk, das schon die 3 hat, liest sich wie eine Änderung, die
    // keine ist.
    final ziel = MovePlace(
      location: (location ?? '').trim(),
      position: (position ?? '').trim(),
      number: number != null && number != vorher.number ? number : null,
    );

    final alt = vorher.effectiveName;
    if (ziel.isEmpty) {
      return 'Von „$alt" weggenommen – steht jetzt ohne Stand';
    }
    return 'Von „$alt" nach ${ziel.label}';
  }

  /// Wie das Volk nach dem Umzug heißt – mit dem Kürzel des Zielplatzes.
  ///
  /// Ein eigener Name bleibt stehen: Er wurde von Hand vergeben und hat mit
  /// dem Platz nichts zu tun.
  static String nameAfter(
    HiveModel vorher, {
    String? location,
    String? position,
    int? number,
    String? kurz,
  }) {
    if ((vorher.name ?? '').trim().isNotEmpty) return vorher.name!.trim();
    final gebildet = PlaceShorts.hiveName(
      number ?? vorher.number,
      position,
      location,
      kurz: kurz,
    );
    if (gebildet.isNotEmpty) return gebildet;
    final n = number ?? vorher.number;
    return n != null ? 'Volk #$n' : 'Volk';
  }

  /// Ändert sich an diesem Volk durch den Umzug überhaupt etwas?
  ///
  /// Ein Umzug, der nichts verschiebt, bekommt keine Maßnahme: Eine Zeile
  /// „Von „1 WS Zuhause" nach Zuhause · Reihe 1" im Verlauf wäre eine
  /// Meldung über nichts.
  static bool changesAnything(
    HiveModel vorher, {
    String? location,
    String? position,
    int? number,
  }) {
    final ort = (location ?? '').trim();
    final platz = (position ?? '').trim();
    return ort != (vorher.location ?? '').trim() ||
        platz != (vorher.position ?? '').trim() ||
        (number != null && number != vorher.number);
  }
}
