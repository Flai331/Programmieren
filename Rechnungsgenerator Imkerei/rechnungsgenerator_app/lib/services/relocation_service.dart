import 'package:uuid/uuid.dart';

import '../models/hive_action_model.dart';
import '../models/hive_model.dart';
import '../models/hive_move.dart';
import '../models/move_place.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';

/// Was mit einem Volk beim Umsetzen geschehen soll.
///
/// Die Nummer steht hier einzeln und nicht am Ziel: Beim Umsetzen mehrerer
/// Völker bekommt jedes seine eigene, und jede lässt sich von Hand ändern.
class HiveMovePlan {
  final HiveModel hive;

  /// Die Nummer, die das Volk am Zielplatz bekommen soll. `null` heißt: die
  /// alte bleibt stehen — auch wenn sie dort schon vergeben ist. Dann steht
  /// sie am Stand rot, und das ist richtig: geraten wird nichts.
  final int? number;

  const HiveMovePlan({required this.hive, this.number});

  HiveMovePlan withNumber(int? neu) => HiveMovePlan(hive: hive, number: neu);
}

/// Völker umsetzen — einzeln oder mehrere auf einmal.
///
/// Umsetzen heißt: Standort, Aufstellungsort und Nummer ändern **und** eine
/// Maßnahme [HiveActionTypes.moved] am Volk hinterlassen. Ohne die wäre der
/// Umzug spurlos: Der neue Platz steht am Volk, der alte nirgends.
class RelocationService {
  final DatabaseService _db;

  RelocationService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Was die Völker am Zielplatz für Nummern bekommen sollen.
  ///
  /// Fortlaufend hinter der höchsten, die dort steht — in der Reihenfolge,
  /// in der die Völker übergeben werden. Völker, die **schon** an diesem
  /// Platz stehen, behalten ihre Nummer: Sie ziehen nicht um, sie stehen
  /// bereits da, und eine neue Zahl wäre eine Umnummerierung, die niemand
  /// verlangt hat.
  Future<List<HiveMovePlan>> plan({
    required List<HiveModel> hives,
    String? location,
    String? position,
  }) async {
    final ort = (location ?? '').trim();
    final platz = (position ?? '').trim();

    final bleiben = <HiveMovePlan>[];
    final ziehen = <HiveModel>[];
    for (final volk in hives) {
      final schonDa = (volk.location ?? '').trim().toLowerCase() ==
              ort.toLowerCase() &&
          (volk.position ?? '').trim().toLowerCase() == platz.toLowerCase();
      if (schonDa) {
        bleiben.add(HiveMovePlan(hive: volk, number: volk.number));
      } else {
        ziehen.add(volk);
      }
    }

    // Die nächste freie Nummer am Ziel – aus derselben Stelle, die auch
    // beim Anlegen eines Volkes zählt. Die Umziehenden stehen noch nicht
    // dort und können die Zählung darum nicht hochtreiben.
    final erste =
        await _db.getNextHiveNumber(location: ort, position: platz);
    final nummern = HiveMove.numbersFrom(erste, ziehen.length);

    final geplant = <HiveMovePlan>[];
    for (var i = 0; i < ziehen.length; i++) {
      geplant.add(HiveMovePlan(hive: ziehen[i], number: nummern[i]));
    }
    // In der Reihenfolge, in der sie hereinkamen – die Liste auf dem Schirm
    // soll sich beim Wechsel des Ziels nicht umsortieren.
    return [
      for (final volk in hives)
        geplant.followedBy(bleiben).firstWhere((p) => p.hive.id == volk.id),
    ];
  }

  /// Setzt die geplanten Völker um und legt je Volk die Spur-Maßnahme an.
  ///
  /// Gibt zurück, wie viele wirklich umgezogen sind. Ein Volk, an dem sich
  /// nichts ändert, wird übersprungen — weder geschrieben noch vermerkt.
  Future<int> apply({
    required List<HiveMovePlan> plans,
    String? location,
    String? position,
    String? note,
    DateTime? date,
  }) async {
    final wann = date ?? DateTime.now();
    final eigene = (note ?? '').trim();
    var bewegt = 0;

    for (final plan in plans) {
      final volk = plan.hive;
      if (!HiveMove.changesAnything(
        volk,
        location: location,
        position: position,
        number: plan.number,
      )) {
        continue;
      }

      // Woher das Volk kam, wird gelesen, **bevor** der neue Platz
      // geschrieben wird: danach steht am Volk nur noch das Ziel.
      final her = MovePlace.ofHive(volk);

      await _db.updateHive(volk.copyWith(
        location: (location ?? '').trim(),
        position: (position ?? '').trim(),
        // Keine Nummer heißt „die alte bleibt": [HiveModel.copyWith] liest
        // ein fehlendes Feld als „unverändert". Hier noch einmal auf die
        // alte zurückzufallen wäre dieselbe Regel ein zweites Mal.
        number: plan.number,
        updatedAt: wann,
      ));

      await _db.insertHiveAction(HiveActionModel(
        id: const Uuid().v4(),
        hiveId: volk.id,
        date: wann,
        type: HiveActionTypes.moved,
        // Die Herkunft in eigene Spalten, die Notiz bleibt die Notiz: Das
        // Wanderbuch braucht Stand und Nummer einzeln, und aus einem Satz
        // ließen sie sich nur erraten.
        fromLocation: her.location,
        fromPosition: her.position,
        fromNumber: her.number,
        note: eigene.isEmpty ? null : eigene,
        createdAt: DateTime.now(),
      ));
      bewegt += 1;
    }

    if (bewegt > 0) {
      FeedbackService.log('🐝 $bewegt Völker umgesetzt');
    }
    return bewegt;
  }
}
