import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/widgets/dialog_fields.dart';

/// Was `showFieldDialog` zusagt, muss sie auch halten.
///
/// Der Quelltext-Test `controller_disposal_test.dart` sieht nur, **dass**
/// ein Verwalter im `fields:`-Argument steht. Ob er danach wirklich
/// freigegeben wird — und vor allem: ob er es nicht zu früh wird —,
/// prüfen erst diese Tests.
void main() {
  /// Ob der Verwalter schon freigegeben ist.
  ///
  /// Ein freigegebener `ChangeNotifier` wirft, sobald man ihn benutzt.
  /// Das ist der einzige Weg, es von außen festzustellen.
  bool istFreigegeben(TextEditingController verwalter) {
    void nichts() {}
    try {
      verwalter.addListener(nichts);
      verwalter.removeListener(nichts);
      return false;
    } on FlutterError {
      return true;
    }
  }

  /// Baut eine Seite mit einem Knopf, der den Dialog zeigt.
  Future<TextEditingController> zeigen(
    WidgetTester tester, {
    required List<TextEditingController> felder,
  }) async {
    late BuildContext kontext;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) {
        kontext = ctx;
        return const Scaffold(body: SizedBox());
      }),
    ));
    showFieldDialog<String>(
      context: kontext,
      fields: felder,
      builder: (ctx) => AlertDialog(
        content: TextField(controller: felder.first),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, felder.first.text),
            child: const Text('Fertig'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    return felder.first;
  }

  testWidgets('der Verwalter wird freigegeben, wenn der Dialog weg ist',
      (tester) async {
    final feld = TextEditingController(text: 'Probe');
    await zeigen(tester, felder: [feld]);
    expect(istFreigegeben(feld), isFalse,
        reason: 'Solange der Dialog offen ist, wird nichts freigegeben');

    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();

    expect(istFreigegeben(feld), isTrue,
        reason: 'Ist der Dialog aus dem Baum, muss der Verwalter weg sein — '
            'sonst bleibt er liegen, solange die App läuft');
  });

  testWidgets('solange die Ausblendung läuft, lebt er noch', (tester) async {
    // Das ist die Regel, an der die erste Fassung dieses Builds zerbrach:
    // `await showDialog` kehrt zurück, sobald geschlossen wird, aber die
    // Route steckt dann noch in der Ausblendanimation und hängt mitsamt
    // Textfeld im Baum. Wer dort freigibt, bekommt „A
    // TextEditingController was used after being disposed".
    final feld = TextEditingController(text: 'Probe');
    await zeigen(tester, felder: [feld]);

    await tester.tap(find.text('Fertig'));
    await tester.pump(); // Die Ausblendung fängt gerade erst an.

    expect(istFreigegeben(feld), isFalse,
        reason: 'Mitten in der Ausblendung darf er noch nicht freigegeben '
            'sein: Der aufrufende Code liest hier seinen Wert aus, und das '
            'Textfeld hängt noch im Baum');

    await tester.pumpAndSettle();
    expect(istFreigegeben(feld), isTrue);
  });

  testWidgets('mehrere Verwalter werden alle freigegeben', (tester) async {
    final eins = TextEditingController(text: 'A');
    final zwei = TextEditingController(text: 'B');
    final drei = TextEditingController(text: 'C');
    await zeigen(tester, felder: [eins, zwei, drei]);

    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();

    for (final feld in [eins, zwei, drei]) {
      expect(istFreigegeben(feld), isTrue,
          reason: 'Keiner darf übrig bleiben');
    }
  });

  testWidgets('der Wert kommt beim Aufrufer an', (tester) async {
    // Der Wächter darf sich zwischen Dialog und Aufrufer nicht
    // einmischen: Was `Navigator.pop` mitgibt, muss ankommen.
    late BuildContext kontext;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (ctx) {
        kontext = ctx;
        return const Scaffold(body: SizedBox());
      }),
    ));
    final feld = TextEditingController(text: 'Registriernummer');
    String? angekommen;
    final warten = showFieldDialog<String>(
      context: kontext,
      fields: [feld],
      builder: (ctx) => AlertDialog(
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, feld.text),
            child: const Text('Fertig'),
          ),
        ],
      ),
    ).then((wert) => angekommen = wert);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fertig'));
    await tester.pumpAndSettle();
    await warten;

    expect(angekommen, 'Registriernummer');
  });

  testWidgets('beim Abbrechen wird ebenso freigegeben', (tester) async {
    // Ein Dialog, den man mit dem Zurück-Knopf verlässt, darf nichts
    // liegen lassen — abgebrochen wird öfter als bestätigt.
    final feld = TextEditingController(text: 'Probe');
    await zeigen(tester, felder: [feld]);

    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();

    expect(istFreigegeben(feld), isTrue);
  });
}
