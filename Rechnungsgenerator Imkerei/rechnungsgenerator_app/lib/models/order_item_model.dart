import 'honey_bucket_model.dart';

/// Eine Zeile auf dem Merkzettel: Sorte, Glasgröße, Anzahl.
///
/// „24 Gläser Sommerblüte 500 g" – das ist die Menge, in der ein Kunde
/// bestellt. **Nicht in Kilo:** der Imker verkauft Gläser, und aus Kilo
/// müsste jede Auskunft erst wieder eine Gläserzahl rechnen. Die Kilo
/// stehen am Eimer, wo der Honig noch unverteilt ist.
///
/// Kein Preis an der Zeile. Was ein Glas kostet, steht in der Artikelliste
/// und wird beim Umwandeln in die Rechnung von dort geholt – sonst stünde
/// derselbe Preis an zwei Stellen und liefe auseinander, sobald der Imker
/// ihn ändert.
class OrderItemModel {
  final String id;

  final String orderId;

  /// Sortenschlüssel, siehe [HoneyVarieties] – dieselben Kürzel wie am
  /// Eimer und am Lagerposten. Daran hängt die Lagerauskunft: gesucht wird
  /// über Sorte und Größe, nicht über einen Namensvergleich.
  final String variety;

  /// Freier Sortenname – nur bei [HoneyVarieties.other] gesetzt.
  final String? varietyName;

  /// Füllgewicht des Glases in Gramm: 250, 500, 1000.
  final int jarSizeG;

  /// Wieviele Gläser.
  final int jars;

  /// Reihenfolge auf dem Merkzettel – der Imker schreibt sie in der
  /// Reihenfolge auf, in der der Kunde sie nennt.
  final int sortOrder;

  final DateTime createdAt;

  const OrderItemModel({
    required this.id,
    required this.orderId,
    required this.variety,
    this.varietyName,
    required this.jarSizeG,
    required this.jars,
    this.sortOrder = 0,
    required this.createdAt,
  });

  /// Wie die Sorte heißt – bei „Sonstige" der freie Name. Dieselbe Regel wie
  /// am Eimer ([HoneyBucketModel.varietyLabel]).
  String get varietyLabel {
    if (variety == HoneyVarieties.other) {
      final eigen = (varietyName ?? '').trim();
      if (eigen.isNotEmpty) return eigen;
    }
    return HoneyVarieties.labelOf(variety);
  }

  /// „500 g" – so heißt die Größe überall, auch an den Lagerposten.
  String get sizeLabel => '$jarSizeG g';

  /// „Sommerblüte 500 g" – das, was auf dem Glas steht. Dient auch als
  /// Beschreibung des Rechnungspostens, wenn kein Artikel dazu passt.
  String get label => '$varietyLabel $sizeLabel';

  /// „24 Gläser", „1 Glas".
  String get jarsLabel => jars == 1 ? '1 Glas' : '$jars Gläser';

  /// „24 × Sommerblüte 500 g" – die Zeile in einem Satz, für die Liste.
  String get summary => '$jars × $label';

  /// Was die Gläser nominal wiegen. Nur zur Einordnung – gebucht wird in
  /// Gläsern.
  double get nominalKg => jars * jarSizeG / 1000;

  Map<String, dynamic> toMap() => {
        'id': id,
        'order_id': orderId,
        'variety': variety,
        'variety_name': varietyName,
        'jar_size_g': jarSizeG,
        'jars': jars,
        'sort_order': sortOrder,
        'created_at': createdAt.toIso8601String(),
      };

  factory OrderItemModel.fromMap(Map<String, dynamic> m) => OrderItemModel(
        id: m['id'] as String,
        orderId: (m['order_id'] as String?) ?? '',
        variety: (m['variety'] as String?) ?? HoneyVarieties.other,
        varietyName: m['variety_name'] as String?,
        jarSizeG: (m['jar_size_g'] as num?)?.toInt() ?? 0,
        jars: (m['jars'] as num?)?.toInt() ?? 0,
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
        createdAt: m['created_at'] == null
            ? DateTime.now()
            : DateTime.parse(m['created_at'] as String),
      );

  OrderItemModel copyWith({
    String? id,
    String? orderId,
    String? variety,
    String? varietyName,
    bool clearVarietyName = false,
    int? jarSizeG,
    int? jars,
    int? sortOrder,
    DateTime? createdAt,
  }) =>
      OrderItemModel(
        id: id ?? this.id,
        orderId: orderId ?? this.orderId,
        variety: variety ?? this.variety,
        varietyName:
            clearVarietyName ? null : (varietyName ?? this.varietyName),
        jarSizeG: jarSizeG ?? this.jarSizeG,
        jars: jars ?? this.jars,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt ?? this.createdAt,
      );
}
