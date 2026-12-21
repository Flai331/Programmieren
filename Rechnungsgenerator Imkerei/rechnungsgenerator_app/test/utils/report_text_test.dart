import 'package:beebrain/build_info.dart';
import 'package:beebrain/utils/feedback_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Bericht, den der Melde-Dialog in die Zwischenablage legt.
///
/// Er ist das, was bei einem Fehler weitergegeben wird. Steht dort etwas
/// anderes als im Protokoll, führt die Suche nach der Ursache ins Leere —
/// darum steht hier, was wörtlich durchkommen muss.
void main() {
  setUp(() {
    FeedbackService.clearLogsForTests();
    FeedbackService.setCurrentScreen('');
    FeedbackService.setScreenContent('');
  });

  group('Berichtstext', () {
    test('ohne Notiz steht keine Fehlerbeschreibung darin', () {
      final text = FeedbackService.buildReportText(null);

      expect(text, isNot(contains('FEHLERBESCHREIBUNG')));
      expect(text, contains('PROTOKOLL'));
      expect(text, contains('SYSTEM'));
    });

    test('eine leere Notiz zählt wie keine', () {
      expect(FeedbackService.buildReportText(''),
          isNot(contains('FEHLERBESCHREIBUNG')));
    });

    test('mit Notiz steht sie ganz oben', () {
      final text = FeedbackService.buildReportText('Knopf tut nichts');

      expect(text, contains('Knopf tut nichts'));
      expect(text.indexOf('FEHLERBESCHREIBUNG'), lessThan(text.indexOf('PROTOKOLL')),
          reason: 'die Beschreibung steht vor dem Protokoll');
    });

    test('ein leeres Protokoll sagt das auch', () {
      expect(FeedbackService.buildReportText(null), contains('(keine Einträge)'));
    });

    test('die Protokollzeilen stehen wörtlich im Bericht', () {
      FeedbackService.log('Kunden geladen');
      FeedbackService.log('Rechnung gespeichert');

      final text = FeedbackService.buildReportText(null);

      expect(text, contains('Kunden geladen'));
      expect(text, contains('Rechnung gespeichert'));
      expect(text, isNot(contains('(keine Einträge)')));
    });

    test('spitze Zeichen kommen so an, wie sie geschrieben wurden', () {
      // Der Bericht wurde früher als HTML gebaut und dann zurückgerechnet.
      // Dabei wurde aus einem wörtlichen „&lt;" ein „<" – ein Zeichen, das
      // nie im Protokoll stand.
      FeedbackService.log('Wert &lt;leer&gt; erwartet');
      FeedbackService.log('Vergleich a < b && c > d');

      final text = FeedbackService.buildReportText('Fehler bei <Honig & Co>');

      expect(text, contains('Wert &lt;leer&gt; erwartet'),
          reason: 'ein wörtliches „&lt;" darf nicht zu „<" werden');
      expect(text, contains('Vergleich a < b && c > d'),
          reason: 'ein spitzes Zeichen bleibt ein spitzes Zeichen');
      expect(text, contains('Fehler bei <Honig & Co>'),
          reason: 'auch die eigene Beschreibung wird nicht umgeschrieben');
      expect(text, isNot(contains('&amp;')),
          reason: 'im Klartext steht kein HTML-Ersatzzeichen');
      expect(text, isNot(contains('<b>')),
          reason: 'im Klartext steht keine HTML-Auszeichnung');
    });

    test('die Seite steht nur drin, wenn eine gesetzt ist', () {
      expect(FeedbackService.buildReportText(null),
          isNot(contains('AKTUELLE SEITE')));

      FeedbackService.setCurrentScreen('Honiglager');
      final text = FeedbackService.buildReportText(null);

      expect(text, contains('AKTUELLE SEITE'));
      expect(text, contains('Seite: Honiglager'));
      expect(text, isNot(contains('Inhalt:')),
          reason: 'ohne Inhalt bleibt die Zeile weg');
    });

    test('der Inhalt der Seite kommt dazu, wenn einer gesetzt ist', () {
      FeedbackService.setCurrentScreen('Honiglager');
      FeedbackService.setScreenContent('3 Eimer, 2 leer');

      expect(FeedbackService.buildReportText(null),
          contains('Inhalt: 3 Eimer, 2 leer'));
    });

    test('die Buildnummer steht im Bericht', () {
      // Ohne sie lässt sich eine Meldung keiner Fassung zuordnen.
      expect(FeedbackService.buildReportText(null),
          contains('Build: #$kBuildNumber'));
    });
  });
}
