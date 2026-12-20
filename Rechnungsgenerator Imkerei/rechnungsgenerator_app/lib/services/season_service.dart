import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/app_utils.dart';
import 'bloom_service.dart';
import 'database_service.dart';
import 'personalization_service.dart';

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

  /// Der Schlüssel dieses Postens – derselbe, unter dem der Haken liegt.
  ///
  /// Über [PackMark.keyFor] und nicht hier gerechnet: Sonst stünde die
  /// Regel, was derselbe Posten ist, an zwei Stellen, und ein Haken läge
  /// unter einem Schlüssel, den die Liste nicht wiederfindet.
  String get key => PackMark.keyFor(label, item.unit);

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

/// Ein eigener Schritt mit seinem Haken für diesen Durchgang.
class BundleChoreStatus {
  final BundleChore chore;

  /// Der Haken dieser Saison – null, wenn offen.
  final BundleChoreMark? mark;

  const BundleChoreStatus({required this.chore, this.mark});

  bool get isDone => mark != null;
}

/// Stand einer Gruppe: die Aufgaben und eine gemeinsame Packliste.
///
/// Der Fortschritt zählt **Handgriffe**, nicht Völker: Bei vier Aufgaben und
/// zehn Völkern sind es vierzig, und jeder eigene Schritt ist einer mehr.
/// „7 von 10 Völkern" wäre falsch, solange bei jedem noch etwas anderes
/// fehlt.
class SeasonBundleStatus {
  final SeasonBundle bundle;

  /// Die Stände der Aufgaben, in der Reihenfolge der Gruppe.
  final List<SeasonTaskStatus> tasks;

  /// Die eigenen Schritte dieses Gangs, in ihrer Reihenfolge.
  ///
  /// Sie hängen an keinem Volk und stehen in keiner Maßnahme – darum sind
  /// sie das Einzige an einem Gang, das gespeichert wird.
  final List<BundleChore> choreList;

  /// Die Haken der eigenen Schritte – **über alle Jahre**.
  ///
  /// Hier liegen sie unausgewertet, weil erst der Stand sagt, welches Jahr
  /// gemeint ist: Im Vorlauf ist es der kommende Durchgang, nicht der
  /// letzte. Würde der Haken beim Laden schon einem Jahr zugeordnet, wäre
  /// er im Vorlauf dem falschen zugeordnet.
  final List<BundleChoreMark> choreMarks;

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
    this.choreList = const [],
    this.choreMarks = const [],
    this.previewMonth,
  });

  bool get isPreview => previewMonth != null;

  /// Die eigenen Schritte mit dem Haken **dieses** Durchgangs.
  ///
  /// Abgeleitet und nicht mitgeschleppt: So steht die Zuordnung Haken→Jahr
  /// an einer Stelle, und im Vorlauf ist es von sich aus der kommende
  /// Durchgang.
  List<BundleChoreStatus> chores({DateTime? reference}) =>
      SeasonService.choreStatuses(
        bundleId: bundle.id,
        seasonYear: seasonYear(reference: reference),
        chores: choreList,
        marks: choreMarks,
      );

  /// Steht in diesem Monat mindestens eine der Aufgaben an?
  bool get isDue => tasks.any((t) => t.isDue);

  /// Die Völker, über die gerechnet wird – dieselben für alle Aufgaben.
  int get hiveCount => tasks.isEmpty ? 0 : tasks.first.total;

  /// Das Jahr dieses Durchgangs.
  ///
  /// Abgeleitet aus dem Zeitraum der ersten Aufgabe und nicht getippt: Bei
  /// einem Gang über den Jahreswechsel ist es das Jahr, in dem er
  /// **begonnen** hat — sonst wäre der Dezember eine andere Saison als der
  /// Januar danach, obwohl es derselbe Gang ist.
  ///
  /// Im Vorlauf zählt der kommende Durchgang: Er beginnt im Vorlaufmonat,
  /// und liegt der vor dem laufenden Monat, dann im nächsten Jahr.
  int seasonYear({DateTime? reference}) {
    final monat = previewMonth;
    if (monat == null) {
      return tasks.isEmpty ? 0 : tasks.first.window.start.year;
    }
    final jetzt = reference ?? DateTime.now();
    return monat < jetzt.month ? jetzt.year + 1 : jetzt.year;
  }

  /// Alle Handgriffe der Gruppe: Völker mal Aufgaben, dazu die eigenen
  /// Schritte. Ein eigener Schritt ist ein Handgriff wie jeder andere – er
  /// hängt nur an keinem Volk.
  int get total => hiveCount * tasks.length + choreList.length;

  int get doneCount {
    var summe = 0;
    for (final t in tasks) {
      summe += t.doneCount;
    }
    for (final c in chores()) {
      if (c.isDone) summe += 1;
    }
    return summe;
  }

  /// Die eigenen Schritte, die in diesem Durchgang noch offen sind.
  List<BundleChoreStatus> openChores({DateTime? reference}) =>
      chores(reference: reference)
          .where((c) => !c.isDone)
          .toList(growable: false);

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
  ///
  /// Das Material der eigenen Schritte kommt hinterher und nach derselben
  /// Regel: Ein abgehakter Schritt fällt heraus wie eine erledigte Arbeit.
  /// Es wird **nicht** mit der Völkerzahl multipliziert – „zwei Kilo Soda
  /// zum Beutenreinigen" hängt an der Arbeit und nicht am Bestand.
  List<PackListEntry> get packList {
    final reihenfolge = <String>[];
    final gesammelt = <String, PackListEntry>{};

    void dazu(PackListEntry eintrag) {
      final schluessel = eintrag.key;
      final vorhanden = gesammelt[schluessel];
      if (vorhanden == null) {
        reihenfolge.add(schluessel);
        gesammelt[schluessel] = eintrag;
        return;
      }
      final a = vorhanden.quantity;
      final b = eintrag.quantity;
      if (a == null && b == null) return;
      gesammelt[schluessel] = PackListEntry(
        item: b == null ? vorhanden.item : eintrag.item,
        quantity: (a ?? 0) + (b ?? 0),
      );
    }

    for (final t in tasks) {
      if (t.openCount == 0) continue;
      for (final eintrag in t.packList) {
        dazu(eintrag);
      }
    }

    for (final c in openChores()) {
      for (final p in c.chore.items) {
        dazu(PackListEntry(
          item: PackItem(p.name, unit: p.unit.isEmpty ? null : p.unit),
          quantity: p.quantity,
        ));
      }
    }

    return [for (final s in reihenfolge) gesammelt[s]!];
  }
}

/// Alles, was der Saison-Bildschirm auf einmal braucht: die Aufgaben und die
/// Gänge, die aus denselben Aufgaben gebaut sind.
///
/// Beides in einem Zug, weil der Bildschirm beides zeigt. Zweimal laden hieße
/// dieselbe Datenbankfrage zweimal – und zwei Stände, die auseinanderlaufen
/// können, wenn zwischen den Abfragen etwas erfasst wird.
class SeasonOverview {
  final List<SeasonTaskStatus> tasks;
  final List<SeasonBundleStatus> bundles;

  /// Was heute blüht, je Stand — aus dem Blühkalender (Build 79).
  ///
  /// Hier und nicht im Bildschirm: Ob am Hausstand Raps blüht, hängt an
  /// den Einträgen des Imkers und nicht daran, welche Aufgabe gerade
  /// angezeigt wird. Steht nichts im Kalender, ist die Karte leer — es wird
  /// nichts erfunden.
  final Map<String, List<BloomWindow>> bloomingByLocation;

  /// Der Tag, auf den der ganze Bildschirm gerechnet ist — ohne Jahr.
  ///
  /// Hier und nicht im Bildschirm: Fragte der sich selbst nach dem heutigen
  /// Tag, stünde über einer Karte ein anderer Tag als in der Rechnung, die
  /// sie füllt. Über Mitternacht hinweg wäre das sichtbar falsch.
  final YearDay today;

  SeasonOverview({
    required this.tasks,
    required this.bundles,
    this.bloomingByLocation = const {},
    YearDay? today,
  }) : today = today ?? YearDay.of(DateTime.now());

  /// Was an den Ständen der noch offenen Völker einer Aufgabe blüht.
  ///
  /// Je Stand einmal, in der Reihenfolge der Stände: Blüht an zwei Ständen
  /// dasselbe, steht es zweimal da — und das ist richtig, denn er fährt zu
  /// zwei Ständen.
  List<(String, List<BloomWindow>)> bloomingFor(SeasonTaskStatus stand) {
    final staende = <String>[];
    for (final h in stand.openHives) {
      final ort = h.hive.location?.trim() ?? '';
      if (ort.isNotEmpty && !staende.contains(ort)) staende.add(ort);
    }
    staende.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return [
      for (final ort in staende)
        if ((bloomingByLocation[ort] ?? const []).isNotEmpty)
          (ort, bloomingByLocation[ort]!),
    ];
  }
}

/// Berechnet aus Völkern und erfassten Maßnahmen, was in der Saison ansteht.
///
/// Der Stand wird abgeleitet, nicht gespeichert: Was erledigt ist, steht
/// bereits als Maßnahme in der Stockkarte. Damit kann kein zweiter
/// Wahrheitsstand entstehen.
class SeasonService {
  final DatabaseService _db;

  final BloomService _bloom;

  SeasonService([DatabaseService? db, BloomService? bloom])
      : _db = db ?? DatabaseService(),
        _bloom = bloom ?? BloomService(db: db);

  /// Stand aller Aufgaben des Imkerjahres.
  Future<List<SeasonTaskStatus>> loadAll({DateTime? reference}) async {
    final now = reference ?? DateTime.now();
    final hives = await _db.getAllHives();
    final actions = await _db.getAllHiveActions();
    return buildStatuses(hives: hives, actions: actions, reference: now);
  }

  /// Die Gänge mit dem Stand ihrer Arbeiten **und** ihrer eigenen Schritte.
  Future<List<SeasonBundleStatus>> loadBundles({DateTime? reference}) async =>
      (await loadOverview(reference: reference)).bundles;

  /// Aufgaben und Gänge in einem Zug – für den Saison-Bildschirm, der beides
  /// zeigt.
  Future<SeasonOverview> loadOverview({DateTime? reference}) async {
    final stati = await loadAll(reference: reference);
    final chores = await _db.getBundleChores();
    final marks = await _db.getBundleChoreMarks();
    return SeasonOverview(
      tasks: stati,
      bundles: buildBundles(stati, chores: chores, marks: marks),
      bloomingByLocation: await _blooming(reference: reference),
      today: YearDay.of(reference ?? DateTime.now()),
    );
  }

  /// Was heute an welchem Stand blüht — ein Zug über den Blühkalender.
  ///
  /// Einmal geladen und je Stand ausgewertet, nicht je Aufgabe neu: Bei
  /// sechs Aufgaben und vier Ständen wären es sonst 24 Abfragen für dieselbe
  /// Auskunft.
  Future<Map<String, List<BloomWindow>>> _blooming(
      {DateTime? reference}) async {
    final kalender = await _bloom.loadOverview(reference: reference);
    return {
      for (final ort in kalender.locations)
        ort: [
          for (final f in kalender.forLocation(ort))
            if (f.statusOn(kalender.today)?.isBlooming ?? false) f,
        ],
    };
  }

  /// Der Stichtag eines Gangs, wie der Imker ihn gesetzt hat – null, wenn
  /// keiner steht. Dann gilt das Monatsfenster der Arbeiten.
  ///
  /// Eine Stelle für den Tag: Der Bildschirm fragt hier und nicht selbst in
  /// den Einstellungen nach.
  static YearDay? dayOf(String bundleId) => YearDay.parse(
        PersonalizationService().text(BundleDay.keyFor(bundleId), ''),
      );

  /// Setzt den Stichtag oder nimmt ihn mit null wieder weg.
  Future<void> setDay(String bundleId, YearDay? tag) =>
      PersonalizationService()
          .setText(BundleDay.keyFor(bundleId), tag?.stored ?? '');

  /// Wie viele Tage noch bis zum Stichtag – negativ, wenn er vorbei ist.
  ///
  /// Gerechnet wird auf den Durchgang, nicht auf das Kalenderjahr: Im
  /// Dezember liegt der Frühjahrstag im nächsten Jahr, nicht elf Monate in
  /// der Vergangenheit.
  static int? daysUntil(YearDay? tag, {DateTime? reference}) {
    if (tag == null) return null;
    final jetzt = reference ?? DateTime.now();
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    var ziel = tag.inYear(heute.year);
    // Mehr als ein halbes Jahr vorbei heißt: gemeint ist der nächste.
    if (_dayGap(ziel, heute) < -182) {
      ziel = tag.inYear(heute.year + 1);
    }
    return _dayGap(ziel, heute);
  }

  /// Ganze Tage von [von] bis [bis] – über Kalendertage, nicht über die
  /// verstrichene Zeit.
  ///
  /// Zwischen März und Oktober liegt die Zeitumstellung: `difference(...)`
  /// gibt dort eine Stunde zu wenig, und `inDays` schneidet sie auf einen
  /// Tag weniger ab. Über UTC gerechnet gibt es diese Stunde nicht.
  static int _dayGap(DateTime bis, DateTime von) =>
      DateTime.utc(bis.year, bis.month, bis.day)
          .difference(DateTime.utc(von.year, von.month, von.day))
          .inDays;

  /// Wie weit der Stichtag weg ist, in Klartext.
  ///
  /// Beide Bildschirme schreiben denselben Satz – darum steht er hier und
  /// nicht zweimal in der Oberfläche.
  static String dayDistanceLabel(YearDay? tag, {DateTime? reference}) {
    final tage = daysUntil(tag, reference: reference);
    if (tage == null) {
      return 'Kein Tag gesetzt – es gilt der Zeitraum der Arbeiten';
    }
    if (tage == 0) return 'Heute';
    if (tage > 0) return 'in $tage ${tage == 1 ? "Tag" : "Tagen"}';
    final her = -tage;
    return 'vor $her ${her == 1 ? "Tag" : "Tagen"}';
  }

  /// Hakt einen eigenen Schritt für diesen Durchgang ab oder nimmt den Haken
  /// zurück. Gibt zurück, ob er danach gesetzt ist.
  Future<bool> toggleChore({
    required BundleChoreStatus status,
    required int seasonYear,
    DateTime? now,
  }) async {
    if (status.isDone) {
      await _db.unmarkBundleChore(status.chore.id, seasonYear);
      return false;
    }
    await _db.markBundleChore(BundleChoreMark(
      id: const Uuid().v4(),
      choreId: status.chore.id,
      seasonYear: seasonYear,
      doneAt: now ?? DateTime.now(),
    ));
    return true;
  }

  /// Die Posten, die für diesen Durchgang schon im Auto liegen.
  ///
  /// [scopeId] ist der Gang (`fruehjahr`) oder die einzelne Arbeit
  /// (`wabentausch`) – zwei Listen, zwei Haken, denn wer eine Arbeit allein
  /// angeht, packt nicht den ganzen Gang.
  Future<Set<String>> packedKeys({
    required String scopeId,
    required int seasonYear,
  }) async {
    final haken = await _db.getPackMarks();
    return {
      for (final h in haken)
        if (h.scopeId == scopeId && h.seasonYear == seasonYear) h.itemKey,
    };
  }

  /// Hakt einen Posten der Packliste ab oder nimmt den Haken zurück. Gibt
  /// zurück, ob er danach gesetzt ist.
  Future<bool> togglePack({
    required String scopeId,
    required String itemKey,
    required int seasonYear,
    required bool isPacked,
    DateTime? now,
  }) async {
    if (isPacked) {
      await _db.unmarkPack(scopeId, itemKey, seasonYear);
      return false;
    }
    await _db.markPack(PackMark(
      id: const Uuid().v4(),
      scopeId: scopeId,
      itemKey: itemKey,
      seasonYear: seasonYear,
      doneAt: now ?? DateTime.now(),
    ));
    return true;
  }

  /// Setzt das Material eines eigenen Schritts auf genau [posten].
  ///
  /// Hier und nicht im Bildschirm: Die Reihenfolge und die Kennungen gehören
  /// zur Sache und nicht zur Oberfläche.
  Future<void> setChoreItems(String choreId, List<ChoreItem> posten) =>
      _db.setChoreItems(choreId, [
        for (var i = 0; i < posten.length; i++) posten[i].copyWith(position: i),
      ]);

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
    List<SeasonTaskStatus> alle, {
    List<BundleChore> chores = const [],
    List<BundleChoreMark> marks = const [],
  }) {
    final nachId = {for (final s in alle) s.task.id: s};
    final gruppen = <SeasonBundleStatus>[];
    for (final bundle in SeasonBundleCatalog.bundles) {
      final stati = [
        for (final id in bundle.taskIds)
          if (nachId[id] != null) nachId[id]!,
      ];
      if (stati.isEmpty) continue;
      gruppen.add(SeasonBundleStatus(
        bundle: bundle,
        tasks: stati,
        choreList: [for (final c in chores) if (c.bundleId == bundle.id) c],
        choreMarks: marks,
      ));
    }
    return gruppen;
  }

  /// Die Schritte eines Gangs mit dem Haken **dieser** Saison.
  ///
  /// Ein Haken aus einem anderen Jahr zählt nicht: Der Gang kommt jedes Jahr
  /// wieder, und was im letzten Frühjahr getan wurde, ist für das nächste
  /// nicht erledigt.
  static List<BundleChoreStatus> choreStatuses({
    required String bundleId,
    required int seasonYear,
    required List<BundleChore> chores,
    required List<BundleChoreMark> marks,
  }) {
    final eigene = chores.where((c) => c.bundleId == bundleId).toList()
      ..sort((a, b) {
        final nach = a.position.compareTo(b.position);
        if (nach != 0) return nach;
        final zeit = a.createdAt.compareTo(b.createdAt);
        if (zeit != 0) return zeit;
        return a.id.compareTo(b.id);
      });

    return [
      for (final c in eigene)
        BundleChoreStatus(
          chore: c,
          mark: _markFor(c.id, seasonYear, marks),
        ),
    ];
  }

  static BundleChoreMark? _markFor(
      String choreId, int seasonYear, List<BundleChoreMark> marks) {
    for (final m in marks) {
      if (m.choreId == choreId && m.seasonYear == seasonYear) return m;
    }
    return null;
  }

  /// Die Aufgaben ohne die, die in einer der [bundles] schon oben stehen.
  ///
  /// Sonst stünde jede Arbeit zweimal auf dem Bildschirm: einmal im Gang und
  /// einmal darunter einzeln. Welche Arbeiten in einem Gang sind, sagt der
  /// Gang selbst – man muss sie nicht noch einmal suchen.
  static List<SeasonTaskStatus> withoutBundled(
    List<SeasonTaskStatus> tasks,
    List<SeasonBundleStatus> bundles,
  ) {
    final drin = <String>{
      for (final g in bundles)
        for (final t in g.tasks) t.task.id,
    };
    return tasks.where((t) => !drin.contains(t.task.id)).toList();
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
        // Die eigenen Schritte kommen samt ihrer Haken mit, aber der Stand
        // rechnet sie auf den **kommenden** Durchgang: „Mittelwände
        // bestellen" ist genau das, was man im Vorlauf schon abhakt, und
        // was im letzten Frühjahr bestellt wurde, zählt dafür nicht.
        choreList: g.choreList,
        choreMarks: g.choreMarks,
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
