/// Die Füllgewichte, mit denen diese Imkerei arbeitet – in Gramm.
///
/// **Eine Quelle, nicht fünf.** Vorher stand `[250, 500, 1000]` an fünf
/// Stellen im Code: im Posten-Formular, in den Buchungsregeln, im
/// Abfüll-Dialog und zweimal an der Bestellung. Wer eine Größe dazunahm,
/// nahm sie an einer Stelle dazu – die anderen vier erfuhren nie davon.
///
/// Die drei üblichen stehen fest. Alles andere kommt aus dem, was schon
/// benutzt wird: Wer ein 80-g-Glas anlegt, hat 80 g danach überall. Die
/// Größe lebt also davon, dass ein Posten oder eine Regel sie trägt, und
/// nicht von einer Liste, die daneben gepflegt werden müsste.
class JarSizes {
  /// Was ohne Zutun dasteht: die drei Gläser des Deutschen Imkerbundes.
  static const List<int> standard = [250, 500, 1000];

  /// Die kleinste Größe, die sich eintippen lässt.
  ///
  /// Zehn Gramm: Kleiner gibt es kein Glas, und eine 0 wäre keine Größe –
  /// sie würde beim Abfüllen durch Null teilen.
  static const int min = 10;

  /// Die größte. Ein 25-kg-Eimer ist das Größte, was hier abgefüllt wird.
  static const int max = 25000;

  /// Die anzubietenden Größen: die üblichen und alles, was schon benutzt
  /// wird – aufsteigend, jede einmal.
  ///
  /// Unsinn fällt heraus: `null`, Null, Negatives und alles jenseits von
  /// [min] und [max]. So kann eine kaputte Zeile in der Datenbank keinen
  /// Chip erzeugen, den niemand erklären kann.
  static List<int> offered(Iterable<int?> inUse) {
    final alle = <int>{...standard};
    for (final g in inUse) {
      if (g != null && g >= min && g <= max) alle.add(g);
    }
    return alle.toList()..sort();
  }

  /// Wie eine Größe geschrieben wird: „500 g", „1 kg", „1500 g".
  ///
  /// In Kilo nur, was glatt aufgeht. Vorher galt `g >= 1000 ? '1 kg'` –
  /// damit las sich **jedes** Gewicht ab einem Kilo als „1 kg", ein
  /// 1500-g-Posten also als 1-kg-Posten.
  static String labelOf(int g) =>
      g >= 1000 && g % 1000 == 0 ? '${g ~/ 1000} kg' : '$g g';

  /// Eine eingetippte Größe lesen. `null`, wenn es keine ist.
  ///
  /// Nimmt „80", „80 g", „80g" und „1 kg"/„1kg" – wer eine Größe eintippt,
  /// schreibt die Einheit oft mit, und daran soll es nicht scheitern.
  /// Kommazahlen nicht: ein halbes Gramm Füllgewicht gibt es nicht.
  static int? parse(String text) {
    final sauber = text.trim().toLowerCase().replaceAll(' ', '');
    if (sauber.isEmpty) return null;

    var zahl = sauber;
    var faktor = 1;
    if (sauber.endsWith('kg')) {
      zahl = sauber.substring(0, sauber.length - 2);
      faktor = 1000;
    } else if (sauber.endsWith('g')) {
      zahl = sauber.substring(0, sauber.length - 1);
    }

    final wert = int.tryParse(zahl);
    if (wert == null) return null;
    final gramm = wert * faktor;
    return gramm >= min && gramm <= max ? gramm : null;
  }
}
