import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/honey_overview_service.dart';
import 'package:beebrain/services/honey_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Honig-Tabelle auf dem Start-Bildschirm: je Sorte, was im Eimer
/// liegt und was im Glas steht.
///
/// Zwei Zahlen aus zwei Quellen in einer Zeile – da ist leicht eine Sorte
/// unter den Tisch gefallen, wenn sie nur in einer der beiden vorkommt.
void main() {
  final jetzt = DateTime(2026, 8, 1);

  HoneyBucketStatus eimer({
    required String sorte,
    required double kg,
    String zustand = HoneyStates.readyToBottle,
    double abgefuellt = 0,
  }) =>
      HoneyBucketStatus(
        bucket: HoneyBucketModel(
          id: 'e-$sorte-$kg-$zustand',
          code: 'X-1',
          number: 1,
          variety: sorte,
          harvestDate: jetzt,
          filledKg: kg,
          state: zustand,
          createdAt: jetzt,
        ),
        bottledKg: abgefuellt,
      );

  StockBalance glas({
    required String sorte,
    required int groesse,
    required double anzahl,
    String kategorie = StockCategories.honey,
  }) =>
      StockBalance(
        item: StockItemModel(
          id: 'p-$sorte-$groesse-$kategorie',
          name: '',
          category: kategorie,
          unit: StockCategories.piece,
          variety: sorte,
          jarSizeG: groesse,
          createdAt: jetzt,
        ),
        quantity: anzahl,
      );

  test('je Sorte eine Zeile mit kg und Gläsern', () {
    final zeilen = HoneyOverview.rows(
      buckets: [
        eimer(sorte: HoneyVarieties.spring, kg: 70),
        eimer(sorte: HoneyVarieties.summer, kg: 24.5),
      ],
      stock: [
        glas(sorte: HoneyVarieties.spring, groesse: 500, anzahl: 70),
        glas(sorte: HoneyVarieties.summer, groesse: 500, anzahl: 132),
      ],
    );

    expect(zeilen.map((z) => z.label),
        ['Frühjahrsblüte', 'Sommerblüte'], reason: 'nach Namen sortiert');
    expect(zeilen.first.kg, 70);
    expect(zeilen.first.jars, 70);
    expect(zeilen.last.kg, 24.5);
    expect(zeilen.last.jars, 132);
  });

  test('zwei Glasgrößen derselben Sorte stehen in einer Zeile', () {
    final zeilen = HoneyOverview.rows(
      buckets: [eimer(sorte: HoneyVarieties.summer, kg: 10)],
      stock: [
        glas(sorte: HoneyVarieties.summer, groesse: 500, anzahl: 40),
        glas(sorte: HoneyVarieties.summer, groesse: 250, anzahl: 12),
      ],
    );

    expect(zeilen, hasLength(1));
    expect(zeilen.single.jars, 52);
  });

  test('nur Eimer und nur Gläser kommen beide vor', () {
    final zeilen = HoneyOverview.rows(
      buckets: [eimer(sorte: HoneyVarieties.rape, kg: 15)],
      stock: [glas(sorte: HoneyVarieties.lime, groesse: 500, anzahl: 8)],
    );

    final nachSorte = {for (final z in zeilen) z.variety: z};
    expect(nachSorte.keys, {HoneyVarieties.rape, HoneyVarieties.lime});
    expect(nachSorte[HoneyVarieties.rape]!.kg, 15);
    expect(nachSorte[HoneyVarieties.rape]!.jars, 0);
    expect(nachSorte[HoneyVarieties.lime]!.kg, 0);
    expect(nachSorte[HoneyVarieties.lime]!.jars, 8);
  });

  test('leere Eimer bringen keine Zeile', () {
    final zeilen = HoneyOverview.rows(
      buckets: [
        eimer(
          sorte: HoneyVarieties.forest,
          kg: 25,
          abgefuellt: 25,
          zustand: HoneyStates.empty,
        ),
      ],
      stock: const [],
    );

    expect(zeilen, isEmpty, reason: 'abgefüllt und leer – nichts mehr da');
  });

  test('Honig neben der Kette zählt nicht als Vorrat', () {
    final zeilen = HoneyOverview.rows(
      buckets: [
        eimer(
          sorte: HoneyVarieties.heather,
          kg: 30,
          zustand: HoneyStates.otherUse,
        ),
      ],
      stock: const [],
    );

    expect(zeilen, isEmpty, reason: 'Met und Fassware gehen nicht in Gläser');
  });

  test('Leergut und Etiketten sind keine Gläser mit Honig', () {
    final zeilen = HoneyOverview.rows(
      buckets: const [],
      stock: [
        glas(
          sorte: HoneyVarieties.summer,
          groesse: 500,
          anzahl: 300,
          kategorie: StockCategories.jars,
        ),
        glas(
          sorte: HoneyVarieties.summer,
          groesse: 500,
          anzahl: 500,
          kategorie: StockCategories.labels,
        ),
      ],
    );

    expect(zeilen, isEmpty);
  });
}
