import 'season_task_model.dart';

/// Mehrere Saison-Aufgaben, die in einem Gang gemacht werden.
///
/// Im Frühjahr fährt man nicht viermal zum Stand: Auswintern, Waben
/// tauschen, Schiede setzen und Honigraum geben passiert mit demselben
/// Anhänger. Eine Gruppe fasst die Aufgaben zusammen und **nur** die
/// Packliste; der Stand je Volk bleibt an der einzelnen Aufgabe, wo er
/// hingehört.
///
/// **Nichts davon ist gespeichert.** Die Gruppe nennt nur Aufgaben-Ids;
/// Fenster, Fortschritt und Packliste werden daraus gerechnet.
class SeasonBundle {
  final String id;
  final String title;
  final String description;

  /// Die Aufgaben, in der Reihenfolge, in der gearbeitet wird.
  final List<String> taskIds;

  const SeasonBundle({
    required this.id,
    required this.title,
    required this.description,
    required this.taskIds,
  });

  /// Die Aufgaben aus dem Katalog, in der Reihenfolge von [taskIds].
  ///
  /// Eine Id, die es im Katalog nicht gibt, fällt heraus statt zu werfen:
  /// Eine Gruppe soll keinen Bildschirm umbringen, weil eine Aufgabe
  /// umbenannt wurde.
  List<SeasonTask> get tasks => [
        for (final id in taskIds)
          if (SeasonCatalog.byId(id) != null) SeasonCatalog.byId(id)!,
      ];

  /// Steht in diesem Monat (1–12) mindestens eine der Aufgaben an?
  bool coversMonth(int month) => tasks.any((t) => t.coversMonth(month));

  /// Die Monate, in denen etwas aus der Gruppe ansteht – aufsteigend.
  ///
  /// Abgeleitet und nicht hingeschrieben: Verschiebt sich das Fenster einer
  /// Aufgabe, verschiebt sich die Gruppe mit.
  List<int> get monthsCovered => [
        for (var m = 1; m <= 12; m++)
          if (coversMonth(m)) m,
      ];
}

/// Die Gruppen des Imkerjahres. Wie der Aufgabenkatalog Fachwissen und
/// deshalb im Code, nicht in der Datenbank.
class SeasonBundleCatalog {
  static const List<SeasonBundle> bundles = [
    SeasonBundle(
      id: 'fruehjahr',
      title: 'Frühjahrsvorbereitung',
      description:
          'Alles, was im Frühjahr an jedes Volk kommt – in einem Gang und '
          'mit einer Packliste. Die Mengen richten sich nach den Völkern, '
          'bei denen die Arbeit noch offen ist.',
      taskIds: ['auswinterung', 'wabentausch', 'schiede', 'honigraum'],
    ),
  ];

  static SeasonBundle? byId(String id) {
    for (final b in bundles) {
      if (b.id == id) return b;
    }
    return null;
  }
}
