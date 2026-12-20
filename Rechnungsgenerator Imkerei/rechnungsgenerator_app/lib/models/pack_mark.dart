import 'stock_item_model.dart';

/// Ein abgehakter Posten der Packliste, für **eine** Saison.
///
/// Warum gespeichert: Was im Auto liegt, steht nirgends sonst. Der Stand
/// einer Arbeit lässt sich aus den Maßnahmen ablesen, ein eingepackter Sack
/// Zucker nicht — dafür gibt es keine Zeile, aus der er sich ableiten ließe.
/// Darum dieselbe Begründung wie bei [BundleChoreMark]: eine eigene Tabelle,
/// und sonst nichts.
///
/// Der Haken gilt für Posten **und** Saison, nicht für den Posten allein:
/// Der Gang kommt jedes Jahr wieder, und was letztes Frühjahr im Auto lag,
/// liegt dieses Frühjahr nicht darin.
class PackMark {
  final String id;

  /// Wozu die Liste gehört: die Id des Gangs (`fruehjahr`) oder die der
  /// einzelnen Arbeit (`wabentausch`). Beide Bildschirme haben eine
  /// Packliste, und ein Haken in der einen ist keiner in der anderen.
  final String scopeId;

  /// Der Posten, normalisiert — siehe [keyFor].
  final String itemKey;

  /// Das Jahr des Durchgangs, abgeleitet wie bei den eigenen Schritten.
  final int seasonYear;

  final DateTime doneAt;

  const PackMark({
    required this.id,
    required this.scopeId,
    required this.itemKey,
    required this.seasonYear,
    required this.doneAt,
  });

  /// Der Schlüssel eines Postens: normalisierter Name und Einheit.
  ///
  /// Dieselbe Regel, nach der die gemeinsame Packliste zusammenfasst
  /// (`SeasonBundleStatus.packList`). Eine Stelle für beide: Fasste die
  /// Liste anders zusammen als der Haken schlüsselt, läge der Haken
  /// irgendwann an einer Zeile, die es so nicht mehr gibt.
  static String keyFor(String name, String? unit) =>
      '${StockItemModel.normalizeName(name)}|${unit ?? ''}';

  Map<String, Object?> toMap() => {
        'id': id,
        'scope_id': scopeId,
        'item_key': itemKey,
        'season_year': seasonYear,
        'done_at': doneAt.toIso8601String(),
      };

  static PackMark fromMap(Map<String, Object?> map) => PackMark(
        id: (map['id'] ?? '').toString(),
        scopeId: (map['scope_id'] ?? '').toString(),
        itemKey: (map['item_key'] ?? '').toString(),
        seasonYear: _int(map['season_year']),
        doneAt: DateTime.tryParse('${map['done_at']}') ?? DateTime(1970),
      );

  static int _int(Object? wert) {
    if (wert is int) return wert;
    if (wert is num) return wert.toInt();
    return int.tryParse('$wert') ?? 0;
  }
}
