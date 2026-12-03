/// Die Kürzel der Aufstellungsorte: „Wirtschaftsstand" → „WS".
///
/// Ein Volk heißt „1 WS Zuhause". Dieser Name wird überall gebildet und
/// nirgends gespeichert – zieht das Volk um, heißt es ab dem nächsten
/// Blick anders. Das Kürzel gehört aber nicht an das einzelne Volk,
/// sondern an den Aufstellungsort: alle Völker am Wirtschaftsstand teilen
/// es.
///
/// Darum liegt es hier und nicht im Modell: einmal beim Start aus der
/// Tabelle `place_shorts` gefüllt ([PlaceShortService]) und bei jeder
/// Änderung neu. So bleibt das Modell ohne Datenbank prüfbar, und doch
/// zeigt jeder Bildschirm denselben Namen – es gibt nur diese eine Stelle,
/// die Kürzel kennt.
class PlaceShorts {
  PlaceShorts._();

  /// Kürzel nach Aufstellungsort, Schlüssel klein und getrimmt.
  static Map<String, String> _kuerzel = const {};

  /// Die bekannten Kürzel setzen. Der Dienst ruft das; Tests auch.
  static void use(Map<String, String> kuerzel) {
    final sauber = <String, String>{};
    for (final e in kuerzel.entries) {
      final platz = e.key.trim().toLowerCase();
      final kurz = e.value.trim();
      if (platz.isEmpty || kurz.isEmpty) continue;
      sauber[platz] = kurz;
    }
    _kuerzel = sauber;
  }

  /// Das Kürzel eines Aufstellungsorts, oder null.
  static String? of(String? platz) {
    final gesucht = (platz ?? '').trim().toLowerCase();
    if (gesucht.isEmpty) return null;
    return _kuerzel[gesucht];
  }

  /// Alle bekannten Kürzel, Schlüssel klein geschrieben.
  static Map<String, String> get all => Map.unmodifiable(_kuerzel);

  /// Der Name eines Volkes: Nummer, Kürzel, Standort – „1 WS Zuhause".
  ///
  /// Fehlt das Kürzel, steht der Aufstellungsort ausgeschrieben da
  /// („1 Wirtschaftsstand Zuhause"): geraten wird nicht, und ein Name ohne
  /// den Platz wäre an einem Stand mit zwei Reihen nicht mehr eindeutig.
  /// Fehlt eine Angabe ganz, fällt nur sie weg.
  ///
  /// [kurz] übergibt der Volk-Editor: Dort steht das Kürzel im Feld und
  /// noch nicht in der Tabelle, und der Imker soll beim Tippen sehen, wie
  /// das Volk danach heißt. Sonst gilt das hinterlegte Kürzel.
  static String hiveName(int? nummer, String? platz, String? ort,
      {String? kurz}) {
    final teile = <String>[];
    if (nummer != null) teile.add('$nummer');
    final getippt = (kurz ?? '').trim();
    final kuerzel =
        getippt.isNotEmpty ? getippt : (of(platz) ?? (platz ?? '').trim());
    if (kuerzel.isNotEmpty) teile.add(kuerzel);
    final standort = (ort ?? '').trim();
    if (standort.isNotEmpty) teile.add(standort);
    // Nur eine Nummer ist kein Name – dafür steht „Volk #1" bereit.
    if (teile.length == 1 && nummer != null) return '';
    return teile.join(' ');
  }
}
