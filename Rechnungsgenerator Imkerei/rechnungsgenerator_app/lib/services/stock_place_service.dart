import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';

/// Die Orte eines Lagerpostens: anlegen, ändern, wegnehmen, ordnen.
///
/// Hier stehen die Regeln darüber, **wo ein Posten geführt wird** — nicht
/// die Bestände: die rechnet [StockService] aus den Buchungen. Und nicht
/// die Orte selbst: die pflegt `PlaceService`.
///
/// Dieser Dienst kennt `PlaceService` mit Absicht nicht. Der gewählte Ort
/// kommt als [PlaceModel] herein, aus der Auswahl, die ohnehin nur Orte
/// zeigt, an denen etwas liegen kann. So bleibt die Abhängigkeit in einer
/// Richtung: `PlaceService` ruft hier [fold] auf, wenn zwei Orte
/// zusammengelegt werden.
class StockPlaceService {
  final DatabaseService _db;

  StockPlaceService([DatabaseService? db]) : _db = db ?? DatabaseService();

  // ── Lesen ──────────────────────────────────────────────────────

  /// Die Orte eines Postens in ihrer Reihenfolge, oder alle.
  Future<List<StockItemPlaceModel>> all({String? itemId}) =>
      _db.getStockItemPlaces(itemId: itemId);

  // Die belegten Fachnummern eines Ortes stehen nicht hier, sondern in
  // `PlaceService.usedNumbers`: Dort werden Eimer **und** Material in
  // einer Abfrage gezählt, denn in Fach 1 steht entweder das eine oder das
  // andere. Zwei Listen nebeneinander würden die Hälfte verschweigen.

  // ── Schreiben ──────────────────────────────────────────────────

  /// Einen Ort am Posten anlegen oder ändern. Null heißt: ging.
  ///
  /// [id] null legt an, sonst wird diese Zeile geändert. [number] ist das
  /// Fach, [minimum] der Mindestbestand an diesem Ort — beide freiwillig,
  /// und beide gehen mit `null` wieder weg.
  Future<String?> save({
    required String itemId,
    String? id,
    required PlaceModel ort,
    int? number,
    double? minimum,
  }) async {
    final problem = pruefe(ort: ort, number: number, minimum: minimum);
    if (problem != null) return problem;

    final vorhandene = await all(itemId: itemId);
    final doppelt = vorhandene.firstWhere(
      (z) => PlaceName.sameAs(z.place, ort.name) && z.id != id,
      orElse: () => _keine,
    );
    if (doppelt != _keine) {
      return 'Der Posten wird in „${doppelt.place}" schon geführt. Ändere '
          'dort den Mindestbestand, statt den Ort zweimal einzutragen.';
    }

    if (id == null) {
      final reihe = vorhandene.isEmpty
          ? 0
          : vorhandene.map((z) => z.sortOrder).reduce((a, b) => a > b ? a : b) +
              1;
      await _db.insertStockItemPlace(StockItemPlaceModel(
        id: const Uuid().v4(),
        itemId: itemId,
        place: ort.name,
        placeNumber: number,
        minQuantity: minimum,
        sortOrder: reihe,
        createdAt: DateTime.now(),
      ));
      FeedbackService.log('📦 Posten-Ort angelegt: „${ort.name}"');
      return null;
    }

    final alt = vorhandene.firstWhere((z) => z.id == id, orElse: () => _keine);
    if (alt == _keine) return 'Diesen Ort gibt es am Posten nicht mehr.';
    await _db.updateStockItemPlace(alt.copyWith(
      place: ort.name,
      placeNumber: number,
      numberLoeschen: number == null,
      minQuantity: minimum,
      minimumLoeschen: minimum == null,
      updatedAt: DateTime.now(),
    ));
    return null;
  }

  /// Was einem Posten-Ort im Weg steht, oder null.
  ///
  /// Eine reine Funktion, damit die Regel ohne Datenbank prüfbar ist.
  static String? pruefe({
    required PlaceModel ort,
    int? number,
    double? minimum,
  }) {
    if (ort.name.trim().isEmpty) return 'Ein Ort braucht einen Namen.';
    if (!ort.stores) {
      return 'Am ${PlaceFlows.label(ort.flow)} liegt nichts: Dort wird '
          'gearbeitet. Wähle einen Ort, an dem etwas liegt.';
    }
    if (number != null && number < 1) return 'Gezählt wird ab 1.';
    if (minimum != null && minimum < 0) {
      return 'Ein Mindestbestand unter 0 wäre keine Grenze.';
    }
    return null;
  }

  /// Dafür sorgen, dass der Posten an diesem Ort geführt wird.
  ///
  /// Wird beim Buchen gerufen: Liegt nach einer Lieferung etwas an einem
  /// Ort, muss der Ort in der Liste des Postens stehen — sonst stünde dort
  /// ein Bestand an einem Ort, den die Liste nicht kennt.
  ///
  /// Prüft **nicht**, ob am Ort etwas liegen darf: Das entscheidet die
  /// Auswahl, aus der gebucht wurde. Hier nachträglich abzuweisen hieße,
  /// eine Buchung zu nehmen und ihren Ort wegzuwerfen.
  Future<void> ensure(String itemId, String? place) async {
    final name = (place ?? '').trim();
    if (name.isEmpty) return;
    final vorhandene = await all(itemId: itemId);
    if (vorhandene.any((z) => PlaceName.sameAs(z.place, name))) return;
    final reihe = vorhandene.isEmpty
        ? 0
        : vorhandene.map((z) => z.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
    await _db.insertStockItemPlace(StockItemPlaceModel(
      id: const Uuid().v4(),
      itemId: itemId,
      place: name,
      sortOrder: reihe,
      createdAt: DateTime.now(),
    ));
  }

  /// Einen Ort vom Posten nehmen. Null heißt: ging.
  ///
  /// Nur, wenn dort nichts mehr liegt: Sonst verschwände ein Bestand aus
  /// der Liste, der weiter in den Buchungen steht — und tauchte beim
  /// nächsten Blick als „ohne Ort" wieder auf.
  Future<String?> remove(
    StockItemPlaceModel zeile, {
    required double bestand,
  }) async {
    if (bestand.abs() > 0.0001) {
      // Die Zahl ohne Einheit: Dieser Dienst kennt den Posten nicht, und
      // eine erfundene Einheit wäre schlimmer als keine.
      return 'In „${zeile.place}" liegen noch '
          '${AppUtils.formatNumber(bestand)}. Erst umlagern oder ausbuchen, '
          'dann den Ort wegnehmen.';
    }
    await _db.deleteStockItemPlace(zeile.id);
    return null;
  }

  /// Nach dem Zusammenlegen zweier Orte: doppelte Zeilen zu einer machen.
  ///
  /// Wird ein Ort auf den Namen eines anderen umbenannt, schreibt
  /// [NameListService.rename] beide Zeilen eines Postens auf denselben
  /// Namen um. Danach steht der Posten zweimal am selben Ort.
  ///
  /// Zusammengelegt wird so: Die **Mindestbestände werden addiert** — wenn
  /// 200 im Keller und 100 in der Scheune liegen sollten und die Scheune
  /// jetzt der Keller ist, sollen dort 300 liegen. Das **Fach** ist das
  /// erste, das eines hat. Übrig bleibt die Zeile, die vorn stand.
  Future<int> fold(String place) async {
    final name = place.trim();
    if (name.isEmpty) return 0;
    final alle = await all();
    final jePosten = <String, List<StockItemPlaceModel>>{};
    for (final zeile in alle) {
      if (!PlaceName.sameAs(zeile.place, name)) continue;
      (jePosten[zeile.itemId] ??= []).add(zeile);
    }

    var zusammengelegt = 0;
    for (final gruppe in jePosten.values) {
      if (gruppe.length < 2) continue;
      gruppe.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      final bleibt = gruppe.first;
      double? summe;
      int? fach = bleibt.placeNumber;
      for (final zeile in gruppe) {
        final mindest = zeile.minQuantity;
        if (mindest != null) summe = (summe ?? 0) + mindest;
        fach ??= zeile.placeNumber;
      }
      await _db.updateStockItemPlace(bleibt.copyWith(
        place: name,
        placeNumber: fach,
        numberLoeschen: fach == null,
        minQuantity: summe,
        minimumLoeschen: summe == null,
        updatedAt: DateTime.now(),
      ));
      for (final zeile in gruppe.skip(1)) {
        await _db.deleteStockItemPlace(zeile.id);
        zusammengelegt++;
      }
    }
    if (zusammengelegt > 0) {
      FeedbackService.log(
          '📦 $zusammengelegt doppelte Posten-Orte in „$name" zusammengelegt');
    }
    return zusammengelegt;
  }

  /// Die Zeile, die „es gibt keine" bedeutet — statt `firstWhere` ohne
  /// `orElse`, das wirft, oder `firstOrNull`, das es hier nicht gibt
  /// (`package:collection` ist keine Abhängigkeit).
  static final StockItemPlaceModel _keine = StockItemPlaceModel(
    id: '',
    itemId: '',
    place: '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
  );
}
