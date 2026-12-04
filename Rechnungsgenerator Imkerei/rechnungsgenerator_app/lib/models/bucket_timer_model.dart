/// Imkerei: Eine Uhr an einem Eimer – etwas, das zu einer Zeit zu tun ist.
///
/// Zwei Dinge in einer Zeile, weil es dieselbe Sache ist:
///
/// * **eine Maßnahme** am Eimer im Wärmeschrank – „nach 6 Stunden drehen":
///   [repeats] ist 1;
/// * **ein Intervall** am Melitherm – „alle 30 Minuten, 7 mal":
///   [repeats] ist 7.
///
/// Die Fälligkeiten stehen **nicht** in der Datenbank. Sie ergeben sich aus
/// [startedAt], [intervalMinutes] und [repeats] – sieben Zeilen für ein
/// Intervall wären siebenmal dieselbe Wahrheit, und eine verschobene Uhr
/// müsste sie alle anfassen. Gespeichert ist nur, was sich nicht ableiten
/// lässt.
///
/// Die Weckzeiten dazu setzt [WarmerAlarms] im Voraus – alle auf einmal, denn
/// sie stehen von Anfang an fest. Jede hängt an [alarmKindOf], damit das
/// Abnehmen dieselbe Kennung trifft wie das Setzen.
class BucketTimerModel {
  /// Die Beschriftung, unter der ein Melitherm-Lauf läuft.
  ///
  /// Eine Konstante, weil zwei Stellen dieselbe Zeile meinen müssen: der
  /// Ablauf, der sie schreibt ([MelithermFlow]), und die Abfrage, die sie
  /// sucht. Eine von Hand eingetragene Maßnahme mit genau diesem Namen
  /// landet mit auf dem Melitherm-Bildschirm – das ist richtig, denn sie
  /// **ist** ein Melitherm-Lauf.
  static const String melithermLabel = 'Melitherm';

  /// Der Takt, mit dem ein Melitherm-Lauf anfängt, wenn es noch keinen
  /// früheren gibt: **alle 30 Minuten, 7 ×**.
  ///
  /// Das ist keine gerechnete Zahl, sondern der Takt aus dem Betrieb – damit
  /// wird am Melitherm gearbeitet. Vorher standen die Felder beim ersten Lauf
  /// leer, und wer das Gerät zum ersten Mal mit der App bedient, muss dann
  /// raten. Ein Startwert, der sich mit einem Griff ändern lässt, ist besser
  /// als ein leeres Feld.
  ///
  /// Sobald an einem Eimer dieser Größe einmal gelaufen wurde, zählt der
  /// letzte Lauf und nicht mehr dieser Wert.
  static const int melithermStartMinutes = 30;
  static const int melithermStartRepeats = 7;

  final String id;

  final String bucketId;

  /// Was zu tun ist: „Eimer drehen", „Eimer tauschen", „Melitherm".
  ///
  /// Freitext mit Vorschlägen: was am Wärmeschrank zu tun ist, weiß der
  /// Imker besser als eine Liste in diesem Quelltext.
  final String label;

  /// Wann die Uhr gestartet wurde. Erste Fälligkeit ist
  /// [startedAt] + [intervalMinutes].
  final DateTime startedAt;

  /// Der Abstand zwischen den Fälligkeiten, in Minuten.
  final int intervalMinutes;

  /// Wie oft es fällig wird. 1 ist die einmalige Maßnahme.
  final int repeats;

  /// Wann die Uhr abgeschlossen wurde – null heißt: sie läuft.
  ///
  /// Abgeschlossen wird von Hand (Stopp-Knopf) oder dadurch, dass der Eimer
  /// aus dem Schrank kommt. Nicht dadurch, dass die letzte Zeit vorbei ist:
  /// eine überfällige Uhr soll sichtbar bleiben.
  final DateTime? doneAt;

  final DateTime createdAt;

  const BucketTimerModel({
    required this.id,
    required this.bucketId,
    required this.label,
    required this.startedAt,
    required this.intervalMinutes,
    required this.repeats,
    this.doneAt,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'bucket_id': bucketId,
        'label': label,
        'started_at': startedAt.toIso8601String(),
        'interval_minutes': intervalMinutes,
        'repeats': repeats,
        'done_at': doneAt?.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  factory BucketTimerModel.fromMap(Map<String, dynamic> m) => BucketTimerModel(
        id: m['id'] as String,
        bucketId: m['bucket_id'] as String,
        label: m['label'] as String,
        startedAt: DateTime.parse(m['started_at'] as String),
        intervalMinutes: (m['interval_minutes'] as num).toInt(),
        repeats: (m['repeats'] as num).toInt(),
        doneAt: m['done_at'] == null
            ? null
            : DateTime.parse(m['done_at'] as String),
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  BucketTimerModel copyWith({DateTime? doneAt, bool clearDone = false}) =>
      BucketTimerModel(
        id: id,
        bucketId: bucketId,
        label: label,
        startedAt: startedAt,
        intervalMinutes: intervalMinutes,
        repeats: repeats,
        doneAt: clearDone ? null : (doneAt ?? this.doneAt),
        createdAt: createdAt,
      );

  /// Läuft die Uhr noch?
  bool get isRunning => doneAt == null;

  /// Wann der [schritt]. Mal fällig ist – gezählt ab 1.
  ///
  /// Außerhalb von 1..[repeats] gerechnet wird trotzdem: die Formel gilt
  /// auch dort, und ein Fehler hier wäre schlimmer als eine Zahl, die
  /// niemand abfragt.
  DateTime dueAtOf(int schritt) =>
      startedAt.add(Duration(minutes: intervalMinutes * schritt));

  /// Alle Fälligkeiten, der Reihe nach.
  List<DateTime> get dueTimes =>
      [for (var i = 1; i <= repeats; i++) dueAtOf(i)];

  /// Die letzte Fälligkeit – danach ist die Uhr durch.
  DateTime get lastDueAt => dueAtOf(repeats);

  /// Der nächste Schritt, der noch aussteht – null, wenn alle vorbei sind.
  int? nextStep(DateTime now) {
    for (var i = 1; i <= repeats; i++) {
      if (dueAtOf(i).isAfter(now)) return i;
    }
    return null;
  }

  /// Wie viele Fälligkeiten schon vorbei sind.
  int passedSteps(DateTime now) {
    var zahl = 0;
    for (var i = 1; i <= repeats; i++) {
      if (!dueAtOf(i).isAfter(now)) zahl++;
    }
    return zahl;
  }

  /// Ist alles vorbei, was diese Uhr zu melden hatte?
  bool isFinished(DateTime now) => nextStep(now) == null;

  /// Die Kennung einer Weckzeit: Uhr **und** Schritt.
  ///
  /// Der Schritt gehört hinein, sonst überschriebe die zweite Meldung eines
  /// Intervalls die erste – dieselbe Falle, die bei „fertig" und „zu lange"
  /// schon einmal zuschlug (siehe `WarmerAlarms.kt`).
  String alarmKindOf(int schritt) => 'uhr:$id#$schritt';

  /// Die Kennungen aller Weckzeiten dieser Uhr – zum Setzen und zum Abnehmen.
  List<String> get alarmKinds =>
      [for (var i = 1; i <= repeats; i++) alarmKindOf(i)];

  /// „alle 30 min, 7 ×" – oder „nach 6 h", wenn es nur einmal fällig wird.
  String get readableSchedule {
    final zeit = readableMinutes(intervalMinutes);
    return repeats <= 1 ? 'nach $zeit' : 'alle $zeit, $repeats ×';
  }

  /// „noch 12 min (3 von 7)", „fällig", „durch".
  String readableNext(DateTime now) {
    final schritt = nextStep(now);
    if (schritt == null) return 'durch';
    final rest = dueAtOf(schritt).difference(now);
    final zahl = repeats <= 1 ? '' : ' ($schritt von $repeats)';
    if (rest.inMinutes < 1) return 'fällig$zahl';
    if (rest.inMinutes < 60) return 'noch ${rest.inMinutes} min$zahl';
    return 'noch ${rest.inHours} h$zahl';
  }

  /// „30 min", „6 h", „1 h 30 min" – eine Dauer, wie sie am Schrank
  /// gesprochen wird.
  static String readableMinutes(int minuten) {
    if (minuten < 60) return '$minuten min';
    final stunden = minuten ~/ 60;
    final rest = minuten % 60;
    return rest == 0 ? '$stunden h' : '$stunden h $rest min';
  }
}
