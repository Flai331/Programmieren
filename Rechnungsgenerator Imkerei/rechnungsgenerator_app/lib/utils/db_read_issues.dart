import 'package:flutter/foundation.dart';

/// Was beim Lesen aus der Datenbank schiefgegangen ist.
///
/// **Warum es das gibt:** Die Lesefunktionen der Datenbank gaben bei einem
/// Fehler eine leere Liste zurück. Am Gerät sieht das genauso aus wie „es
/// ist nichts da": kein Volk, kein Eimer, kein Kunde. Wer nicht weiß, dass
/// er vorhin zwölf Völker hatte, hält das für die Wahrheit — und wer es
/// weiß, kann nichts damit anfangen, weil nirgends steht, was fehlgeschlagen
/// ist. Der Fehler stand nur im Protokoll, und das sieht man erst in einem
/// Fehlerbericht.
///
/// Jetzt wird jeder Lesefehler hier vermerkt. Der Start-Bildschirm zeigt
/// einen Streifen, solange etwas vermerkt ist, und von dort führt der Weg
/// auf die Seite mit den Einzelheiten und zum Fehlerbericht.
@immutable
class DbReadIssue {
  /// Die Funktion, in der es passierte — `getAllHiveActions`.
  final String operation;

  /// Die Tabelle, um die es ging — `hive_actions`.
  final String table;

  /// Was schiefging, im Klartext der Datenbank.
  final String message;

  /// Die Kennung der Zeile, wenn eine einzelne Zeile unleserlich war.
  /// Null heißt: die Abfrage selbst ist nicht durchgekommen.
  final String? rowId;

  final DateTime at;

  const DbReadIssue({
    required this.operation,
    required this.table,
    required this.message,
    required this.at,
    this.rowId,
  });

  /// Eine einzelne Zeile war unleserlich, der Rest der Liste kam durch.
  bool get isSingleRow => rowId != null;

  /// Was im Fehlerbericht steht.
  String get line => '[$table] $operation'
      '${rowId == null ? '' : ' (Zeile $rowId)'}: $message';
}

/// Die Sammelstelle. Statisch, weil die Datenbank selbst statisch
/// erreichbar ist und ein Lesefehler überall auftreten kann — auch, wo
/// gerade kein Bildschirm aufgebaut wird.
class DbReadIssues {
  DbReadIssues._();

  /// Höchstzahl. Läuft eine Tabelle Zeile für Zeile auf, soll die Liste
  /// nicht den Speicher füllen; was zuerst kam, ist das Aufschlussreichste
  /// und bleibt darum stehen.
  static const int max = 50;

  static final List<DbReadIssue> _all = [];

  /// Wie viele Lesefehler vermerkt sind. Daran hängt der Streifen auf dem
  /// Start-Bildschirm.
  static final ValueNotifier<int> count = ValueNotifier<int>(0);

  /// Die Vermerke, der erste zuerst.
  static List<DbReadIssue> get all => List.unmodifiable(_all);

  /// Wie viele es insgesamt waren — auch die, die über [max] hinaus nicht
  /// aufbewahrt wurden. Ohne diese Zahl stünde dort „50", während es
  /// hunderte waren.
  static int get total => _total;
  static int _total = 0;

  /// Einen Lesefehler vermerken.
  ///
  /// Derselbe Fehler aus derselben Funktion wird nicht zweimal vermerkt:
  /// Eine Liste, die alle zwei Sekunden neu geladen wird, schriebe sonst
  /// in einer Minute dreißig gleiche Zeilen, und die eine andere, auf die
  /// es ankommt, wäre nicht mehr zu finden.
  static void note({
    required String operation,
    required String table,
    required String message,
    String? rowId,
  }) {
    final schon = _all.any((i) =>
        i.operation == operation &&
        i.table == table &&
        i.rowId == rowId &&
        i.message == message);
    _total++;
    // Gezählt, aber nicht zweimal aufbewahrt. Am Zähler ändert sich dabei
    // nichts: `schon` heißt, dass die Zeile schon in [_all] steht, also
    // stimmt [count] bereits.
    if (schon) return;
    if (_all.length < max) {
      _all.add(DbReadIssue(
        operation: operation,
        table: table,
        message: message,
        rowId: rowId,
        at: DateTime.now(),
      ));
    }
    count.value = _all.length;
  }

  /// Abhaken. Der Streifen verschwindet, bis wieder etwas schiefgeht.
  static void clear() {
    _all.clear();
    _total = 0;
    count.value = 0;
  }
}
