import 'place_name.dart';

/// Imkerei: Ein Ort, an dem ein Lagerposten geführt wird — mit dem
/// Mindestbestand, der dort gelten soll.
///
/// Bis Build 63 hatte Material keinen Ort: Gläser lagen „im Lager", und wo
/// sie standen, wusste nur der Imker. Seit Build 64 trägt jede Lagerbuchung
/// ihren Ort (`stock_movements.place`), und **der Bestand an einem Ort ist
/// die Summe der Buchungen an diesem Ort** — abgeleitet und nicht
/// gespeichert, genau wie der Gesamtbestand seit Schema v5.
///
/// Diese Zeile speichert nur das, was sich nicht ableiten lässt:
///
/// * Dass der Posten an diesem Ort **geführt** wird. Sonst verschwände ein
///   Ort aus der Liste, sobald sein Bestand auf 0 fällt — und genau dann
///   will man ihn sehen, denn dann ist nachzulegen.
/// * Der **Mindestbestand an diesem Ort**: „im Keller sollen 200 Gläser
///   liegen". Eine Entscheidung, keine Rechnung.
/// * Das **Fach** darin, freiwillig — „Keller Regal · 1".
///
/// **Ein Posten wird je Ort einmal geführt.** Die Fachnummer sagt, wo er
/// dort liegt; sie trennt keinen zweiten Bestand ab. Wer in Fach 1 und in
/// Fach 3 getrennt zählen will, legt zwei Orte an — sonst stünde eine Zahl
/// an einer Nummer, zu der sie nicht gehört.
class StockItemPlaceModel {
  final String id;
  final String itemId;

  /// Der Ortsname aus `places` — der Verweis, wie am Eimer
  /// (`honey_buckets.location`). Umbenennen zieht über
  /// `NameFields.storagePlace` mit, und Löschen ist gesperrt, solange hier
  /// noch etwas geführt wird.
  final String place;

  /// Das Fach im Ort, freiwillig. Zählt in jedem Ort ab 1 und wird immer
  /// selbst getippt — ein Vorschlag wäre geraten.
  final int? placeNumber;

  /// Mindestbestand **an diesem Ort**. Null heißt: für diesen Ort keine
  /// Warnung. Der Mindestbestand des Postens insgesamt steht weiter am
  /// Posten (`stock_items.min_quantity`) und beantwortet die andere Frage:
  /// nachkaufen gegen nachlegen.
  final double? minQuantity;

  /// Die Reihenfolge der Orte an diesem Posten.
  final int sortOrder;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const StockItemPlaceModel({
    required this.id,
    required this.itemId,
    required this.place,
    this.placeNumber,
    this.minQuantity,
    this.sortOrder = 0,
    required this.createdAt,
    this.updatedAt,
  });

  bool get hasMinimum => minQuantity != null && minQuantity! > 0;

  /// „Keller Regal · 1" — der Ort und das Fach darin, oder nur der Ort.
  String get label => PlaceName.numbered(place, placeNumber);

  Map<String, dynamic> toMap() => {
        'id': id,
        'item_id': itemId,
        'place': place,
        'place_number': placeNumber,
        'min_quantity': minQuantity,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory StockItemPlaceModel.fromMap(Map<String, dynamic> m) =>
      StockItemPlaceModel(
        id: m['id'] as String,
        itemId: m['item_id'] as String,
        place: (m['place'] as String?) ?? '',
        placeNumber: (m['place_number'] as num?)?.toInt(),
        minQuantity: (m['min_quantity'] as num?)?.toDouble(),
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] == null
            ? null
            : DateTime.parse(m['updated_at'] as String),
      );

  /// [numberLoeschen] und [minimumLoeschen] nehmen die Angabe weg. Ohne sie
  /// könnte `null` nur „nicht ändern" heißen und das Fach nie wieder leer
  /// werden — derselbe Weg wie bei `PlaceModel.flowLoeschen`.
  StockItemPlaceModel copyWith({
    String? place,
    int? placeNumber,
    bool numberLoeschen = false,
    double? minQuantity,
    bool minimumLoeschen = false,
    int? sortOrder,
    DateTime? updatedAt,
  }) =>
      StockItemPlaceModel(
        id: id,
        itemId: itemId,
        place: place ?? this.place,
        placeNumber:
            numberLoeschen ? null : (placeNumber ?? this.placeNumber),
        minQuantity:
            minimumLoeschen ? null : (minQuantity ?? this.minQuantity),
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
