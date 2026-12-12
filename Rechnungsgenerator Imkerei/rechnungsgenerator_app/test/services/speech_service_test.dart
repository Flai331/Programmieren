import 'package:beebrain/services/speech_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Rechnung hinter dem Diktat – ohne Bildschirm.
///
/// Aufgenommen wird in Androids Spracheingabe, nicht hier. Geprüft wird,
/// was Dart mit dem Ergebnis macht: den Text zusammenfügen, die richtige
/// Meldung wählen (und bei Abbrechen gar keine) und die Antwort über
/// „vorhanden?" merken.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SpeechService.resetCache();
    SpeechService.availableFn = null;
    SpeechService.listenFn = null;
  });

  tearDown(() {
    SpeechService.resetCache();
    SpeechService.availableFn = null;
    SpeechService.listenFn = null;
  });

  group('append', () {
    test('an leerem Text steht der gesprochene Satz, getrimmt', () {
      expect(SpeechService.append('', '  Drei Völker gesehen  '),
          'Drei Völker gesehen');
    });

    test('endet der alte Text auf keinem Satzzeichen, kommt ein Punkt dazwischen',
        () {
      expect(SpeechService.append('Zwei Waben Brut', 'Königin gesehen'),
          'Zwei Waben Brut. Königin gesehen');
    });

    test('endet der alte Text auf einen Punkt, kommt nur ein Leerzeichen dazu',
        () {
      expect(SpeechService.append('Alles gut.', 'Nächste Woche wieder'),
          'Alles gut. Nächste Woche wieder');
    });

    test('endet der alte Text auf ein Komma, kommt nur ein Leerzeichen dazu',
        () {
      expect(SpeechService.append('Brut,', 'Honig'), 'Brut, Honig');
    });

    test('endet der alte Text auf ein Ausrufezeichen oder Fragezeichen', () {
      expect(SpeechService.append('Wer war das!', 'Die Kiste'),
          'Wer war das! Die Kiste');
      expect(SpeechService.append('Wer war das?', 'Die Kiste'),
          'Wer war das? Die Kiste');
    });

    test('endet der alte Text auf einen Strich, kommt nur ein Leerzeichen dazu',
        () {
      expect(SpeechService.append('Stand am Haus –', 'siehe oben'),
          'Stand am Haus – siehe oben');
      expect(SpeechService.append('Stand am Haus -', 'siehe oben'),
          'Stand am Haus - siehe oben');
    });

    test('anhängender Leerraum am alten Text wird abgeschnitten, nicht doppelt',
        () {
      expect(SpeechService.append('Notiz   ', 'dazu'), 'Notiz. dazu');
    });

    test('ein leerer gesprochener Satz lässt den alten Text genau wie er war',
        () {
      expect(SpeechService.append('Notiz   ', '   '), 'Notiz   ');
      expect(SpeechService.append('Notiz', ''), 'Notiz');
    });

    test('nach Auslassungspunkten kommt kein zweiter Punkt', () {
      // „Mal sehen…. dann" wäre falsch gesetzt.
      expect(SpeechService.append('Mal sehen…', 'dann weiter'),
          'Mal sehen… dann weiter');
    });

    test('nach einer schließenden Klammer kommt kein Punkt', () {
      expect(SpeechService.append('Stand am Haus (siehe oben)', 'kein Netz'),
          'Stand am Haus (siehe oben) kein Netz');
    });
  });

  group('SpeechResult.spoken', () {
    test('ist null ohne Text', () {
      expect(const SpeechResult(SpeechOutcome.heard).spoken, isNull);
    });

    test('ist null bei nur Leerzeichen', () {
      expect(const SpeechResult(SpeechOutcome.heard, '   ').spoken, isNull);
    });

    test('gibt sonst den getrimmten Text zurück', () {
      expect(const SpeechResult(SpeechOutcome.heard, '  Hallo  ').spoken,
          'Hallo');
    });
  });

  group('failureMessage', () {
    test('ist null bei Erfolg', () {
      expect(SpeechService.failureMessage(SpeechOutcome.heard), isNull);
    });

    test('ist null beim Abbrechen – das ist keine Meldung', () {
      expect(SpeechService.failureMessage(SpeechOutcome.nothing), isNull);
    });

    test('ist ein nicht-leerer Satz, wenn keine App da ist', () {
      expect(SpeechService.failureMessage(SpeechOutcome.noApp), isNotEmpty);
    });

    test('ist ein nicht-leerer Satz auf dem Rechner', () {
      expect(SpeechService.failureMessage(SpeechOutcome.unsupported),
          isNotEmpty);
    });

    test('ist ein nicht-leerer Satz, wenn etwas schiefging', () {
      expect(SpeechService.failureMessage(SpeechOutcome.failed), isNotEmpty);
    });
  });

  group('available', () {
    test('merkt sich die Antwort – die Frage wird nur einmal gestellt', () async {
      var fragen = 0;
      SpeechService.availableFn = () async {
        fragen++;
        return true;
      };

      final erste = await SpeechService.available();
      final zweite = await SpeechService.available();

      expect(fragen, 1);
      expect(erste, isTrue);
      expect(zweite, isTrue);
    });

    test('ist false, wenn die Frage false sagt', () async {
      SpeechService.availableFn = () async => false;

      expect(await SpeechService.available(), isFalse);
    });
  });

  group('listen', () {
    test('gibt zurück, was die Frage liefert – einen Satz', () async {
      SpeechService.listenFn = (_) async =>
          const SpeechResult(SpeechOutcome.heard, 'Königin gesehen');

      final ergebnis = await SpeechService.listen(prompt: 'Notiz');

      expect(ergebnis.outcome, SpeechOutcome.heard);
      expect(ergebnis.text, 'Königin gesehen');
    });

    test('gibt zurück, was die Frage liefert – nichts', () async {
      SpeechService.listenFn =
          (_) async => const SpeechResult(SpeechOutcome.nothing);

      final ergebnis = await SpeechService.listen();

      expect(ergebnis.outcome, SpeechOutcome.nothing);
      expect(ergebnis.spoken, isNull);
    });
  });

  group('listen über den echten Kanal', () {
    // Hier läuft nicht listenFn, sondern der Weg, den das Handy nimmt:
    // Welcher Fehlercode aus Kotlin zu welchem Ausgang wird, steht nur in
    // SpeechService – und darum nur hier.
    const kanal = MethodChannel('beebrain/speech');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    void antworte(Future<Object?>? Function(MethodCall)? handler) {
      messenger.setMockMethodCallHandler(kanal, handler);
    }

    tearDown(() => antworte(null));

    test('ein Satz kommt als „gehört" zurück', () async {
      antworte((_) async => '  Zwei Waben Brut  ');

      final ergebnis = await SpeechService.listen(prompt: 'Notiz');

      expect(ergebnis.outcome, SpeechOutcome.heard);
      expect(ergebnis.text, 'Zwei Waben Brut');
    });

    test('nichts Verstandenes ist „nichts" und kein Fehler', () async {
      antworte((_) async => null);

      expect((await SpeechService.listen()).outcome, SpeechOutcome.nothing);
    });

    test('leerer Text ist auch „nichts"', () async {
      antworte((_) async => '   ');

      expect((await SpeechService.listen()).outcome, SpeechOutcome.nothing);
    });

    test('„keine Spracheingabe" wird zu noApp – und merkt es sich', () async {
      antworte((_) async => throw PlatformException(
            code: 'keine_spracheingabe',
            message: 'Auf diesem Gerät nimmt keine App Sprache an.',
          ));

      expect((await SpeechService.listen()).outcome, SpeechOutcome.noApp);
      // Der Knopf darf danach nicht weiter dastehen: Die gemerkte Antwort
      // muss auf false gefallen sein, ohne dass neu gefragt wird.
      var gefragt = false;
      SpeechService.availableFn = () async {
        gefragt = true;
        return true;
      };
      expect(await SpeechService.available(), isFalse);
      expect(gefragt, isFalse);
    });

    test('ein zweiter Druck auf den Knopf meldet nichts', () async {
      antworte((_) async => throw PlatformException(code: 'schon_offen'));

      // Das offene Fenster antwortet; eine Meldung wäre eine Beschwerde
      // über einen Doppeltipp.
      final ergebnis = await SpeechService.listen();
      expect(ergebnis.outcome, SpeechOutcome.nothing);
      expect(SpeechService.failureMessage(ergebnis.outcome), isNull);
    });

    test('jeder andere Fehler ist failed', () async {
      antworte((_) async => throw PlatformException(code: 'was_anderes'));

      expect((await SpeechService.listen()).outcome, SpeechOutcome.failed);
    });

    test('ohne Android gibt es diesen Weg nicht', () async {
      antworte((_) async => throw MissingPluginException('kein Android'));

      expect(
          (await SpeechService.listen()).outcome, SpeechOutcome.unsupported);
    });

    test('available sagt ohne Android false', () async {
      antworte((_) async => throw MissingPluginException('kein Android'));

      expect(await SpeechService.available(), isFalse);
    });
  });
}
