import '../models/models.dart';
import 'honey_service.dart';
import 'stock_service.dart';

/// Eine Sorte, wie der Start-Bildschirm sie zeigt: was noch in Eimern
/// liegt und was schon im Glas steht.
class HoneyVarietyRow {
  final String variety;

  /// Wie die Sorte heißt – „Frühjahrsblüte", „Sommerblüte".
  final String label;

  /// Kilo in Eimern. Leere Eimer und was nicht in Gläser geht (Met,
  /// Fassware, Futterhonig) sind hier schon draußen, siehe
  /// [HoneyService.kgPerVariety].
  final double kg;

  /// Gläser im Lager, über **alle** Größen zusammen: 500 g und 250 g
  /// derselben Sorte stehen in einer Zeile. Eine Zeile je Größe wäre auf
  /// dem Start-Bildschirm eine Liste und keine Übersicht.
  final double jars;

  const HoneyVarietyRow({
    required this.variety,
    required this.label,
    required this.kg,
    required this.jars,
  });

  /// Von dieser Sorte ist nichts mehr da – weder im Eimer noch im Glas.
  bool get isEmpty => kg <= 0 && jars <= 0;
}

/// Honig je Sorte, aus Eimern und Lager zusammengezogen.
///
/// Rein: Listen rein, Zeilen raus – keine Datenbank, keine Oberfläche,
/// wie [JarAvailability]. Der Start-Bildschirm hat beide Listen ohnehin
/// im Speicher.
class HoneyOverview {
  HoneyOverview._();

  /// Je Sorte eine Zeile, nach Namen sortiert. Sorten, von denen nichts
  /// mehr da ist, fallen heraus: Eine Zeile mit zwei Nullen ist keine
  /// Auskunft.
  static List<HoneyVarietyRow> rows({
    required List<HoneyBucketStatus> buckets,
    required List<StockBalance> stock,
  }) {
    final kg = HoneyService.kgPerVariety(buckets);

    final glaeser = <String, double>{};
    for (final posten in stock) {
      final item = posten.item;
      if (!item.isFilledJar) continue;
      final sorte = item.variety;
      if (sorte == null) continue;
      glaeser[sorte] = (glaeser[sorte] ?? 0) + posten.quantity;
    }

    final zeilen = <HoneyVarietyRow>[
      for (final sorte in {...kg.keys, ...glaeser.keys})
        HoneyVarietyRow(
          variety: sorte,
          label: HoneyVarieties.labelOf(sorte),
          kg: kg[sorte] ?? 0,
          jars: glaeser[sorte] ?? 0,
        ),
    ]..removeWhere((zeile) => zeile.isEmpty);

    zeilen.sort((a, b) => a.label.compareTo(b.label));
    return zeilen;
  }
}
