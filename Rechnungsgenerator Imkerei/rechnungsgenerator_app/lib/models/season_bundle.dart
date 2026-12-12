import '../utils/app_utils.dart';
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

/// Der Stichtag eines Gangs, so wie der Imker ihn gesetzt hat.
///
/// Nicht im Katalog, sondern in den App-Einstellungen: Wann ein Betrieb
/// auswintert, hängt an Lage und Wetter und nicht an einem Lehrbuch. Ohne
/// gesetzten Tag bleibt der Gang bei seinem Monatsfenster.
///
/// Eine Zeile `gang_tag_<id>` in `app_settings`, Wert `"3-15"`. Kein Jahr:
/// Der Tag kommt jedes Jahr wieder, das Jahr steht im Durchgang.
class BundleDay {
  /// 1–12.
  final int month;

  /// 1–31; ein Tag, den der Monat nicht hat, rutscht auf dessen Ende.
  final int day;

  const BundleDay({required this.month, required this.day});

  static const String keyPrefix = 'gang_tag_';

  /// Der Name der Einstellung für diesen Gang.
  static String keyFor(String bundleId) => '$keyPrefix$bundleId';

  /// Liest `"3-15"`. Unleserliches oder Unmögliches gibt null: Lieber kein
  /// Tag als ein falscher, nach dem er dann sucht.
  static BundleDay? parse(String? gespeichert) {
    final text = gespeichert?.trim() ?? '';
    if (text.isEmpty) return null;
    final teile = text.split('-');
    if (teile.length != 2) return null;
    final m = int.tryParse(teile[0]);
    final t = int.tryParse(teile[1]);
    if (m == null || t == null) return null;
    if (m < 1 || m > 12 || t < 1 || t > 31) return null;
    return BundleDay(month: m, day: t);
  }

  String get stored => '$month-$day';

  /// „15. März" – der Monatsname kommt aus `AppUtils`, damit er nicht an
  /// zwei Stellen steht.
  String get label => '$day. ${AppUtils.monthName(month)}';

  /// Der Tag in [year] – am Monatsende abgeschnitten, damit der 31. Februar
  /// nicht in den März rutscht.
  DateTime inYear(int year) {
    final letzter = DateTime(year, month + 1, 1)
        .subtract(const Duration(days: 1))
        .day;
    return DateTime(year, month, day > letzter ? letzter : day);
  }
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
    SeasonBundle(
      id: 'abraeumen',
      title: 'Abräumen und behandeln',
      description:
          'Die letzte Ernte und die Sommerbehandlung gehören zusammen: Erst '
          'wenn der Honig heraus ist, darf die Säure hinein. Ein Gang, eine '
          'Packliste.',
      taskIds: ['honigernte', 'varroa_sommer'],
    ),
    SeasonBundle(
      id: 'einwintern',
      title: 'Einwintern',
      description:
          'Auffüttern und winterfest machen – in einem Gang, damit du nicht '
          'zweimal zu jedem Stand fährst.',
      taskIds: ['einfuetterung', 'wintervorbereitung'],
    ),
  ];

  static SeasonBundle? byId(String id) {
    for (final b in bundles) {
      if (b.id == id) return b;
    }
    return null;
  }
}
