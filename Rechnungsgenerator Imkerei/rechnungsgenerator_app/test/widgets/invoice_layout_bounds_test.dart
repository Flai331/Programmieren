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

  // Was nach dem Zug im Bogen steht. Bleibt die Karte leer, hat der Zug
  // den Griff nicht erwischt — dann prüft der Test nichts und muss
  // rot werden.
  late Map<String, ElementPos> danach;

  /// Baut den Bogen in Blattgröße auf und wählt das Element aus.
  ///
  /// In Blattgröße ist der Maßstab genau 1, darum sind die Zahlen hier
  /// dieselben wie im Bogen. Der Testbildschirm wird dafür groß genug
  /// gemacht: A4 ist 842 Punkte hoch, die voreingestellten 600 reichen
  /// nicht und der Bogen liefe über.
  Future<void> zeigeUndWaehle(WidgetTester tester, ElementPos pos,
      {bool istBild = false}) async {
    danach = {};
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
                isImage: istBild,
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
    await tester.tapAt(tester.getCenter(find.text('Probe')));
    await tester.pumpAndSettle();
  }

  Finder griff(String name) => find.byKey(ValueKey('griff_${name}_probe'));

  Future<void> ziehAb(
      WidgetTester tester, Offset start, Offset weg) async {
    final geste = await tester.startGesture(start);
    for (var i = 0; i < 10; i++) {
      await geste.moveBy(weg / 10);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await geste.up();
    await tester.pumpAndSettle();
  }

  /// Zieht an einem Griff und gibt zurück, was danach im Bogen steht.
  ///
  /// Angefasst wird die **Mitte** des Griffs. Das geht, weil die Griffe
  /// in der Zeichenfläche selbst liegen und nicht mehr im Element:
  /// Dort sind sie auch außerhalb der Elementkante anfassbar.
  ///
  /// Gezogen wird in zehn Schritten, nicht in einem Sprung: Ein
  /// `drag` schickt die ganze Strecke auf einmal, und damit setzt sich
  /// der Zug-Erkenner des Griffs nicht durch — die Geste versandet.
  /// Der Weg muss zudem über `kTouchSlop` (18 Punkte) hinausgehen,
  /// sonst wertet Flutter die Berührung gar nicht erst als Zug.
  Future<ElementPos> zieh(
      WidgetTester tester, String name, Offset weg) async {
    await ziehAb(tester, tester.getCenter(griff(name)), weg);
    final neu = danach['probe'];
    expect(neu, isNotNull,
        reason: 'Der Zug am Griff „$name“ muss im Bogen angekommen '
            'sein — sonst prüft dieser Test nichts');
    return neu!;
  }

  group('Die Größengriffe überstehen Randlagen', () {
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

    testWidgets('ein schmales Feld hat quer fingerbreite Griffe',
        (tester) async {
      // Ein Feld von 20 Punkten Breite — die Mindestbreite. Oben und
      // unten liegen die Griffe quer darüber; wären sie nur so lang wie
      // die Kante, blieben 20 Punkte zum Treffen. Entlang der Kante
      // werden sie darum auf Fingerbreite gestreckt.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 200, y: 300, w: 20, h: 200));
      for (final name in ['oben', 'unten']) {
        expect(tester.getRect(griff(name)).width, greaterThanOrEqualTo(24),
            reason: 'Der Griff „$name“ muss quer mindestens fingerbreit '
                'sein, auch über einem 20 Punkte schmalen Feld');
      }
    });

    testWidgets('ein flaches Feld hat längs fingerbreite Griffe',
        (tester) async {
      await zeigeUndWaehle(
          tester, const ElementPos(x: 200, y: 300, w: 200, h: 20));
      for (final name in ['links', 'rechts']) {
        expect(tester.getRect(griff(name)).height, greaterThanOrEqualTo(24),
            reason: 'Der Griff „$name“ muss längs mindestens fingerbreit '
                'sein, auch neben einem 20 Punkte flachen Feld');
      }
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

  group('Die Größengriffe sind mit dem Finger zu treffen', () {
    const kanten = ['oben', 'unten', 'links', 'rechts'];
    const alle = [...kanten, 'ecke'];
    // Normale Lage: rundherum ist Platz.
    const normal = ElementPos(x: 200, y: 300, w: 150, h: 80);

    Rect flaeche(WidgetTester tester) => tester.getRect(find
        .descendant(
            of: find.byType(InvoiceLayoutCanvas),
            matching: find.byType(Stack))
        .first);

    testWidgets('jeder Griff ist mindestens 24 Punkte dick',
        (tester) async {
      await zeigeUndWaehle(tester, normal);
      for (final name in ['oben', 'unten']) {
        expect(tester.getRect(griff(name)).height,
            greaterThanOrEqualTo(24),
            reason: name);
      }
      for (final name in ['links', 'rechts']) {
        expect(tester.getRect(griff(name)).width,
            greaterThanOrEqualTo(24),
            reason: name);
      }
      final ecke = tester.getRect(griff('ecke'));
      expect(ecke.width, greaterThanOrEqualTo(24));
      expect(ecke.height, greaterThanOrEqualTo(24));
    });

    // Mitten auf dem Blatt und an allen Rändern, wo Griffe nach innen
    // klappen und sich darum in die Quere kommen könnten.
    for (final y in [300.0, 0.0, 10.0, 800.0, 820.0]) {
      testWidgets('oben und unten überlappen nicht, flach bei y = $y',
          (tester) async {
        await zeigeUndWaehle(
            tester, ElementPos(x: 200, y: y, w: 150, h: 22));
        final schnitt = tester
            .getRect(griff('oben'))
            .intersect(tester.getRect(griff('unten')));
        expect(schnitt.height, lessThanOrEqualTo(0));
      });
    }

    for (final x in [300.0, 0.0, 10.0, 555.0, 575.0]) {
      testWidgets('links und rechts überlappen nicht, schmal bei x = $x',
          (tester) async {
        await zeigeUndWaehle(
            tester, ElementPos(x: x, y: 300, w: 20, h: 80));
        // Der Text ist schmaler als sein Element, angetippt ist es.
        final schnitt = tester
            .getRect(griff('links'))
            .intersect(tester.getRect(griff('rechts')));
        expect(schnitt.width, lessThanOrEqualTo(0));
      });
    }

    // Weg und erwartetes Ergebnis (x, y, w, h) je Griff.
    const zuege = {
      'oben': (Offset(0, -50), [200.0, 250.0, 150.0, 130.0]),
      'unten': (Offset(0, 50), [200.0, 300.0, 150.0, 130.0]),
      'links': (Offset(-50, 0), [150.0, 300.0, 200.0, 80.0]),
      'rechts': (Offset(50, 0), [200.0, 300.0, 200.0, 80.0]),
      'ecke': (Offset(50, 50), [200.0, 300.0, 200.0, 130.0]),
    };
    for (final name in alle) {
      testWidgets('ein Zug auf die Mitte kommt an: $name', (tester) async {
        await zeigeUndWaehle(tester, normal);
        final (weg, soll) = zuege[name]!;
        final neu = await zieh(tester, name, weg);
        final ist = [neu.x, neu.y, neu.w, neu.h];
        for (var i = 0; i < 4; i++) {
          // Die ersten Punkte des Wegs gehen an den Zug-Erkenner
          // verloren, darum die großzügige Toleranz.
          expect(ist[i], closeTo(soll[i], 20), reason: '$name, Wert $i');
          if (soll[i] != [normal.x, normal.y, normal.w, normal.h][i]) {
            expect(ist[i],
                isNot([normal.x, normal.y, normal.w, normal.h][i]));
          }
        }
      });
    }

    testWidgets('die Elementfläche bleibt zum Verschieben frei',
        (tester) async {
      await zeigeUndWaehle(tester, normal);
      // Mitte des Elements, die Zeichenfläche beginnt hinter dem Rahmen.
      final mitte = flaeche(tester).topLeft + const Offset(275, 340);
      await ziehAb(tester, mitte, const Offset(50, 50));
      final neu = danach['probe']!;
      expect(neu.x, greaterThan(normal.x));
      expect(neu.y, greaterThan(normal.y));
      expect(neu.w, normal.w);
      expect(neu.h, normal.h);
    });

    /// Liegt der Griff ganz auf der Zeichenfläche?
    void erwarteInnen(WidgetTester tester, String name) {
      final blatt = flaeche(tester);
      final g = tester.getRect(griff(name));
      expect(g.left, greaterThanOrEqualTo(blatt.left), reason: name);
      expect(g.top, greaterThanOrEqualTo(blatt.top), reason: name);
      expect(g.right, lessThanOrEqualTo(blatt.right), reason: name);
      expect(g.bottom, lessThanOrEqualTo(blatt.bottom), reason: name);
    }

    // Flach und am Rand: Der nach innen geklappte Griff darf das Element
    // nicht zudecken, sonst ließe es sich nicht mehr verschieben.
    testWidgets('flach bei y = 0 bleibt zum Verschieben frei',
        (tester) async {
      await zeigeUndWaehle(
          tester, const ElementPos(x: 200, y: 0, w: 150, h: 22));
      expect(tester.getRect(griff('oben')).height, 11);
      final mitte = flaeche(tester).topLeft + const Offset(275, 11);
      await ziehAb(tester, mitte, const Offset(0, 80));
      final neu = danach['probe']!;
      expect(neu.y, greaterThan(0));
      expect(neu.h, 22);
    });

    testWidgets('schmal bei x = 0 bleibt zum Verschieben frei',
        (tester) async {
      await zeigeUndWaehle(
          tester, const ElementPos(x: 0, y: 300, w: 60, h: 80));
      expect(tester.getRect(griff('links')).width, 24);
      final mitte = flaeche(tester).topLeft + const Offset(30, 340);
      await ziehAb(tester, mitte, const Offset(80, 0));
      final neu = danach['probe']!;
      expect(neu.x, greaterThan(0));
      expect(neu.w, 60);
    });

    testWidgets('füllt das Element das Blatt, bleibt die Hälfte frei',
        (tester) async {
      await zeigeUndWaehle(
          tester, const ElementPos(x: 0, y: 300, w: 593, h: 80));
      expect(tester.getRect(griff('links')).width, 24);
      expect(tester.getRect(griff('rechts')).width, 24);
    });

    testWidgets('am oberen Rand klappt der Griff nach innen',
        (tester) async {
      await zeigeUndWaehle(
          tester, const ElementPos(x: 200, y: 0, w: 150, h: 80));
      erwarteInnen(tester, 'oben');
      expect(tester.getRect(griff('oben')).top, flaeche(tester).top);
      final neu = await zieh(tester, 'oben', const Offset(0, 50));
      expect(neu.y, greaterThan(0));
      expect(neu.h, lessThan(80));
    });

    testWidgets('am linken Rand klappt der Griff nach innen',
        (tester) async {
      await zeigeUndWaehle(
          tester, const ElementPos(x: 0, y: 300, w: 150, h: 80));
      erwarteInnen(tester, 'links');
      expect(tester.getRect(griff('links')).left, flaeche(tester).left);
      final neu = await zieh(tester, 'links', const Offset(50, 0));
      expect(neu.x, greaterThan(0));
      expect(neu.w, lessThan(150));
    });

    testWidgets('unten rechts bleiben Ecke und Kanten auf dem Blatt',
        (tester) async {
      // Rechte und untere Kante liegen genau am Blattrand.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 445, y: 762, w: 150, h: 80));
      for (final name in ['unten', 'rechts', 'ecke']) {
        erwarteInnen(tester, name);
      }
      final neu = await zieh(tester, 'ecke', const Offset(-50, -50));
      expect(neu.w, lessThan(150));
      expect(neu.h, lessThan(80));
    });

    testWidgets('jeder Griff ist zu sehen', (tester) async {
      await zeigeUndWaehle(tester, normal);
      for (final name in alle) {
        final farbig = find.descendant(
            of: griff(name),
            matching: find.byWidgetPredicate((w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).color ==
                    const Color(0xFFfda085)));
        expect(farbig, findsOneWidget, reason: name);
        final strich = tester.getSize(farbig);
        expect(strich.shortestSide, name == 'ecke' ? 16 : 3,
            reason: 'Ein Strich, keine eingefärbte Fläche: $name');
      }
    });

    testWidgets('ein Antippen des Griffs hebt die Auswahl nicht auf',
        (tester) async {
      await zeigeUndWaehle(tester, normal);
      for (final name in alle) {
        await tester.tap(griff(name));
        await tester.pumpAndSettle();
        expect(griff(name), findsOneWidget, reason: name);
      }
    });

    testWidgets('Spiegelknöpfe bleiben neben geklappten Griffen '
        'antippbar', (tester) async {
      // Wie das Kopfbild auf dem Handy: flach und nah an beiden Rändern.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 11, y: 11, w: 320, h: 34),
          istBild: true);
      await tester.tap(find.byIcon(Icons.swap_horiz));
      await tester.pumpAndSettle();
      expect(danach['probe']?.flipH, isTrue);
      await tester.tap(find.byIcon(Icons.swap_vert));
      await tester.pumpAndSettle();
      expect(danach['probe']?.flipV, isTrue);
    });
  });

  group('Kleine Felder lassen sich treffen (Build 135)', () {
    // Zwei Felder nebeneinander, so dicht, dass die Griffe des einen
    // über dem anderen liegen. Genau dort gingen bis Build 134 Tipper
    // verloren, die dem Nachbarn galten. a liegt obenauf: Gezeichnet
    // wird in der Reihenfolge der Liste, das letzte liegt oben.
    Future<void> zeigeZwei(
      WidgetTester tester, {
      required ElementPos a,
      required ElementPos b,
    }) async {
      tester.view.physicalSize = const Size(900, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: blattBreite,
            child: InvoiceLayoutCanvas(
              elements: [
                for (final id in ['b', 'a'])
                  LayoutElement(
                    id: id,
                    label: id,
                    builder: (_) => Text('Feld $id'),
                  ),
              ],
              initialLayout: {'a': a, 'b': b},
              onLayoutChanged: (_) {},
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.text('Feld a')));
      await tester.pumpAndSettle();
    }

    Finder griffVon(String id, String name) =>
        find.byKey(ValueKey('griff_${name}_$id'));

    // Wie weit das orange Quadrat von der oberen linken Ecke seiner
    // Grifffläche entfernt sitzt. Die Fläche ist 24 Punkte breit, das
    // Quadrat 16 — oben links angeschlagen liegt seine Mitte bei 8,
    // unten rechts bei 16.
    Offset quadratVersatz(WidgetTester tester) {
      final feld = griff('ecke');
      return tester.getCenter(find.descendant(
              of: feld, matching: find.byIcon(Icons.open_in_full))) -
          tester.getTopLeft(feld);
    }

    testWidgets('die Ecke sitzt draußen, wie die Kantengriffe',
        (tester) async {
      // Mitten auf dem Blatt ist ringsum Platz, also liegt jeder Griff
      // außerhalb des Feldes — die Ecke auch. Früher saß sie 24 Punkte
      // weiter innen und deckte ein kleines Feld zu.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 200, y: 300, w: 60, h: 40));
      final ecke = tester.getTopLeft(griff('ecke'));
      expect(ecke.dx, tester.getTopLeft(griff('rechts')).dx,
          reason: 'Die Ecke steht in derselben Spalte wie der rechte '
              'Kantengriff — draußen an der Kante');
      expect(ecke.dy, tester.getTopLeft(griff('unten')).dy,
          reason: 'Und in derselben Zeile wie der untere');
      // Das Quadrat sitzt an der Ecke des Elements, hier also oben
      // links in seiner Fläche.
      final versatz = quadratVersatz(tester);
      expect(versatz.dx, lessThan(12),
          reason: 'Das orange Quadrat klebt an der Elementecke, nicht '
              'am äußeren Rand des Griffs');
      expect(versatz.dy, lessThan(12));
    });

    testWidgets('am Blattrand klappt sie nach innen', (tester) async {
      // Unten rechts ist kein Platz mehr. Dann muss sie nach innen,
      // sonst läge sie außerhalb der Zeichenfläche und wäre nicht
      // mehr anzufassen.
      await zeigeUndWaehle(
          tester, const ElementPos(x: 520, y: 780, w: 70, h: 55));
      final bogen = find.byType(InvoiceLayoutCanvas);
      final ecke = griff('ecke');
      expect(tester.getBottomRight(ecke).dx,
          lessThanOrEqualTo(tester.getBottomRight(bogen).dx),
          reason: 'Die Ecke darf nicht über den rechten Blattrand '
              'hinausragen');
      expect(tester.getBottomRight(ecke).dy,
          lessThanOrEqualTo(tester.getBottomRight(bogen).dy),
          reason: 'Und nicht über den unteren');
      expect(tester.getTopLeft(ecke).dx,
          tester.getTopLeft(griff('rechts')).dx,
          reason: 'Auch eingeklappt bleibt sie bei ihrem Kantengriff');
      // Eingeklappt liegt die Elementecke auf der anderen Seite der
      // Grifffläche, das Quadrat also unten rechts.
      final versatz = quadratVersatz(tester);
      expect(versatz.dx, greaterThan(12),
          reason: 'Nach innen geklappt sitzt das Quadrat unten rechts — '
              'wieder an der Elementecke');
      expect(versatz.dy, greaterThan(12));
    });

    testWidgets('ein Tipp auf einen Griff geht an das Feld darunter',
        (tester) async {
      // Der rechte Griff von a ist 24 Punkte breit und liegt damit auf
      // b. Wer dort tippt, meint b — nicht den Griff von a.
      await zeigeZwei(
        tester,
        a: const ElementPos(x: 100, y: 100, w: 100, h: 50),
        b: const ElementPos(x: 205, y: 100, w: 100, h: 50),
      );
      expect(griffVon('a', 'rechts'), findsOneWidget,
          reason: 'a ist ausgewählt, also stehen seine Griffe da');

      await tester.tapAt(tester.getCenter(griffVon('a', 'rechts')));
      await tester.pumpAndSettle();

      expect(griffVon('b', 'rechts'), findsOneWidget,
          reason: 'Der Tipp lag über b — jetzt ist b ausgewählt');
      expect(griffVon('a', 'rechts'), findsNothing);
    });

    testWidgets('über leerem Grund bleibt die Auswahl stehen',
        (tester) async {
      // Hier liegt unter dem Griff nichts. Die Auswahl aufzuheben, weil
      // jemand den Griff knapp verfehlt hat, wäre ärgerlicher als gar
      // nichts zu tun.
      await zeigeZwei(
        tester,
        a: const ElementPos(x: 100, y: 100, w: 100, h: 50),
        b: const ElementPos(x: 100, y: 600, w: 100, h: 50),
      );
      await tester.tapAt(tester.getCenter(griffVon('a', 'rechts')));
      await tester.pumpAndSettle();

      expect(griffVon('a', 'rechts'), findsOneWidget,
          reason: 'a bleibt ausgewählt');
      expect(griffVon('b', 'rechts'), findsNothing);
    });

    testWidgets('ein verdecktes Feld wird nicht hervorgeholt',
        (tester) async {
      // a liegt auf dem großen b und klebt am linken Blattrand, darum
      // klappt sein linker Griff nach innen und liegt auf a selbst.
      // Dort sieht man a, nicht b — also darf der Tipp nicht b
      // hervorholen, nur weil b an derselben Stelle auch liegt.
      await zeigeZwei(
        tester,
        a: const ElementPos(x: 0, y: 150, w: 60, h: 40),
        b: const ElementPos(x: 0, y: 100, w: 300, h: 200),
      );
      await tester.tapAt(tester.getCenter(griffVon('a', 'links')));
      await tester.pumpAndSettle();

      expect(griffVon('a', 'links'), findsOneWidget,
          reason: 'a bleibt ausgewählt — dort ist a zu sehen');
      expect(griffVon('b', 'links'), findsNothing);
    });

    testWidgets('ziehen geht weiter, der Tipp nimmt es dem Zug nicht weg',
        (tester) async {
      // Der neue Tipp-Erkenner sitzt auf demselben Griff wie der Zug.
      // Gewinnt er die Geste, ließe sich nichts mehr vergrößern.
      await zeigeZwei(
        tester,
        a: const ElementPos(x: 100, y: 100, w: 100, h: 50),
        b: const ElementPos(x: 205, y: 100, w: 100, h: 50),
      );
      final vorher = tester.getTopLeft(griffVon('a', 'rechts')).dx;
      await ziehAb(tester, tester.getCenter(griffVon('a', 'rechts')),
          const Offset(60, 0));

      expect(griffVon('a', 'rechts'), findsOneWidget,
          reason: 'Nach einem Zug ist immer noch a ausgewählt — der '
              'Tipp-Erkenner darf die Auswahl nicht an b abgeben');
      // Von den 60 gezogenen Punkten kommen 36 an: Die ersten Schritte
      // gehen drauf, bis der Zug-Erkenner die Geste für sich
      // entschieden hat. Das war vor Build 135 genauso — geprüft wird
      // hier, dass überhaupt noch gezogen wird.
      expect(tester.getTopLeft(griffVon('a', 'rechts')).dx,
          greaterThan(vorher + 30),
          reason: 'Der Griff ist mitgewandert, a also breiter geworden');
    });
  });
}
