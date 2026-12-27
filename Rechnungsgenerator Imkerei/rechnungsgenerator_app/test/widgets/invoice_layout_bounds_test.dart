import 'package:beebrain/widgets/invoice_layout_canvas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prüft die Grenzen des Entwurfsbogens.
///
/// Bis Build 126 stürzte die App ab, sobald man ein Element anfasste, das
/// über den Blattrand hinausragte: `wert.clamp(unten, oben)` wirft in
/// Dart, sobald `unten > oben` ist, und genau das wird aus
/// `refWidth - pos.w`, wenn das Element breiter als das Blatt ist.
void main() {
  // A4 bei 72 Punkten je Zoll — dieselben Maße wie im Bogen.
  const blattBreite = 595.0;
  const blattHoehe = 842.0;

  group('haltZwischen', () {
    test('lässt einen Wert zwischen den Grenzen stehen', () {
      expect(haltZwischen(300, 0, blattBreite), 300);
    });

    test('hebt einen zu kleinen Wert auf die Untergrenze', () {
      expect(haltZwischen(-50, 0, blattBreite), 0);
    });

    test('zieht einen zu großen Wert auf die Obergrenze', () {
      expect(haltZwischen(900, 0, blattBreite), blattBreite);
    });

    test('wirft nicht, wenn die Obergrenze unter der Untergrenze liegt', () {
      // Das ist der Fall, der abstürzen ließ: ein Element von 700 Punkten
      // Breite auf einem 595 Punkte breiten Blatt ergibt als Obergrenze
      // 595 - 700 = -105.
      expect(() => haltZwischen(10, 0, blattBreite - 700), returnsNormally);
      expect(haltZwischen(10, 0, blattBreite - 700), 0,
          reason: 'Passt das Element nicht aufs Blatt, schlägt es links an');
    });

    test('hält die Mindestgröße, auch wenn rechts kein Platz mehr ist', () {
      // Ein Element, das bei x = 590 sitzt: 595 - 590 = 5, also weniger
      // als die Mindestbreite von 20.
      expect(() => haltZwischen(40, 20, blattBreite - 590), returnsNormally);
      expect(haltZwischen(40, 20, blattBreite - 590), 20,
          reason: 'Schmaler als die Mindestbreite darf nichts werden');
    });

    test('gibt bei gleichen Grenzen genau diesen Wert', () {
      expect(haltZwischen(5, 100, 100), 100);
      expect(haltZwischen(500, 100, 100), 100);
    });

    test('rechnet auch senkrecht mit der Blatthöhe', () {
      expect(haltZwischen(1000, 0, blattHoehe - 60), blattHoehe - 60);
      expect(haltZwischen(10, 0, blattHoehe - 900), 0,
          reason: 'Höher als das Blatt heißt: oben anschlagen');
    });
  });

  group('Der Bogen übersteht ein Element außerhalb des Blatts', () {
    /// Baut den Bogen mit genau einem Element auf [pos].
    Future<Map<String, ElementPos>> zeige(
        WidgetTester tester, ElementPos pos) async {
      var letztes = <String, ElementPos>{};
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: InvoiceLayoutCanvas(
              elements: [
                LayoutElement(
                  id: 'probe',
                  label: 'Probe',
                  builder: (_) => const Text('Probe'),
                ),
              ],
              initialLayout: {'probe': pos},
              onLayoutChanged: (l) => letztes = l,
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return letztes;
    }

    testWidgets('ein zu breites Element lässt sich ziehen', (tester) async {
      // 700 Punkte breit auf einem 595 Punkte breiten Blatt.
      await zeige(tester, const ElementPos(x: 0, y: 40, w: 700, h: 50));
      await tester.drag(find.text('Probe'), const Offset(30, 10));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Ein Element breiter als das Blatt darf die App nicht '
              'zum Absturz bringen, wenn man es anfasst');
    });

    testWidgets('ein zu hohes Element lässt sich ziehen', (tester) async {
      await zeige(tester, const ElementPos(x: 20, y: 0, w: 100, h: 900));
      await tester.drag(find.text('Probe'), const Offset(10, 30));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Dasselbe senkrecht: höher als das Blatt darf nicht '
              'abstürzen');
    });

  });

  group('Die Größengriffe überstehen Randlagen', () {
    // Was nach dem Zug im Bogen steht. Bleibt die Karte leer, hat der Zug
    // den Griff nicht erwischt — dann prüft der Test nichts und muss
    // rot werden.
    late Map<String, ElementPos> danach;
    // Wo das Element auf dem Bogen liegt — gebraucht, um den Punkt zu
    // finden, an dem ein Griff überhaupt angefasst werden kann.
    late Rect element;

    /// Baut den Bogen in Blattgröße auf und wählt das Element aus.
    ///
    /// In Blattgröße ist der Maßstab genau 1, darum sind die Zahlen hier
    /// dieselben wie im Bogen. Der Testbildschirm wird dafür groß genug
    /// gemacht: A4 ist 842 Punkte hoch, die voreingestellten 600 reichen
    /// nicht und der Bogen liefe über.
    Future<void> zeigeUndWaehle(WidgetTester tester, ElementPos pos) async {
      danach = {};
      // Der Maßstab ist 1 und der Bogen sitzt bei (0, 0), darum ist
      // das Rechteck des Elements genau das aus [pos].
      element = Rect.fromLTWH(pos.x, pos.y, pos.w, pos.h);
      tester.view.physicalSize = const Size(900, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: blattBreite,
            child: InvoiceLayoutCanvas(
              elements: [
                LayoutElement(
                  id: 'probe',
                  label: 'Probe',
                  builder: (_) => const Text('Probe'),
                ),
              ],
              initialLayout: {'probe': pos},
              onLayoutChanged: (l) => danach = Map<String, ElementPos>.from(l),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      // Erst das Antippen lässt die Griffe erscheinen.
      await tester.tap(find.text('Probe'));
      await tester.pumpAndSettle();
    }

    Finder griff(String name) => find.byKey(ValueKey('griff_${name}_probe'));

    /// Zieht an einem Griff und gibt zurück, was danach im Bogen steht.
    ///
    /// Angefasst wird **nicht** die Mitte des Griffs: Die Griffe ragen
    /// über den Elementrand hinaus, und dort draußen nimmt Flutter keine
    /// Berührung mehr an. Bei einem schmalen Element liegt die Mitte des
    /// Griffs schon im Freien, und der Zug ginge ins Leere. Darum fasst
    /// der Zug in der Mitte der Fläche an, die Griff und Element
    /// **gemeinsam** haben.
    ///
    /// Gezogen wird in zehn Schritten, nicht in einem Sprung: Ein
    /// `drag` schickt die ganze Strecke auf einmal, und damit setzt sich
    /// der Zug-Erkenner des Griffs nicht durch — die Geste versandet.
    /// Der Weg muss zudem über `kTouchSlop` (18 Punkte) hinausgehen,
    /// sonst wertet Flutter die Berührung gar nicht erst als Zug.
    Future<ElementPos> zieh(
        WidgetTester tester, String name, Offset weg) async {
      final gemeinsam = tester.getRect(griff(name)).intersect(element);
      expect(gemeinsam.width > 0 && gemeinsam.height > 0, isTrue,
          reason: 'Der Griff „$name“ muss eine Fläche auf dem Element '
              'haben, sonst ist er überhaupt nicht zu treffen');
      final geste = await tester.startGesture(gemeinsam.center);
      for (var i = 0; i < 10; i++) {
        await geste.moveBy(weg / 10);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await geste.up();
      await tester.pumpAndSettle();
      final neu = danach['probe'];
      expect(neu, isNotNull,
          reason: 'Der Zug am Griff „$name“ muss im Bogen angekommen '
              'sein — sonst prüft dieser Test nichts');
      return neu!;
    }

    testWidgets('rechte Kante, wenn rechts kein Platz mehr ist',
        (tester) async {
      // x = 580 lässt bis zum Blattrand nur 15 Punkte — weniger als die
      // Mindestbreite von 20. Ohne Schutz wirft `clamp(20, 15)`.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 580, y: 40, w: 10, h: 50));
      expect(griff('rechts'), findsOneWidget,
          reason: 'Der Griff an der rechten Kante muss am ausgewählten '
              'Element dastehen');
      final neu = await zieh(tester, 'rechts', const Offset(50, 0));
      expect(tester.takeException(), isNull,
          reason: 'Ein Element am rechten Blattrand darf beim Ziehen an '
              'der Kante nicht abstürzen');
      expect(neu.w, 20.0,
          reason: 'Rechts ist kein Platz mehr, also bleibt die '
              'Mindestbreite von 20 stehen');
    });

    testWidgets('untere Kante, wenn unten kein Platz mehr ist',
        (tester) async {
      // y = 830 lässt bis zum Blattende 12 Punkte, wieder unter 20.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 50, y: 830, w: 100, h: 10));
      expect(griff('unten'), findsOneWidget,
          reason: 'Der Griff an der unteren Kante muss dastehen');
      final neu = await zieh(tester, 'unten', const Offset(0, 50));
      expect(tester.takeException(), isNull,
          reason: 'Ein Element am unteren Blattrand darf beim Ziehen an '
              'der Kante nicht abstürzen');
      expect(neu.h, 20.0,
          reason: 'Unten ist kein Platz mehr, also bleibt die '
              'Mindesthöhe von 20 stehen');
    });

    testWidgets('obere Kante bei einem sehr flachen Element',
        (tester) async {
      // Die obere Kante rechnet `cur.y + cur.h - 20`: 5 + 10 - 20 = -5.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 50, y: 5, w: 100, h: 10));
      expect(griff('oben'), findsOneWidget,
          reason: 'Der Griff an der oberen Kante muss dastehen');
      final neu = await zieh(tester, 'oben', const Offset(0, -50));
      expect(tester.takeException(), isNull,
          reason: 'Ein flaches Element am oberen Blattrand darf beim '
              'Ziehen an der Kante nicht abstürzen');
      expect(neu.y, 0.0,
          reason: 'Weiter als bis zum oberen Blattrand geht es nicht');
    });

    testWidgets('linke Kante bei einem sehr schmalen Element',
        (tester) async {
      // Die linke Kante rechnet `cur.x + cur.w - 20`: 5 + 10 - 20 = -5.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 5, y: 40, w: 10, h: 50));
      expect(griff('links'), findsOneWidget,
          reason: 'Der Griff an der linken Kante muss dastehen');
      final neu = await zieh(tester, 'links', const Offset(-50, 0));
      expect(tester.takeException(), isNull,
          reason: 'Ein schmales Element am linken Blattrand darf beim '
              'Ziehen an der Kante nicht abstürzen');
      expect(neu.x, 0.0,
          reason: 'Weiter als bis zum linken Blattrand geht es nicht');
    });

    testWidgets('die Ecke, wenn rechts und unten kein Platz mehr ist',
        (tester) async {
      // Die Ecke rechnet beides zugleich: 595 - 580 = 15 und
      // 842 - 830 = 12, beide unter der Mindestgröße von 20.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 580, y: 830, w: 10, h: 10));
      expect(griff('ecke'), findsOneWidget,
          reason: 'Der Griff an der Ecke muss dastehen');
      final neu = await zieh(tester, 'ecke', const Offset(50, 50));
      expect(tester.takeException(), isNull,
          reason: 'In der unteren rechten Blattecke darf das Ziehen an '
              'der Ecke nicht abstürzen — dort laufen beide Grenzen '
              'zugleich über');
      expect(neu.w, 20.0,
          reason: 'Rechts ist kein Platz: Mindestbreite bleibt');
      expect(neu.h, 20.0,
          reason: 'Unten ist kein Platz: Mindesthöhe bleibt');
    });
  });
}
