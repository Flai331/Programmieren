import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/models/place_name.dart';

void main() {
  group('join', () {
    test('Ort und Platz werden mit Trenner verbunden', () {
      expect(PlaceName.join('Keller', 'Regal 1'), 'Keller · Regal 1');
    });

    test('fehlt der Platz, steht der Ort allein – ohne Trenner am Ende', () {
      expect(PlaceName.join('Keller', null), 'Keller');
      expect(PlaceName.join('Keller', ''), 'Keller');
    });

    test('fehlt der Ort, steht der Platz allein', () {
      expect(PlaceName.join(null, 'Regal 1'), 'Regal 1');
      expect(PlaceName.join('', 'Regal 1'), 'Regal 1');
    });

    test('beide leer ergibt einen leeren Text – kein Trenner, kein Strich',
        () {
      expect(PlaceName.join(null, null), '');
      expect(PlaceName.join('', ''), '');
      expect(PlaceName.join('  ', null), '');
    });

    test('Leerzeichen rundherum werden abgeschnitten', () {
      expect(PlaceName.join('  Keller  ', '  Regal 1 '), 'Keller · Regal 1');
      expect(PlaceName.join('  Keller  ', null), 'Keller');
    });
  });

  group('sameAs', () {
    test('Groß und klein ist derselbe Platz', () {
      expect(PlaceName.sameAs('keller', 'Keller'), isTrue);
    });

    test('Leerzeichen rundherum zählen nicht mit', () {
      expect(PlaceName.sameAs('  Keller ', 'Keller'), isTrue);
    });

    test('verschiedene Namen sind verschiedene Plätze', () {
      expect(PlaceName.sameAs('Keller', 'Dachboden'), isFalse);
    });

    test('leer trifft nichts – sonst stünde jeder ortlose Eimer überall',
        () {
      expect(PlaceName.sameAs(null, 'Keller'), isFalse);
      expect(PlaceName.sameAs('', 'Keller'), isFalse);
      expect(PlaceName.sameAs('  ', 'Keller'), isFalse);
      expect(PlaceName.sameAs(null, null), isFalse);
      expect(PlaceName.sameAs('', ''), isFalse);
    });
  });
}
