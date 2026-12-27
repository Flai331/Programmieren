import 'package:beebrain/utils/bold_markup.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const grund = TextStyle(fontSize: 14);

  List<(String, bool)> teile(String text) => [
        for (final t in fetteTeile(text, grund))
          (t.text!, t.style!.fontWeight == FontWeight.bold),
      ];

  test('normaler Text bleibt normal', () {
    expect(teile('Antippen'), [('Antippen', false)]);
  });

  test('ein Paar', () {
    expect(teile('Auf **Mehr** tippen'),
        [('Auf ', false), ('Mehr', true), (' tippen', false)]);
  });

  test('mehrere Paare, auch am Rand', () {
    expect(teile('**a** und **b**'),
        [('a', true), (' und ', false), ('b', true)]);
  });

  test('ein Paar ohne Gegenstück bleibt stehen', () {
    expect(teile('**a** b **c'),
        [('a', true), (' b **c', false)]);
    expect(teile('2 ** 3'), [('2 ** 3', false)]);
  });

  test('leerer Text und nur Sterne', () {
    expect(teile(''), isEmpty);
    expect(teile('**'), [('**', false)]);
    expect(teile('****'), isEmpty);
  });

  test('der Grundstil bleibt erhalten', () {
    for (final t in fetteTeile('a **b**', grund)) {
      expect(t.style!.fontSize, 14);
    }
  });
}
