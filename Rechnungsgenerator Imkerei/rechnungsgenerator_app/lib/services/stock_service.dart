import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';
import 'season_service.dart';
import 'stock_place_service.dart';

/// Ein Ort eines Lagerpostens mit dem Bestand, der dort liegt.
///
/// Der Bestand ist die Summe der Buchungen an diesem Ort – abgeleitet wie
/// der Gesamtbestand. Gespeichert ist nur, **dass** der Posten hier geführt
/// wird, mit welchem Mindestbestand und in welchem Fach: siehe
/// [StockItemPlaceModel].
class PlaceStock {
  /// Die Zeile, die sagt, dass der Posten hier geführt wird.
  final StockItemPlaceModel row;

  /// Was hier liegt. Kann negativ werden – dann wurde hier mehr gebucht als
  /// hingelegt, und das soll man sehen.
  final double quantity;

  /// Die Einheit des Postens – zum Anschreiben der Menge.
  final String unit;

  /// Was hier offen in Reparatur liegt. Es liegt noch da, ist aber nicht
  /// einsatzbereit – siehe [usable].
  final double inRepair;

  const PlaceStock({
    required this.row,
    required this.quantity,
    required this.unit,
    this.inRepair = 0,
  });

  /// Was hier einsatzbereit liegt.
  double get usable => quantity - inRepair;

  /// „Keller Regal" – der Ortsname.
  String get place => row.place;

  /// „Keller Regal · 1" – mit dem Fach, wenn eines dransteht.
  String get label => row.label;

  /// Unter dem Mindestbestand **dieses Ortes**? Ohne gesetzten
  /// Mindestbestand nie.
  ///
  /// Gerechnet wird mit [usable]: Eine kaputte Beute im Regal macht den
  /// Mindestbestand nicht voll, und eine Warnung, die sie mitzählt, wäre
  /// eine falsche Entwarnung.
  bool get isBelowMinimum =>
      row.hasMinimum && usable < row.minQuantity!;

  /// Was hier bis zum Mindestbestand fehlt, 0 wenn er erreicht ist.
  double get shortfall {
    if (!row.hasMinimum) return 0;
    final fehlt = row.minQuantity! - usable;
    return fehlt > 0 ? fehlt : 0;
  }

  /// z.B. „300 Stk"
  String get quantityLabel => AppUtils.formatQuantity(quantity, unit);
}

/// Ein Lagerposten mit seinem errechneten Bestand.
class StockBalance {
  final StockItemModel item;

  /// Summe aller Bewegungen. Kann negativ werden – dann wurde mehr gebucht
  /// als vorhanden war, und das soll sichtbar bleiben statt stillschweigend
  /// auf 0 gekappt zu werden.
  final double quantity;

  /// Die Orte, an denen dieser Posten geführt wird, mit ihrem Bestand.
  ///
  /// Leer heißt: Der Posten hat keine Orte – dann liegt alles, was da ist,
  /// in [unplaced].
  final List<PlaceStock> places;

  /// Was von diesem Posten offen in Reparatur ist, über alle Orte.
  ///
  /// Nicht abgebucht: Das Teil steht noch im Schuppen. Was einsatzbereit
  /// ist, sagt [usable].
  final double inRepair;

  const StockBalance({
    required this.item,
    required this.quantity,
    this.places = const [],
    this.inRepair = 0,
  });

  /// Was einsatzbereit da ist – Bestand minus die offenen Schäden.
  double get usable => quantity - inRepair;

  /// Liegt etwas in Reparatur?
  bool get hasRepairs => inRepair > 0.0001;

  String get name => item.displayName;
  String get unit => item.unit;

  /// Bestand, der an keinem geführten Ort hängt.
  ///
  /// **Gerechnet und nicht gezählt:** Gesamtbestand minus die Bestände der
  /// Orte. Damit stimmt die Summe immer, und was vor Build 64 ohne Ort
  /// gebucht wurde, verschwindet nicht, sondern steht als „ohne Ort" da und
  /// lässt sich umlagern.
  double get unplaced {
    var summe = quantity;
    for (final ort in places) {
      summe -= ort.quantity;
    }
    // Rundungsreste aus den Summen der Buchungen sollen nicht als
    // „0,0000001 ohne Ort" erscheinen.
    return summe.abs() < 0.0001 ? 0 : summe;
  }

  /// Liegt etwas ohne Ort da?
  bool get hasUnplaced => unplaced.abs() > 0.0001;

  /// Die Orte dieses Postens, die unter ihrem Mindestbestand sind – die
  /// größte Fehlmenge zuerst.
  List<PlaceStock> get placesBelowMinimum {
    final knapp = places.where((o) => o.isBelowMinimum).toList()
      ..sort((a, b) => b.shortfall.compareTo(a.shortfall));
    return knapp;
  }

  bool get isEmpty => quantity <= 0;

  /// Unter dem Mindestbestand? Ohne gesetzten Mindestbestand nie.
  ///
  /// Gerechnet mit [usable] und nicht mit dem Bestand: Zehn Beuten, von
  /// denen drei ein Loch haben, sind sieben – und wer nachlegen muss, soll
  /// das erfahren.
  bool get isBelowMinimum =>
      item.hasMinimum && usable < item.minQuantity!;

  /// Fehlmenge bis zum Mindestbestand, 0 wenn er erreicht ist.
  double get shortfall {
    if (!item.hasMinimum) return 0;
    final fehlt = item.minQuantity! - usable;
    return fehlt > 0 ? fehlt : 0;
  }

  /// Wert des Bestands, null ohne hinterlegten Preis.
  ///
  /// Über das, was **einsatzbereit** ist, wie der Mindestbestand und die
  /// Packliste: Eine Beute mit Loch kann man nicht aufstellen und nicht
  /// verkaufen, und ein Lagerwert, der sie zum vollen Preis mitzählt, sagt,
  /// dass mehr dasteht, als dasteht. Was sie nach dem Flicken wieder wert
  /// ist, steht in [repairValue] daneben — geschätzt wird nichts, die Zahl
  /// ist nur umgeräumt.
  double? get value =>
      item.pricePerUnit == null ? null : item.pricePerUnit! * usable;

  /// Was das Kaputte zum vollen Preis wert wäre – null ohne Preis, 0 ohne
  /// offenen Schaden.
  ///
  /// Nicht abgeschrieben, sondern nur beiseitegestellt: Was es nach dem
  /// Flicken wert ist, weiß niemand, und eine geschätzte Abschreibung wäre
  /// eine erfundene Zahl. Darum steht es ungekürzt da.
  double? get repairValue =>
      item.pricePerUnit == null ? null : item.pricePerUnit! * inRepair;

  /// z.B. „12,5 kg"
  String get quantityLabel => AppUtils.formatQuantity(quantity, unit);
}

/// Abgleich eines Packlisten-Postens mit dem Lager.
class StockCoverage {
  final PackListEntry entry;

  /// Passender Lagerposten, null wenn es ihn nicht gibt.
  final StockBalance? balance;

  const StockCoverage({required this.entry, this.balance});

  String get label => entry.label;

  /// Benötigte Menge, null bei Werkzeug.
  double? get required => entry.quantity;

  /// Fehlt etwas? Nur beurteilbar, wenn eine Menge gebraucht wird UND der
  /// Posten im Lager geführt wird. Ein unbekannter Posten gilt nicht als
  /// Fehlmenge – die App weiß dann einfach nichts darüber.
  ///
  /// Gerechnet wird mit [StockBalance.usable], wie beim Mindestbestand:
  /// Eine kaputte Beute kann man nicht mitnehmen, und eine Packliste, die
  /// sie mitzählt, schickt einen ohne Ersatz zum Stand.
  bool get isShort {
    final brauche = required;
    final b = balance;
    if (brauche == null || b == null) return false;
    return b.usable < brauche;
  }

  bool get isUnknown => balance == null;

  /// Fehlmenge, 0 wenn genug da oder nicht beurteilbar.
  double get missing {
    if (!isShort) return 0;
    return required! - balance!.usable;
  }

  /// z.B. „20 Stk im Lager", mit Schäden „20 Stk im Lager · 4 Stk kaputt".
  String get stockLabel {
    final b = balance;
    if (b == null) return 'nicht im Lager geführt';
    if (!b.hasRepairs) return '${b.quantityLabel} im Lager';
    return '${b.quantityLabel} im Lager · '
        '${AppUtils.formatQuantity(b.inRepair, b.unit)} kaputt';
  }
}

/// Vorschlag, eine Maßnahme ins Lager zu buchen.
class StockBookingSuggestion {
  final HiveActionModel action;

  /// Lagerposten der passenden Warengruppe, aus denen gewählt wird.
  final List<StockBalance> candidates;

  /// Vorzeichenbehaftete Menge, die gebucht würde.
  final double quantity;

  final String reason;

  /// Die bereits vorhandene Buchung dieser Maßnahme, falls es eine gibt.
  ///
  /// Dann geht es nicht um eine neue Buchung, sondern um das Nachziehen
  /// einer geänderten Menge. Ohne diesen Fall bliebe eine nachträglich
  /// korrigierte Fütterung mit der alten Menge im Lager stehen.
  final StockMovementModel? existing;

  const StockBookingSuggestion({
    required this.action,
    required this.candidates,
    required this.quantity,
    required this.reason,
    this.existing,
  });

  bool get isInbound => quantity > 0;

  /// Ersetzt der Vorschlag eine frühere Buchung?
  bool get isUpdate => existing != null;

  /// Der naheliegendste Posten: der schon gebuchte, bei einer Behandlung
  /// der, dessen Name zum eingesetzten Mittel passt; sonst der einzige der
  /// Warengruppe.
  StockBalance? get preselected {
    if (candidates.isEmpty) return null;
    // Beim Nachziehen bleibt es beim Posten, auf den schon gebucht wurde.
    final frueher = existing?.itemId;
    if (frueher != null) {
      for (final k in candidates) {
        if (k.item.id == frueher) return k;
      }
    }
    final mittel = action.treatment;
    if (mittel != null && mittel.trim().isNotEmpty) {
      final gesucht = StockItemModel.normalizeName(mittel);
      for (final k in candidates) {
        if (k.item.matchKey == gesucht) return k;
      }
      for (final k in candidates) {
        if (k.item.matchKey.contains(gesucht) ||
            gesucht.contains(k.item.matchKey)) {
          return k;
        }
      }
    }
    return candidates.length == 1 ? candidates.first : null;
  }
}

/// Ein Rechnungsposten, dem ein Lagerposten zugeordnet werden konnte.
///
/// Rechnungsposten sind Freitext. Die Zuordnung über den Namen ist deshalb
/// ein Vorschlag und keine Tatsache – deswegen wird sie dem Imker gezeigt
/// und nicht stillschweigend gebucht.
class StockSaleLine {
  final InvoiceItemModel line;
  final StockBalance balance;

  const StockSaleLine({required this.line, required this.balance});

  /// Verkaufte Menge, wie sie auf der Rechnung steht.
  double get quantity => line.quantity;

  /// Reicht der Bestand? Negativ darf er werden – aber man soll es sehen.
  bool get exceedsStock => quantity > balance.quantity;

  /// Wieviel fehlt, um diese Zeile aus dem Lager zu bedienen – 0, wenn der
  /// Bestand reicht.
  ///
  /// Nicht zu verwechseln mit [StockBalance.shortfall]: das ist der Abstand
  /// zum Mindestbestand, hier geht es um diesen einen Verkauf.
  double get missingForSale {
    final fehlt = quantity - balance.quantity;
    return fehlt > 0 ? fehlt : 0;
  }

  String get label => line.description;
}

/// Vorschlag, den Verkauf einer Rechnung aus dem Lager abzubuchen.
class StockSaleSuggestion {
  final String invoiceId;
  final List<StockSaleLine> lines;

  /// Wurde diese Rechnung schon einmal gebucht? Dann geht es um das
  /// Nachziehen geänderter Posten, nicht um eine neue Buchung.
  final bool alreadyBooked;

  const StockSaleSuggestion({
    required this.invoiceId,
    required this.lines,
    this.alreadyBooked = false,
  });

  bool get isEmpty => lines.isEmpty;
}

/// Eine Zeile eines Einkaufs: welcher Posten, wieviel, zu welchem Preis.
///
/// Das Gegenstück zu [StockSaleLine], nur ohne Rätselraten: der Posten ist
/// hier ausgewählt und nicht über einen Freitext erschlossen.
///
/// Gespeichert wird so eine Zeile nicht – daraus wird eine Lagerbuchung mit
/// `purchase_id`, und die *ist* der Posten der Lieferung.
class PurchaseLine {
  final String itemId;

  /// Menge in der Einheit des Postens.
  final double quantity;

  /// Preis je Einheit, brutto, wie auf der Rechnung des Händlers. Null,
  /// wenn kein Preis dransteht – eine Beigabe, ein Werbegeschenk.
  final double? unitCost;

  final String? note;

  const PurchaseLine({
    required this.itemId,
    required this.quantity,
    this.unitCost,
    this.note,
  });

  /// Die Zeilensumme, brutto. Ohne Preis null und nicht 0: „kein Preis
  /// angegeben" ist etwas anderes als „kostet nichts".
  double? get total => unitCost == null ? null : quantity.abs() * unitCost!;
}

/// Lager: Bestände, Warnungen und Buchungen.
///
/// Der Bestand wird abgeleitet, nicht gespeichert – wie beim Saison-Stand.
/// Jede Zahl im Lager lässt sich damit auf Bewegungen zurückführen.
class StockService {
  final DatabaseService _db;
  final StockPlaceService _places;

  StockService([DatabaseService? db])
      : _db = db ?? DatabaseService(),
        _places = StockPlaceService(db);

  /// Alle Posten mit Bestand, nach Name sortiert.
  Future<List<StockBalance>> loadBalances() async {
    final items = await _db.getAllStockItems();
    final balances = await _db.getStockBalances();
    final places = await _db.getStockItemPlaces();
    final placeBalances = await _db.getStockBalancesByPlace();
    final repairs = await _db.getRepairs();
    return buildBalances(
      items: items,
      balances: balances,
      places: places,
      placeBalances: placeBalances,
      repairs: repairs,
    );
  }

  /// Ein einzelner Posten mit Bestand und seinen Orten, oder null.
  ///
  /// Dieselbe Zuordnung wie [loadBalances], nur für einen Posten: Der
  /// Posten-Bildschirm braucht die Orte, nicht das ganze Lager.
  Future<StockBalance?> loadBalance(String itemId) async {
    final item = await _db.getStockItem(itemId);
    if (item == null) return null;
    final balances = await _db.getStockBalances();
    final places = await _db.getStockItemPlaces(itemId: itemId);
    final placeBalances = await _db.getStockBalancesByPlace();
    final repairs = await _db.getRepairs(itemId: itemId);
    return buildBalances(
      items: [item],
      balances: balances,
      places: places,
      placeBalances: placeBalances,
      repairs: repairs,
    ).first;
  }

  /// Reine Zuordnung ohne Datenbank – so ist die Logik testbar.
  ///
  /// [placeBalances] kommt aus [DatabaseService.getStockBalancesByPlace]:
  /// je Posten der Bestand je Ort, der Ortsname klein geschrieben.
  ///
  /// [repairs] darf alle Schäden enthalten, auch die erledigten und die
  /// anderer Posten: Was zählt, entscheidet `RepairTally` – an einer
  /// Stelle, damit der Bildschirm und die Warnung nie auseinanderlaufen.
  static List<StockBalance> buildBalances({
    required List<StockItemModel> items,
    required Map<String, double> balances,
    List<StockItemPlaceModel> places = const [],
    Map<String, Map<String, double>> placeBalances = const {},
    List<RepairModel> repairs = const [],
  }) {
    final jePosten = <String, List<StockItemPlaceModel>>{};
    for (final zeile in places) {
      (jePosten[zeile.itemId] ??= []).add(zeile);
    }
    return [
      for (final item in items)
        StockBalance(
          item: item,
          quantity: balances[item.id] ?? 0,
          inRepair: RepairTally.openForItem(repairs, item.id),
          places: [
            for (final zeile in jePosten[item.id] ?? const [])
              PlaceStock(
                row: zeile,
                quantity: placeBalances[item.id]
                        ?[zeile.place.trim().toLowerCase()] ??
                    0,
                unit: item.unit,
                inRepair:
                    RepairTally.openAtPlace(repairs, item.id, zeile.place),
              ),
          ],
        ),
    ];
  }

  /// Was an diesem Ort liegt – leerer Ortsname heißt „ohne Ort".
  ///
  /// Eine reine Funktion: dieselbe Zahl, die der Bildschirm anzeigt, prüft
  /// [transfer]. Stünde die Rechnung an beiden Stellen, könnte der Knopf
  /// erlauben, was die Buchung abweist.
  static double availableAt(StockBalance stand, String? place) {
    final gesucht = (place ?? '').trim();
    if (gesucht.isEmpty) return stand.unplaced;
    for (final ort in stand.places) {
      if (PlaceName.sameAs(ort.place, gesucht)) return ort.quantity;
    }
    return 0;
  }

  /// Alle Orte aller Posten, die unter ihrem Mindestbestand sind – die
  /// größte Fehlmenge zuerst.
  ///
  /// Das Gegenstück zu [belowMinimum], eine Ebene tiefer: Dort geht es um
  /// „muss ich nachkaufen?", hier um „muss ich nachlegen?".
  static List<({StockBalance item, PlaceStock place})> placesBelowMinimum(
      List<StockBalance> alle) {
    final knapp = <({StockBalance item, PlaceStock place})>[];
    for (final posten in alle) {
      for (final ort in posten.placesBelowMinimum) {
        knapp.add((item: posten, place: ort));
      }
    }
    knapp.sort((a, b) => b.place.shortfall.compareTo(a.place.shortfall));
    return knapp;
  }

  /// Posten unter ihrem Mindestbestand – die größte Fehlmenge zuerst.
  static List<StockBalance> belowMinimum(List<StockBalance> alle) {
    final knapp = alle.where((b) => b.isBelowMinimum).toList()
      ..sort((a, b) => b.shortfall.compareTo(a.shortfall));
    return knapp;
  }

  /// Gesamtwert aller Posten mit hinterlegtem Preis – das Einsatzbereite.
  static double totalValue(List<StockBalance> alle) {
    var summe = 0.0;
    for (final b in alle) {
      summe += b.value ?? 0;
    }
    return summe;
  }

  /// Was an allen Posten zusammen kaputt daliegt, zum vollen Preis.
  ///
  /// Eine eigene Zahl neben [totalValue] und keine zweite Rechnung: Sonst
  /// sähe der Imker nur, dass der Lagerwert kleiner wurde, und wüsste
  /// nicht, wo die Differenz steckt.
  static double repairValue(List<StockBalance> alle) {
    var summe = 0.0;
    for (final b in alle) {
      summe += b.repairValue ?? 0;
    }
    return summe;
  }

  /// Packliste gegen das Lager prüfen.
  static List<StockCoverage> coverage(
    List<PackListEntry> packliste,
    List<StockBalance> bestand,
  ) {
    final nachName = <String, StockBalance>{
      for (final b in bestand) b.item.matchKey: b,
    };
    return [
      for (final entry in packliste)
        StockCoverage(
          entry: entry,
          balance: _findMatch(nachName, entry.label),
        ),
    ];
  }

  /// Posten über den Namen finden. Exakter Treffer zuerst, danach ein
  /// Teiltreffer – „Ameisensäure 60%" auf der Packliste und
  /// „Ameisensäure" im Lager sollen zusammenfinden.
  ///
  /// Ein leerer Name nimmt am Teiltreffer **nicht** teil: er steckt in jedem
  /// anderen Namen. Ohne diese Sperre fiele eine Rechnungszeile ohne
  /// Beschreibung dem ersten Lagerposten zu und zöge dort eine Menge ab.
  static StockBalance? _findMatch(
      Map<String, StockBalance> nachName, String gesuchterName) {
    final key = StockItemModel.normalizeName(gesuchterName);
    if (key.isEmpty) return null;
    final exakt = nachName[key];
    if (exakt != null) return exakt;
    for (final eintrag in nachName.entries) {
      if (eintrag.key.isEmpty) continue;
      if (key.contains(eintrag.key) || eintrag.key.contains(key)) {
        return eintrag.value;
      }
    }
    return null;
  }

  /// Eine Bewegung buchen. [quantity] ist vorzeichenbehaftet.
  ///
  /// [place] ist der Ort, an dem die Menge zu- oder abgeht. Steht einer da,
  /// wird der Posten an diesem Ort auch **geführt** — sonst stünde dort ein
  /// Bestand an einem Ort, den die Liste des Postens nicht kennt.
  Future<StockMovementModel> book({
    required String itemId,
    required double quantity,
    required String reason,
    DateTime? date,
    String? place,
    String? note,
    String? hiveActionId,
    String? invoiceId,
    String? purchaseId,
    String? honeyEventId,
    String? orderId,
    String? customerId,
    String? transferId,
    double? unitCost,
  }) async {
    final movement = _compose(
      itemId: itemId,
      quantity: quantity,
      reason: reason,
      date: date,
      place: place,
      note: note,
      hiveActionId: hiveActionId,
      invoiceId: invoiceId,
      purchaseId: purchaseId,
      honeyEventId: honeyEventId,
      orderId: orderId,
      customerId: customerId,
      transferId: transferId,
      unitCost: unitCost,
    );
    await _db.insertStockMovement(movement);
    await _places.ensure(itemId, movement.place);
    FeedbackService.logUserAction('Lagerbewegung gebucht', context: {
      'grund': reason,
      'menge': quantity.toString(),
      if (movement.place != null) 'ort': movement.place!,
    });
    return movement;
  }

  /// Eine Buchung zusammenstellen, ohne sie zu schreiben.
  ///
  /// Dieselbe Stelle für [book] und [transfer]: die Umlagerung braucht
  /// **beide** Hälften, bevor die erste in die Datenbank geht. Ein leerer
  /// Ort heißt „ohne Ort" und wird zu `null` – sonst gäbe es zwei
  /// Schreibweisen für dasselbe.
  static StockMovementModel _compose({
    required String itemId,
    required double quantity,
    required String reason,
    DateTime? date,
    String? place,
    String? note,
    String? hiveActionId,
    String? invoiceId,
    String? purchaseId,
    String? honeyEventId,
    String? orderId,
    String? customerId,
    String? transferId,
    double? unitCost,
  }) {
    final ort = (place ?? '').trim();
    return StockMovementModel(
      id: const Uuid().v4(),
      itemId: itemId,
      date: date ?? DateTime.now(),
      quantity: quantity,
      reason: reason,
      place: ort.isEmpty ? null : ort,
      note: note,
      hiveActionId: hiveActionId,
      invoiceId: invoiceId,
      purchaseId: purchaseId,
      honeyEventId: honeyEventId,
      orderId: orderId,
      customerId: customerId,
      transferId: transferId,
      unitCost: unitCost,
      createdAt: DateTime.now(),
    );
  }

  /// Material von einem Ort an einen anderen umlagern.
  ///
  /// Das sind **zwei** Buchungen über dieselbe Menge – ein Abgang am alten
  /// Ort, ein Zugang am neuen – mit derselben Kennung. Damit bleibt der
  /// Gesamtbestand gleich, nur der Bestand je Ort ändert sich, und die
  /// Umlagerung lässt sich als ein Vorgang zurücknehmen.
  ///
  /// [from] null heißt „ohne Ort": der Weg, Bestand aus der Zeit vor Build
  /// 64 zu verorten.
  ///
  /// Gibt die Kennung der Umlagerung zurück. Abgewiesen wird als
  /// gescheiterte Future, nicht mit einem Wurf beim Aufruf – wie bei
  /// [bookShelfWithdrawal].
  Future<String> transfer({
    required String itemId,
    required String? from,
    required String to,
    required double quantity,
    DateTime? date,
    String? note,
  }) async {
    final her = (from ?? '').trim();
    final hin = to.trim();
    if (quantity <= 0) {
      throw ArgumentError('Eine Umlagerung über 0 ist keine Umlagerung.');
    }
    if (hin.isEmpty) {
      throw ArgumentError('Wohin soll es? Ein Ziel fehlt.');
    }
    if (PlaceName.sameAs(her, hin)) {
      throw ArgumentError('Her und hin ist derselbe Ort.');
    }

    // Umlagern heißt tragen: Was nicht dort liegt, kann man nicht von dort
    // wegtragen. Ein Zugang gehört an die andere Stelle — darum hier eine
    // Absage und keine stillschweigend negative Menge am Herkunftsort.
    final stand = await loadBalance(itemId);
    if (stand == null) {
      throw ArgumentError('Diesen Posten gibt es nicht mehr.');
    }
    final verfuegbar = availableAt(stand, her);
    if (quantity - verfuegbar > 0.0001) {
      throw ArgumentError(her.isEmpty
          ? 'Ohne Ort liegen nur '
              '${AppUtils.formatQuantity(verfuegbar, stand.unit)}.'
          : 'In „$her“ liegen nur '
              '${AppUtils.formatQuantity(verfuegbar, stand.unit)}.');
    }

    final kennung = const Uuid().v4();
    final wann = date ?? DateTime.now();
    final abgang = _compose(
      itemId: itemId,
      quantity: -quantity,
      reason: StockReasons.transfer,
      date: wann,
      // Leer heißt „ohne Ort“; zu null gemacht wird das in [_compose],
      // damit die Regel nicht zweimal dasteht.
      place: her,
      note: note ?? 'umgelagert nach $hin',
      transferId: kennung,
    );
    final zugang = _compose(
      itemId: itemId,
      quantity: quantity,
      reason: StockReasons.transfer,
      date: wann,
      place: hin,
      note: note ?? (her.isEmpty ? 'verortet' : 'umgelagert aus $her'),
      transferId: kennung,
    );
    // Beide Hälften in einem Schritt: allein stehend würde der Abgang
    // Material verschwinden lassen, das noch im Regal liegt.
    await _db.insertStockMovements([abgang, zugang]);
    await _places.ensure(itemId, zugang.place);
    FeedbackService.logUserAction('Material umgelagert', context: {
      'menge': quantity.toString(),
      'her': her.isEmpty ? 'ohne Ort' : her,
      'hin': hin,
    });
    return kennung;
  }

  /// Bestand auf einen gezählten Wert setzen – Inventur.
  ///
  /// Gebucht wird die Differenz, nicht der Zielwert: Die Historie bleibt
  /// damit lückenlos und der alte Bestand nachvollziehbar.
  Future<StockMovementModel?> takeInventory({
    required String itemId,
    required double countedQuantity,
    String? note,
  }) async {
    final bestaende = await _db.getStockBalances();
    final aktuell = bestaende[itemId] ?? 0;
    final differenz = countedQuantity - aktuell;
    // Ohne Abweichung gibt es nichts zu buchen.
    if (differenz.abs() < 0.0001) return null;
    return book(
      itemId: itemId,
      quantity: differenz,
      reason: StockReasons.correction,
      note: note ?? 'Inventur',
    );
  }

  /// Soll diese Maßnahme ins Lager gebucht werden?
  ///
  /// Null, wenn die Maßnahme keine Menge hat, es keine passende Warengruppe
  /// gibt oder die Maßnahme schon gebucht wurde. Auch null, wenn für die
  /// Warengruppe noch kein Posten angelegt ist – dann gibt es nichts zu
  /// wählen, und ein Dialog wäre nur im Weg.
  Future<StockBookingSuggestion?> suggestBooking(
      HiveActionModel action) async {
    final menge = action.amount;
    if (menge == null || menge <= 0) return null;

    final kategorie = StockCategories.forActionType(action.type);
    if (kategorie == null) return null;

    final alle = await loadBalances();
    final kandidaten = alle
        .where((b) => b.item.category == kategorie)
        .toList(growable: false);
    if (kandidaten.isEmpty) return null;

    // Ernte füllt das Lager, alles andere zehrt daran.
    final vorzeichen = action.type == HiveActionTypes.harvest ? 1 : -1;
    final signierteMenge = menge * vorzeichen;

    final bereitsGebucht = await _db.getStockMovementsForAction(action.id);
    if (bereitsGebucht.isNotEmpty) {
      // Schon gebucht. Stimmt die Menge noch, gibt es nichts zu fragen.
      // Weicht sie ab, weil die Maßnahme nachträglich geändert wurde, soll
      // die Buchung nachziehen können – sonst steht im Lager eine Zahl,
      // die ihrer eigenen Quelle widerspricht.
      final vorhanden = bereitsGebucht.first;
      final summe = bereitsGebucht.fold<double>(0, (a, b) => a + b.quantity);
      if ((summe - signierteMenge).abs() < 0.0001) return null;
      return StockBookingSuggestion(
        action: action,
        candidates: kandidaten,
        quantity: signierteMenge,
        reason: StockReasons.forActionType(action.type),
        existing: vorhanden,
      );
    }

    return StockBookingSuggestion(
      action: action,
      candidates: kandidaten,
      quantity: signierteMenge,
      reason: StockReasons.forActionType(action.type),
    );
  }

  /// Rechnungsposten den Glas-Posten im Lager zuordnen.
  ///
  /// Reine Funktion ohne Datenbank. Zugeordnet wird über den Namen, mit
  /// demselben Abgleich wie bei der Packliste: exakt, sonst Teiltreffer.
  /// Was nicht passt, bleibt außen vor – geraten wird nicht.
  static List<StockSaleLine> matchInvoiceLines(
    List<InvoiceItemModel> items,
    List<StockBalance> bestand,
  ) {
    final nachName = <String, StockBalance>{
      for (final b in bestand) b.item.matchKey: b,
    };
    final treffer = <StockSaleLine>[];
    for (final zeile in items) {
      if (zeile.quantity <= 0) continue;
      final posten = _findMatch(nachName, zeile.description);
      if (posten == null) continue;
      treffer.add(StockSaleLine(line: zeile, balance: posten));
    }
    return treffer;
  }

  /// Soll der Verkauf dieser Rechnung ins Lager gebucht werden?
  ///
  /// Null, wenn sich kein Posten zuordnen ließ oder die Rechnung schon mit
  /// genau diesen Mengen gebucht ist. Nur Honig und Gläser werden
  /// angeboten – eine Rechnung über Arbeitszeit mindert kein Lager.
  Future<StockSaleSuggestion?> suggestSale({
    required String invoiceId,
    required List<InvoiceItemModel> items,
  }) async {
    final alle = await loadBalances();
    final verkaeuflich = alle
        .where((b) =>
            b.item.category == StockCategories.honey ||
            b.item.category == StockCategories.jars)
        .toList(growable: false);
    final zeilen = matchInvoiceLines(items, verkaeuflich);
    if (zeilen.isEmpty) return null;

    final gebucht = await _db.getStockMovementsForInvoice(invoiceId);
    if (gebucht.isNotEmpty) {
      // Stimmen die gebuchten Mengen noch mit der Rechnung überein, gibt
      // es nichts zu fragen.
      final gebuchtJePosten = <String, double>{};
      for (final b in gebucht) {
        gebuchtJePosten[b.itemId] =
            (gebuchtJePosten[b.itemId] ?? 0) + b.quantity;
      }
      final sollJePosten = <String, double>{};
      for (final z in zeilen) {
        sollJePosten[z.balance.item.id] =
            (sollJePosten[z.balance.item.id] ?? 0) - z.quantity;
      }
      var gleich = gebuchtJePosten.length == sollJePosten.length;
      if (gleich) {
        for (final e in sollJePosten.entries) {
          final ist = gebuchtJePosten[e.key];
          if (ist == null || (ist - e.value).abs() > 0.0001) {
            gleich = false;
            break;
          }
        }
      }
      if (gleich) return null;
      return StockSaleSuggestion(
          invoiceId: invoiceId, lines: zeilen, alreadyBooked: true);
    }

    return StockSaleSuggestion(invoiceId: invoiceId, lines: zeilen);
  }

  /// Verkauf einer Rechnung buchen.
  ///
  /// Frühere Buchungen derselben Rechnung weichen den neuen, damit eine
  /// nachträglich geänderte Rechnung nicht doppelt zählt.
  Future<void> bookSale({
    required String invoiceId,
    required List<StockSaleLine> lines,
    required DateTime date,
  }) async {
    await _db.deleteStockMovementsForInvoice(invoiceId);
    for (final z in lines) {
      await book(
        itemId: z.balance.item.id,
        quantity: -z.quantity,
        reason: StockReasons.sale,
        date: date,
        note: z.label,
        invoiceId: invoiceId,
      );
    }
  }

  /// Die Posten eines Einkaufs buchen.
  ///
  /// Wie [bookSale], nur in die andere Richtung: frühere Buchungen desselben
  /// Einkaufs weichen den neuen, damit eine nachträglich geänderte Menge
  /// nicht doppelt im Bestand landet.
  ///
  /// Zeilen ohne Menge werden übersprungen – eine leere Zeile im Editor ist
  /// kein Zugang über 0. Gebucht wird der Betrag der Menge: der Grund
  /// „Zugang" zählt nach oben, eine negative Zahl wäre ein Tippfehler und
  /// keine Rückgabe (die führt die App nicht).
  /// [place] ist der Ort, an dem die Lieferung ankommt — **einer für die
  /// ganze Fuhre**. Material kommt in einem Schwung an und wird danach
  /// verteilt; das Verteilen ist eine Umlagerung ([transfer]) und keine
  /// zweite Angabe an jeder Zeile des Belegs.
  Future<void> bookPurchase({
    required String purchaseId,
    required List<PurchaseLine> lines,
    required DateTime date,
    String? place,
  }) async {
    await _db.deleteStockMovementsForPurchase(purchaseId);
    for (final z in lines) {
      if (z.quantity == 0) continue;
      await book(
        itemId: z.itemId,
        quantity: z.quantity.abs(),
        reason: StockReasons.purchase,
        date: date,
        place: place,
        note: z.note,
        purchaseId: purchaseId,
        unitCost: z.unitCost,
      );
    }
  }

  /// Entnahme am Regal: Material geht heraus, nie herein.
  ///
  /// Die Richtung steht **hier** und nicht am Bildschirm. Am Regal wird
  /// entnommen; der Zugang läuft über die Lieferung, mit Beleg und Preis.
  /// Würde er auch hier gebucht, stünde derselbe Karton zweimal im Bestand —
  /// und dagegen hilft keine Sorgfalt am Gerät, nur eine Regel an einer
  /// Stelle.
  ///
  /// Eine Menge von 0 oder weniger wird abgewiesen statt gebucht: Eine
  /// Buchung über nichts steht später im Verlauf und sagt nichts, und eine
  /// negative Zahl wäre eine Rückgabe — die führt die App nicht.
  ///
  /// `async`, damit die Abweisung als gescheiterte Future kommt und nicht
  /// schon beim Aufruf fliegt: Ein Rückgabewert `Future` und ein Wurf davor
  /// sind zwei Wege für denselben Fehler.
  /// Der Ort steht seit Build 64 in der **Spalte** und nicht mehr in der
  /// Notiz: Daraus ergibt sich der Bestand je Ort. In der Notiz stünde er
  /// zweimal, und beim Umbenennen des Ortes liefe die eine Fassung der
  /// anderen hinterher.
  Future<StockMovementModel> bookShelfWithdrawal({
    required String itemId,
    required double quantity,
    required String place,
  }) async {
    if (quantity <= 0) {
      throw ArgumentError('Eine Entnahme über 0 ist keine Entnahme.');
    }
    return book(
      itemId: itemId,
      quantity: -quantity,
      reason: StockReasons.consumption,
      place: place,
      note: 'Entnahme am Regal',
    );
  }

  /// Buchung einer Maßnahme übernehmen.
  Future<void> bookFromAction({
    required HiveActionModel action,
    required String itemId,
    required double quantity,
  }) async {
    // Eine frühere Buchung derselben Maßnahme weicht der neuen, sonst zählt
    // eine nachträglich geänderte Menge doppelt.
    await _db.deleteStockMovementsForAction(action.id);
    await book(
      itemId: itemId,
      quantity: quantity,
      reason: StockReasons.forActionType(action.type),
      date: action.date,
      note: action.typeLabel,
      hiveActionId: action.id,
    );
  }
}
