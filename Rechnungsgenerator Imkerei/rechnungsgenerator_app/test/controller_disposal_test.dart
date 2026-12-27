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
/// Dateien unter `lib/` und zählt nach. Das ist weniger, als ein echter
/// Leck-Melder könnte — der aber schlägt in Widget-Tests nicht an
/// (ausprobiert in Build 127: Mit entferntem `dispose` blieb er grün,
/// weil er auf die Speicherbereinigung wartet, die im Test nie kommt).
/// Ein Test, der nicht rot werden kann, ist schlimmer als keiner; dieser
/// hier wird rot.
///
/// **Gezählt wird je Fundstelle, nicht je Name.** Bis Build 131 fragte
/// dieser Test nur, ob zu einem Namen *irgendwo* in der Datei ein
/// `dispose()` steht. Wird derselbe Name in zwei Methoden angelegt — und
/// `ctrl` kommt in einer Datei gern mehrfach vor —, reichte ihm ein
/// einziges. So blieben zwei Lecks jahrelang unbemerkt und standen nicht
/// einmal auf der Liste der bekannten.
///
/// **Zwei Wege gelten als Freigabe.** Entweder steht `name.dispose()` da
/// — dann gehört der Verwalter einem `StatefulWidget`, das ihn in seinem
/// `dispose()` hergibt, so wie `_VorlagenNameDialog` in
/// `lib/screens/templates_screen.dart`. Oder der Name steht im
/// `fields:`-Argument eines `showFieldDialog` (siehe
/// `lib/widgets/dialog_fields.dart`), das die Freigabe übernimmt, sobald
/// der Dialog samt Ausblendanimation aus dem Baum ist. Gleich nach
/// `await showDialog` freizugeben ist **kein** gültiger Weg: Der Dialog
/// hängt dann noch im Baum, und die App bricht ab mit „A
/// TextEditingController was used after being disposed".
void main() {
  test('jeder Textfeld-Verwalter wird wieder freigegeben', () {
    final anlegen = RegExp(
      r'^\s*(?:final|late final)\s+(?:TextEditingController\s+)?'
      r'(_?\w+)\s*=\s*TextEditingController\(',
      multiLine: true,
    );
    final uebergeben = RegExp(r'fields:\s*\[([^\]]*)\]');

    final offen = <String>[];
    for (final datei in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final quelle = datei.readAsStringSync();
      final listen =
          uebergeben.allMatches(quelle).map((m) => m.group(1)!).toList();

      final angelegt = <String, int>{};
      for (final treffer in anlegen.allMatches(quelle)) {
        final name = treffer.group(1)!;
        angelegt[name] = (angelegt[name] ?? 0) + 1;
      }

      angelegt.forEach((name, male) {
        final gesperrt = RegExp('\\b${RegExp.escape(name)}\\b');
        final frei = RegExp('\\b${RegExp.escape(name)}\\.dispose\\(\\)')
                .allMatches(quelle)
                .length +
            listen.where(gesperrt.hasMatch).length;
        if (frei < male) {
          offen.add(
              '${datei.path}: $name — ${male}x angelegt, nur ${frei}x '
              'freigegeben');
        }
      });
    }

    expect(
      offen,
      isEmpty,
      reason: 'Hier wird ein Textfeld-Verwalter angelegt und nicht wieder '
          'freigegeben. Entweder gehört er als Feld in ein eigenes '
          'StatefulWidget, das ihn in dessen dispose() hergibt (Vorbild: '
          '_VorlagenNameDialog in lib/screens/templates_screen.dart), oder '
          'der Dialog läuft über showFieldDialog aus '
          'lib/widgets/dialog_fields.dart und bekommt ihn in fields: [...] '
          'mit. Ein dispose() gleich nach "await showDialog" ist zu früh — '
          'der Dialog steckt dann noch in der Ausblendanimation.',
    );
  });
}
