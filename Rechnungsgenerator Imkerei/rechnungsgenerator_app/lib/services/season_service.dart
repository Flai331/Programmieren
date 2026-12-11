import '../models/models.dart';
import '../utils/app_utils.dart';
import 'database_service.dart';

/// Ein Volk im Zusammenhang einer Saison-Aufgabe.
class SeasonHiveStatus {
  final HiveModel hive;

  /// Die Maßnahme, mit der die Aufgabe erledigt wurde – null, wenn offen.
  final HiveActionModel? fulfilledBy;

  const SeasonHiveStatus({required this.hive, this.fulfilledBy});

  bool get isDone => fulfilledBy != null;
}

/// Stand einer Saison-Aufgabe über alle aktiven Völker.
class SeasonTaskStatus {
  final SeasonTask task;
  final List<SeasonHiveStatus> hives;

  /// Zeitraum, für den der Stand berechnet wurde.
  final SeasonWindow window;

  /// Steht die Aufgabe im Referenzmonat an?
  final bool isDue;

  const SeasonTaskStatus({
    required this.task,
    required this.hives,
    required this.window,
    required this.isDue,
  });

  List<SeasonHiveStatus> get openHives =>
      hives.where((h) => !h.isDone).toList(growable: false);

  List<SeasonHiveStatus> get doneHives =>
      hives.where((h) => h.isDone).toList(growable: false);

  int get total => hives.length;
  int get doneCount => doneHives.length;
  int get openCount => total - doneCount;

  bool get isComplete => total > 0 && openCount == 0;

  /// 0.0–1.0; ohne Völker 0.
  double get progress => total == 0 ? 0 : doneCount / total;

  /// Packliste für die noch offenen Völker.
  List<PackListEntry> get packList => [
        for (final item in task.material)
          PackListEntry(item: item, quantity: item.quantityFor(openCount)),
      ];
}

/// Ein Posten der Packliste mit ausgerechneter Menge.
class PackListEntry {
  final PackItem item;

  /// Null bei Werkzeug, das unabhängig von der Völkerzahl einmal mitkommt.
  final double? quantity;

  const PackListEntry({required this.item, this.quantity});

  String get label => item.name;

  /// z.B. „3 kg", „600 ml" oder '' bei Werkzeug.
  String get quantityLabel {
    final q = quantity;
    if (q == null) return '';
    return AppUtils.formatQuantity(q, item.unit ?? '');
  }
}

/// Ein Volk in einer Gruppe: welche Arbeiten dort noch offen sind.
class BundleHiveStatus {
  final HiveModel hive;

  /// Die offenen Aufgaben, in der Reihenfolge der Gruppe.
  final List<SeasonTask> openTasks;

  const BundleHiveStatus({required this.hive, required this.openTasks});

  /// „Schiede setzen · Honigraum aufsetzen"
  String get label => openTasks.map((t) => t.title).join(' · ');
}

/// Stand einer Gruppe: die Aufgaben und eine gemeinsame Packliste.
///
/// Der Fortschritt zählt **Volk-Arbeiten**, nicht Völker: Bei vier Aufgaben
/// und zehn Völkern sind es vierzig Handgriffe. „7 von 10 Völkern" wäre
/// falsch, solange bei jedem noch etwas anderes fehlt.
class SeasonBundleStatus {
  final SeasonBundle bundle;

  /// Die Stände der Aufgaben, in der Reihenfolge der Gruppe.
  final List<SeasonTaskStatus> tasks;

  /// Gesetzt, wenn dieser Stand ein **Vorlauf** ist: der Monat, in dem die
  /// Gruppe das nächste Mal ansteht.
  ///
  /// Im Vorlauf ist nichts erledigt – was im letzten Frühjahr getan wurde,
  /// sagt nichts über das nächste. Die Packliste ist dann die vollständige
  /// Liste für den ganzen Bestand, und genau die braucht man im Winter beim
  /// Bestellen.
  final int? previewMonth;

  const SeasonBundleStatus({
    required this.bundle,
    required this.tasks,
    this.previewMonth,
  });

  bool get isPreview => previewMonth != null;

  /// Steht in diesem Monat mindestens eine der Aufgaben an?
  bool get isDue => tasks.any((t) => t.isDue);

  /// Die Völker, über die gerechnet wird – dieselben für alle Aufgaben.
  int get hiveCount => tasks.isEmpty ? 0 : tasks.first.total;

  /// Alle Handgriffe der Gruppe: Völker mal Aufgaben.
  int get total => hiveCount * tasks.length;

  int get doneCount {
    var summe = 0;
    for (final t in tasks) {
      summe += t.doneCount;
    }
    return summe;
  }

  int get openCount => total - doneCount;

  bool get isComplete => total > 0 && openCount == 0;

  /// 0.0–1.0; ohne Handgriffe 0.
  double get progress => total == 0 ? 0 : doneCount / total;

  /// Die Völker, bei denen noch etwas offen ist – mit den offenen Arbeiten.
  ///
  /// Reihenfolge: die mit dem meisten Offenen zuerst, bei gleichem Stand
  /// nach Volksname. Wer die meiste Arbeit vor sich hat, steht oben.
  List<BundleHiveStatus> get openHives {
    final jeVolk = <String, List<SeasonTask>>{};
    final voelker = <String, HiveModel>{};
    for (final t in tasks) {
      for (final h in t.hives) {
        voelker[h.hive.id] = h.hive;
        if (h.isDone) continue;
        (jeVolk[h.hive.id] ??= []).add(t.task);
      }
    }
    final zeilen = [
      for (final eintrag in jeVolk.entries)
        BundleHiveStatus(
          hive: voelker[eintrag.key]!,
          openTasks: eintrag.value,
        ),
    ]..sort((a, b) {
        final nach = b.openTasks.length.compareTo(a.openTasks.length);
        if (nach != 0) return nach;
        return a.hive.effectiveName.compareTo(b.hive.effectiveName);
      });
    return zeilen;
  }

  /// Die gemeinsame Packliste – gleiche Posten einmal, mit der Summe.
  ///
  /// Zusammengefasst wird über Name **und** Einheit: Zwei Zeilen „Futter"
  /// in kg und in l werden nicht addiert, sonst stünde dort eine Zahl, die
  /// es nicht gibt. Werkzeug (ohne Menge) steht einmal da; trifft ein
  /// Werkzeugname auf eine Zeile mit Menge, gewinnt die Menge — mitnehmen
  /// muss man dann ohnehin die Menge.
  ///
  /// Die Reihenfolge ist die des ersten Auftretens, also die des Katalogs:
  /// So steht die Liste bei jedem Öffnen gleich da.
  ///
  /// Eine Aufgabe, die bei allen Völkern erledigt ist, **fällt ganz heraus**
  /// – mit ihrem Werkzeug. Das ist der Sinn der Gruppe: Was getan ist, muss
  /// nicht mehr mit.
  List<PackListEntry> get packList {
    final reihenfolge = <String>[];
    final gesammelt = <String, PackListEntry>{};

    for (final t in tasks) {
      if (t.openCount == 0) continue;
      for (final eintrag in t.packList) {
        final schluessel = '${StockItemModel.normalizeName(eintrag.label)}'
            '|${eintrag.item.unit ?? ''}';
        final vorhanden = gesammelt[schluessel];
        if (vorhanden == null) {
          reihenfolge.add(schluessel);
          gesammelt[schluessel] = eintrag;
          continue;
        }
        final a = vorhanden.quantity;
        final b = eintrag.quantity;
        if (a == null && b == null) continue;
        gesammelt[schluessel] = PackListEntry(
          item: b == null ? vorhanden.item : eintrag.item,
          quantity: (a ?? 0) + (b ?? 0),
        );
      }
    }

    return [for (final s in reihenfolge) gesammelt[s]!];
  }
}

/// Berechnet aus Völkern und erfassten Maßnahmen, was in der Saison ansteht.
///
/// Der Stand wird abgeleitet, nicht gespeichert: Was erledigt ist, steht
/// bereits als Maßnahme in der Stockkarte. Damit kann kein zweiter
/// Wahrheitsstand entstehen.
class SeasonService {
  final DatabaseService _db;

  SeasonService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Stand aller Aufgaben des Imkerjahres.
  Future<List<SeasonTaskStatus>> loadAll({DateTime? reference}) async {
    final now = reference ?? DateTime.now();
    final hives = await _db.getAllHives();
    final actions = await _db.getAllHiveActions();
    return buildStatuses(hives: hives, actions: actions, reference: now);
  }

  /// Reine Berechnung ohne Datenbank – so ist die Logik testbar.
  static List<SeasonTaskStatus> buildStatuses({
    required List<HiveModel> hives,
    required List<HiveActionModel> actions,
    required DateTime reference,
  }) {
    // Nur aktive Völker: Für abgegebene oder eingegangene Völker steht
    // nichts mehr an, sie würden die Fortschrittsanzeige verfälschen.
    final aktive = hives.where((h) => h.isActive).toList(growable: false);

    final proVolk = <String, List<HiveActionModel>>{};
    for (final a in actions) {
      (proVolk[a.hiveId] ??= []).add(a);
    }

    return [
      for (final task in SeasonCatalog.tasks)
        _statusFor(task, aktive, proVolk, reference),
    ];
  }

  static SeasonTaskStatus _statusFor(
    SeasonTask task,
    List<HiveModel> hives,
    Map<String, List<HiveActionModel>> actionsByHive,
    DateTime reference,
  ) {
    final window = task.currentWindow(reference);

    final stati = <SeasonHiveStatus>[];
    for (final hive in hives) {
      HiveActionModel? treffer;
      for (final action in actionsByHive[hive.id] ?? const <HiveActionModel>[]) {
        if (!window.contains(action.date)) continue;
        if (!task.isFulfilledBy(action)) continue;
        // Jüngste passende Maßnahme gewinnt.
        if (treffer == null || action.date.isAfter(treffer.date)) {
          treffer = action;
        }
      }
      stati.add(SeasonHiveStatus(hive: hive, fulfilledBy: treffer));
    }

    return SeasonTaskStatus(
      task: task,
      hives: stati,
      window: window,
      isDue: task.coversMonth(reference.month),
    );
  }

  /// Die Gruppen des Katalogs mit dem Stand ihrer Aufgaben.
  ///
  /// Eine Gruppe ohne auffindbare Aufgabe fällt heraus: Eine Karte, hinter
  /// der nichts steht, ist schlimmer als keine Karte.
  static List<SeasonBundleStatus> buildBundles(
      List<SeasonTaskStatus> alle) {
    final nachId = {for (final s in alle) s.task.id: s};
    final gruppen = <SeasonBundleStatus>[];
    for (final bundle in SeasonBundleCatalog.bundles) {
      final stati = [
        for (final id in bundle.taskIds)
          if (nachId[id] != null) nachId[id]!,
      ];
      if (stati.isEmpty) continue;
      gruppen.add(SeasonBundleStatus(bundle: bundle, tasks: stati));
    }
    return gruppen;
  }

  /// Dieselbe Gruppe als **Vorlauf** für [month]: nichts erledigt.
  ///
  /// Der laufende Stand bezieht sich auf den letzten Durchgang. Im Dezember
  /// die Packliste des vergangenen Frühjahrs zu zeigen wäre falsch – wer im
  /// Winter bestellt, braucht die Liste für den ganzen Bestand.
  static SeasonBundleStatus asFreshRun(SeasonBundleStatus g, int month) =>
      SeasonBundleStatus(
        bundle: g.bundle,
        previewMonth: month,
        tasks: [
          for (final t in g.tasks)
            SeasonTaskStatus(
              task: t.task,
              hives: [
                for (final h in t.hives) SeasonHiveStatus(hive: h.hive),
              ],
              window: t.window,
              isDue: t.isDue,
            ),
        ],
      );

  /// Gruppen, die in den kommenden [months] Monaten anstehen, jetzt aber
  /// noch nicht – als Vorlauf, damit vorher eingekauft werden kann.
  ///
  /// Drei Monate, nicht zwei wie bei den einzelnen Aufgaben: Mittelwände und
  /// Schiede bestellt man nicht in der Woche, in der man sie einsetzt.
  static List<SeasonBundleStatus> upcomingBundles(
    List<SeasonBundleStatus> alle,
    DateTime reference, {
    int months = 3,
  }) {
    final kommende = <SeasonBundleStatus>[];
    for (var offset = 1; offset <= months; offset++) {
      final monat = ((reference.month - 1 + offset) % 12) + 1;
      for (final g in alle) {
        if (g.isDue) continue;
        if (!g.bundle.coversMonth(monat)) continue;
        if (kommende.any((k) => k.bundle.id == g.bundle.id)) continue;
        kommende.add(asFreshRun(g, monat));
      }
    }
    return kommende;
  }

  /// Gruppen, in denen gerade etwas ansteht – die mit dem meisten Offenen
  /// zuerst, Fertiges nach unten.
  static List<SeasonBundleStatus> dueBundles(
      List<SeasonBundleStatus> alle) {
    final anstehend = alle.where((g) => g.isDue).toList()
      ..sort((a, b) {
        if (a.isComplete != b.isComplete) return a.isComplete ? 1 : -1;
        return b.openCount.compareTo(a.openCount);
      });
    return anstehend;
  }

  /// Aufgaben, die im Referenzmonat anstehen – offene zuerst.
  static List<SeasonTaskStatus> due(List<SeasonTaskStatus> alle) {
    final anstehend = alle.where((s) => s.isDue).toList()
      ..sort((a, b) {
        // Was noch offen ist, gehört nach oben.
        if (a.isComplete != b.isComplete) return a.isComplete ? 1 : -1;
        return b.openCount.compareTo(a.openCount);
      });
    return anstehend;
  }

  /// Aufgaben der kommenden [months] Monate, die jetzt noch nicht anstehen.
  static List<SeasonTaskStatus> upcoming(
    List<SeasonTaskStatus> alle,
    DateTime reference, {
    int months = 2,
  }) {
    final kommende = <SeasonTaskStatus>[];
    for (var offset = 1; offset <= months; offset++) {
      final monat = ((reference.month - 1 + offset) % 12) + 1;
      for (final s in alle) {
        if (s.isDue) continue;
        if (!s.task.coversMonth(monat)) continue;
        if (kommende.any((k) => k.task.id == s.task.id)) continue;
        kommende.add(s);
      }
    }
    return kommende;
  }
}
