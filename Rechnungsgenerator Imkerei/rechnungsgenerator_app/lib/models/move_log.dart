import 'hive_action_model.dart';
import 'hive_model.dart';
import 'move_place.dart';

/// Ein Umzug im Wanderbuch: welches Volk, wann, von wo nach wo.
class MoveEntry {
  final HiveModel hive;
  final HiveActionModel action;

  /// Woher das Volk kam. `null` bei Umzügen aus Build 84.
  final MovePlace? from;

  /// Wohin es ging. `null`, wenn es sich nicht ablesen lässt — siehe
  /// [MoveLog.chain].
  final MovePlace? to;

  const MoveEntry({
    required this.hive,
    required this.action,
    this.from,
    this.to,
  });

  DateTime get date => action.date;

  /// Die eigene Notiz des Imkers zu diesem Umzug.
  String get note => (action.note ?? '').trim();

  /// „Zuhause · Reihe 1 · Nr. 3 → Heidkamp · Reihe 2 · Nr. 1"
  ///
  /// Was nicht dasteht, wird nicht erfunden: Fehlt eine Seite, steht dort
  /// ein Fragezeichen und nicht der nächstbeste Stand.
  String get label => '${from?.label ?? '?'} → ${to?.label ?? '?'}';

  /// Betrifft dieser Umzug den Stand [name] – als Herkunft oder als Ziel?
  bool touches(String name) {
    final gesucht = name.trim().toLowerCase();
    if (gesucht.isEmpty) return false;
    return from?.location.trim().toLowerCase() == gesucht ||
        to?.location.trim().toLowerCase() == gesucht;
  }
}

/// Das Wanderbuch: die Umzüge, die an den Völkern stehen, in eine Reihe
/// gebracht.
///
/// **Das Ziel wird nicht gespeichert, sondern abgelesen.** Wo ein Volk nach
/// einem Umzug stand, ist die Herkunft seines nächsten Umzugs; beim letzten
/// ist es der Platz, an dem es heute steht. Eine eigene Zielspalte wäre
/// dieselbe Angabe ein zweites Mal — und falsch, sobald jemand den Stand von
/// Hand im Blatt ändert.
class MoveLog {
  MoveLog._();

  /// Die Umzüge **eines** Volkes, der älteste zuerst.
  ///
  /// [actions] darf alle Maßnahmen des Volkes enthalten; was kein Umzug ist,
  /// fällt heraus.
  static List<MoveEntry> chain({
    required HiveModel hive,
    required Iterable<HiveActionModel> actions,
  }) {
    final umzuege = actions
        .where((a) => a.hiveId == hive.id && a.type == HiveActionTypes.moved)
        .toList();

    // Der älteste zuerst: Die Kette liest jeweils die Herkunft des nächsten
    // als Ziel, und dafür muss die Reihenfolge die des Jahres sein. Bei
    // gleichem Tag entscheidet, wann der Eintrag angelegt wurde — zwei
    // Umzüge am selben Tag sind am Stand nacheinander passiert.
    umzuege.sort((a, b) {
      final nachTag = a.date.compareTo(b.date);
      if (nachTag != 0) return nachTag;
      final nachAnlage = a.createdAt.compareTo(b.createdAt);
      if (nachAnlage != 0) return nachAnlage;
      return a.id.compareTo(b.id);
    });

    final heute = MovePlace.ofHive(hive);
    return [
      for (var i = 0; i < umzuege.length; i++)
        MoveEntry(
          hive: hive,
          action: umzuege[i],
          from: umzuege[i].origin,
          // Der letzte Umzug endet dort, wo das Volk jetzt steht. Bei allen
          // davor steht das Ziel in der nächsten Zeile — fehlt dort die
          // Herkunft (Build 84), bleibt das Ziel offen.
          to: i == umzuege.length - 1 ? heute : umzuege[i + 1].origin,
        ),
    ];
  }

  /// Die Umzüge **aller** Völker, der neueste zuerst.
  ///
  /// Für das Wanderbuch: Dort liest man von oben, und oben steht, was
  /// zuletzt gefahren wurde.
  static List<MoveEntry> forAll({
    required Iterable<HiveModel> hives,
    required Iterable<HiveActionModel> actions,
  }) {
    // Was ein Umzug ist, entscheidet [chain] – hier wird nur nach Volk
    // einsortiert. Dieselbe Prüfung zweimal hinzuschreiben hieße, sie beim
    // nächsten Mal nur an einer Stelle zu ändern.
    final jeVolk = <String, List<HiveActionModel>>{};
    for (final a in actions) {
      (jeVolk[a.hiveId] ??= []).add(a);
    }

    final alle = <MoveEntry>[];
    for (final volk in hives) {
      final eigene = jeVolk[volk.id];
      if (eigene == null) continue;
      alle.addAll(chain(hive: volk, actions: eigene));
    }

    alle.sort((a, b) {
      final nachTag = b.date.compareTo(a.date);
      if (nachTag != 0) return nachTag;
      return b.action.createdAt.compareTo(a.action.createdAt);
    });
    return alle;
  }

  /// Wo ein Volk an einem bestimmten Tag stand.
  ///
  /// Abgelesen aus der Umzugskette, nicht gespeichert: Der Platz vor einem
  /// Umzug ist dessen Herkunft. Gesucht wird darum der **erste Umzug ab
  /// diesem Tag** – seine Herkunft ist der Platz. Gab es danach keinen Umzug
  /// mehr, steht das Volk noch dort, wo es heute steht.
  ///
  /// Ein Umzug **am** gesuchten Tag zählt als danach: Am Stand wird erst
  /// gearbeitet und dann gefahren, nicht umgekehrt. Die Uhrzeit des Umzugs
  /// bleibt außen vor, weil der gesuchte Tag bei 0 Uhr anfängt: Ein Umzug
  /// vom selben Tag liegt damit nie davor, ganz gleich, wann er eingetragen
  /// wurde.
  ///
  /// `null` heißt: Es lässt sich nicht ablesen. Der nächste Umzug stammt aus
  /// Build 84 und hat keine Herkunft. Nicht „ohne Stand" – das wäre eine
  /// Behauptung über einen Platz, von dem nichts dasteht.
  static MovePlace? placeAt({
    required HiveModel hive,
    required Iterable<HiveActionModel> actions,
    required DateTime date,
  }) {
    final tag = DateTime(date.year, date.month, date.day);
    for (final e in chain(hive: hive, actions: actions)) {
      if (!e.date.isBefore(tag)) return e.from;
    }
    return MovePlace.ofHive(hive);
  }

  /// Die Jahre, in denen gefahren wurde – das jüngste zuerst.
  static List<int> years(Iterable<MoveEntry> entries) {
    final jahre = {for (final e in entries) e.date.year}.toList();
    jahre.sort((a, b) => b.compareTo(a));
    return jahre;
  }

  /// Die Stände, die in den Umzügen vorkommen – als Herkunft oder als Ziel.
  static List<String> apiaries(Iterable<MoveEntry> entries) {
    final namen = <String>{};
    for (final e in entries) {
      if (e.from?.hasApiary == true) namen.add(e.from!.location.trim());
      if (e.to?.hasApiary == true) namen.add(e.to!.location.trim());
    }
    final liste = namen.toList();
    liste.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return liste;
  }
}
