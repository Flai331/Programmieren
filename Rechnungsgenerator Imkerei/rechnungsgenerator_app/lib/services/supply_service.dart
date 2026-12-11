import '../models/models.dart';
import 'database_service.dart';

/// Was auf dem Futterbedarf-Bildschirm steht: der Bedarf je Volk und die
/// Völker, bei denen keine Zahl herauskommt.
class FeedLoad {
  final FeedPlan plan;

  /// Wieviele Völker überhaupt mitgerechnet wurden – aktive, nichts
  /// anderes. Ein abgegebenes Volk braucht kein Futter.
  final int hiveCount;

  const FeedLoad({required this.plan, required this.hiveCount});
}

/// Was auf der Einkaufsliste steht, samt der Zahlen, auf denen sie beruht.
class SupplyLoad {
  /// Die Jahre, aus denen gerechnet werden kann – das jüngste zuerst. Leer
  /// heißt: Es ist noch nichts verbraucht worden.
  final List<int> years;

  /// Das Jahr, das gerade zugrunde liegt – `null`, wenn es keines gibt.
  final int? year;

  /// Der Verbrauch dieses Jahres je Posten.
  final List<YearConsumption> consumption;

  /// Die Einkaufsliste, was gekauft werden muss zuerst.
  final List<SupplyLine> lines;

  /// Wieviele Völker heute stehen.
  final int hiveCount;

  /// Wieviele fürs nächste Jahr geplant sind.
  final int plannedHives;

  const SupplyLoad({
    this.years = const [],
    this.year,
    this.consumption = const [],
    this.lines = const [],
    this.hiveCount = 0,
    this.plannedHives = 0,
  });

  bool get isEmpty => lines.isEmpty;
}

/// Futterbedarf und Einkaufsliste – beides aus Zahlen, die schon dastehen.
///
/// Der Dienst lädt und ordnet zu; gerechnet wird in [FeedNeed],
/// [FeedPlan] und [SupplyForecast], damit jede Regel ohne Datenbank
/// prüfbar ist.
class SupplyService {
  final DatabaseService _db;

  SupplyService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Wieviele Völker im Betrieb stehen – nur die aktiven.
  Future<int> activeHiveCount() async {
    final voelker = await _db.getAllHives();
    return voelker.where((v) => v.isActive).length;
  }

  /// Den Futterbedarf aller aktiven Völker rechnen.
  ///
  /// Die Maßnahmen werden **einmal** geholt und je Volk zugeordnet, nicht
  /// je Volk einzeln abgefragt: Bei vierzig Völkern wären das vierzig
  /// Abfragen für dieselbe Tabelle.
  Future<FeedLoad> loadFeedNeeds() async {
    final voelker = (await _db.getAllHives()).where((v) => v.isActive).toList();
    final alle = await _db.getAllHiveActions();
    final jeVolk = <String, List<HiveActionModel>>{};
    for (final a in alle) {
      (jeVolk[a.hiveId] ??= []).add(a);
    }
    final bedarf = [
      for (final volk in voelker)
        FeedNeed.of(volk, jeVolk[volk.id] ?? const []),
    ];
    return FeedLoad(plan: FeedPlan(bedarf), hiveCount: voelker.length);
  }

  /// Die Einkaufsliste fürs nächste Jahr.
  ///
  /// [year] ist das Basisjahr; ohne Angabe das jüngste, in dem etwas
  /// verbraucht wurde. [plannedHives] ist die geplante Völkerzahl; ohne
  /// Angabe die heutige — die ist gezählt und nicht geraten.
  Future<SupplyLoad> loadShoppingList({int? year, int? plannedHives}) async {
    final bewegungen = await _db
        .getConsumptionMovements(SupplyForecast.consumptionReasons);
    final jahre = SupplyForecast.years(bewegungen);
    final voelker = await activeHiveCount();
    final geplant = plannedHives ?? voelker;
    if (jahre.isEmpty) {
      return SupplyLoad(hiveCount: voelker, plannedHives: geplant);
    }
    // Ein Jahr, in dem nichts verbraucht wurde, ergibt eine leere Liste.
    // Darum fällt eine Angabe, die nicht in der Liste steht, auf das
    // jüngste zurück statt auf eine leere Seite.
    final basis = jahre.contains(year) ? year! : jahre.first;

    final posten = await _db.getAllStockItems();
    final verbrauch = SupplyForecast.consumption(
      items: posten,
      movements: bewegungen,
      year: basis,
      hiveCount: voelker,
    );
    final bestand = await _db.getStockBalances();
    final schaeden = await _db.getRepairs();
    final inReparatur = <String, double>{
      for (final v in verbrauch)
        v.item.id: RepairTally.openForItem(schaeden, v.item.id),
    };
    return SupplyLoad(
      years: jahre,
      year: basis,
      consumption: verbrauch,
      lines: SupplyForecast.shoppingList(
        consumption: verbrauch,
        plannedHives: geplant,
        onHand: bestand,
        inRepair: inReparatur,
      ),
      hiveCount: voelker,
      plannedHives: geplant,
    );
  }
}
