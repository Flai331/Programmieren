import 'stock_item_model.dart';
import 'stock_movement_model.dart';
import '../utils/app_utils.dart';

/// Was von einem Posten in einem Jahr verbraucht wurde, und wieviel das je
/// Volk war.
///
/// **Verbrauch heißt Verbrauch.** Gezählt werden die Abgänge mit den
/// Gründen in [SupplyForecast.consumptionReasons] – Futter und
/// Behandlungsmittel am Volk, Verbrauchsmaterial, Eigenbedarf, Schwund. Was
/// verkauft wurde, gehört nicht dazu: Gläser Honig gehen in den Verkauf und
/// nicht in die Völker, und eine Umlagerung ist überhaupt kein Abgang.
class YearConsumption {
  final StockItemModel item;

  /// Das Jahr, aus dem gerechnet wird.
  final int year;

  /// Verbrauchte Menge, **positiv** – aus den negativen Buchungen.
  final double consumed;

  /// Wieviele Völker im Betrieb stehen. Die Zahl von **heute**, nicht die
  /// von damals: Wieviele es im Basisjahr waren, steht nirgends, und eine
  /// erfundene Zahl wäre schlimmer als eine benannte.
  final int hiveCount;

  const YearConsumption({
    required this.item,
    required this.year,
    required this.consumed,
    required this.hiveCount,
  });

  /// Verbrauch je Volk – `null` ohne Völker, denn durch null wird nicht
  /// geteilt.
  double? get perHive => hiveCount <= 0 ? null : consumed / hiveCount;

  String get unit => item.unit;

  /// „18 kg · 1,5 kg je Volk"
  String get label {
    final menge = AppUtils.formatQuantity(consumed, unit);
    final jeVolk = perHive;
    if (jeVolk == null) return menge;
    return '$menge · ${AppUtils.formatQuantity(jeVolk, unit)} '
        'je Volk';
  }
}

/// Eine Zeile der Einkaufsliste fürs nächste Jahr.
///
/// Gerechnet: Verbrauch je Volk × geplante Völker − was im Lager liegt.
/// Alles drei steht schon da, keine Zahl wird gespeichert.
class SupplyLine {
  final YearConsumption basis;

  /// Wieviele Völker im nächsten Jahr geplant sind. Tippt der Imker ein.
  final int plannedHives;

  /// Was heute im Lager liegt.
  final double onHand;

  /// Was in Reparatur liegt und darum nicht zählt.
  final double inRepair;

  const SupplyLine({
    required this.basis,
    required this.plannedHives,
    required this.onHand,
    this.inRepair = 0,
  });

  StockItemModel get item => basis.item;
  String get unit => item.unit;

  /// Was einsatzbereit da ist.
  double get usable => onHand - inRepair;

  /// Was fürs nächste Jahr gebraucht wird – `null`, wenn der Verbrauch je
  /// Volk unbekannt ist.
  double? get needed {
    final jeVolk = basis.perHive;
    if (jeVolk == null) return null;
    return jeVolk * plannedHives;
  }

  /// Was gekauft werden muss, 0 wenn genug da ist – `null`, wenn der Bedarf
  /// unbekannt ist.
  double? get toBuy {
    final bedarf = needed;
    if (bedarf == null) return null;
    final fehlt = bedarf - usable;
    // Rundungsreste aus den Summen sollen nicht als „0,0001 kaufen"
    // erscheinen.
    return fehlt < 0.0001 ? 0 : fehlt;
  }

  /// Muss etwas gekauft werden?
  bool get hasNeed => (toBuy ?? 0) > 0;

  /// Was die Zeile kosten würde – `null` ohne hinterlegten Preis oder ohne
  /// Bedarf.
  double? get cost {
    final menge = toBuy;
    final preis = item.pricePerUnit;
    if (menge == null || preis == null) return null;
    return menge * preis;
  }

  /// „Brauchen 24 kg · 6 kg da · 18 kg kaufen"
  String get line {
    final bedarf = needed;
    if (bedarf == null) return 'Verbrauch je Volk unbekannt';
    final teile = <String>[
      'Brauchen ${AppUtils.formatQuantity(bedarf, unit)}',
      '${AppUtils.formatQuantity(usable, unit)} da',
      if (inRepair > 0)
        '${AppUtils.formatQuantity(inRepair, unit)} in Reparatur',
      hasNeed
          ? '${AppUtils.formatQuantity(toBuy!, unit)} kaufen'
          : 'reicht',
    ];
    return teile.join(' · ');
  }
}

/// Die Einkaufsliste fürs nächste Jahr, aus dem Verbrauch eines Jahres
/// hochgerechnet.
class SupplyForecast {
  /// Welche Gründe als Verbrauch gelten.
  ///
  /// **Verkauf fehlt mit Absicht:** Was verkauft wurde, kommt nicht im
  /// nächsten Jahr wieder auf die Völker. **Umlagerung und Korrektur
  /// fehlen auch:** die eine verschiebt nur, die andere berichtigt eine
  /// Zählung.
  static const List<String> consumptionReasons = [
    StockReasons.consumption,
    StockReasons.ownUse,
    StockReasons.loss,
  ];

  /// Die Jahre, aus denen gerechnet werden kann – das jüngste zuerst.
  static List<int> years(List<StockMovementModel> movements) {
    final jahre = <int>{};
    for (final b in movements) {
      if (!consumptionReasons.contains(b.reason)) continue;
      if (b.quantity >= 0) continue;
      jahre.add(b.date.year);
    }
    final liste = jahre.toList()..sort((a, b) => b.compareTo(a));
    return liste;
  }

  /// Der Verbrauch eines Jahres je Posten, der größte zuerst.
  ///
  /// Posten ohne Verbrauch kommen nicht vor: Eine Einkaufsliste mit
  /// dreißig Nullzeilen ist keine Liste.
  static List<YearConsumption> consumption({
    required List<StockItemModel> items,
    required List<StockMovementModel> movements,
    required int year,
    required int hiveCount,
  }) {
    final jePosten = <String, double>{};
    for (final b in movements) {
      if (b.date.year != year) continue;
      if (!consumptionReasons.contains(b.reason)) continue;
      // Nur Abgänge: Ein Zugang mit dem Grund „Schwund" wäre eine
      // Berichtigung und kein Verbrauch.
      if (b.quantity >= 0) continue;
      jePosten[b.itemId] = (jePosten[b.itemId] ?? 0) + b.quantity.abs();
    }

    final zeilen = <YearConsumption>[];
    for (final posten in items) {
      final menge = jePosten[posten.id];
      if (menge == null || menge <= 0) continue;
      zeilen.add(YearConsumption(
        item: posten,
        year: year,
        consumed: menge,
        hiveCount: hiveCount,
      ));
    }
    zeilen.sort((a, b) {
      final nach = b.consumed.compareTo(a.consumed);
      return nach != 0 ? nach : a.item.displayName.compareTo(b.item.displayName);
    });
    return zeilen;
  }

  /// Die Einkaufsliste: aus dem Verbrauch, der geplanten Völkerzahl und dem
  /// Bestand.
  ///
  /// [onHand] und [inRepair] sind Zuordnungen von Postenkennung auf Menge –
  /// so, wie das Lager sie ohnehin schon hat. Hier wird nichts nachgeladen.
  static List<SupplyLine> shoppingList({
    required List<YearConsumption> consumption,
    required int plannedHives,
    required Map<String, double> onHand,
    Map<String, double> inRepair = const {},
  }) {
    final zeilen = [
      for (final v in consumption)
        SupplyLine(
          basis: v,
          plannedHives: plannedHives,
          onHand: onHand[v.item.id] ?? 0,
          inRepair: inRepair[v.item.id] ?? 0,
        ),
    ];
    // Was gekauft werden muss, steht oben – und darin das Teuerste zuerst,
    // denn danach wird der Einkauf geplant. Zeilen ohne Preis kommen nach
    // denen mit Preis: eine unbekannte Summe ist nicht „0 €".
    zeilen.sort((a, b) {
      if (a.hasNeed != b.hasNeed) return a.hasNeed ? -1 : 1;
      final preisA = a.cost;
      final preisB = b.cost;
      if ((preisA == null) != (preisB == null)) return preisA == null ? 1 : -1;
      if (preisA != null && preisB != null && preisA != preisB) {
        return preisB.compareTo(preisA);
      }
      return a.item.displayName.compareTo(b.item.displayName);
    });
    return zeilen;
  }

  /// Was die Liste zusammen kostet – nur über die Zeilen mit Preis.
  ///
  /// Dass Zeilen ohne Preis fehlen, muss daneben stehen: Eine Summe, die
  /// stillschweigend die Hälfte auslässt, ist eine falsche Zahl. Siehe
  /// [withoutPrice].
  static double totalCost(List<SupplyLine> zeilen) {
    var summe = 0.0;
    for (final z in zeilen) {
      summe += z.cost ?? 0;
    }
    return summe;
  }

  /// Wieviele Zeilen etwas brauchen, aber keinen Preis haben.
  static int withoutPrice(List<SupplyLine> zeilen) =>
      zeilen.where((z) => z.hasNeed && z.cost == null).length;

  /// „Aus 2026 · 12 Völker · geplant 15" – worauf die Liste beruht.
  ///
  /// Der Satz steht über der Liste, weil jede Zahl darin von diesen drei
  /// abhängt. Eine Einkaufsliste ohne ihre Grundlage ist eine Behauptung.
  static String basisLine({
    required int year,
    required int hiveCount,
    required int plannedHives,
  }) =>
      'Aus $year · $hiveCount ${hiveCount == 1 ? 'Volk' : 'Völker'} heute · '
      'geplant $plannedHives';

  /// Die Zeile unter der Summe: „Zusammen 248,50 € · 3 Posten ohne Preis".
  static String costLine(List<SupplyLine> zeilen) {
    final ohne = withoutPrice(zeilen);
    final teile = <String>[
      'Zusammen ${AppUtils.formatCurrency(totalCost(zeilen))}',
      if (ohne > 0) '$ohne davon ohne Preis — nicht darin enthalten',
    ];
    return teile.join(' · ');
  }
}
