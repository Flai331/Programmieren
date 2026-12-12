/// Ein eigener Schritt an einem Gang – einer, der **nicht** an einem Volk
/// hängt.
///
/// Die Arbeiten eines Gangs stehen im Katalog und ihr Haken wird aus den
/// Maßnahmen der Stockkarte abgeleitet. Für „Beuten reinigen", „Futter
/// bestellen" oder „Wasserstelle einrichten" gibt es keine Maßnahme und kein
/// Volk — die Zeile steht nirgends, also wird sie hier gespeichert. Das ist
/// der einzige Grund für diese Tabelle; alles, was sich ableiten lässt,
/// bleibt abgeleitet.
class BundleChore {
  final String id;

  /// Der Gang, an dem der Schritt hängt (`SeasonBundle.id`).
  final String bundleId;

  final String title;

  /// Was dabei zu beachten ist – darf leer sein.
  final String hint;

  /// Reihenfolge innerhalb des Gangs, aufsteigend.
  final int position;

  final DateTime createdAt;

  const BundleChore({
    required this.id,
    required this.bundleId,
    required this.title,
    this.hint = '',
    this.position = 0,
    required this.createdAt,
  });

  BundleChore copyWith({
    String? title,
    String? hint,
    int? position,
  }) =>
      BundleChore(
        id: id,
        bundleId: bundleId,
        title: title ?? this.title,
        hint: hint ?? this.hint,
        position: position ?? this.position,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'bundle_id': bundleId,
        'title': title,
        'hint': hint,
        'position': position,
        'created_at': createdAt.toIso8601String(),
      };

  static BundleChore fromMap(Map<String, Object?> map) => BundleChore(
        id: (map['id'] ?? '').toString(),
        bundleId: (map['bundle_id'] ?? '').toString(),
        title: (map['title'] ?? '').toString(),
        hint: (map['hint'] ?? '').toString(),
        position: _int(map['position']),
        createdAt: _date(map['created_at']) ?? DateTime(1970),
      );

  static int _int(Object? wert) {
    if (wert is int) return wert;
    if (wert is num) return wert.toInt();
    return int.tryParse('$wert') ?? 0;
  }

  static DateTime? _date(Object? wert) {
    if (wert == null) return null;
    return DateTime.tryParse('$wert');
  }
}

/// Der Haken an einem eigenen Schritt, für **eine** Saison.
///
/// Ein Gang kommt jedes Jahr wieder. Der Haken gilt darum nicht für den
/// Schritt, sondern für Schritt **und** Saison: Was im letzten Frühjahr
/// gemacht wurde, sagt nichts über das nächste.
///
/// Welche Saison gemeint ist, wird nicht getippt, sondern aus dem Zeitraum
/// des Gangs abgeleitet (`SeasonBundleStatus.seasonYear`). Darum steht hier
/// nur die Zahl, die dabei herauskam.
class BundleChoreMark {
  final String id;
  final String choreId;

  /// Das Jahr des Durchgangs – bei einem Gang über den Jahreswechsel das
  /// Jahr, in dem er **begonnen** hat.
  final int seasonYear;

  final DateTime doneAt;

  const BundleChoreMark({
    required this.id,
    required this.choreId,
    required this.seasonYear,
    required this.doneAt,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'chore_id': choreId,
        'season_year': seasonYear,
        'done_at': doneAt.toIso8601String(),
      };

  static BundleChoreMark fromMap(Map<String, Object?> map) => BundleChoreMark(
        id: (map['id'] ?? '').toString(),
        choreId: (map['chore_id'] ?? '').toString(),
        seasonYear: BundleChore._int(map['season_year']),
        doneAt: BundleChore._date(map['done_at']) ?? DateTime(1970),
      );
}
