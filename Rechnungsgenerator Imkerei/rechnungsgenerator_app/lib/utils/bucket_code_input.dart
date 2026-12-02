import 'package:flutter/services.dart';

import 'bucket_code.dart';

/// Setzt die Bindestriche beim Tippen: `FR26002` wird zu `FR-26-002`.
///
/// Die Trenner spielen für den Abgleich keine Rolle – [BucketCode.normalize]
/// wirft sie ohnehin weg. Sie sind für die **Augen** da: Wer einen Code
/// abtippt, der auf dem Deckel in drei Gruppen steht, will ihn auch in
/// drei Gruppen wiedersehen, um vergleichen zu können, ohne zu zählen.
///
/// **Gesetzt wird nur, was der Code selbst hergibt – geraten wird nicht.**
/// Die Zerlegung folgt genau der Regel, nach der die App den Code auch
/// wieder liest ([BucketCode.numberOf] über `_teileZiffern`): bis zu vier
/// Ziffern sind der Zähler allein, fünf oder sechs tragen vorn das
/// Schleuderjahr. Darum bekommt `042` **keinen** Bindestrich – die drei
/// Ziffern allein sind eine gültige Eingabe, und ein Strich davor wäre
/// eine Behauptung über ein Jahr, das nicht dasteht.
///
/// Ist aus der Eingabe keine Zerlegung abzulesen – Buchstaben mitten in
/// den Ziffern, mehr als sechs Ziffern –, bleibt sie ungegliedert stehen.
/// Lieber kein Strich als ein falscher.
class BucketCodeInputFormatter extends TextInputFormatter {
  const BucketCodeInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue alt, TextEditingValue neu) {
    var roh = neu.text;
    var cursor = neu.selection.end;
    if (cursor < 0 || cursor > roh.length) cursor = roh.length;

    // **Löschen bleibt Löschen.** Wer rückwärts über einen Bindestrich
    // geht, hat ihn nicht gemeint – er will das Zeichen davor los. Ohne
    // diesen Zweig setzt die Formatierung den Strich sofort wieder und
    // die Taste tritt auf der Stelle: Der Code lässt sich dann nicht mehr
    // zurückbauen, ohne das Feld zu leeren.
    if (_nurTrennerWeg(alt, neu) && cursor > 0) {
      roh = roh.substring(0, cursor - 1) + roh.substring(cursor);
      cursor -= 1;
    }

    final davor = _zaehle(roh.substring(0, cursor));
    final text = format(roh);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: _stelleNach(text, davor)),
    );
  }

  /// Die Eingabe gegliedert – rein, und darum ohne Feld prüfbar.
  ///
  /// `'fr26002'` → `'FR-26-002'`, `'042'` → `'042'`, `'26042'` →
  /// `'26-042'`.
  static String format(String eingabe) {
    final kern = BucketCode.normalize(eingabe);
    if (kern.isEmpty) return '';

    final kuerzel = RegExp(r'^[A-Z]+').stringMatch(kern) ?? '';
    final rest = kern.substring(kuerzel.length);

    // Buchstaben mitten in den Ziffern: Das ist keine Gliederung, die
    // sich ablesen ließe. Stehen lassen, nicht raten.
    if (rest.contains(RegExp(r'[^0-9]'))) return kern;
    if (rest.isEmpty) return kuerzel;

    final teile = <String>[
      if (kuerzel.isNotEmpty) kuerzel,
      ..._ziffernTeile(rest),
    ];
    return teile.join('-');
  }

  /// Der Ziffernblock, zerlegt wie [BucketCode] ihn auch wieder liest.
  ///
  /// Bis vier Stellen ist er der Zähler allein. Fünf oder sechs tragen
  /// vorn das Schleuderjahr. Mehr als sechs ist keine Eimernummer – dann
  /// wird nichts zerlegt, weil nichts zu zerlegen ist.
  static List<String> _ziffernTeile(String ziffern) {
    const ohneJahr = BucketCode.numberDigits + 1; // 4
    const hoechstens = BucketCode.yearDigits + ohneJahr; // 6
    if (ziffern.length <= ohneJahr || ziffern.length > hoechstens) {
      return [ziffern];
    }
    return [
      ziffern.substring(0, BucketCode.yearDigits),
      ziffern.substring(BucketCode.yearDigits),
    ];
  }

  /// Wurde **nur** ein Trenner gelöscht?
  ///
  /// Genau ein Zeichen weniger, und der Kern – Buchstaben und Ziffern –
  /// ist derselbe geblieben. Dann war das gelöschte Zeichen ein Strich.
  static bool _nurTrennerWeg(TextEditingValue alt, TextEditingValue neu) =>
      alt.text.length - neu.text.length == 1 &&
      BucketCode.normalize(alt.text) == BucketCode.normalize(neu.text);

  /// Wie viele Buchstaben und Ziffern in [text] stehen.
  static int _zaehle(String text) => BucketCode.normalize(text).length;

  /// Die Stelle hinter dem [n]-ten Buchstaben oder der [n]-ten Ziffer.
  ///
  /// So wandert der Cursor mit dem Zeichen, das der Imker gerade getippt
  /// hat, und nicht mit der Zeichenzahl – sonst stünde er nach jedem neu
  /// gesetzten Bindestrich eine Stelle zu weit links.
  static int _stelleNach(String text, int n) {
    if (n <= 0) return 0;
    var gezaehlt = 0;
    for (var i = 0; i < text.length; i++) {
      if (RegExp(r'[A-Z0-9]').hasMatch(text[i])) gezaehlt++;
      if (gezaehlt == n) return i + 1;
    }
    return text.length;
  }
}
