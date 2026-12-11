import 'hive_action_model.dart';
import 'hive_model.dart';
import 'hive_weight.dart';
import '../utils/app_utils.dart';

/// Wieviel Gewicht ein Kilo Futtermittel am Volk bringt.
///
/// **Werkseinstellung ist nichts** – wie beim Zielgewicht. Zucker, Sirup
/// und Fertigfutter bringen unterschiedlich viel, und das hängt am Mittel,
/// am Wetter und daran, wieviel das Volk gleich verbraucht. Eine Zahl, die
/// der Imker nie eingetragen hat, sähe aus wie seine eigene, und nach ihr
/// würde Futter gekauft.
///
/// Steht keine da, bleibt der Bedarf in Kilo **Gewicht**. Das ist weniger,
/// aber es ist wahr.
class FeedYield {
  FeedYield._();

  /// Weniger als ein Zehntel Kilo je Kilo wäre kein Futter, und mehr als
  /// ein Kilo kann kein Mittel bringen – es wiegt selbst nur eines.
  static const double min = 0.1;
  static const double max = 1.0;

  static double? _wert;

  /// Das hinterlegte Verhältnis – `null`, wenn nichts dasteht.
  static double? get ratio => _wert;

  /// Den Einstellungstext lesen. Rein, damit die Regel ohne Datenbank
  /// prüfbar ist.
  ///
  /// Das Komma ist hier das Dezimalzeichen: „0,75" ist eine Zahl. Was
  /// außerhalb der Grenzen liegt, wird **nicht** zurechtgebogen, sondern
  /// fällt heraus – eine stillschweigend gekappte Zahl wäre eine erfundene.
  static double? parse(String? text) {
    if (text == null) return null;
    final roh = text.trim().replaceAll(',', '.');
    if (roh.isEmpty) return null;
    final zahl = double.tryParse(roh);
    if (zahl == null || !zahl.isFinite) return null;
    if (zahl < min || zahl > max) return null;
    return zahl;
  }

  static void apply(String? text) => _wert = parse(text);

  static void useDefaults() => _wert = null;

  /// Wie die Einstellung geschrieben wird – damit das Feld dasselbe Format
  /// zeigt, das es liest.
  static String get asText =>
      _wert == null ? '' : AppUtils.formatNumber(_wert!);

  /// Wieviel Futtermittel es braucht, um [gewichtKg] zuzulegen – `null`,
  /// solange kein Verhältnis dasteht.
  static double? feedFor(double gewichtKg) {
    final verhaeltnis = _wert;
    if (verhaeltnis == null) return null;
    return gewichtKg / verhaeltnis;
  }
}

/// Was ein Volk noch braucht, bis es sein Zielgewicht hat.
///
/// **Alles abgeleitet:** aus der letzten Wiegung, dem Zielgewicht der Art
/// und den Fütterungen, die danach eingetragen wurden. Gespeichert wird
/// davon nichts.
class FeedNeed {
  final HiveModel hive;

  /// Die jüngste Wiegung – `null`, wenn das Volk noch nicht auf der Waage
  /// war. Dann ist der Bedarf unbekannt und wird nicht geschätzt.
  final HiveActionModel? weighing;

  /// Das Ziel für die Art dieses Volkes – `null`, wenn keines eingetragen
  /// ist.
  final double? targetKg;

  /// Die Fütterungen **nach** der Wiegung, die jüngste zuletzt.
  ///
  /// Sie werden **nicht** vom Fehlgewicht abgezogen: Ein Kilo Sirup ist
  /// kein Kilo Stockgewicht, und wieviel davon ankommt, weiß nur die Waage.
  /// Sie stehen daneben, damit niemand zweimal füttert, was schon drin ist.
  final List<HiveActionModel> fedSince;

  const FeedNeed({
    required this.hive,
    this.weighing,
    this.targetKg,
    this.fedSince = const [],
  });

  /// Was bis zum Ziel fehlt, in Kilo Gewicht – `null`, wenn Wiegung oder
  /// Ziel fehlen, und 0, wenn das Ziel erreicht ist.
  double? get missingKg =>
      HiveWeighing.missing(weighing?.amount, targetKg);

  /// Fehlt etwas Zählbares?
  bool get needsFeed => (missingKg ?? 0) > 0;

  /// Warum hier keine Zahl steht – leer, wenn eine dasteht.
  ///
  /// Beides kann gleichzeitig fehlen; dann wird beides gesagt. Ein „keine
  /// Angabe" ohne Grund wäre eine Sackgasse: Der Imker soll wissen, ob er
  /// wiegen oder ein Ziel eintragen muss.
  String get reasonMissing {
    final teile = <String>[
      if (weighing == null) 'noch nicht gewogen',
      if (targetKg == null) 'kein Zielgewicht',
    ];
    return teile.join(' · ');
  }

  /// Was nach der Wiegung schon gegeben wurde, je Einheit zusammengefasst:
  /// „seit dem Wiegen 10 kg · 5 l gegeben".
  ///
  /// Leer heißt: nichts gegeben. Die Einheiten werden **nicht**
  /// zusammengerechnet – Liter und Kilo sind nicht dasselbe.
  String get fedSinceLabel {
    if (fedSince.isEmpty) return '';
    final jeEinheit = <String, double>{};
    for (final a in fedSince) {
      if (a.amount == null) continue;
      final einheit = (a.unit ?? '').trim();
      jeEinheit[einheit] = (jeEinheit[einheit] ?? 0) + a.amount!;
    }
    if (jeEinheit.isEmpty) {
      // Gefüttert, aber ohne Menge: Das ist eine Auskunft und keine Zahl.
      return 'seit dem Wiegen ${fedSince.length}× gefüttert, ohne Menge';
    }
    final teile = [
      for (final e in jeEinheit.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key)))
        e.key.isEmpty
            ? AppUtils.formatNumber(e.value)
            : '${AppUtils.formatNumber(e.value)} ${e.key}',
    ];
    return 'seit dem Wiegen ${teile.join(' · ')} gegeben';
  }

  /// Der Satz am Volk: „Zuletzt 17,5 kg · Ziel 20 kg · 2,5 kg fehlen".
  String get line =>
      HiveWeighing.line(weighing == null ? const [] : [weighing!],
          kind: hive.kind);

  /// Aus einem Volk und seinen Maßnahmen rechnen.
  ///
  /// Gefüttert zählt nur, was **nach** dem Wiegetag eingetragen ist: Was
  /// davor gegeben wurde, steht schon auf der Waage.
  ///
  /// Die Grenze ist der **Tagesanfang** der Wiegung, nicht ihre Uhrzeit: Am
  /// Wiegetag morgens gefüttert und mittags gewogen – die Uhrzeit trägt
  /// niemand ein, also zählt der Tag.
  static FeedNeed of(HiveModel hive, List<HiveActionModel> actions) {
    final letzte = HiveWeighing.latest(actions);
    final grenze =
        letzte == null ? null : AppUtils.dayStart(letzte.date);
    final danach = <HiveActionModel>[
      for (final a in actions)
        if (a.type == HiveActionTypes.feeding &&
            (grenze == null || !a.date.isBefore(grenze)))
          a,
    ]..sort((a, b) => a.date.compareTo(b.date));
    return FeedNeed(
      hive: hive,
      weighing: letzte,
      targetKg: HiveTargetWeights.forKind(hive.kind),
      fedSince: danach,
    );
  }
}

/// Der Futterbedarf eines Standes oder des ganzen Betriebs.
///
/// Die Summe steht **nur über den Völkern, bei denen eine Zahl steht**. Die
/// anderen werden gezählt und benannt, nicht geschätzt: Eine Summe, die
/// ungewogene Völker mit einem Mittelwert auffüllt, sieht vollständig aus
/// und ist es nicht.
class FeedPlan {
  final List<FeedNeed> needs;

  const FeedPlan(this.needs);

  /// Die Völker, bei denen etwas fehlt – das größte Fehlgewicht zuerst.
  List<FeedNeed> get needing {
    final liste = needs.where((n) => n.needsFeed).toList()
      ..sort((a, b) => b.missingKg!.compareTo(a.missingKg!));
    return liste;
  }

  /// Die Völker, bei denen keine Zahl herauskommt, nach Name sortiert.
  List<FeedNeed> get unknown {
    final liste = needs.where((n) => n.missingKg == null).toList()
      ..sort((a, b) => a.hive.effectiveName.compareTo(b.hive.effectiveName));
    return liste;
  }

  /// Die Völker, die ihr Ziel erreicht haben.
  int get doneCount => needs.where((n) => n.missingKg == 0).length;

  /// Was zusammen fehlt, in Kilo Gewicht.
  double get totalMissingKg {
    var summe = 0.0;
    for (final n in needing) {
      summe += n.missingKg!;
    }
    return summe;
  }

  /// Wieviel Futtermittel das wäre – `null`, solange kein Verhältnis
  /// eingetragen ist.
  double? get totalFeedKg => FeedYield.feedFor(totalMissingKg);

  /// Nach Stand gruppiert, die Stände nach Name. Völker ohne Stand kommen
  /// unter einem leeren Schlüssel und am Ende – „ohne Stand" ist ein Ort,
  /// kein Fehler.
  Map<String, FeedPlan> get byLocation {
    final jeStand = <String, List<FeedNeed>>{};
    for (final n in needs) {
      final stand = (n.hive.location ?? '').trim();
      jeStand.putIfAbsent(stand, () => []).add(n);
    }
    final namen = jeStand.keys.toList()
      ..sort((a, b) {
        if (a.isEmpty) return 1;
        if (b.isEmpty) return -1;
        return a.compareTo(b);
      });
    return {for (final s in namen) s: FeedPlan(jeStand[s]!)};
  }
}
