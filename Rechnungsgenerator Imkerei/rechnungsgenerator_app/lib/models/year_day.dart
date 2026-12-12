import '../utils/app_utils.dart';

/// Ein Tag im Jahr **ohne Jahreszahl** — „15. März".
///
/// Zwei Dinge in dieser App wiederholen sich jedes Jahr am selben Tag: der
/// Stichtag eines Gangs (seit Build 77) und die Blütezeit einer Pflanze
/// (seit Build 79). Beide brauchen dieselbe Rechnung — „welches Datum ist
/// das in diesem Jahr", „wie viele Tage sind es noch" —, und deshalb steht
/// sie hier einmal und nicht zweimal.
///
/// Gespeichert wird `"3-15"`: Monat, Bindestrich, Tag. Ohne Jahr, denn das
/// Jahr steht im Durchgang.
class YearDay {
  /// 1–12.
  final int month;

  /// 1–31; ein Tag, den der Monat nicht hat, rutscht auf dessen Ende.
  final int day;

  const YearDay({required this.month, required this.day});

  /// Liest `"3-15"`. Unleserliches oder Unmögliches gibt null: Lieber kein
  /// Tag als ein falscher, nach dem er dann sucht.
  static YearDay? parse(String? gespeichert) {
    final text = gespeichert?.trim() ?? '';
    if (text.isEmpty) return null;
    final teile = text.split('-');
    if (teile.length != 2) return null;
    final m = int.tryParse(teile[0]);
    final t = int.tryParse(teile[1]);
    if (m == null || t == null) return null;
    if (m < 1 || m > 12 || t < 1 || t > 31) return null;
    return YearDay(month: m, day: t);
  }

  /// Der Tag, an dem ein Datum liegt — die Jahreszahl fällt weg.
  factory YearDay.of(DateTime datum) =>
      YearDay(month: datum.month, day: datum.day);

  String get stored => '$month-$day';

  /// „15. März" – der Monatsname kommt aus `AppUtils`, damit er nicht an
  /// zwei Stellen steht.
  String get label => '$day. ${AppUtils.monthName(month)}';

  /// Der Tag in [year] – am Monatsende abgeschnitten, damit der 31. Februar
  /// nicht in den März rutscht.
  DateTime inYear(int year) {
    final letzter = _lastDayOfMonth(year, month);
    return DateTime(year, month, day > letzter ? letzter : day);
  }

  /// Der letzte Tag eines Monats. Gerechnet in **UTC**: Ein Tag mehr oder
  /// weniger kommt sonst aus der Zeitumstellung, und die hat mit dem
  /// Kalender nichts zu tun.
  static int _lastDayOfMonth(int year, int month) =>
      DateTime.utc(year, month + 1, 1)
          .subtract(const Duration(days: 1))
          .day;

  /// Der wievielte Tag des Jahres, 1 bis 365.
  ///
  /// Gerechnet in **2001**, einem Jahr ohne 29. Februar. Nur so sind zwei
  /// Jahre vergleichbar: Wäre der 1. März in einem Schaltjahr der 61. und
  /// sonst der 60. Tag, wären Blütebeginne aus zwei Jahren um einen Tag
  /// verschoben, ohne dass draußen etwas anders war. Der 29. Februar zählt
  /// deshalb wie der 28.
  ///
  /// Und gerechnet in **UTC**, nicht in Ortszeit: In der Sommerzeit ist ein
  /// Tag seit dem 1. Januar nur 23 Stunden von Mitternacht entfernt, und
  /// `inDays` schneidet die fehlende Stunde ab. Jeder Tag ab Ende März wäre
  /// um einen zu früh — die halbe Trachtsaison.
  int get dayOfYear {
    final tag = inYear(2001);
    return DateTime.utc(2001, tag.month, tag.day)
            .difference(DateTime.utc(2001, 1, 1))
            .inDays +
        1;
  }

  /// Der Tag, der [tage] nach dem 1. Januar liegt — die Umkehrung von
  /// [dayOfYear]. Werte außerhalb 1–365 laufen um, damit ein Mittelwert
  /// nicht in einem leeren Tag endet.
  static YearDay fromDayOfYear(int tage) {
    final gekappt = ((tage - 1) % 365 + 365) % 365;
    final datum = DateTime.utc(2001, 1, 1).add(Duration(days: gekappt));
    return YearDay(month: datum.month, day: datum.day);
  }

  /// Liegt dieser Tag im Zeitraum [von] bis [bis], beide eingeschlossen?
  ///
  /// Läuft der Zeitraum über den Jahreswechsel (Haselnuss von Dezember bis
  /// Februar), ist [bis] der kleinere Wert — dann gilt „außerhalb"
  /// umgekehrt. Ohne diesen Fall wäre jeder Winterblüher das ganze Jahr
  /// nicht in Blüte.
  bool isIn(YearDay von, YearDay bis) {
    final tag = dayOfYear;
    final a = von.dayOfYear;
    final b = bis.dayOfYear;
    return a <= b ? tag >= a && tag <= b : tag >= a || tag <= b;
  }

  /// Wie viele Tage von diesem Tag bis [ziel], immer vorwärts gezählt:
  /// 0 heißt heute, 364 ist der weiteste Abstand.
  int daysUntil(YearDay ziel) =>
      ((ziel.dayOfYear - dayOfYear) % 365 + 365) % 365;

  @override
  bool operator ==(Object other) =>
      other is YearDay && other.month == month && other.day == day;

  @override
  int get hashCode => month * 100 + day;

  @override
  String toString() => stored;
}
