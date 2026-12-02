import 'package:beebrain/models/carton_size.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Kartonzahl ist eine **hinterlegte** Zahl, keine gerechnete.
///
/// Es wäre leicht, sie aus einem Kartongewicht zu rechnen – sechs Kilo je
/// Karton macht 24 Gläser à 250 g. Aber die Kartons kommen vom
/// Lieferanten und nicht aus einer Formel, und eine gerechnete Kartonzahl
/// sähe auf dem Bildschirm aus wie eine gezählte. Diese Tests halten
/// darum beides fest: was eingetragen ist, gilt – und wo nichts
/// eingetragen ist, steht nichts.
void main() {
  setUp(CartonSizes.useDefaults);
  tearDownAll(CartonSizes.useDefaults);

  group('Ohne Zutun gelten die drei üblichen', () {
    test('250 g, 500 g und 1 kg sind hinterlegt', () {
      expect(CartonSizes.per(250), 20);
      expect(CartonSizes.per(500), 12);
      expect(CartonSizes.per(1000), 6);
    });

    test('Für eine Größe ohne Eintrag wird keine Zahl erfunden', () {
      // 80-g-Gläser gibt es, Kartons dafür vielleicht auch – aber die App
      // weiß sie nicht, und Raten ist hier schlimmer als Schweigen.
      expect(CartonSizes.per(80), isNull);
      expect(CartonSizes.label(40, 80), isNull);
    });
  });

  group('Die Einstellung lesen', () {
    test('„250:24, 500:12" wird übernommen', () {
      CartonSizes.apply('250:24, 500:12');
      expect(CartonSizes.per(250), 24);
      expect(CartonSizes.per(500), 12);
      // Was nicht im Text steht, gilt auch nicht mehr: Der Text ist die
      // ganze Zuordnung, nicht eine Ergänzung zur Vorgabe. Sonst ließe
      // sich ein Eintrag nie wieder loswerden.
      expect(CartonSizes.per(1000), isNull);
    });

    test('Semikolon und Zeilenumbruch trennen auch', () {
      CartonSizes.apply('250:24;500:12\n1000:6');
      expect(CartonSizes.per(250), 24);
      expect(CartonSizes.per(500), 12);
      expect(CartonSizes.per(1000), 6);
    });

    test('Ein leeres Feld bedeutet die Vorgabe', () {
      CartonSizes.apply('');
      expect(CartonSizes.per(500), 12);
      CartonSizes.apply(null);
      expect(CartonSizes.per(500), 12);
      CartonSizes.apply('   ');
      expect(CartonSizes.per(500), 12);
    });

    test('Ein ausgefülltes Feld gilt, auch wenn nichts darin lesbar ist', () {
      // Das Unbequeme ist hier das Richtige: Fiele „abc" still auf die
      // Vorgabe zurück, stünde danach eine 12 da, die niemand eingetragen
      // hat – und der Tippfehler bliebe unentdeckt.
      CartonSizes.apply('abc');
      expect(CartonSizes.per(500), isNull);
      expect(CartonSizes.per(250), isNull);
    });

    test('Ein vertippter Eintrag nimmt die anderen nicht mit', () {
      // Der wichtige Teil: Wer sich bei einer Größe vertippt, soll nicht
      // alle verlieren und auch nicht still auf die Vorgabe zurückfallen.
      CartonSizes.apply('250:24, 500:abc, 1000:6');
      expect(CartonSizes.per(250), 24);
      expect(CartonSizes.per(1000), 6);
      expect(CartonSizes.per(500), isNull);
    });

    test('Unsinnige Paare fallen heraus', () {
      CartonSizes.apply('0:12, 500:0, 1000:-3, 99999:5, 250:20');
      expect(CartonSizes.per(0), isNull, reason: 'Eine Größe 0 gibt es nicht');
      expect(CartonSizes.per(500), isNull, reason: 'Ein Karton ohne Glas');
      expect(CartonSizes.per(1000), isNull, reason: 'Negative Gläser');
      expect(CartonSizes.per(99999), isNull, reason: 'Jenseits von 25 kg');
      expect(CartonSizes.per(250), 20, reason: 'Das Gute bleibt');
    });

    test('Eine Kartongröße 0 kommt nie durch – sie würde durch Null teilen',
        () {
      CartonSizes.apply('500:0');
      expect(CartonSizes.per(500), isNull);
      // Und darum stürzt auch das Beschriften nicht ab.
      expect(CartonSizes.label(48, 500), isNull);
    });

    test('Eine Größe zweimal: die letzte gilt', () {
      CartonSizes.apply('500:12, 500:6');
      expect(CartonSizes.per(500), 6);
    });

    test('Der Text liest sich wieder so, wie er geschrieben wird', () {
      CartonSizes.apply('1000:6, 250:24');
      // Aufsteigend, damit das Feld in den Einstellungen nicht jedes Mal
      // anders aussieht als beim letzten Speichern.
      expect(CartonSizes.asText, '250:24, 1000:6');
      CartonSizes.apply(CartonSizes.asText);
      expect(CartonSizes.per(250), 24);
      expect(CartonSizes.per(1000), 6);
    });
  });

  group('Volle Kartons und Rest', () {
    test('48 Gläser à 500 g sind 4 Kartons', () {
      expect(CartonSizes.label(48, 500), '4 Kartons');
    });

    test('49 sind „4 Kartons + 1" – nicht 4 und nicht 5', () {
      // Gerundet wäre die Auskunft in beide Richtungen falsch: bei 4
      // fehlte ein Glas, bei 5 wäre einer fast leer. Beides merkt man
      // erst beim Packen.
      expect(CartonSizes.label(49, 500), '4 Kartons + 1');
    });

    test('12 sind ein Karton, im Singular', () {
      expect(CartonSizes.label(12, 500), '1 Karton');
      expect(CartonSizes.label(13, 500), '1 Karton + 1');
    });

    test('Weniger als ein Karton ergibt keine Kartonzahl', () {
      // „0 Kartons + 7" wäre eine Zahl, die nichts sagt. Dann stehen die
      // Gläser allein da.
      expect(CartonSizes.label(7, 500), isNull);
      expect(CartonSizes.label(0, 500), isNull);
    });

    test('Nichts und Negatives ergeben nichts', () {
      expect(CartonSizes.label(-5, 500), isNull);
    });
  });
}
