import 'dart:io';

import 'package:beebrain/utils/feedback_report.dart';
import 'package:beebrain/utils/feedback_service.dart';
import 'package:beebrain/utils/report_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Das Protokoll und die Fehlerregeln von [FeedbackService].
///
/// Die Stoppuhren sind in stopwatch_test.dart, der Berichtstext in
/// report_text_test.dart und die Ablage selbst in report_store_test.dart —
/// hier geht es um die Zeilen, die das Protokoll schreibt, und darum, wann
/// ein Fehler einen Bericht ablegt.

/// Die Nachricht einer Protokollzeile, ohne den Zeitstempel davor.
String nachricht(String zeile) =>
    zeile.replaceFirst(RegExp(r'^\[\d{2}:\d{2}:\d{2}\] '), '');

/// Die letzte Protokollzeile, ohne Zeitstempel.
String letzte() => nachricht(FeedbackService.logEntries.last);

/// Wartet kurz, bis [anzahl] Berichte in der Ablage stehen. Gibt nach
/// spätestens zwei Sekunden zurück, auch wenn es weniger sind.
Future<List<FeedbackReport>> warteAufBerichte(int anzahl) async {
  final ende = DateTime.now().add(const Duration(seconds: 2));
  while (true) {
    final alle = await ReportStore.list();
    if (alle.length >= anzahl || DateTime.now().isAfter(ende)) return alle;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  // Jeder Test bekommt ein eigenes Verzeichnis, aufgeräumt wird erst ganz
  // am Ende.
  //
  // Der Grund steht in `_autoSendError`: Der Bericht wird ohne `await`
  // abgelegt, und nach dem Ablegen räumt die Ablage noch die alten
  // Berichte weg. Dieser Nachlauf kann nach dem Ende des Tests kommen.
  // Würde hier zwischendurch das Verzeichnis zurückgesetzt und gelöscht,
  // liefe er ins Leere — mal ohne Folgen, mal mit „Binding has not yet
  // been initialized". Eine feste Wartezeit dagegen wäre geraten: Auf
  // einem langsamen Rechner reicht sie, auf einem langsameren nicht.
  // Also zeigt die Ablage immer auf ein gültiges Verzeichnis.
  final verzeichnisse = <Directory>[];
  late Directory temp;

  setUp(() async {
    FeedbackService.clearLogsForTests();
    temp = await Directory.systemTemp.createTemp('beebrain_fehler_');
    verzeichnisse.add(temp);
    ReportStore.overrideDirectoryForTest(temp);
  });

  tearDownAll(() async {
    ReportStore.overrideDirectoryForTest(null);
    for (final d in verzeichnisse) {
      if (await d.exists()) await d.delete(recursive: true);
    }
  });

  group('Protokoll', () {
    test(
      'log schreibt die Nachricht mit Uhrzeit in eckigen Klammern davor',
      () {
        FeedbackService.log('Hallo Welt');
        final zeile = FeedbackService.logEntries.single;
        expect(zeile, matches(RegExp(r'^\[\d{2}:\d{2}:\d{2}\] Hallo Welt$')));
      },
    );

    test('das Protokoll behält nur die letzten 200 Zeilen', () {
      for (var i = 0; i <= 200; i++) {
        FeedbackService.log('Eintrag $i');
      }
      final alle = FeedbackService.logEntries;
      expect(alle, hasLength(200));
      expect(nachricht(alle.first), 'Eintrag 1');
      expect(nachricht(alle.last), 'Eintrag 200');
    });

    test('logEntries lässt sich nicht verändern', () {
      FeedbackService.log('Eins');
      expect(
        () => FeedbackService.logEntries.add('von außen'),
        throwsUnsupportedError,
      );
    });

    test('logEvent schreibt "EVENT: Name"', () {
      FeedbackService.logEvent('Name');
      expect(letzte(), 'EVENT: Name');
    });

    test(
      'logEvent hängt Einzelheiten als schluessel=wert an, durch Komma getrennt',
      () {
        FeedbackService.logEvent(
          'Speichern',
          details: {'kunde': 'Müller', 'betrag': '12'},
        );
        expect(letzte(), 'EVENT: Speichern | kunde=Müller, betrag=12');
      },
    );

    test('logEvent mit einer leeren Map hängt nichts an', () {
      FeedbackService.logEvent('Speichern', details: {});
      expect(letzte(), 'EVENT: Speichern');
    });

    test('logUserAction schreibt "👆 ACTION: Tat"', () {
      FeedbackService.logUserAction('Tat');
      expect(letzte(), '👆 ACTION: Tat');
    });

    test('logUserAction hängt den Zusammenhang wie bei logEvent an', () {
      FeedbackService.logUserAction('Tat', context: {'volk': '7'});
      expect(letzte(), '👆 ACTION: Tat | volk=7');
    });

    test('logSelection schreibt die Auswahl in Anführungszeichen', () {
      FeedbackService.logSelection('feld', 'wert');
      expect(letzte(), '✓ AUSWAHL: feld = "wert"');
    });

    test('logSelection hängt die Auswahlliste in eckigen Klammern an', () {
      FeedbackService.logSelection(
        'Farbe',
        'rot',
        availableOptions: ['rot', 'blau'],
      );
      expect(letzte(), '✓ AUSWAHL: Farbe = "rot" [rot, blau]');
    });

    test(
      'logDbOperation zeigt bei Erfolg einen Haken und den Tabellennamen',
      () {
        FeedbackService.logDbOperation('INSERT', 'kunden');
        expect(letzte(), contains('DB ✓ INSERT [kunden]'));
      },
    );

    test('logDbOperation mit success: false zeigt ein Kreuz', () {
      FeedbackService.logDbOperation('INSERT', 'kunden', success: false);
      expect(letzte(), contains('DB ✗ INSERT [kunden]'));
    });

    test('logDbOperation mit id hängt " id=..." hinten an', () {
      FeedbackService.logDbOperation('UPDATE', 'kunden', id: 'k-42');
      expect(letzte(), endsWith('[kunden] id=k-42'));
    });

    test('logScreenLoad schreibt "📄 SCREEN: Name"', () {
      FeedbackService.logScreenLoad('Honiglager');
      expect(letzte(), '📄 SCREEN: Honiglager');
    });

    test('logScreenLoad setzt die aktuelle Seite im Berichtstext', () {
      FeedbackService.logScreenLoad('Honiglager');
      expect(
        FeedbackService.buildReportText(null),
        contains('Seite: Honiglager'),
      );
    });

    test(
      'logScreenLoad mit additionalInfo hängt den Zusatz in Klammern an',
      () {
        FeedbackService.logScreenLoad('Honiglager', additionalInfo: 'Lager 2');
        expect(letzte(), '📄 SCREEN: Honiglager (Lager 2)');
      },
    );

    // Nicht `letzte()`: Nach `logError` läuft die Ablage des automatischen
    // Berichts nebenher weiter und schreibt selbst noch ins Protokoll —
    // etwa, dass kein Bildschirm zum Aufnehmen da war. Geprüft wird darum,
    // dass die Fehlerzeile im Protokoll steht, nicht dass sie zuletzt kam.
    test('logError schreibt "⚠️ ERROR: kaputt"', () {
      FeedbackService.logError('kaputt');
      expect(
        FeedbackService.logEntries.map(nachricht),
        contains('⚠️ ERROR: kaputt'),
      );
    });

    test('logError mit context hängt "(Kontext: ...)" an', () {
      FeedbackService.logError('kaputt', context: 'Speichern');
      expect(
        FeedbackService.logEntries.map(nachricht),
        contains('⚠️ ERROR: kaputt (Kontext: Speichern)'),
      );
    });

    test('logError mit stackTrace schreibt nur die erste Zeile des Stacks', () {
      FeedbackService.logError(
        'kaputt',
        stackTrace: StackTrace.fromString('#0 erste\n#1 zweite'),
      );
      final zeilen = FeedbackService.logEntries.map(nachricht).toList();
      expect(zeilen, contains('Stack: #0 erste'));
      expect(zeilen.any((z) => z.contains('#1 zweite')), isFalse);
    });
  });

  group('Automatische Fehlerberichte', () {
    test('logError legt einen Bericht als automatischen Fehler ab', () async {
      FeedbackService.logError('kaputt');
      final alle = await warteAufBerichte(1);
      expect(alle, hasLength(1));
      expect(alle.single.isAutoError, isTrue);
    });

    test(
      'derselbe Fehler mit demselben Kontext legt keinen zweiten Bericht ab',
      () async {
        FeedbackService.logError('doppelt', context: 'Speichern');
        await warteAufBerichte(1);
        FeedbackService.logError('doppelt', context: 'Speichern');
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(await ReportStore.list(), hasLength(1));
      },
    );

    test('ein anderer Fehlertext legt einen zweiten Bericht ab', () async {
      FeedbackService.logError('erster');
      await warteAufBerichte(1);
      FeedbackService.logError('zweiter');
      expect(await warteAufBerichte(2), hasLength(2));
    });

    test(
      'derselbe Fehlertext mit anderem Kontext legt einen zweiten Bericht ab',
      () async {
        FeedbackService.logError('gleich', context: 'A');
        await warteAufBerichte(1);
        FeedbackService.logError('gleich', context: 'B');
        expect(await warteAufBerichte(2), hasLength(2));
      },
    );

    test('der Bericht enthält das Protokoll bis zum Fehler', () async {
      FeedbackService.log('Vorher-Marke');
      FeedbackService.logError('kaputt');
      final alle = await warteAufBerichte(1);
      expect(alle.single.log, contains('Vorher-Marke'));
    });

    test(
      'ein langer Fehlertext wird im Titel gekürzt, im Feld note steht er ganz',
      () async {
        final lang = 'Ein sehr langer Fehlertext ' * 4;
        expect(lang.length, greaterThan(70));
        FeedbackService.logError(lang);
        final bericht = (await warteAufBerichte(1)).single;
        expect(bericht.title, contains('${lang.substring(0, 67)}...'));
        expect(bericht.title, isNot(contains(lang)));
        expect(bericht.note, contains(lang));
      },
    );
  });
}
