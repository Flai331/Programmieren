import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/silben.dart';

void main() {
  test('deutsche Silbentrennung', () {
    String t(String w) => trenne(w).join('-');
    final erwartet = {
      'Bundestag': 'Bun-des-tag',
      'Verantwortung': 'Ver-ant-wor-tung',
      'Abstimmung': 'Ab-stim-mung',
      'Fenster': 'Fens-ter',
      'Zucker': 'Zu-cker',
      'Bücher': 'Bü-cher',
      'Geschichte': 'Ge-schichte', // hinten mind. 3 Buchstaben,
      'Berlin': 'Ber-lin',
      'Entwicklung': 'Ent-wick-lung',
      'Mittwoch': 'Mitt-woch',
      'Ordnungen': 'Ord-nun-gen',
      'Regierung,': 'Re-gie-rung,',
      '„Nachrichten“': '„Nach-rich-ten“',
      'NATO': 'NATO',
      'Feuerwerks-Initiative': 'Feuerwerks-Initiative',
      'Haus': 'Haus',
    };
    erwartet.forEach((w, e) => expect(t(w), e, reason: w));
    for (final w in ['Wahlergebnis', 'Abgeltungsteuer', 'Sparerpauschbetrag', 'Polizeiinspektion']) {
      expect(trenne(w).join(), w);
    }
  });
}
