import 'dart:math' as math;

import 'package:beebrain/services/stl_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stl_lesen.dart';

/// Das Dreiecksnetz und die Datei: Kästen, Striche, Löcher, QR-Code.
///
/// Geprüft wird vor allem **Dichtheit**: jede Kante hat ihre Gegenkante, und
/// der Rauminhalt ist positiv. Ein Körper, der das nicht ist, sieht am
/// Bildschirm richtig aus und kommt am Drucker krumm heraus.
void main() {
  group('Die Datei', () {
    test('beginnt nicht mit „solid" und trägt die Zahl der Dreiecke', () {
      final mesh = StlMesh()..box(0, 0, 0, 10, 10, 2);
      final bytes = mesh.toBinary(header: 'Prüfung');
      expect(bytes.length, 84 + 12 * 50);
      expect(String.fromCharCodes(bytes.sublist(0, 5)), isNot('solid'));
      expect(dreiecke(bytes), 12, reason: 'ein Kasten sind sechs Vierecke');
    });

    test('lässt nur ASCII in den Kopf', () {
      final bytes = (StlMesh()..box(0, 0, 0, 1, 1, 1))
          .toBinary(header: 'Wärmeschrank');
      for (var i = 0; i < 80; i++) {
        expect(bytes[i], lessThan(128));
      }
    });
  });

  group('Ein Kasten', () {
    test('ist dicht und zeigt nach außen', () {
      final bytes = (StlMesh()..box(1, 2, 3, 10, 20, 4)).toBinary();
      expect(offeneKanten(bytes), 0, reason: 'ein Kasten hat kein Loch');
      expect(volumen(bytes), closeTo(10 * 20 * 4, 0.01),
          reason: 'das Vorzeichen sagt, wohin die Flächen zeigen');
    });

    test('ohne Maß entsteht nicht', () {
      final mesh = StlMesh()
        ..box(0, 0, 0, 0, 10, 2)
        ..box(0, 0, 0, 10, -1, 2);
      expect(mesh.triangleCount, 0);
    });
  });

  group('Ein Strich', () {
    test('ist dicht und so lang wie gewollt plus die Breite', () {
      final bytes = (StlMesh()..bar(0, 0, 10, 0, 2, 0, 1)).toBinary();
      expect(offeneKanten(bytes), 0);
      // 10 lang, an beiden Enden um 1 verlängert, 2 breit, 1 hoch.
      expect(volumen(bytes), closeTo(12 * 2 * 1, 0.01));
    });

    test('schräg ist genauso dicht', () {
      expect(offeneKanten((StlMesh()..bar(0, 0, 7, 9, 1.2, 0, 0.8)).toBinary()),
          0);
    });

    test('ohne Länge entsteht nicht', () {
      expect((StlMesh()..bar(3, 3, 3, 3, 1, 0, 1)).triangleCount, 0);
    });
  });

  group('Eine Platte mit Löchern', () {
    test('ohne Loch ist ein Kasten', () {
      final mesh = StlMesh();
      addPlateWithHoles(mesh, const StlRect(0, 0, 50, 30), 2, const []);
      expect(mesh.triangleCount, 12);
    });

    test('mit einem Loch ist dicht', () {
      final mesh = StlMesh();
      addPlateWithHoles(
          mesh, const StlRect(0, 0, 50, 30), 2, [const StlHole(25, 15, 3)]);
      expect(offeneKanten(mesh.toBinary()), 0);
    });

    test('mit zwei Löchern ist dicht', () {
      final mesh = StlMesh();
      addPlateWithHoles(mesh, const StlRect(0, 0, 70, 40), 2.4, [
        const StlHole(6, 20, 2),
        const StlHole(64, 20, 2),
      ]);
      expect(offeneKanten(mesh.toBinary()), 0);
    });

    test('hat so viel Rauminhalt wie die Platte ohne die Löcher', () {
      final mesh = StlMesh();
      addPlateWithHoles(mesh, const StlRect(0, 0, 50, 30), 2, [
        const StlHole(12, 15, 2.5),
        const StlHole(38, 15, 2.5),
      ]);
      const ohneLoch = 50 * 30 * 2;
      final loecher = 2 * math.pi * 2.5 * 2.5 * 2;
      // Der Kreis ist ein Vieleck: etwas kleiner als der Kreis, also bleibt
      // etwas mehr Material stehen. Zwei Prozent Luft.
      expect(volumen(mesh.toBinary()),
          closeTo(ohneLoch - loecher, loecher * 0.02));
    });

    test('hat keine Wand da, wo kein Loch ist', () {
      // Eine Wand mitten im Material macht den Körper nicht undicht und
      // ändert den Rauminhalt nicht — der Slicer zieht dort aber doch eine
      // Naht, und auf dem Schild steht hinterher ein Strich, den niemand
      // gewollt hat. Darum wird die Oberfläche nachgerechnet: zwei
      // Deckflächen ohne das Loch, die vier Außenwände und die Wand im Loch.
      final mesh = StlMesh();
      addPlateWithHoles(mesh, const StlRect(0, 0, 50, 30), 2, [
        const StlHole(25, 15, 4),
      ]);
      const loch = 4.0;
      final deckel = 2 * (50 * 30 - math.pi * loch * loch);
      const aussen = 2 * (50 + 30) * 2;
      final lochwand = 2 * math.pi * loch * 2;
      expect(flaeche(mesh.toBinary()),
          closeTo(deckel + aussen + lochwand, 2),
          reason: 'mehr Fläche heißt: es stehen Wände im Material');
    });

    test('weist ein Loch ab, das über den Rand geht', () {
      expect(
          () => addPlateWithHoles(StlMesh(), const StlRect(0, 0, 50, 30), 2,
              [const StlHole(2, 15, 3)]),
          throwsArgumentError);
    });

    test('weist Löcher ab, die nicht auf einer Höhe liegen', () {
      expect(
          () => addPlateWithHoles(StlMesh(), const StlRect(0, 0, 50, 30), 2, [
                const StlHole(10, 10, 2),
                const StlHole(40, 20, 2),
              ]),
          throwsArgumentError,
          reason: 'die Streifen-Zerlegung trägt nur eine Lochhöhe — was sie '
              'nicht kann, sagt sie, statt krumm herauszukommen');
    });

    test('weist ein Loch ohne Durchmesser ab', () {
      expect(
          () => addPlateWithHoles(StlMesh(), const StlRect(0, 0, 50, 30), 2,
              [const StlHole(25, 15, 0)]),
          throwsArgumentError);
    });

    test('weist zwei Löcher ab, die sich im Weg stehen', () {
      expect(
          () => addPlateWithHoles(StlMesh(), const StlRect(0, 0, 50, 30), 2, [
                const StlHole(20, 15, 6),
                const StlHole(26, 15, 6),
              ]),
          throwsArgumentError);
    });

    test('ohne Dicke entsteht nicht', () {
      expect(
          () => addPlateWithHoles(
              StlMesh(), const StlRect(0, 0, 50, 30), 0, const []),
          throwsArgumentError);
    });
  });

  group('Der QR-Code', () {
    test('legt Punkte in das Feld und hält den hellen Rand frei', () {
      final mesh = StlMesh();
      addQrRelief(mesh, 'BEE-1234', x: 0, y: 0, size: 30, z: 2, height: 0.8);
      expect(mesh.triangleCount, greaterThan(0));
      final g = Grenzen(mesh.toBinary());
      // Vier Module Rand bei 21 Modulen und 30 mm: 30/29 ≈ 1,03 je Modul.
      expect(g.minX, greaterThan(3.5));
      expect(g.maxX, lessThan(26.5));
      expect(g.minY, greaterThan(3.5));
      expect(g.maxY, lessThan(26.5));
    });

    test('setzt die dunklen Punkte, nicht die hellen', () {
      // Die linke obere Ecke ist in **jedem** QR-Code dunkel: dort sitzt das
      // Suchmuster. Fehlt dort Material, ist der Code verkehrt herum, und
      // dann liest ihn kein Handy.
      final mesh = StlMesh();
      addQrRelief(mesh, 'BEE-1234', x: 0, y: 0, size: 30, z: 2, height: 0.8);
      final zelle = 30 / (21 + 8);
      final ecke = [4 * zelle, 30 - 4 * zelle];
      final treffer = punkte(mesh.toBinary()).any((p) =>
          (p[0] - ecke[0]).abs() < 0.001 && (p[1] - ecke[1]).abs() < 0.001);
      expect(treffer, isTrue,
          reason: 'das Suchmuster links oben muss erhaben sein');
    });

    test('ohne Inhalt entsteht nicht', () {
      expect(
          () => addQrRelief(StlMesh(), '   ',
              x: 0, y: 0, size: 30, z: 2, height: 0.8),
          throwsArgumentError);
    });
  });
}
