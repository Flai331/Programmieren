/// Wahrheitswerte und die Datenbank.
///
/// SQLite kennt kein `bool`. Hinein geht 1 oder 0, heraus kommt eine Zahl –
/// und beide Richtungen sind einmal falsch gemacht worden:
///
/// * Ein `bool` in `insert` bricht mit „Invalid argument: true" ab. Daran
///   ließ sich der Brief nicht speichern.
/// * `as bool?` wirft beim Lesen. Mit `as bool?` davor stand dort immer
///   `null`, die Einstellung kam also nie zurück.
///
/// Darum stehen beide Richtungen hier an einer Stelle.
class DbFlag {
  const DbFlag._();

  /// Für `toMap`.
  static int of(bool wert) => wert ? 1 : 0;

  /// Für `fromMap`, auf alles gefasst, was SQLite liefern kann.
  ///
  /// [wennLeer] gilt, wenn die Spalte fehlt oder leer ist: eine Zeile, die
  /// vor der Spalte angelegt wurde, hat sie nicht. Was dann richtig ist,
  /// weiß nur das Feld selbst – die Falzmarken am Brief stehen auf an,
  /// ein gespiegeltes Logo auf aus.
  static bool from(Object? wert, {bool wennLeer = false}) {
    if (wert is bool) return wert;
    if (wert is num) return wert != 0;
    if (wert is String) return wert == '1' || wert.toLowerCase() == 'true';
    return wennLeer;
  }
}
