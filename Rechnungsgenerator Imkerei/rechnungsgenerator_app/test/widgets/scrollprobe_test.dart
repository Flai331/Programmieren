import 'package:beebrain/widgets/invoice_layout_canvas.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prüft, ob sich am Entwurfsbogen überhaupt etwas ziehen lässt, wenn er
/// — wie im echten Bildschirm „Design & Vorlagen" — in einer scrollenden
/// Seite liegt.
void main() {
  const blattBreite = 595.0;
  late Map<String, ElementPos> danach;
  late ScrollController seite;
  var doppelt = 0;

  Future<void> bauen(
    WidgetTester tester,
    ElementPos pos, {
    double start = 0,
    double? touchSlop,
  }) async {
    danach = {};
    doppelt = 0;
    seite = ScrollController(initialScrollOffset: start);
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      // Android-Geräte melden oft eine kleinere Schwelle als die 18
      // Punkte, mit denen Flutter sonst rechnet.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          gestureSettings: DeviceGestureSettings(touchSlop: touchSlop),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          controller: seite,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const SizedBox(height: 400, child: Placeholder()),
              SizedBox(
                width: blattBreite,
                child: InvoiceLayoutCanvas(
                  elements: [
                    LayoutElement(
                      id: 'probe',
                      label: 'Probe',
                      builder: (_) => const Text('Probe'),
                      onDoubleTap: () => doppelt++,
                    ),
                  ],
                  initialLayout: {'probe': pos},
                  onLayoutChanged: (l) =>
                      danach = Map<String, ElementPos>.from(l),
                ),
              ),
              const SizedBox(height: 400, child: Placeholder()),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> ziehen(WidgetTester tester, Offset von, Offset weg) async {
    final geste = await tester.startGesture(von);
    for (var i = 0; i < 10; i++) {
      await geste.moveBy(weg / 10);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await geste.up();
    await tester.pumpAndSettle();
  }

  /// Waehlt das Element aus und gibt die linke obere Ecke des Bogens.
  ///
  /// Nach dem Tippen muss die Doppeltipp-Frist ablaufen: Das Element hat
  /// ein [onDoubleTap], darum haelt Flutter das einfache Antippen so
  /// lange zurueck. `pumpAndSettle` allein wartet darauf nicht — ohne
  /// das Warten bleibt nichts ausgewaehlt, und der Test prueft ins Leere.
  Future<Offset> waehlen(WidgetTester tester) async {
    final bogen = tester.getTopLeft(find.byType(InvoiceLayoutCanvas));
    await tester.tapAt(bogen + const Offset(200, 325));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    return bogen;
  }

  testWidgets('senkrecht verschieben in der scrollenden Seite',
      (tester) async {
    await bauen(tester, const ElementPos(x: 100, y: 300, w: 200, h: 50));
    final mitte = await waehlen(tester) + const Offset(200, 325);
    await ziehen(tester, mitte, const Offset(0, 80));
    final neu = danach['probe'];
    expect(neu, isNotNull,
        reason: 'Der Zug muss überhaupt im Bogen ankommen — kommt '
            'nichts an, hat die scrollende Seite die Geste '
            'geschluckt');
    expect(neu!.y, isNot(300.0),
        reason: 'Ein senkrechter Zug am Element muss das Element '
            'verschieben, nicht die Seite scrollen');
  });

  testWidgets('waagerecht verschieben in der scrollenden Seite',
      (tester) async {
    await bauen(tester, const ElementPos(x: 100, y: 300, w: 200, h: 50));
    // Massstab 1: Die Zeichenflaeche ist genau blattBreite breit, also
    // liegt das Element bei (100,300) bis (300,350) auf ihr.
    final mitte = await waehlen(tester) + const Offset(200, 325);
    await ziehen(tester, mitte, const Offset(80, 0));
    final neu = danach['probe'];
    expect(neu, isNotNull,
        reason: 'Der Zug muss überhaupt im Bogen ankommen');
    expect(neu!.x, isNot(100.0));
  });

  const lage = ElementPos(x: 100, y: 300, w: 200, h: 50);

  /// Wählt das Element aus und gibt den Punkt auf dem Bogen zurück.
  Future<Offset> waehle(WidgetTester tester) async {
    final bogen = tester.getTopLeft(find.byType(InvoiceLayoutCanvas));
    await tester.tapAt(bogen + const Offset(200, 325));
    // Die Doppeltipp-Frist abwarten, erst dann zählt das Antippen.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    return bogen;
  }

  for (final slop in [null, 8.0]) {
    for (final name in ['oben', 'unten', 'links', 'rechts', 'ecke']) {
      for (final weg in const [
        Offset(0, 80),
        Offset(0, -80),
        Offset(80, 0),
      ]) {
        testWidgets('Griff $name, Weg $weg, Schwelle $slop', (tester) async {
          await bauen(tester, lage, start: 100, touchSlop: slop);
          await waehle(tester);
          final griff = find.byKey(ValueKey('griff_${name}_probe'));
          await ziehen(tester, tester.getCenter(griff), weg);
          expect(danach['probe'], isNotNull,
              reason: 'Der Zug muss im Bogen ankommen');
          expect(seite.offset, 100, reason: 'Die Seite bleibt stehen');
          // Wirkt die Richtung auf diesen Griff, ändert sich die Größe.
          final senkrecht = weg.dy != 0;
          final wirkt = name == 'ecke' ||
              (senkrecht
                  ? name == 'oben' || name == 'unten'
                  : name == 'links' || name == 'rechts');
          final neu = danach['probe']!;
          expect(neu.w != lage.w || neu.h != lage.h, wirkt);
        });
      }
    }

    testWidgets('Element senkrecht nach dem Auswählen, Schwelle $slop',
        (tester) async {
      await bauen(tester, lage, start: 100, touchSlop: slop);
      final bogen = await waehle(tester);
      await ziehen(
          tester, bogen + const Offset(200, 325), const Offset(0, -80));
      expect(danach['probe'], isNotNull);
      expect(danach['probe']!.y, lessThan(300));
      expect(seite.offset, 100, reason: 'Die Seite bleibt stehen');
    });

    testWidgets('ein nicht ausgewähltes Element scrollt die Seite, '
        'Schwelle $slop', (tester) async {
      await bauen(tester, lage, start: 100, touchSlop: slop);
      // Ohne Auswählen. Der Bogen liegt in einer scrollenden Seite, und
      // das Kopfbild einer echten Rechnung ist 555 von 595 Punkten
      // breit: Hätte jedes Element den Vorrang-Erkenner, verschöbe jeder
      // Wischer über dem Bogen ein Feld, statt zu blättern — und
      // gespeichert wäre es sofort. Angefasst wird erst nach dem
      // Antippen.
      final bogen = tester.getTopLeft(find.byType(InvoiceLayoutCanvas));
      await ziehen(
          tester, bogen + const Offset(200, 325), const Offset(0, -80));
      expect(danach['probe'], isNull,
          reason: 'Ein nicht ausgewähltes Element darf sich nicht '
              'verschieben lassen');
      expect(seite.offset, greaterThan(100),
          reason: 'Stattdessen blättert die Seite weiter');
    });

    testWidgets('ein Zug auf den leeren Blattgrund scrollt, Schwelle $slop',
        (tester) async {
      await bauen(tester, lage, start: 100, touchSlop: slop);
      final bogen = await waehle(tester);
      await ziehen(
          tester, bogen + const Offset(450, 325), const Offset(0, -80));
      expect(seite.offset, greaterThan(100),
          reason: 'Neben den Elementen muss die Seite weiter scrollen');
      expect(danach, isEmpty, reason: 'Kein Element darf sich bewegen');
    });

    testWidgets('ein Zug neben dem Bogen scrollt, Schwelle $slop',
        (tester) async {
      await bauen(tester, lage, start: 100, touchSlop: slop);
      await ziehen(tester, const Offset(800, 500), const Offset(0, -80));
      expect(seite.offset, greaterThan(100));
      expect(danach, isEmpty);
    });
  }

  testWidgets('Antippen und Doppeltippen gehen weiter', (tester) async {
    await bauen(tester, lage, start: 100, touchSlop: 8);
    final bogen = await waehle(tester);
    final griff = find.byKey(const ValueKey('griff_unten_probe'));
    expect(griff, findsOneWidget);
    await tester.tap(griff);
    await tester.pumpAndSettle();
    expect(griff, findsOneWidget);
    // Ein leicht wackelnder Finger bleibt ein Antippen.
    final mitte = bogen + const Offset(200, 325);
    for (var i = 0; i < 2; i++) {
      final geste = await tester.startGesture(mitte);
      await geste.moveBy(const Offset(0, 5));
      await geste.up();
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pumpAndSettle();
    expect(doppelt, 1);
    expect(danach, isEmpty);
  });
}
