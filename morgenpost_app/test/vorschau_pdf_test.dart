import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/modelle.dart';
import 'package:morgenpost/pdf_export.dart';

/// Setzt die mitgelieferte Vorschau-Ausgabe als PDF (Seitenzahl-Prüfung);
/// mit MORGENPOST_PDF=<ordner> wird sie zum Ansehen gespeichert.
void main() {
  test('Vorschau-Ausgabe: Titelseite, Börsenschule und Rätselseite', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final j = jsonDecode(await rootBundle.loadString('assets/vorschau_2026-11-30b.json')) as Map;
    final a = Ausgabe(
      erstellt: DateTime(2026, 11, 30, 7),
      datum: j['datum'] as String,
      info: j['info'] as String,
      inhalt: Map<String, dynamic>.from(j['inhalt'] as Map),
      meldungen: ((j['meldungen'] as List?) ?? []).map((m) => Map<String, dynamic>.from(m as Map)).toList(),
      wetter: {
        'ort': 'Bremen',
        'tage': [
          {'name': 'Heute', 'text': 'leichter Regen', 'max': 2, 'min': -1, 'regen': 90, 'aufgang': '08:12', 'untergang': '16:13'},
          {'name': 'Morgen', 'text': 'Regenschauer', 'max': 6, 'min': 2, 'regen': 0, 'aufgang': '08:13', 'untergang': '16:12'},
        ],
      },
      nummer: 11,
    );
    a.inhalt['boerse_lektion'] = 0;
    a.inhalt['boerse'] = {
      'titel': 'Was ist eine Aktie?',
      'text': List.filled(6, List.filled(9, 'Wer eine Aktie kauft, wird Miteigentümer eines Unternehmens und ist an dessen Erfolg beteiligt.').join(' ')).join('\n'),
      'beispiel': 'Du kaufst 10 Aktien zu je 50 Euro, also für 500 Euro. Steigt der Kurs auf 55 Euro, sind sie 550 Euro wert.',
      'merke': 'Eine Aktie ist ein Stück vom Unternehmen – mit Chancen und Risiken.',
      'begriffe': [
        {'begriff': 'Aktionär', 'erklaerung': 'Besitzer von Aktien.'},
        {'begriff': 'Hauptversammlung', 'erklaerung': 'Jährliches Treffen der Aktionäre.'},
      ],
    };
    final pdf = await ausgabeAlsPdf(a, Einstellungen(leser: 'Klaas'));
    final modern = await ausgabeAlsPdf(a, Einstellungen(stil: 'modern'));
    expect(String.fromCharCodes(modern.take(5)), '%PDF-');
    final seiten = RegExp(r'/Type\s*/Page[^s]').allMatches(String.fromCharCodes(pdf)).length;
    expect(seiten, greaterThanOrEqualTo(mindestSeiten + 1));
    final ordner = Platform.environment['MORGENPOST_PDF'];
    if (ordner != null) File('$ordner/vorschau.pdf').writeAsBytesSync(pdf);
  });
}
