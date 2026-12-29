import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:parkplatz_merker/logic/voice_words.dart';

void main() {
  test('jedes Wort der Listen wird erkannt, auch groß und mit Satzzeichen', () {
    for (final (list, command) in const [
      (voiceYes, VoiceCommand.yes),
      (voiceNo, VoiceCommand.no),
      (voiceAgain, VoiceCommand.again),
      (voiceEdit, VoiceCommand.edit),
    ]) {
      for (final word in list) {
        expect(classifyVoice(word), command, reason: word);
        expect(classifyVoice('${word.toUpperCase()}!'), command, reason: word);
      }
    }
  });

  test('Abbrechen geht vor Ja', () {
    expect(classifyVoice('Nein, nicht senden.'), VoiceCommand.no);
    expect(classifyVoice('ja stopp'), VoiceCommand.no);
    expect(classifyVoice('nein, ändern'), VoiceCommand.edit);
  });

  test('Ja nur ohne andere Wörter', () {
    expect(classifyVoice('Ja, bitte.'), VoiceCommand.yes);
    expect(classifyVoice('ok senden'), VoiceCommand.yes);
    expect(classifyVoice('bitte'), VoiceCommand.none);
    expect(classifyVoice('ja und dann fahren wir links'), VoiceCommand.none);
  });

  test('keine Treffer in Wortteilen', () {
    expect(classifyVoice('Januar'), VoiceCommand.none);
    expect(classifyVoice('Neuigkeiten'), VoiceCommand.none);
    expect(classifyVoice(''), VoiceCommand.none);
    expect(classifyVoice(' …! '), VoiceCommand.none);
  });

  test('Diktat bricht nur ab, wenn sonst nichts gesagt wird', () {
    expect(cancelsDictation('Stopp.'), isTrue);
    expect(cancelsDictation('abbrechen'), isTrue);
    expect(cancelsDictation('nein'), isFalse);
    expect(cancelsDictation('Stopp bitte am Bäcker'), isFalse);
  });

  test('Kotlin hat dieselben Listen', () {
    final kotlin = File(
      'android/app/src/main/kotlin/com/klaasotte/parkplatz_merker/VoiceWords.kt',
    ).readAsStringSync();
    for (final (name, list) in const [
      ('YES', voiceYes),
      ('NO', voiceNo),
      ('AGAIN', voiceAgain),
      ('EDIT', voiceEdit),
      ('CANCEL_DICTATION', voiceCancelDictation),
    ]) {
      final match = RegExp('val $name = listOf\\((.*)\\)').firstMatch(kotlin);
      expect(match, isNotNull, reason: name);
      final words = RegExp('"([^"]*)"')
          .allMatches(match!.group(1)!)
          .map((m) => m.group(1))
          .toList();
      expect(words, list, reason: name);
    }
  });
}
