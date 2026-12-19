import '../models/models.dart';

// ═══════════════════════════════════════════════════════════════
//  ERNTEBILANZ — was die Völker gebracht haben, Jahr für Jahr
// ═══════════════════════════════════════════════════════════════
//
// Hier wird **nichts Neues eingegeben**. Jede Zahl steht schon an einer
// Maßnahme „Honigernte" am Volk; diese Datei bringt sie nur zusammen: je
// Volk, je Stand, je Jahr.
//
// Der Stand einer Ernte ist der Stand, an dem das Volk **an diesem Tag**
// stand – abgelesen aus dem Wanderbuch ([MoveLog.placeAt]) und nicht der
// Platz von heute. Ein Volk, das im Juli am Heidkamp schleuderte und im
// August nach Hause kam, hat seine Ernte am Heidkamp gebracht.

/// Was ein Volk in einem Jahr gebracht hat.
class HarvestRow {
  final HiveModel hive;

  /// Die Ernten des Jahres mit Menge in kg, die neueste zuerst.
  final List<HiveActionModel> harvests;

  /// Was im Vorjahr zusammenkam – `null`, wenn das Volk im Vorjahr nicht
  /// geerntet wurde. Kein 0: „nicht geerntet" und „null Kilo" sind zwei
  /// verschiedene Auskünfte.
  final double? previousKg;

  const HarvestRow({
    required this.hive,
    required this.harvests,
    this.previousKg,
  });

  double get kg {
    var summe = 0.0;
    for (final a in harvests) {
      summe += a.amount!;
    }
    return summe;
  }

  int get times => harvests.length;

  bool get harvested => harvests.isNotEmpty;

  /// Mehr (positiv) oder weniger (negativ) als im Vorjahr – `null`, wenn es
  /// kein Vorjahr zum Vergleichen gibt.
  double? get difference => previousKg == null ? null : kg - previousKg!;
}

/// Was ein Stand in einem Jahr gebracht hat.
class HarvestApiaryRow {
  /// Der Name des Standes. Leer heißt: Das Volk stand ohne Stand.
  final String apiary;

  final double kg;

  /// Wie viele Völker dort geerntet wurden.
  final int hiveCount;

  /// Wie oft dort geschleudert wurde.
  final int times;

  /// Was im Vorjahr von diesem Stand kam – `null`, wenn dort im Vorjahr
  /// nicht geerntet wurde.
  final double? previousKg;

  const HarvestApiaryRow({
    required this.apiary,
    required this.kg,
    required this.hiveCount,
    required this.times,
    this.previousKg,
  });

  String get label => apiary.trim().isEmpty ? 'ohne Stand' : apiary.trim();

  double? get difference => previousKg == null ? null : kg - previousKg!;
}

/// Die Ernte eines Jahres über alle Völker und Stände.
///
/// Gerechnet, nicht gespeichert – siehe [HarvestYearService].
class HarvestYear {
  final int year;

  /// Je Volk, die ergiebigsten zuerst; Völker ohne Ernte stehen am Ende.
  final List<HarvestRow> rows;

  /// Je Stand, die ergiebigsten zuerst; „ohne Stand" steht am Ende.
  final List<HarvestApiaryRow> apiaries;

  /// Ernte, deren Stand sich nicht ablesen lässt, weil der nächste Umzug
  /// aus Build 84 stammt und keine Herkunft hat. Die Kilo zählen in der
  /// Jahressumme mit, nur bei keinem Stand.
  final double unknownApiaryKg;

  /// Ernten mit einer anderen Einheit als Kilo. Die zählen **nirgends**
  /// mit – sonst wären fünf Eimer fünf Kilo.
  final int otherUnitCount;

  /// Ernten ohne Mengenangabe. Zählen auch nirgends mit; sie stehen da,
  /// damit „4 Ernten, 60 kg" nicht nach einem Rechenfehler aussieht.
  final int withoutAmountCount;

  /// Die Jahressumme des Vorjahres – `null`, wenn im Vorjahr nicht
  /// geerntet wurde.
  final double? previousKg;

  const HarvestYear({
    required this.year,
    required this.rows,
    required this.apiaries,
    required this.unknownApiaryKg,
    required this.otherUnitCount,
    required this.withoutAmountCount,
    this.previousKg,
  });

  Iterable<HarvestRow> get harvestedRows => rows.where((r) => r.harvested);

  int get harvestedCount => harvestedRows.length;

  /// Völker ohne Ernte im Jahr. Steht mit da, damit der Schnitt darüber
  /// nicht nach „alle Völker" aussieht.
  int get notHarvestedCount => rows.length - harvestedCount;

  double get kg {
    var summe = 0.0;
    for (final r in harvestedRows) {
      summe += r.kg;
    }
    return summe;
  }

  int get times {
    var mal = 0;
    for (final r in harvestedRows) {
      mal += r.times;
    }
    return mal;
  }

  /// Der Schnitt je **geerntetem** Volk – `null`, wenn keines geerntet
  /// wurde. Kein 0: Ohne Ernte gibt es keinen Schnitt.
  double? get averageKg =>
      harvestedCount == 0 ? null : kg / harvestedCount;

  double? get bestKg => harvestedCount == 0
      ? null
      : harvestedRows.map((r) => r.kg).reduce((a, b) => a > b ? a : b);

  double? get weakestKg => harvestedCount == 0
      ? null
      : harvestedRows.map((r) => r.kg).reduce((a, b) => a < b ? a : b);

  double? get difference => previousKg == null ? null : kg - previousKg!;

  bool get isEmpty => harvestedCount == 0;
}

/// Die Summen eines Jahres, bevor daraus Zeilen werden.
///
/// Eine eigene Stufe, weil dieselbe Rechnung zweimal gebraucht wird: für
/// das Jahr und für das Vorjahr darunter. Zweimal hingeschrieben wären es
/// zwei Regeln, von denen beim nächsten Mal nur eine geändert wird.
class _Sums {
  final Map<String, List<HiveActionModel>> byHive = {};
  final Map<String, _ApiarySum> byApiary = {};
  double unknownKg = 0;
  int otherUnitCount = 0;
  int withoutAmountCount = 0;

  double? kgOfHive(String hiveId) {
    final ernten = byHive[hiveId];
    if (ernten == null || ernten.isEmpty) return null;
    var summe = 0.0;
    for (final a in ernten) {
      summe += a.amount!;
    }
    return summe;
  }
}

class _ApiarySum {
  double kg = 0;
  int times = 0;
  final Set<String> hives = {};
}

class HarvestYearService {
  HarvestYearService._();

  /// Zählt diese Einheit als Kilo?
  ///
  /// Leer zählt mit: Kilo ist die Vorbelegung der Ernte, und wer das Feld
  /// leer lässt, meint Kilo. Alles andere – Eimer, Waben, Gläser – wird
  /// **nicht** umgerechnet, sondern beiseite gelegt.
  static bool isKg(String? unit) {
    final e = (unit ?? '').trim().toLowerCase();
    return e.isEmpty || e == 'kg';
  }

  /// Die Jahre, in denen geerntet wurde – das jüngste zuerst.
  ///
  /// Gezählt wird **jede** Honigernte, auch eine in Eimern und eine ohne
  /// Menge. Sonst wäre ein Jahr, in dem nur in Eimern notiert wurde, aus
  /// der Jahresleiste verschwunden – und mit ihm der Hinweis, dass dort
  /// etwas steht, was nirgends mitzählt. Ein Jahr ohne jede Ernte steht
  /// nicht dabei.
  static List<int> years(Iterable<HiveActionModel> actions) {
    final jahre = {
      for (final a in actions)
        if (a.type == HiveActionTypes.harvest) a.date.year,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return jahre;
  }

  static _Sums _summen({
    required List<HiveModel> hives,
    required List<HiveActionModel> actions,
    required int year,
  }) {
    final jeVolk = <String, List<HiveActionModel>>{};
    for (final a in actions) {
      (jeVolk[a.hiveId] ??= []).add(a);
    }

    final s = _Sums();
    for (final volk in hives) {
      final eigene = jeVolk[volk.id] ?? const <HiveActionModel>[];
      for (final a in eigene) {
        if (a.type != HiveActionTypes.harvest) continue;
        if (a.date.year != year) continue;
        if (a.amount == null) {
          s.withoutAmountCount++;
          continue;
        }
        if (!isKg(a.unit)) {
          s.otherUnitCount++;
          continue;
        }
        (s.byHive[volk.id] ??= []).add(a);

        // Der Stand zum Erntetag, nicht der von heute – siehe Kopf.
        final platz =
            MoveLog.placeAt(hive: volk, actions: eigene, date: a.date);
        if (platz == null) {
          s.unknownKg += a.amount!;
          continue;
        }
        final name = platz.location.trim();
        final stand = s.byApiary[name] ??= _ApiarySum();
        stand.kg += a.amount!;
        stand.times++;
        stand.hives.add(volk.id);
      }
    }

    // Je Volk die neueste Ernte zuerst: So liest man am Volk, was zuletzt
    // herunterkam.
    for (final liste in s.byHive.values) {
      liste.sort((a, b) {
        final nachTag = b.date.compareTo(a.date);
        if (nachTag != 0) return nachTag;
        return b.createdAt.compareTo(a.createdAt);
      });
    }
    return s;
  }

  /// Die Ernte eines Jahres.
  ///
  /// [actions] sind die Maßnahmen **aller** Völker; einsortiert wird hier.
  /// Abgegebene und eingegangene Völker zählen mit, solange sie im Jahr
  /// geerntet wurden: Die Kilo sind gekommen, und sie gehören ins Jahr. Ein
  /// Volk, das es nicht mehr gibt und im Jahr nichts brachte, bleibt
  /// draußen – es wäre ein „nichts geerntet", das niemand nachholen kann.
  static HarvestYear of({
    required List<HiveModel> hives,
    required List<HiveActionModel> actions,
    required int year,
  }) {
    final jetzt = _summen(hives: hives, actions: actions, year: year);
    final davor = _summen(hives: hives, actions: actions, year: year - 1);

    // ── Je Volk ────────────────────────────────────────────────
    final zeilen = <HarvestRow>[];
    for (final volk in hives) {
      final ernten = jetzt.byHive[volk.id] ?? const <HiveActionModel>[];
      if (ernten.isEmpty && !volk.isActive) continue;
      zeilen.add(HarvestRow(
        hive: volk,
        harvests: ernten,
        previousKg: davor.kgOfHive(volk.id),
      ));
    }
    zeilen.sort((a, b) {
      if (!a.harvested && !b.harvested) {
        // Ohne Nummer nach hinten: eine fehlende Nummer ist keine 0.
        final na = a.hive.number, nb = b.hive.number;
        if (na == null && nb == null) return 0;
        if (na == null) return 1;
        if (nb == null) return -1;
        return na.compareTo(nb);
      }
      if (!a.harvested) return 1;
      if (!b.harvested) return -1;
      return b.kg.compareTo(a.kg);
    });

    // ── Je Stand ───────────────────────────────────────────────
    // Auch die Stände des Vorjahres: Ein Stand, der dieses Jahr nichts
    // brachte, ist gerade die Zeile, die man sucht.
    final namen = {...jetzt.byApiary.keys, ...davor.byApiary.keys};
    final staende = <HarvestApiaryRow>[
      for (final name in namen)
        HarvestApiaryRow(
          apiary: name,
          kg: jetzt.byApiary[name]?.kg ?? 0,
          hiveCount: jetzt.byApiary[name]?.hives.length ?? 0,
          times: jetzt.byApiary[name]?.times ?? 0,
          previousKg: davor.byApiary[name]?.kg,
        ),
    ];
    staende.sort((a, b) {
      // „ohne Stand" ans Ende: Es ist kein Stand, sondern das, was übrig
      // bleibt.
      final aLeer = a.apiary.trim().isEmpty, bLeer = b.apiary.trim().isEmpty;
      if (aLeer != bLeer) return aLeer ? 1 : -1;
      final nachKg = b.kg.compareTo(a.kg);
      if (nachKg != 0) return nachKg;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });

    final vorjahr = _gesamt(davor);
    return HarvestYear(
      year: year,
      rows: zeilen,
      apiaries: staende,
      unknownApiaryKg: jetzt.unknownKg,
      otherUnitCount: jetzt.otherUnitCount,
      withoutAmountCount: jetzt.withoutAmountCount,
      previousKg: vorjahr == 0 ? null : vorjahr,
    );
  }

  static double _gesamt(_Sums s) {
    var summe = 0.0;
    for (final id in s.byHive.keys) {
      summe += s.kgOfHive(id) ?? 0;
    }
    return summe;
  }
}
