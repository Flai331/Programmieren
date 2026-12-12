import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Wächter über das Versprechen „die App fragt nicht nach dem Mikrofon".
///
/// Diktiert wird über Androids eigenes Spracheingabe-Fenster
/// ([RecognizerIntent]): Aufgenommen wird dort, nicht in BeeBrain. Darum
/// braucht die App **kein** `RECORD_AUDIO` — und genau das steht so im
/// Prüfdokument und im Doc von `SpeechService`.
///
/// Würde später jemand auf `SpeechRecognizer` umbauen, käme die
/// Berechtigung dazu, und beide Sätze wären falsch, ohne dass ein Dart-Test
/// es merkt. Kein Dart-Test kann das Manifest prüfen — darum dieser
/// Wächter, nach dem Vorbild von `release_assets_test.dart`.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  final kotlin = File('android/app/src/main/kotlin/com/klaasotte/beebrain/'
      'SpeechInput.kt');

  test('Manifest und Kotlin-Datei sind da, wo sie erwartet werden', () {
    expect(manifest.existsSync(), isTrue,
        reason: 'Ohne die Datei prüft dieser Test nichts: ${manifest.path}');
    expect(kotlin.existsSync(), isTrue,
        reason: 'Ohne die Datei prüft dieser Test nichts: ${kotlin.path}');
  });

  test('die App verlangt kein Mikrofonrecht', () {
    expect(
      manifest.readAsStringSync(),
      isNot(contains('RECORD_AUDIO')),
      reason: 'Im Prüfdokument steht: „Darum fragt die App nicht nach dem '
          'Mikrofon." Steht RECORD_AUDIO im Manifest, ist dieser Satz '
          'falsch — und ein falsches Versprechen in der Oberfläche ist '
          'schlimmer als eine fehlende Stelle.',
    );
  });

  test('Android darf die Spracheingabe sehen', () {
    final text = manifest.readAsStringSync();

    // Ab Android 11 sieht eine App fremde Apps nur, wenn sie im Manifest
    // danach fragt. Ohne diese Zeilen sagt queryIntentActivities „keine" —
    // und der Knopf „Diktieren" wäre nirgends zu sehen, obwohl das Handy
    // Sprache annimmt.
    expect(
      text,
      contains('android.speech.action.RECOGNIZE_SPEECH'),
      reason: 'Ohne diese <queries>-Zeile hält SpeechInput.available() die '
          'Spracheingabe für nicht vorhanden.',
    );
    expect(text, contains('android.speech.RecognitionService'));
  });

  test('diktiert wird über das Fenster, nicht über ein eigenes Mikrofon', () {
    final text = kotlin.readAsStringSync();

    expect(
      text,
      contains('ACTION_RECOGNIZE_SPEECH'),
      reason: 'Der ganze Weg hängt daran: Ein Umbau auf SpeechRecognizer '
          'bräuchte RECORD_AUDIO und eine Berechtigungsfrage.',
    );
    // Nicht nach dem Wort „SpeechRecognizer" gesucht: Das steht im Doc
    // genau als Begründung, warum es *nicht* so gemacht ist. Geprüft wird
    // das, was der andere Weg zwingend bräuchte.
    expect(
      text,
      isNot(contains('RecognitionListener')),
      reason: 'Laufend mitschreiben hieße SpeechRecognizer samt '
          'RecognitionListener — und damit RECORD_AUDIO. Siehe den Test '
          'über das Mikrofonrecht.',
    );
    expect(
      text,
      contains('EXTRA_PREFER_OFFLINE'),
      reason: 'Am Bienenstand ist oft kein Netz. Das Prüfdokument sagt zu, '
          'dass es mit geladenem Sprachpaket im Flugmodus geht.',
    );
    expect(
      text,
      contains('de-DE'),
      reason: 'Eine englische Erkennung macht aus „Schiede" „she had". Die '
          'Sprache steht fest auf Deutsch, und das Prüfdokument sagt es so.',
    );
  });
}
