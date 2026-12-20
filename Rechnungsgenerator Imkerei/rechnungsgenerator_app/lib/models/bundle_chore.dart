/// Ein Posten, der zu einem eigenen Schritt mitkommt.
///
/// [quantity] null heißt Werkzeug: Es kommt einmal mit, unabhängig von
/// allem. Anders als beim Material einer Katalog-Arbeit wird hier **nicht**
/// mit der Völkerzahl multipliziert — „zwei Kilo Soda zum Beutenreinigen"
/// hängt an der Arbeit und nicht an der Zahl der Völker, und eine Zahl, die
/// sich mit dem Bestand ändert, hätte er nicht so getippt.
class ChoreItem {
  final String id;
  final String choreId;
  final String name;
  final double? quantity;

  /// Einheit der Menge, z.B. „kg". Leer bei Werkzeug.
  final String unit;

  /// Reihenfolge innerhalb des Schritts, aufsteigend.
  final int position;

  const ChoreItem({
    required this.id,
    required this.choreId,
    required this.name,
    this.quantity,
    this.unit = '',
    this.position = 0,
  });

  ChoreItem copyWith({
    String? name,
    double? quantity,
    bool clearQuantity = false,
    String? unit,
    int? position,
  }) =>
      ChoreItem(
        id: id,
        choreId: choreId,
        name: name ?? this.name,
        quantity: clearQuantity ? null : (quantity ?? this.quantity),
        unit: unit ?? this.unit,
        position: position ?? this.position,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'chore_id': choreId,
        'name': name,
        'quantity': quantity,
        'unit': unit,
        'position': position,
      };

  static ChoreItem fromMap(Map<String, Object?> map) => ChoreItem(
        id: (map['id'] ?? '').toString(),
        choreId: (map['chore_id'] ?? '').toString(),
        name: (map['name'] ?? '').toString(),
        quantity: BundleChore._double(map['quantity']),
        unit: (map['unit'] ?? '').toString(),
        position: BundleChore._int(map['position']),
      );
}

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

  /// Was zu diesem Schritt mitkommt, in seiner Reihenfolge.
  ///
  /// Steht am Schritt und nicht in der Packliste: Die Packliste wird
  /// daraus gerechnet, wie die der Katalog-Arbeiten aus deren Material.
  /// Zwei Wahrheiten über dieselbe Zeile gibt es damit nicht.
  final List<ChoreItem> items;

  const BundleChore({
    required this.id,
    required this.bundleId,
    required this.title,
    this.hint = '',
    this.position = 0,
    required this.createdAt,
    this.items = const [],
  });

  BundleChore copyWith({
    String? title,
    String? hint,
    int? position,
    List<ChoreItem>? items,
  }) =>
      BundleChore(
        id: id,
        bundleId: bundleId,
        title: title ?? this.title,
        hint: hint ?? this.hint,
        position: position ?? this.position,
        createdAt: createdAt,
        items: items ?? this.items,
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

  static double? _double(Object? wert) {
    if (wert == null) return null;
    if (wert is double) return wert;
    if (wert is num) return wert.toDouble();
    return double.tryParse('$wert'.replaceAll(',', '.'));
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
