import '../utils/app_utils.dart';
import 'hive_action_model.dart';

/// Das Zielgewicht eines Volkes – was am Ende auf der Waage stehen soll.
///
/// Im Herbst ist die Frage am Stand immer dieselbe: Hat das Volk genug
/// drauf? Dafür braucht es zwei Zahlen – was gewogen wurde (die Maßnahme
/// [HiveActionTypes.weighing]) und was draufstehen soll. Die zweite kann
/// die App nicht rechnen: Wieviel ein Volk braucht, hängt an Beute,
/// Wabenmaß und daran, wie der Imker überwintert. Also wird sie
/// eingetragen.
///
/// Eingestellt wird sie als **ein** Text ([AppTexts.hiveTargetWeights]),
/// zum Beispiel `'20, Ableger:12, MiniPlus:6'` – dasselbe Muster wie
/// [CartonSizes]. Nicht als eine Zahl je Art: Welche Arten es gibt, steht
/// nirgends fest ([HiveKinds] ist freier Text), und drei Einstellungen für
/// drei Arten wären vier, sobald eine vierte Art dazukommt.
///
/// Eine Zahl **ohne** Art ist die allgemeine: Sie gilt für jedes Volk, zu
/// dessen Art nichts eigenes dasteht – auch für die Völker, an denen keine
/// Art eingetragen ist. Ohne sie wäre die Einstellung für die meisten
/// Völker wirkungslos, denn die Art ist ein freiwilliges Feld.
class HiveTargetWeights {
  HiveTargetWeights._();

  /// Das kleinste sinnvolle Ziel. Ein halbes Kilo ist kein Volk, aber auch
  /// kein Unsinn – ein Begattungskästchen wiegt kaum mehr.
  static const double min = 0.5;

  /// Das größte. Über 100 kg hebt niemand eine Beute an.
  static const double max = 100;

  /// **Werkseinstellung ist nichts.** Geraten wird nicht: Eine Zahl, die
  /// der Imker nie eingetragen hat, sähe am Volk aus wie seine eigene, und
  /// nach ihr würde gefüttert.
  static double? _allgemein;
  static Map<String, double> _jeArt = {};

  /// Das Ziel für ein Volk dieser Art – null, wenn nichts dasteht.
  ///
  /// Die Art zuerst, dann die allgemeine Zahl: Wer für Ableger eine eigene
  /// einträgt, meint sie auch.
  ///
  /// Dass eine **leere** Art nie eine eigene Zahl hat, steht nicht hier
  /// noch einmal: [parse] lässt gar keinen leeren Schlüssel in die
  /// Zuordnung. Zwei Stellen für dieselbe Regel wären zwei Stellen zum
  /// Vergessen.
  static double? forKind(String? kind) {
    final art = (kind ?? '').trim();
    if (_jeArt.containsKey(art)) return _jeArt[art];
    return _allgemein;
  }

  /// Steht überhaupt ein Ziel? Daran hängt, ob die Oberfläche den Weg zur
  /// Einstellung zeigt statt einer leeren Zeile.
  static bool get isSet => _allgemein != null || _jeArt.isNotEmpty;

  /// Die Einstellung übernehmen.
  ///
  /// Ein leeres Feld heißt: kein Ziel. Das ist keine Vorgabe, die
  /// einspringt, sondern die ehrliche Antwort – siehe [_allgemein].
  static void apply(String? text) {
    final gelesen = parse(text);
    _allgemein = gelesen.general;
    _jeArt = gelesen.byKind;
  }

  /// Den Einstellungstext lesen. Rein, damit die Regel ohne Datenbank
  /// prüfbar ist.
  ///
  /// Trennzeichen sind Komma, Semikolon und Zeilenumbruch – wer die Zahlen
  /// untereinander schreibt, soll nicht am Komma scheitern. Ein Stück ohne
  /// Doppelpunkt ist die allgemeine Zahl; dieselbe Art zweimal: die
  /// **letzte** gilt, wie bei einer Zuordnung üblich.
  ///
  /// Das Komma ist hier aber **auch das Dezimalzeichen** – anders als bei
  /// [CartonSizes], wo nur ganze Gläser stehen. „17,5" ist ein
  /// Zielgewicht und keine zwei. Darum wird ein Komma **zwischen zwei
  /// Ziffern** zuerst zum Punkt; nur die übrigen trennen. „20, Ableger:12"
  /// zerfällt also in zwei Stücke, „17,5" nicht.
  ///
  /// Einzelne unsinnige Stücke fallen **einzeln** heraus und nehmen die
  /// anderen nicht mit: Wer sich bei einer Art vertippt, soll nicht alle
  /// verlieren.
  static ({double? general, Map<String, double> byKind}) parse(String? text) {
    double? allgemein;
    final jeArt = <String, double>{};
    if (text == null) return (general: null, byKind: jeArt);

    final zerlegbar = text.replaceAll(RegExp(r'(?<=\d),(?=\d)'), '.');
    for (final stueck in zerlegbar.split(RegExp(r'[,;\n]'))) {
      final teile = stueck.split(':');
      if (teile.length == 1) {
        final zahl = _zahl(teile[0]);
        if (zahl != null) allgemein = zahl;
        continue;
      }
      if (teile.length != 2) continue;
      final art = teile[0].trim();
      final zahl = _zahl(teile[1]);
      if (art.isEmpty || zahl == null) continue;
      jeArt[art] = zahl;
    }
    return (general: allgemein, byKind: jeArt);
  }

  /// Eine Zahl aus dem Feld, nur innerhalb der Grenzen. Null heißt: daraus
  /// wird kein Zielgewicht.
  ///
  /// Das Dezimalkomma hat [parse] schon zum Punkt gemacht – hier steht es
  /// nicht noch einmal.
  static double? _zahl(String roh) {
    final text = roh.trim();
    if (text.isEmpty) return null;
    final zahl = double.tryParse(text);
    if (zahl == null || zahl < min || zahl > max) return null;
    return zahl;
  }

  /// Wie die Einstellung geschrieben wird – damit das Feld in den
  /// Einstellungen dasselbe Format zeigt, das es liest.
  static String get asText {
    final teile = <String>[
      if (_allgemein != null) AppUtils.formatNumber(_allgemein!),
      for (final art in _jeArt.keys.toList()..sort())
        '$art:${AppUtils.formatNumber(_jeArt[art]!)}',
    ];
    return teile.join(', ');
  }

  static void useDefaults() {
    _allgemein = null;
    _jeArt = {};
  }
}

/// Was am Volk über sein Gewicht steht – aus den Wiegungen gerechnet.
///
/// Gespeichert wird nur die Wiegung selbst (eine Maßnahme mit Menge in kg).
/// „Zuletzt", „es fehlen" und „erreicht" ergeben sich daraus und bekommen
/// keine Spalte.
class HiveWeighing {
  /// Die jüngste Wiegung aus dem Verlauf – null, wenn noch keine da ist.
  ///
  /// Gewogen wird am **Datum** der Maßnahme, nicht am Zeitpunkt des
  /// Eintippens: Wer die Wiegung von gestern heute nachträgt, hat gestern
  /// gewogen.
  static HiveActionModel? latest(List<HiveActionModel> actions) {
    HiveActionModel? neueste;
    for (final a in actions) {
      if (a.type != HiveActionTypes.weighing) continue;
      if (a.amount == null) continue;
      if (neueste == null || a.date.isAfter(neueste.date)) neueste = a;
    }
    return neueste;
  }

  /// Die jüngste Wiegung **im** Jahr – null, wenn in dem Jahr keine war.
  ///
  /// Für die Auswertung: dort zählt je Volk der Stand am Ende der Saison,
  /// nicht der von heute. Ein Volk, das im Jahr nie auf die Waage kam,
  /// bekommt keine erfundene Zahl.
  static HiveActionModel? latestIn(List<HiveActionModel> actions, int year) =>
      latest([
        for (final a in actions)
          if (a.date.year == year) a,
      ]);

  /// Wie weit eine Wiegung von der Jahreszeit der anderen abweichen darf,
  /// damit der Vergleich noch etwas sagt.
  ///
  /// Anderthalb Monate: Wer im September wiegt, wiegt im Vorjahr auch im
  /// September, und eine Woche früher oder später ist dieselbe Jahreszeit.
  /// Eine Wiegung vom Mai gegen eine vom September zu stellen wäre kein
  /// Vergleich, sondern ein Zufall – der eine Stand ist vor der
  /// Einfütterung, der andere danach.
  static const int seasonWindowDays = 45;

  /// Die Wiegung aus dem Vorjahr, die zur jüngsten passt – null, wenn es
  /// keine gibt oder die nächste zu weit von der Jahreszeit weg liegt.
  ///
  /// Verglichen wird gegen **die jüngste Wiegung minus ein Jahr**, nicht
  /// gegen heute: Die Karte sagt „zuletzt am 12.09.", also gehört der
  /// 12.09. des Vorjahres daneben. Gesucht wird die Wiegung mit dem
  /// kleinsten Abstand dazu; bei gleichem Abstand die **ältere**, damit
  /// dieselbe Liste immer dasselbe ergibt.
  ///
  /// Die Wiegung muss in einem **früheren Kalenderjahr** liegen, auch wenn
  /// das Fenster weiter reicht: Wer am 20.12. wiegt, hätte sonst den 15.01.
  /// desselben Jahres als „vor einem Jahr" dastehen – elf Monate, und der
  /// Satz wäre schlicht falsch.
  static HiveActionModel? yearAgo(List<HiveActionModel> actions) {
    final letzte = latest(actions);
    if (letzte == null) return null;
    final ziel = DateTime(
        letzte.date.year - 1, letzte.date.month, letzte.date.day);

    HiveActionModel? beste;
    var besterAbstand = 0;
    for (final a in actions) {
      if (a.type != HiveActionTypes.weighing) continue;
      if (a.amount == null) continue;
      if (a.date.year >= letzte.date.year) continue;
      final abstand = a.date.difference(ziel).inDays.abs();
      if (abstand > seasonWindowDays) continue;
      if (beste == null ||
          abstand < besterAbstand ||
          (abstand == besterAbstand && a.date.isBefore(beste.date))) {
        beste = a;
        besterAbstand = abstand;
      }
    }
    return beste;
  }

  /// Die Zeile unter dem Stockgewicht: „Vor einem Jahr am 22.09.2025 waren
  /// es 19 kg · 1,5 kg weniger".
  ///
  /// Leer heißt: Es gibt keine passende Wiegung aus dem Vorjahr. Dann steht
  /// da nichts – ein „kein Vergleich möglich" wäre eine Zeile, die nur sich
  /// selbst erklärt.
  static String yearAgoLine(List<HiveActionModel> actions) {
    final letzte = latest(actions);
    final damals = yearAgo(actions);
    if (letzte == null || damals == null) return '';

    final unterschied = letzte.amount! - damals.amount!;
    final teile = <String>[
      'Vor einem Jahr am ${AppUtils.formatDate(damals.date)} waren es '
          '${AppUtils.formatNumber(damals.amount!)} kg',
      // Gleich schwer ist eine Auskunft und kein fehlender Unterschied.
      if (unterschied == 0)
        'gleich schwer'
      else
        '${AppUtils.formatNumber(unterschied.abs())} kg '
            '${unterschied > 0 ? 'mehr' : 'weniger'}',
    ];
    return teile.join(' · ');
  }

  /// Wieviel noch fehlt – null, wenn eine der beiden Zahlen fehlt, und 0,
  /// wenn das Ziel erreicht ist.
  ///
  /// Nicht gerundet: 19,8 von 20 sind 0,2 kg und nicht „fast".
  static double? missing(double? weighedKg, double? targetKg) {
    if (weighedKg == null || targetKg == null) return null;
    final fehlt = targetKg - weighedKg;
    return fehlt <= 0 ? 0 : fehlt;
  }

  /// Der Satz am Volk: „Zuletzt 17,5 kg am 12.09.2026 · Ziel 20 kg · 2,5 kg
  /// fehlen".
  ///
  /// Leer heißt: Es gibt nichts zu sagen – weder eine Wiegung noch ein
  /// Ziel. Dann steht da auch nichts; eine Zeile „noch nichts" ist keine
  /// Auskunft.
  ///
  /// Rein gerechnet, damit der Satz ohne Gerät prüfbar ist.
  static String line(List<HiveActionModel> actions, {String? kind}) {
    final ziel = HiveTargetWeights.forKind(kind);
    final letzte = latest(actions);
    if (letzte == null && ziel == null) return '';

    final teile = <String>[];
    if (letzte != null) {
      teile.add('Zuletzt ${AppUtils.formatNumber(letzte.amount!)} kg '
          'am ${AppUtils.formatDate(letzte.date)}');
    }
    if (ziel != null) teile.add('Ziel ${AppUtils.formatNumber(ziel)} kg');

    if (letzte == null) {
      teile.add('noch nicht gewogen');
    } else {
      final fehlt = missing(letzte.amount, ziel);
      if (fehlt != null) {
        teile.add(fehlt <= 0
            ? 'erreicht'
            : '${AppUtils.formatNumber(fehlt)} kg fehlen');
      }
    }
    return teile.join(' · ');
  }
}
