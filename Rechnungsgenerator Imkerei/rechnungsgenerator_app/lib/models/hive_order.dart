import 'hive_model.dart';

/// Die Reihenfolge, in der Völker am Stand stehen.
///
/// **Eine Regel an einer Stelle:** Die Völkerliste, die Blöcke je Stand und
/// das Durchblättern am Stand zeigen dieselbe Reihenfolge. Zwei eigene
/// Sortierungen wären zwei Wahrheiten darüber, welches Volk das nächste ist
/// — und am Stand läuft man dann in der falschen Richtung.
class HiveOrder {
  HiveOrder._();

  /// Nach Standort, dann Art, dann Aufstellungsort, dann Nummer.
  ///
  /// Völker ohne Standort stehen am Ende: Sie gehören zu keinem Stand, und
  /// unter „A" einsortiert würden sie dort einen vortäuschen. Ohne Nummer
  /// kommt das Volk hinter die nummerierten seines Platzes — eine fehlende
  /// Zahl ist keine Null.
  ///
  /// Die Art steht vor dem Platz, seit Build 95: Am Stand sucht man die
  /// Wirtschaftsvölker beieinander und die MiniPlus beieinander, nicht
  /// Reihe für Reihe durcheinander. In welcher Folge die Arten stehen,
  /// entscheidet das Verzeichnis — siehe `HiveKinds`.
  static List<HiveModel> byApiary(Iterable<HiveModel> hives) {
    final liste = hives.toList();
    liste.sort(compare);
    return liste;
  }

  static int compare(HiveModel a, HiveModel b) {
    final nachOrt = _text(a.location).compareTo(_text(b.location));
    if (nachOrt != 0) return nachOrt;
    final nachArt = _art(a.kind).compareTo(_art(b.kind));
    if (nachArt != 0) return nachArt;
    final nachPlatz = _text(a.position).compareTo(_text(b.position));
    if (nachPlatz != 0) return nachPlatz;
    final nachNummer = _zahl(a.number).compareTo(_zahl(b.number));
    if (nachNummer != 0) return nachNummer;
    // Letzter Halt, damit die Reihenfolge bei gleichen Angaben nicht
    // springt: Zwei Völker ohne Nummer am selben Platz sollen heute wie
    // morgen gleich stehen.
    return a.id.compareTo(b.id);
  }

  /// Leer sortiert ans Ende, sonst ohne Rücksicht auf Groß- und
  /// Kleinschreibung.
  static String _text(String? wert) {
    final text = (wert ?? '').trim();
    return text.isEmpty ? '\uFFFF' : text.toLowerCase();
  }

  /// Keine Nummer heißt „hinter allen", nicht „vor der 1".
  static int _zahl(int? wert) => wert ?? 1 << 30;

  /// Der Platz der Art im Verzeichnis. Eine Art, die dort nicht steht
  /// — selbst getippt oder ausgeblendet —, kommt dahinter, und Völker ohne
  /// Art ganz ans Ende: Keine Art ist keine Art und keine erste.
  static int _art(String? wert) {
    final art = HiveKinds.normalize(wert);
    if (art == null) return 1 << 30;
    final platz = HiveKinds.all.indexOf(art);
    return platz < 0 ? (1 << 29) : platz;
  }

  /// Die Völker eines Stands, nach ihrer Reihenfolge – Stände alphabetisch,
  /// die ohne Standort zuletzt unter [withoutApiary].
  ///
  /// Die Schlüssel sind die Standnamen, wie sie am Volk stehen; Völker ohne
  /// Standort liegen unter [withoutApiary], damit die Überschrift „ohne
  /// Stand" lauten kann, ohne dass der Name erfunden wird.
  static const String withoutApiary = '';

  /// Der Block der Völker, an denen keine Art steht — wie [withoutApiary]
  /// für den Stand.
  static const String withoutKind = '';

  /// Die Völker eines Stands nach Art — die Blöcke, die in der Völkerliste
  /// unter einer Standüberschrift stehen.
  ///
  /// Die Schlüssel sind die Arten, wie sie am Volk stehen; Völker ohne Art
  /// liegen unter [withoutKind]. Die Reihenfolge kommt aus [byApiary] und
  /// wird hier nicht noch einmal gerechnet.
  static Map<String, List<HiveModel>> groupByKind(Iterable<HiveModel> hives) {
    final gruppen = <String, List<HiveModel>>{};
    for (final volk in byApiary(hives)) {
      (gruppen[HiveKinds.normalize(volk.kind) ?? withoutKind] ??= [])
          .add(volk);
    }
    return gruppen;
  }

  static Map<String, List<HiveModel>> groupByApiary(
      Iterable<HiveModel> hives) {
    // Die Reihenfolge der Blöcke kommt aus [byApiary] selbst: Dort stehen
    // die Stände schon alphabetisch und „ohne Stand" zuletzt, und eine Map
    // behält die Reihenfolge, in der eingetragen wurde. Noch einmal
    // sortieren hieße, dieselbe Regel zweimal hinzuschreiben.
    final gruppen = <String, List<HiveModel>>{};
    for (final volk in byApiary(hives)) {
      final ort = (volk.location ?? '').trim();
      (gruppen[ort] ??= []).add(volk);
    }
    return gruppen;
  }
}
