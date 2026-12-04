import '../models/models.dart';

/// Ein Volk mit seinem Stand am Ende eines Jahres.
class HiveWeightRow {
  final HiveModel hive;

  /// Die jüngste Wiegung **des Jahres** – null, wenn das Volk im Jahr nicht
  /// auf die Waage kam.
  final HiveActionModel? weighing;

  /// Das Ziel für die Art dieses Volkes – null, wenn keines dasteht.
  final double? targetKg;

  const HiveWeightRow({
    required this.hive,
    required this.weighing,
    required this.targetKg,
  });

  double? get kg => weighing?.amount;

  /// Lag das Volk am Ziel? Null heißt: Das lässt sich nicht sagen, weil die
  /// Wiegung oder das Ziel fehlt. Nicht „nein" – ein fehlendes Ziel ist
  /// kein verfehltes.
  bool? get reached {
    final fehlt = HiveWeighing.missing(kg, targetKg);
    return fehlt == null ? null : fehlt <= 0;
  }
}

/// Das Stockgewicht eines Jahres über alle Völker.
///
/// Gerechnet wird aus den Wiegungen, nicht gespeichert. Je Volk zählt die
/// **jüngste Wiegung des Jahres**: In der Auswertung interessiert der Stand
/// am Ende der Saison, nicht der von heute.
class HiveWeightYear {
  final int year;

  /// Alle Völker mit ihrem Stand, die schwersten zuerst; Völker ohne
  /// Wiegung stehen am Ende.
  final List<HiveWeightRow> rows;

  const HiveWeightYear({required this.year, required this.rows});

  /// Die Völker, die im Jahr gewogen wurden.
  Iterable<HiveWeightRow> get weighed =>
      rows.where((r) => r.weighing != null);

  int get weighedCount => weighed.length;

  /// Völker ohne Wiegung im Jahr. Steht mit da, damit die Zahlen darüber
  /// nicht nach „alle Völker" aussehen.
  int get notWeighedCount => rows.length - weighedCount;

  int get reachedCount => rows.where((r) => r.reached == true).length;

  int get belowCount => rows.where((r) => r.reached == false).length;

  /// Gewogen, aber ohne Ziel – die lassen sich weder zu „am Ziel" noch zu
  /// „darunter" zählen.
  int get withoutTargetCount =>
      weighed.where((r) => r.targetKg == null).length;

  /// Das mittlere Gewicht der gewogenen Völker – null, wenn keines gewogen
  /// wurde. Kein 0, denn null Kilo hat kein Volk.
  double? get averageKg {
    if (weighedCount == 0) return null;
    var summe = 0.0;
    for (final r in weighed) {
      summe += r.kg!;
    }
    return summe / weighedCount;
  }

  double? get lightestKg =>
      weighedCount == 0 ? null : weighed.map((r) => r.kg!).reduce(
          (a, b) => a < b ? a : b);

  double? get heaviestKg =>
      weighedCount == 0 ? null : weighed.map((r) => r.kg!).reduce(
          (a, b) => a > b ? a : b);

  bool get isEmpty => weighedCount == 0;
}

class HiveWeightYearService {
  /// Die Jahre, in denen gewogen wurde – neueste zuerst.
  static List<int> years(Iterable<HiveActionModel> actions) {
    final jahre = {
      for (final a in actions)
        if (a.type == HiveActionTypes.weighing && a.amount != null) a.date.year,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return jahre;
  }

  /// Der Stand eines Jahres.
  ///
  /// `actions` sind die Maßnahmen **aller** Völker; sortiert wird hier nach
  /// Volk. Abgegebene und eingegangene Völker zählen mit, solange sie im
  /// Jahr gewogen wurden: Das Volk stand damals am Stand, und seine Zahl
  /// gehört ins Jahr. Ein Volk, das nicht mehr aktiv ist und im Jahr nicht
  /// gewogen wurde, bleibt draußen – es wäre ein „nicht gewogen", das
  /// niemand nachholen kann.
  static HiveWeightYear of({
    required List<HiveModel> hives,
    required List<HiveActionModel> actions,
    required int year,
  }) {
    final jeVolk = <String, List<HiveActionModel>>{};
    for (final a in actions) {
      (jeVolk[a.hiveId] ??= []).add(a);
    }

    final zeilen = <HiveWeightRow>[];
    for (final volk in hives) {
      final wiegung = HiveWeighing.latestIn(jeVolk[volk.id] ?? const [], year);
      if (wiegung == null && !volk.isActive) continue;
      zeilen.add(HiveWeightRow(
        hive: volk,
        weighing: wiegung,
        targetKg: HiveTargetWeights.forKind(volk.kind),
      ));
    }

    // Die schwersten zuerst, die ungewogenen ans Ende: Wer nachsehen will,
    // welches Volk zu leicht ist, sucht unten und nicht in der Mitte.
    zeilen.sort((a, b) {
      final ka = a.kg, kb = b.kg;
      if (ka == null && kb == null) {
        // Ohne Nummer nach hinten: eine fehlende Nummer ist keine 0.
        final na = a.hive.number, nb = b.hive.number;
        if (na == null && nb == null) return 0;
        if (na == null) return 1;
        if (nb == null) return -1;
        return na.compareTo(nb);
      }
      if (ka == null) return 1;
      if (kb == null) return -1;
      return kb.compareTo(ka);
    });

    return HiveWeightYear(year: year, rows: zeilen);
  }
}
