import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Ein Textfeld-Verwalter muss wieder freigegeben werden.
///
/// Ein `TextEditingController`, der angelegt und nie mit `dispose()`
/// freigegeben wird, bleibt liegen, solange die App läuft. Bei einem
/// Dialog, den man an einem Arbeitstag fünfzig Mal öffnet, sind das
/// fünfzig. Zu merken ist davon nichts, bis die App ohne Grund träge
/// wird — und dann sucht man an der falschen Stelle.
///
/// **Dies ist ein Quelltext-Test, kein Laufzeittest.** Er liest die
/// Dateien unter `lib/` und sieht nach, ob zu jedem angelegten Verwalter
/// irgendwo ein `dispose()` steht. Das ist weniger, als ein echter
/// Leck-Melder könnte — der aber schlägt in Widget-Tests nicht an
/// (ausprobiert in Build 127: Mit entferntem `dispose` blieb er grün,
/// weil er auf die Speicherbereinigung wartet, die im Test nie kommt).
/// Ein Test, der nicht rot werden kann, ist schlimmer als keiner; dieser
/// hier wird rot.
///
/// **Die Liste unten ist ein eingefrorener Stand, keine Erlaubnis.** Es
/// sind zwanzig Namen an 25 Stellen — derselbe Fehler wie im
/// Vorlagen-Dialog vor Build 127 (manche Namen kommen in einer Datei
/// mehrfach vor, in verschiedenen Methoden). Sie gehören aufgeräumt; bis dahin hält diese Liste
/// fest, dass **nichts dazukommt**. Wer eine aufräumt, nimmt ihre Zeile
/// mit heraus — sonst wird der Test rot, und das ist Absicht: Die Liste
/// soll schrumpfen, nicht wachsen.
const altlasten = <String>{
  'lib/screens/address_book_screen.dart: cityCtrl',
  'lib/screens/address_book_screen.dart: emailCtrl',
  'lib/screens/address_book_screen.dart: nameCtrl',
  'lib/screens/address_book_screen.dart: numberCtrl',
  'lib/screens/address_book_screen.dart: phoneCtrl',
  'lib/screens/address_book_screen.dart: streetCtrl',
  'lib/screens/address_book_screen.dart: zipCtrl',
  'lib/screens/catalog_screen.dart: kuerzel',
  'lib/screens/catalog_screen.dart: label',
  'lib/screens/catalog_screen.dart: striche',
  'lib/screens/design_customizer_screen.dart: ctrl',
  'lib/screens/hive_edit_screen.dart: feld',
  'lib/screens/honey_stock_screen.dart: ctrl',
  'lib/screens/label_maker_screen.dart: ctrl',
  'lib/screens/screen_places_screen.dart: feld',
  'lib/screens/settings_screen.dart: ctrl',
  'lib/screens/stock_item_screen.dart: mengeCtrl',
  'lib/screens/stock_item_screen.dart: notizCtrl',
  'lib/screens/stock_item_screen.dart: problemCtrl',
  'lib/screens/travel_log_screen.dart: feld',
};

void main() {
  test('jeder Textfeld-Verwalter wird wieder freigegeben', () {
    final anlegen = RegExp(
      r'^\s*(?:final|late final)\s+(?:TextEditingController\s+)?'
      r'(_?\w+)\s*=\s*TextEditingController\(',
      multiLine: true,
    );

    final offen = <String>{};
    for (final datei in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final quelle = datei.readAsStringSync();
      for (final treffer in anlegen.allMatches(quelle)) {
        final name = treffer.group(1)!;
        final freigabe = RegExp('\\b${RegExp.escape(name)}\\.dispose\\(\\)');
        if (!freigabe.hasMatch(quelle)) {
          offen.add('${datei.path}: $name');
        }
      }
    }

    expect(
      offen.difference(altlasten),
      isEmpty,
      reason: 'Hier wird ein Textfeld-Verwalter angelegt und nie wieder '
          'freigegeben. Leg ihn als Feld in ein eigenes StatefulWidget und '
          'gib ihn in dessen dispose() frei — so wie '
          '_VorlagenNameDialog in lib/screens/templates_screen.dart.',
    );
    expect(
      altlasten.difference(offen),
      isEmpty,
      reason: 'Diese Stellen sind aufgeräumt. Nimm sie oben aus der Liste '
          'heraus, damit die Liste den Stand sagt und nicht mehr.',
    );
  });
}
