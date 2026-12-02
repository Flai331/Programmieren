import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/jar_size.dart';

/// Die Füllgewichte – eine Quelle statt fünf.
///
/// Der Anlass: `[250, 500, 1000]` stand an fünf Stellen im Code. Ein
/// 80-g-Glas ließ sich darum gar nicht anlegen, und wer es doch in die
/// Datenbank bekam, fand es an vier der fünf Stellen nicht wieder.
///
/// Der zweite Anlass steht in `labelOf`: `g >= 1000 ? '1 kg'` las **jedes**
/// Gewicht ab einem Kilo als „1 kg". Ein 1500-g-Posten stand also als
/// 1-kg-Posten in der Liste, und keine Rechnung hätte es gezeigt.
void main() {
  group('Welche Größen angeboten werden', () {
    test('ohne alles die drei des Imkerbundes', () {
      expect(JarSizes.offered(const []), [250, 500, 1000]);
      expect(JarSizes.standard, [250, 500, 1000]);
    });

    test('was benutzt wird, kommt dazu – aufsteigend und einmal', () {
      expect(JarSizes.offered(const [80, 500, 80, 1500]),
          [80, 250, 500, 1000, 1500]);
    });

    test('Unsinn fällt heraus', () {
      // Eine 0 wäre keine Größe: beim Abfüllen teilt sie durch Null.
      expect(JarSizes.offered(const [null, 0, -500, 9, 25001]),
          [250, 500, 1000]);
      // Die Mutation, die das fangen soll: alles durchlassen. Dann stünde
      // ein Chip „0 g" im Formular, den niemand erklären kann.
      expect(JarSizes.offered(const [0]), isNot(contains(0)));
    });

    test('die Ränder gelten noch', () {
      expect(JarSizes.offered(const [JarSizes.min, JarSizes.max]),
          [10, 250, 500, 1000, 25000]);
    });
  });

  group('Wie eine Größe geschrieben wird', () {
    test('Gramm bleiben Gramm', () {
      expect(JarSizes.labelOf(80), '80 g');
      expect(JarSizes.labelOf(250), '250 g');
      expect(JarSizes.labelOf(500), '500 g');
    });

    test('in Kilo nur, was glatt aufgeht', () {
      expect(JarSizes.labelOf(1000), '1 kg');
      expect(JarSizes.labelOf(2000), '2 kg');
      expect(JarSizes.labelOf(25000), '25 kg');
    });

    test('1500 g sind nicht ein Kilo', () {
      // Genau der Fehler, der dazu geführt hat.
      expect(JarSizes.labelOf(1500), '1500 g');
      expect(JarSizes.labelOf(1500), isNot('1 kg'));
      expect(JarSizes.labelOf(1250), '1250 g');
    });

    test('jede angebotene Größe hat ihre eigene Beschriftung', () {
      // Zwei Chips mit demselben Text wären nicht auseinanderzuhalten –
      // und im Test nicht antippbar.
      final groessen = JarSizes.offered(const [80, 1500, 2000]);
      final texte = groessen.map(JarSizes.labelOf).toSet();
      expect(texte, hasLength(groessen.length));
    });
  });

  group('Eine eingetippte Größe lesen', () {
    test('die nackte Zahl', () {
      expect(JarSizes.parse('80'), 80);
      expect(JarSizes.parse(' 80 '), 80);
    });

    test('mit Einheit, mit und ohne Leerzeichen', () {
      expect(JarSizes.parse('80 g'), 80);
      expect(JarSizes.parse('80g'), 80);
      expect(JarSizes.parse('80 G'), 80);
      expect(JarSizes.parse('1 kg'), 1000);
      expect(JarSizes.parse('1kg'), 1000);
      expect(JarSizes.parse('1 KG'), 1000);
      expect(JarSizes.parse('2kg'), 2000);
    });

    test('was keine Größe ist, wird keine', () {
      expect(JarSizes.parse(''), isNull);
      expect(JarSizes.parse('   '), isNull);
      expect(JarSizes.parse('Glas'), isNull);
      expect(JarSizes.parse('g'), isNull);
      expect(JarSizes.parse('kg'), isNull);
      // Kommazahlen nicht: ein halbes Gramm Füllgewicht gibt es nicht.
      expect(JarSizes.parse('0,5 kg'), isNull);
      expect(JarSizes.parse('0.5kg'), isNull);
    });

    test('außerhalb der Ränder wird nichts angenommen', () {
      expect(JarSizes.parse('0'), isNull);
      expect(JarSizes.parse('9'), isNull);
      expect(JarSizes.parse('-500'), isNull);
      expect(JarSizes.parse('26 kg'), isNull);
      // Die Ränder selbst gehen.
      expect(JarSizes.parse('10'), 10);
      expect(JarSizes.parse('25 kg'), 25000);
    });

    test('was gelesen wurde, wird auch angeboten', () {
      // Der Weg, den eine eigene Größe im Formular wirklich geht: eintippen,
      // lesen, anbieten. Wäre `parse` großzügiger als `offered`, ließe sich
      // eine Größe eintippen, die danach nirgends auftaucht.
      for (final text in ['10', '80', '1500', '25 kg']) {
        final gramm = JarSizes.parse(text);
        expect(gramm, isNotNull, reason: '„$text" muss lesbar sein');
        expect(JarSizes.offered([gramm]), contains(gramm),
            reason: '„$text" wird gelesen, muss also auch angeboten werden');
      }
    });
  });
}
