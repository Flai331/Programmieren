import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Platz unter einer Liste, über der ein Schwebeknopf liegt.
///
/// Warum dafür ein Test: Die Zahl allein sagt nichts. Entscheidend ist, dass
/// sie **mit der Schrift wächst** — sonst legt sich der Knopf bei großer
/// Systemschrift auf die letzte Zeile, und genau die braucht man meistens.
/// Ein festes `96` sieht im Code völlig harmlos aus; nur dieser Test merkt es.
void main() {
  /// Liest `fabPadding` unter einer bestimmten Schriftgröße ab.
  Future<double> polsterBei(WidgetTester tester, double faktor) async {
    late double gelesen;
    await tester.pumpWidget(MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(faktor)),
      child: Builder(builder: (context) {
        gelesen = fabPadding(context);
        return const SizedBox();
      }),
    ));
    return gelesen;
  }

  testWidgets('bei gewöhnlicher Schrift bleibt Platz für den Knopf',
      (tester) async {
    // 56 ist die Höhe eines FloatingActionButton. Weniger als das wäre kein
    // Polster, sondern eine Zusage, die nicht eingehalten wird.
    expect(await polsterBei(tester, 1.0), greaterThanOrEqualTo(56));
  });

  testWidgets('bei doppelter Schrift wird das Polster doppelt so hoch',
      (tester) async {
    final einfach = await polsterBei(tester, 1.0);
    final doppelt = await polsterBei(tester, 2.0);
    expect(doppelt, closeTo(einfach * 2, 0.01),
        reason: 'ein festes Polster würde den Knopf auf die letzte Zeile '
            'legen, sobald die Schrift größer gestellt ist');
  });

  testWidgets('bei kleinerer Schrift wird es nicht größer', (tester) async {
    final einfach = await polsterBei(tester, 1.0);
    expect(await polsterBei(tester, 0.8), lessThan(einfach),
        reason: 'wer die Schrift kleiner stellt, will mehr Liste sehen, '
            'nicht mehr leeren Rand');
  });
}
