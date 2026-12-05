import '../utils/db_flag.dart';

/// Imkerei: Ein Ort — „Keller Regal", „Wärmeschrank", „Abfüllplatz".
///
/// Bis Build 62 war ein Lagerort ein Freitext an jedem Eimer und ein Ort
/// mit Rolle ein Aufkleber. Beides hat nicht gehalten: Derselbe Keller
/// stand als „Keller", „keller" und „Keller " in der Liste, und die Rolle
/// hing am Aufkleber — zwei Aufkleber am selben Schrank konnten zwei
/// verschiedene Dinge behaupten. Jetzt ist der Ort eine Zeile, und alles,
/// was über ihn gilt, steht an dieser Zeile.
///
/// Zwei Haken entscheiden, was ein Ort kann, und sie schließen sich nicht
/// aus:
///
/// * [stores] — **hier liegt was.** Der Ort steht in der Lagerort-Auswahl
///   am Eimer.
/// * [flow] — **hier wird gearbeitet.** Ein Aufkleber auf diesem Ort führt
///   in den Ablauf, der hier ansteht (siehe [PlaceFlows]).
///
/// Der Wärmeschrank hat beide: dort wird gearbeitet, und ein Eimer darin
/// liegt auch dort. Der Abfüllplatz hat nur den zweiten — ein Eimer steht
/// nie „im Abfüllplatz", er wird dort leer.
///
/// Die **Platznummer** steht nicht hier, sondern am Eimer
/// (`honey_buckets.place_number`): „Keller Regal" ist der Ort, die 1 ist
/// das Fach darin. Sie beginnt in jedem Ort wieder bei 1 und wird immer
/// selbst getippt — ein Vorschlag wäre geraten, und ein Eimer, der nach
/// dem Vorschlag im falschen Fach steht, ist schlimmer als keine Nummer.
class PlaceModel {
  final String id;

  /// Der Name, wie er überall erscheint — „Keller Regal".
  ///
  /// Er ist der Verweis: Am Eimer steht dieser Text in
  /// `honey_buckets.location`, am Schild in `scan_codes.target`. Umbenennen
  /// zieht über [NameFields.storagePlace] mit, Löschen ist gesperrt,
  /// solange noch etwas darauf steht.
  final String name;

  /// Hier liegt was: Der Ort steht in der Lagerort-Auswahl.
  final bool stores;

  /// Hier wird gearbeitet — ein Ablauf aus [PlaceFlows] oder null.
  final String? flow;

  final String? note;

  /// Die Reihenfolge in der Liste. Der Keller, in dem alles steht, soll
  /// oben stehen und nicht dort, wo das Alphabet ihn hinlegt.
  final int sortOrder;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const PlaceModel({
    required this.id,
    required this.name,
    this.stores = true,
    this.flow,
    this.note,
    this.sortOrder = 0,
    required this.createdAt,
    this.updatedAt,
  });

  /// Ob an diesem Ort gearbeitet wird. Ein Ort ohne beides gibt es nicht —
  /// das verhindert [PlaceService.savePlace].
  bool get works => flow != null;

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'stores': DbFlag.of(stores),
        'flow': flow,
        'note': note,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory PlaceModel.fromMap(Map<String, dynamic> m) => PlaceModel(
        id: m['id'] as String,
        name: m['name'] as String,
        // Eine Zeile aus der Wanderung hat den Haken gesetzt; `true` ist
        // trotzdem die richtige Vorgabe für eine Spalte, die fehlt: ein
        // Ort ohne jede Angabe ist ein Lagerort.
        stores: DbFlag.from(m['stores'], wennLeer: true),
        flow: PlaceFlows.normalize(m['flow'] as String?),
        note: m['note'] as String?,
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] == null
            ? null
            : DateTime.parse(m['updated_at'] as String),
      );

  PlaceModel copyWith({
    String? name,
    bool? stores,
    String? flow,
    bool flowLoeschen = false,
    String? note,
    int? sortOrder,
    DateTime? updatedAt,
  }) =>
      PlaceModel(
        id: id,
        name: name ?? this.name,
        stores: stores ?? this.stores,
        flow: flowLoeschen ? null : (flow ?? this.flow),
        note: note ?? this.note,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Was an einem Ort getan wird.
///
/// Ein Schild auf einem Ort mit Ablauf führt nicht in die Ortsliste,
/// sondern in den Ablauf, der dort ansteht. Bis Build 62 stand das am
/// Aufkleber (`scan_codes.role`) — das war falsch: Wenn am Wärmeschrank
/// zwei Schilder kleben, dürfen sie nicht zwei verschiedene Dinge tun.
class PlaceFlows {
  PlaceFlows._();

  /// Eimer hineinstellen, Uhren sehen, Eimer austragen.
  ///
  /// Der Wärmeschrank ist der eine Ablauf, der auch ein Lagerort sein
  /// kann: Was darin steht, steht darin.
  static const String warmer = 'waermeschrank';

  /// Eimer anhängen, das Intervall laufen sehen, den Lauf abschließen.
  ///
  /// Ein eigener Ablauf und nicht der Wärmeschrank: Dort zählt eine Dauer
  /// in Stunden und am Ende kommt der Eimer heraus; hier zählt ein
  /// Intervall in Minuten und am Ende ist der Honig wieder flüssig.
  static const String melitherm = 'melitherm';

  /// Abfüllen: einen Eimer wählen und in Gläser buchen.
  ///
  /// Hier steht kein Gerät, auf das etwas wartet — hier wird gebucht, was
  /// gerade in die Gläser läuft. Der Eimer muss dafür nicht an diesem Ort
  /// stehen.
  static const String bottling = 'abfuellen';

  /// Regal: Eimer hinstellen und wegnehmen, Material entnehmen.
  ///
  /// Der gewöhnliche Ort **zeigt**, was dort steht; dieser Ablauf
  /// **ändert** es, ohne dass man erst den Eimer suchen muss.
  static const String shelf = 'regal';

  /// Weitere kommen, wenn ihr Ablauf steht — ein Schild, das auf nichts
  /// führt, ist ein falsches Versprechen.
  static const List<String> all = [warmer, melitherm, bottling, shelf];

  /// Ob an einem Ort mit diesem Ablauf auch etwas liegen kann.
  ///
  /// Wärmeschrank und Regal ja: Was darin steht, steht darin. Melitherm
  /// und Abfüllplatz nein — am Melitherm hängt ein Eimer für die Dauer des
  /// Laufs und liegt dort nicht, am Abfüllplatz wird er leer. Steht hier,
  /// damit die Lagerort-Auswahl und die Ortsmaske dieselbe Antwort geben.
  static bool canStore(String? flow) =>
      flow != melitherm && flow != bottling;

  /// Wie der Ablauf auf dem Bildschirm heißt. Ohne Ablauf: ein Ort, an dem
  /// nur etwas liegt.
  static String label(String? flow) => switch (flow) {
        warmer => 'Wärmeschrank',
        melitherm => 'Melitherm',
        bottling => 'Abfüllplatz',
        shelf => 'Regal',
        _ => 'nur Lagerort',
      };

  /// Ein Satz über das, was hier getan wird — für die Ortsmaske.
  static String hint(String? flow) => switch (flow) {
        warmer => 'fragt, welche Eimer hineinkommen und wie lange',
        melitherm => 'hängt einen Eimer an und lässt das Intervall laufen',
        bottling => 'wählt einen Eimer und bucht ihn in Gläser',
        shelf => 'stellt Eimer hin oder nimmt sie weg, bucht Material heraus',
        _ => 'zeigt, was dort steht',
      };

  /// Leeres und Unbekanntes ist kein Ablauf.
  ///
  /// Ein Wert aus einer älteren Fassung oder einer, den diese Fassung nicht
  /// kennt, soll den Scan nicht ins Leere führen — dann ist es ein Ort, an
  /// dem nur etwas liegt.
  static String? normalize(String? flow) {
    final wert = (flow ?? '').trim();
    return all.contains(wert) ? wert : null;
  }
}

/// Ort und Platznummer aus dem alten Freitext-Paar.
///
/// Bis Build 62 standen am Eimer zwei Freitexte: `location` („Keller") und
/// `position` („Regal 1"). Klaas liest die Zahl am Ende als Platznummer,
/// den Rest als Teil des Ortsnamens — aus „Keller" + „Regal 1" wird der
/// Ort „Keller Regal" mit der Nummer 1.
///
/// Geraten wird dabei nichts: Steht die Zahl **nicht** am Ende („Regal 1
/// oben"), wandert der ganze Text in den Namen und die Nummer bleibt leer.
/// Lieber ein Ort, der komisch heißt und sich umbenennen lässt, als eine
/// Nummer, die jemand erfunden hat.
class PlaceSplit {
  /// Der Ortsname. Leer, wenn beide Texte leer waren — dann hatte der
  /// Eimer keinen Platz und bekommt auch keinen.
  final String name;

  /// Die Platznummer oder null.
  final int? number;

  const PlaceSplit(this.name, this.number);

  bool get isEmpty => name.isEmpty;

  /// Die Zahl am Ende, nach mindestens einem Leerzeichen oder am Anfang
  /// des Textes. „Regal 1" trifft, „Regal1" nicht: das ist ein Name.
  static final RegExp _zahlAmEnde = RegExp(r'^(?:(.*?)\s+)?(\d{1,6})$');

  static PlaceSplit of(String? location, String? position) {
    final ort = (location ?? '').trim();
    final platz = (position ?? '').trim();
    if (platz.isEmpty) return PlaceSplit(ort, null);

    final treffer = _zahlAmEnde.firstMatch(platz);
    if (treffer == null) return PlaceSplit(_zusammen(ort, platz), null);

    final rest = (treffer.group(1) ?? '').trim();
    final nummer = int.tryParse(treffer.group(2)!);
    // Eine 0 oder eine unlesbare Zahl ist keine Platznummer: Gezählt wird
    // ab 1, und was keine Nummer ist, bleibt im Namen stehen.
    if (nummer == null || nummer < 1) {
      return PlaceSplit(_zusammen(ort, platz), null);
    }
    return PlaceSplit(_zusammen(ort, rest), nummer);
  }

  static String _zusammen(String ort, String rest) {
    if (ort.isEmpty) return rest;
    if (rest.isEmpty) return ort;
    return '$ort $rest';
  }
}
