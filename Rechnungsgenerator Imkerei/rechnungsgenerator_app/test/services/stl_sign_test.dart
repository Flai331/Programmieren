import 'dart:math' as math;

import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/stl_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stl_lesen.dart';

/// Das Schild als Ganzes: was draufsteht, wie es aufgeteilt wird, wie es
/// hält.
const _mass =
    SignDimensions(width: 70, height: 40, thickness: 2.4, titleHeight: 8);

/// Ein breites, flaches Schild ohne Code — dann ist alles, was über der
/// Platte steht, Schrift, und man kann sie ausmessen.
const _breit =
    SignDimensions(width: 120, height: 40, thickness: 3, titleHeight: 10);

void main() {
  final service = StlService();

  group('Was aufs Schild soll', () {
    test('ohne Klartext entsteht nicht', () {
      expect(() => SignSpec(title: '  '), throwsArgumentError);
    });

    test('mit leerem Code entsteht nicht — dann lieber ohne', () {
      expect(() => SignSpec(title: 'Stand', code: '  '), throwsArgumentError);
    });

    test('ohne Code ist in Ordnung', () {
      expect(SignSpec.blank('Platz 4').code, isNull);
    });

    test('nimmt Titel und zweite Zeile vom Aufkleber', () {
      final eimer = HoneyBucketModel(
        id: 'e1',
        code: 'S-01',
        number: 1,
        variety: 'sommerbluete',
        harvestDate: DateTime(2026, 7, 1),
        filledKg: 25,
        state: 'eingelagert',
        createdAt: DateTime(2026, 7, 1),
      );
      final schild = SignSpec.forBucket(eimer);
      expect(schild.code, 'S-01');
      expect(schild.title, 'S-01');
      expect(schild.subtitle, contains('2026'),
          reason: 'auf dem Schild steht, was auch auf dem Aufkleber steht');
    });
  });

  group('Die Aufteilung', () {
    test('ohne Code gehört die ganze Breite dem Text', () {
      final l = SignLayout.of(SignSpec.blank('PLATZ 4'), _mass);
      expect(l.qrSize, 0);
      expect(l.hasQr, isFalse);
      expect(l.textX, l.margin);
    });

    test('mit Code nimmt der Code links ein Quadrat', () {
      final l =
          SignLayout.of(SignSpec(code: 'BEE-1', title: 'STAND 1'), _mass);
      expect(l.qrSize, greaterThan(0));
      expect(l.qrSize, lessThanOrEqualTo(_mass.height - 2 * l.margin));
      expect(l.qrSize, lessThanOrEqualTo(_mass.width / 2));
      expect(l.textX, greaterThan(l.qrSize));
    });

    test('der Rand ist mindestens so groß wie die Platte dick ist', () {
      // Eine dünne Platte bekommt 2 mm, eine dicke so viel, wie sie dick
      // ist — sonst steht die Schrift auf einem dicken Schild am Abgrund.
      expect(
          SignLayout.of(SignSpec.blank('A'),
                  const SignDimensions(
                      width: 60, height: 40, thickness: 1, titleHeight: 8))
              .margin,
          2.0);
      expect(
          SignLayout.of(SignSpec.blank('A'),
                  const SignDimensions(
                      width: 60, height: 40, thickness: 5, titleHeight: 8))
              .margin,
          5.0);
    });

    test('verkleinert die Schrift, wenn der Text zu lang ist', () {
      final kurz = SignLayout.of(SignSpec.blank('AB'), _mass);
      final lang = SignLayout.of(
          SignSpec.blank('WÄRMESCHRANK IM KELLER HINTEN'), _mass);
      expect(kurz.shrunk, isFalse);
      expect(lang.shrunk, isTrue);
      expect(lang.titleHeight, lessThan(kurz.titleHeight));
    });

    test('verkleinert auch, wenn zwei Zeilen zu hoch wären', () {
      // Ein flaches Schild: in der Höhe ist nur für eine große Zeile Platz.
      const flach = SignDimensions(
          width: 120, height: 14, thickness: 1, titleHeight: 10);
      final eine = SignLayout.of(SignSpec.blank('AB'), flach);
      final zwei =
          SignLayout.of(SignSpec(title: 'AB', subtitle: 'CD'), flach);
      expect(eine.titleHeight, greaterThan(zwei.titleHeight * 1.5),
          reason: 'zwei Zeilen übereinander brauchen kleinere Schrift');
      expect(zwei.subtitleHeight, closeTo(zwei.titleHeight * 0.6, 0.0001));
    });

    test('sagt, ob es eine zweite Zeile gibt', () {
      // Daran hängt zweierlei: das Netz setzt die zweite Zeile, und der
      // Bildschirm schreibt ihre Höhe hin. Stünde die Frage an beiden Stellen
      // eigens da, sagte der Bildschirm irgendwann „zweite Zeile 4 mm" für
      // ein Schild, auf dem nur eine Zeile steht.
      const mass = SignDimensions(
          width: 80, height: 40, thickness: 2, titleHeight: 8);
      expect(SignLayout.of(SignSpec.blank('PLATZ 4'), mass).hasSubtitle,
          isFalse);
      expect(SignLayout.of(SignSpec.blank('PLATZ 4'), mass).subtitleHeight, 0);
      expect(
          SignLayout.of(
                  SignSpec(title: 'PLATZ 4', subtitle: 'KELLER'), mass)
              .hasSubtitle,
          isTrue);
    });

    // Eine zu kleine Platte fällt auch den Prüfungen danach auf — aber die
    // sagen etwas anderes („der Text passt nicht"), und dann kürzt man den
    // Text, obwohl die Platte zu klein ist. Darum wird hier nicht nur
    // geprüft, **dass** abgewiesen wird, sondern **womit**.
    Matcher sagtRand() => throwsA(isA<ArgumentError>().having(
        (e) => e.message.toString(), 'Meldung', contains('Rand')));

    test('weist eine Platte ab, die kleiner ist als ihr Rand', () {
      expect(
          () => SignLayout.of(
              SignSpec.blank('A'),
              const SignDimensions(
                  width: 3, height: 3, thickness: 4, titleHeight: 2)),
          sagtRand());
    });

    test('weist ein Schild ohne Maße ab', () {
      expect(
          () => SignLayout.of(
              SignSpec.blank('A'),
              const SignDimensions(
                  width: 0, height: 10, thickness: 1, titleHeight: 2)),
          sagtRand());
    });

    test('weist eine Platte ab, die flacher ist als zweimal ihr Rand', () {
      // Breit genug für den Klartext, aber zu flach für den Rand: 3 mm dick
      // heißt 3 mm Rand oben und unten, und dazwischen bleibt bei 5 mm Höhe
      // nichts übrig.
      expect(
          () => SignLayout.of(
              SignSpec(code: 'BEE-7', title: 'A'),
              const SignDimensions(
                  width: 100, height: 5, thickness: 3, titleHeight: 10)),
          sagtRand());
    });
  });

  group('Das fertige Schild', () {
    test('bleibt bei „nur Platte" in den Maßen der Platte', () {
      final bytes = service.build(SignSpec(code: 'BEE-7', title: 'VOLK 7'),
          mount: SignMount.flat, dim: _mass);
      final g = Grenzen(bytes);
      expect(dreiecke(bytes), greaterThan(100));
      expect(g.minX, closeTo(0, 0.001));
      expect(g.maxX, lessThanOrEqualTo(_mass.width + 0.001));
      expect(g.minY, closeTo(0, 0.001));
      expect(g.maxY, lessThanOrEqualTo(_mass.height + 0.001));
      expect(g.minZ, closeTo(0, 0.001),
          reason: 'nur die Platte: nichts geht nach hinten');
      expect(g.maxZ, closeTo(_mass.thickness + _mass.relief, 0.001),
          reason: 'Code und Schrift stehen um das Relief über');
    });

    test('mit Schraublöchern hat zwei Löcher und bleibt in den Maßen', () {
      final platt = service.build(SignSpec.blank('VOLK 7'),
          mount: SignMount.flat, dim: _mass);
      final gelocht = service.build(SignSpec.blank('VOLK 7'),
          mount: SignMount.screwHoles, dim: _mass);
      final g = Grenzen(gelocht);
      expect(g.minZ, closeTo(0, 0.001));
      expect(g.maxX, lessThanOrEqualTo(_mass.width + 0.001));
      final r = _mass.holeDiameter / 2;
      final weg = 2 * math.pi * r * r * _mass.thickness;
      expect(volumen(platt) - volumen(gelocht), closeTo(weg, weg * 0.03),
          reason: 'ein Loch links, eines rechts — nicht eines');
    });

    test('mit Magnettasche geht nach hinten, nicht nach vorn', () {
      final g = Grenzen(service.build(SignSpec.blank('PLATZ 4'),
          mount: SignMount.magnetPocket, dim: _mass));
      expect(g.minZ, closeTo(-_mass.magnetDepth, 0.001));
      expect(g.maxZ, closeTo(_mass.thickness + _mass.relief, 0.001));
    });

    test('mit Klemme greift um die Zargendicke nach hinten', () {
      final g = Grenzen(service.build(SignSpec.blank('VOLK 7'),
          mount: SignMount.clip, dim: _mass));
      expect(g.minZ, closeTo(-(_mass.clipGap + _mass.thickness), 0.001),
          reason: 'die Klemme greift über die Wand, nicht nur an sie');
      expect(g.minY, closeTo(0, 0.001));
    });

    test('weist eine Klemme ab, deren Lippe länger ist als das Schild', () {
      expect(
          () => service.build(SignSpec.blank('A'),
              mount: SignMount.clip, dim: _mass.copyWith(clipLip: 60)),
          throwsArgumentError);
    });

    test('weist eine Klemme ohne Maß ab', () {
      expect(
          () => service.build(SignSpec.blank('A'),
              mount: SignMount.clip, dim: _mass.copyWith(clipGap: 0)),
          throwsArgumentError);
    });

    test('weist einen Magneten ab, der größer ist als das Schild', () {
      expect(
          () => service.build(SignSpec.blank('A'),
              mount: SignMount.magnetPocket,
              dim: _mass.copyWith(magnetSize: 80)),
          throwsArgumentError);
    });

    test('Schrift und Code greifen in die Platte hinein', () {
      final bytes = service.build(SignSpec(code: 'BEE-7', title: 'VOLK 7'),
          mount: SignMount.flat, dim: _mass);
      final drin = punkte(bytes)
          .where((p) => p[2] > 0.001 && p[2] < _mass.thickness - 0.001)
          .length;
      expect(drin, greaterThan(0),
          reason: 'was nur auf der Platte aufsitzt, berührt sie — und was '
              'der Slicer daraus macht, ist dann Glückssache');
    });

    test('eine Zeile steht mittig, und der Text in seinem Platz', () {
      final spec = SignSpec.blank('ABC');
      final layout = SignLayout.of(spec, _breit);
      final bytes = service.build(spec, mount: SignMount.flat, dim: _breit);
      final g = Grenzen(bytes, abZ: _breit.thickness + 0.001);
      final breite = StrokeFont.width('ABC', layout.titleHeight);
      // Die Enden der Striche stehen über — bei schrägen etwas mehr als bei
      // senkrechten. Darum wird nicht auf die Stelle geprüft: Hier geht es
      // darum, dass der Text mittig steht und nicht am Rand klebt.
      expect((g.minX + g.maxX) / 2, closeTo(_breit.width / 2, 0.3),
          reason: 'der Text steht mittig in seinem Platz');
      expect(g.breite, greaterThan(breite));
      expect(g.breite, lessThan(breite + 2 * _breit.stroke));
      // In der Höhe geht es genau: Die Striche von „ABC" stehen oben so weit
      // über wie unten, also liegt die Mitte des Erhabenen genau auf der
      // Mitte der Platte. Auf die Unterkante zu prüfen wäre unscharf — der
      // Überstand hängt daran, wie schräg der Strich ist.
      expect((g.minY + g.maxY) / 2, closeTo(_breit.height / 2, 0.05),
          reason: 'eine Zeile steht mittig in der Höhe');
      expect(g.hoehe, greaterThan(layout.titleHeight));
      expect(g.hoehe, lessThan(layout.titleHeight + 2 * _breit.stroke));
    });

    test('bei zwei Zeilen steht eine über der anderen', () {
      final spec = SignSpec(title: 'ABC', subtitle: 'DEF');
      final layout = SignLayout.of(spec, _breit);
      final g = Grenzen(service.build(spec, mount: SignMount.flat, dim: _breit),
          abZ: _breit.thickness + 0.001);
      expect(g.hoehe, greaterThan(layout.titleHeight + layout.subtitleHeight),
          reason: 'die kleine Zeile steht unter der großen und nicht in ihr');
      expect(g.maxY, lessThanOrEqualTo(_breit.height - layout.margin + 0.9));
    });

    test('ohne Code hat weniger Dreiecke als mit', () {
      final ohne = service.build(SignSpec.blank('VOLK 7'),
          mount: SignMount.flat, dim: _mass);
      final mit = service.build(SignSpec(code: 'BEE-7', title: 'VOLK 7'),
          mount: SignMount.flat, dim: _mass);
      expect(dreiecke(mit), greaterThan(dreiecke(ohne)));
    });

    test('jede Vorlage hat Maße, mit denen ein Schild entsteht', () {
      for (final vorlage in SignTemplate.values) {
        final dim = SignDimensions.forTemplate(vorlage);
        for (final halt in SignMount.values) {
          final bytes = service.build(
              SignSpec(code: 'BEE-1234', title: 'WÄRMESCHRANK'),
              mount: halt,
              dim: dim);
          expect(dreiecke(bytes), greaterThan(50), reason: '$vorlage mit $halt');
        }
      }
    });
  });

  group('Die Strichschrift', () {
    test('kennt Großbuchstaben, Zahlen und Umlaute', () {
      expect(StrokeFont.unsupported('WÄRMESCHRANK ÖL ÜBER 1234567890'),
          isEmpty);
    });

    test('macht aus Kleinbuchstaben Großbuchstaben', () {
      expect(StrokeFont.normalize('keller regal'), 'KELLER REGAL');
    });

    test('sagt, welche Zeichen sie nicht kann', () {
      expect(StrokeFont.unsupported('ÖL @ 50 %'), {'@', '%'});
    });

    test('weist einen Text mit unbekannten Zeichen ab', () {
      expect(
          () => StrokeFont.engrave(StlMesh(), 'A@B',
              x: 0, y: 0, height: 5, stroke: 1, z: 0, depth: 1),
          throwsArgumentError);
    });

    test('rechnet die Breite ohne den Abstand hinter dem letzten Zeichen', () {
      expect(StrokeFont.width('', 10), 0);
      expect(StrokeFont.width('A', 10), closeTo(6, 0.0001));
      expect(StrokeFont.width('AB', 10),
          closeTo(StrokeFont.advance * 10 + 6, 0.0001));
    });

    test('ist breiter, je höher die Schrift', () {
      expect(StrokeFont.width('KELLER', 10),
          closeTo(StrokeFont.width('KELLER', 5) * 2, 0.0001));
    });
  });

  group('Der Dateiname', () {
    test('trägt die Art und den Namen', () {
      expect(StlService.fileName(SignSpec.blank('Platz 4'), SignTemplate.blank),
          'Schild-Platzhalter-Platz-4');
      expect(
          StlService.fileName(
              SignSpec(code: 'x', title: 'S-01'), SignTemplate.bucket),
          'Schild-Eimer-S-01');
    });

    test('behält Umlaute und wirft Zeichen weg, die kein Dateiname mag', () {
      expect(
          StlService.fileName(
              SignSpec.blank('Wärmeschrank / Keller'), SignTemplate.place),
          'Schild-Ort-Wärmeschrank-Keller');
    });
  });
}
