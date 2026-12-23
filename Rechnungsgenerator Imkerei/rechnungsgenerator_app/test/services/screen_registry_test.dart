import 'package:beebrain/models/models.dart';
import 'package:beebrain/screens/screen_builders.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Liste der Bildschirme und ihre Baupläne müssen zueinander passen.
///
/// Beide stehen getrennt: die Liste bei den Modellen, weil sie auch ohne
/// Oberfläche gebraucht wird (zum Säen des Verzeichnisses), die Baupläne bei
/// den Bildschirmen. Getrennt heißt aber nicht: unabhängig. Ein Eintrag ohne
/// Bauplan wäre ein Name in „Mehr", der ins Leere führt; ein Bauplan ohne
/// Eintrag ein Bildschirm, zu dem kein Weg führt.
void main() {
  test('jeder Bildschirm hat einen Bauplan', () {
    for (final bildschirm in ScreenRegistry.all) {
      expect(ScreenBuilders.all.containsKey(bildschirm.key), isTrue,
          reason: '${bildschirm.key} steht in der Liste, aber kein Bauplan '
              'sagt, was aufgehen soll');
    }
  });

  test('jeder Bauplan hat einen Eintrag', () {
    for (final schluessel in ScreenBuilders.all.keys) {
      expect(ScreenRegistry.of(schluessel), isNotNull,
          reason: '$schluessel lässt sich bauen, steht aber in keiner '
              'Liste – also führt kein Weg dorthin');
    }
  });

  test('kein Schlüssel zweimal', () {
    final gesehen = <String>{};
    for (final bildschirm in ScreenRegistry.all) {
      expect(gesehen.add(bildschirm.key), isTrue,
          reason: '${bildschirm.key} steht zweimal da');
    }
  });

  test('Start und Mehr lassen sich nicht aus der Leiste nehmen', () {
    expect(ScreenRegistry.fixedInBar,
        containsAll([ScreenRegistry.start, ScreenRegistry.more]));
  });

  test('jeder Werksplatz ist eine Gruppe, die es gibt', () {
    for (final bildschirm in ScreenRegistry.all) {
      expect(ScreenGroups.defaults, contains(bildschirm.group),
          reason: '${bildschirm.key} steht ab Werk in "${bildschirm.group}" '
              '– diese Gruppe wird aber nie angelegt');
    }
  });

  test('jede Gruppe hat eine Überschrift', () {
    for (final gruppe in ScreenGroups.defaults) {
      expect(ScreenGroups.defaultLabels[gruppe], isNotNull);
    }
  });

  test('ab Werk steht nichts unter „Nicht anzeigen“', () {
    final versteckt = ScreenRegistry.all
        .where((e) => e.group == ScreenGroups.hidden)
        .map((e) => e.key);
    expect(versteckt, isEmpty,
        reason: 'Wer die App zum ersten Mal öffnet, soll alles finden');
  });

  test('ab Werk passt die Leiste in die Leiste', () {
    final inLeiste =
        ScreenRegistry.all.where((e) => e.group == ScreenGroups.bar);
    expect(inLeiste.length, lessThanOrEqualTo(ScreenRegistry.maxInBar));
  });

  test('die Kurzform ist kürzer als der Name oder gleich', () {
    for (final bildschirm in ScreenRegistry.all) {
      expect(bildschirm.barLabel.length,
          lessThanOrEqualTo(bildschirm.label.length),
          reason: '${bildschirm.key}: eine Kurzform, die länger ist, ist '
              'keine');
    }
  });
}
