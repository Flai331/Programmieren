import '../models/hive_action_model.dart';
import '../models/hive_model.dart';
import '../models/season_task_model.dart';

/// Warum ein Volk auf der Liste „Was ist zu tun" steht.
enum TodoKind {
  /// Eine Arbeit mit Takt ist wieder dran: Die letzte liegt länger zurück,
  /// als der Takt der Saisonaufgabe erlaubt.
  overdue,

  /// Ein Ableger, an dem zur Königin noch nichts steht.
  nucleusWithoutQueen,

  /// Ein Volk, das in diesem Jahr noch keine Durchsicht hatte.
  noInspection,
}

/// Ein Posten auf der Liste „Was ist zu tun".
///
/// Jeder Posten steht für **ein** Volk und **einen** Grund. Nichts daran ist
/// gespeichert: Die Liste wird aus den Völkern, den Maßnahmen und dem
/// Saisonplan gerechnet und ist beim nächsten Eintrag von selbst wieder weg.
class TodoItem {
  final TodoKind kind;
  final HiveModel hive;

  /// Die Saisonaufgabe, deren Takt abgelaufen ist – nur bei [TodoKind.overdue].
  final SeasonTask? task;

  /// Wann zuletzt etwas dazu eingetragen wurde.
  ///
  /// Bei [TodoKind.overdue] die letzte Maßnahme dieser Aufgabe, bei
  /// [TodoKind.nucleusWithoutQueen] der Tag, an dem der Ableger angelegt
  /// wurde. Bei [TodoKind.noInspection] `null` – es gibt nichts.
  final DateTime? since;

  /// Wie viele Tage das her ist. `null`, wenn [since] `null` ist.
  final int? daysAgo;

  const TodoItem({
    required this.kind,
    required this.hive,
    this.task,
    this.since,
    this.daysAgo,
  });

  /// Was zu tun ist – der Satz, der in der Zeile steht.
  String get title => switch (kind) {
        TodoKind.overdue => task?.title ?? 'Wieder dran',
        TodoKind.nucleusWithoutQueen => 'Königin eintragen',
        TodoKind.noInspection => 'Durchsicht',
      };

  /// Woran man es sieht – der Satz darunter.
  String get detail => switch (kind) {
        TodoKind.overdue =>
          'zuletzt vor ${_tage(daysAgo)} – Takt ${task?.repeatDays} Tage',
        TodoKind.nucleusWithoutQueen =>
          'Ableger seit ${_tage(daysAgo)}, noch kein Eintrag zur Königin',
        TodoKind.noInspection => 'in diesem Jahr noch keine eingetragen',
      };

  static String _tage(int? n) => switch (n) {
        null => 'unbekannter Zeit',
        0 => 'heute',
        1 => 'einem Tag',
        _ => '$n Tagen',
      };
}

/// Rechnet aus, was zu tun ist – ohne Datenbank, damit es prüfbar bleibt.
///
/// **Was hier steht, steht nirgends sonst.** Die Liste zeigt nur, was sich
/// aus den Einträgen ableiten lässt, und sie zeigt bewusst **nicht**, was
/// „Jetzt im Bienenjahr" schon nennt: Dort stehen die Völker, an denen eine
/// Saisonaufgabe im laufenden Fenster noch gar nicht gemacht wurde. Hier
/// stehen die, an denen sie gemacht wurde und **wieder** dran ist.
class TodoService {
  TodoService._();

  /// Ab diesem Monat zählt ein Volk ohne Durchsicht als Posten.
  ///
  /// Bis April steht die Frühjahrsdurchsicht als Saisonaufgabe in „Jetzt im
  /// Bienenjahr"; dasselbe hier noch einmal wäre doppelt. Ab Mai ist das
  /// Fenster vorbei, und ein Volk ohne jede Durchsicht ist dann ein Posten
  /// für sich.
  static const int inspectionFromMonth = 5;

  static List<TodoItem> build({
    required List<HiveModel> hives,
    required List<HiveActionModel> actions,
    required DateTime reference,
  }) {
    final aktive = hives.where((h) => h.isActive).toList(growable: false);
    if (aktive.isEmpty) return const [];

    final proVolk = <String, List<HiveActionModel>>{};
    for (final a in actions) {
      (proVolk[a.hiveId] ??= []).add(a);
    }

    final posten = <TodoItem>[];
    for (final volk in aktive) {
      final eigene = proVolk[volk.id] ?? const <HiveActionModel>[];
      posten.addAll(_overdue(volk, eigene, reference));
      final koenigin = _nucleusWithoutQueen(volk, eigene, reference);
      if (koenigin != null) posten.add(koenigin);
      final durchsicht = _noInspection(volk, eigene, reference);
      if (durchsicht != null) posten.add(durchsicht);
    }

    // Das Dringendste zuerst: erst die abgelaufenen Takte, die längsten
    // oben, dann die fehlenden Einträge.
    posten.sort((a, b) {
      final nachArt = a.kind.index.compareTo(b.kind.index);
      if (nachArt != 0) return nachArt;
      return (b.daysAgo ?? 0).compareTo(a.daysAgo ?? 0);
    });
    return posten;
  }

  /// Arbeiten mit Takt, die wieder dran sind.
  ///
  /// Nur Aufgaben, bei denen der Takt **in der Aufgabe selbst** steht
  /// ([SeasonTask.repeatDays]), und nur, solange ihr Monatsfenster läuft:
  /// Nach der Schwarmzeit ist eine Schwarmkontrolle nicht überfällig,
  /// sondern vorbei.
  static List<TodoItem> _overdue(
    HiveModel volk,
    List<HiveActionModel> actions,
    DateTime reference,
  ) {
    final treffer = <TodoItem>[];
    for (final task in SeasonCatalog.tasks) {
      final takt = task.repeatDays;
      if (takt == null) continue;
      if (!task.coversMonth(reference.month)) continue;

      final fenster = task.currentWindow(reference);
      HiveActionModel? letzte;
      for (final a in actions) {
        if (!fenster.contains(a.date)) continue;
        if (!task.isFulfilledBy(a)) continue;
        if (letzte == null || a.date.isAfter(letzte.date)) letzte = a;
      }
      // Noch gar nichts gemacht? Dann steht das Volk schon unter „Jetzt im
      // Bienenjahr" als offen. Hier doppelt es nicht.
      if (letzte == null) continue;

      final herPrecise = reference.difference(letzte.date).inDays;
      if (herPrecise < takt) continue;
      treffer.add(TodoItem(
        kind: TodoKind.overdue,
        hive: volk,
        task: task,
        since: letzte.date,
        daysAgo: herPrecise,
      ));
    }
    return treffer;
  }

  /// Ein Ableger, an dem zur Königin noch nichts steht.
  ///
  /// Nicht am Tag der Bildung: Vor dem Schlüpfen gibt es nichts
  /// einzutragen, und ein Posten, der sofort erscheint, ist nur Lärm. Darum
  /// erst, wenn der Ableger nicht mehr aus dem laufenden Monat stammt – eine
  /// Kalendergrenze und keine erfundene Frist.
  static TodoItem? _nucleusWithoutQueen(
    HiveModel volk,
    List<HiveActionModel> actions,
    DateTime reference,
  ) {
    if (volk.kind != HiveKinds.nucleus) return null;
    if (volk.queenYear != null) return null;

    final gebildet = volk.createdAt;
    if (gebildet.year == reference.year &&
        gebildet.month == reference.month) {
      return null;
    }
    if (gebildet.isAfter(reference)) return null;

    for (final a in actions) {
      if (a.type == HiveActionTypes.queen) return null;
      if ((a.queenStep ?? '').trim().isNotEmpty) return null;
    }

    return TodoItem(
      kind: TodoKind.nucleusWithoutQueen,
      hive: volk,
      since: gebildet,
      daysAgo: reference.difference(gebildet).inDays,
    );
  }

  /// Ein Volk, das in diesem Jahr noch keine Durchsicht hatte.
  ///
  /// Ein Volk aus dem laufenden Monat fällt heraus – wie beim Ableger: Wer
  /// vorgestern einen Ableger gebildet hat, braucht keine App, die ihm eine
  /// fehlende Durchsicht vorhält.
  static TodoItem? _noInspection(
    HiveModel volk,
    List<HiveActionModel> actions,
    DateTime reference,
  ) {
    if (reference.month < inspectionFromMonth) return null;
    if (volk.createdAt.year == reference.year &&
        volk.createdAt.month == reference.month) {
      return null;
    }

    for (final a in actions) {
      if (a.type != HiveActionTypes.inspection) continue;
      if (a.date.year == reference.year) return null;
    }
    return TodoItem(kind: TodoKind.noInspection, hive: volk);
  }
}
