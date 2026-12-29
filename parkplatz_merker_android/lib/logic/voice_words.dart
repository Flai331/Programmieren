/// Sprachbefehle des Fahrmodus. Dieselben Listen und Regeln wie in
/// `VoiceWords.kt` (dort läuft die Erkennung), hier für die Tests.
enum VoiceCommand { yes, no, again, edit, none }

const voiceYes = ['ja', 'jo', 'jap', 'jep', 'jawohl', 'jaja', 'yes', 'yeah', 'klar', 'okay', 'ok', 'antworten', 'senden', 'ja bitte'];
const voiceNo = ['nein', 'nee', 'stopp', 'stop', 'abbrechen', 'nicht'];
const voiceAgain = ['nochmal', 'noch mal', 'wiederholen'];
const voiceEdit = ['ändern', 'neu', 'korrigieren'];

/// Brechen auch das Diktat ab, aber nur, wenn sonst nichts gesagt wurde.
const voiceCancelDictation = ['stopp', 'stop', 'abbrechen'];

final _other = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Kleingeschrieben, ohne Satzzeichen, einfache Leerzeichen.
String normalizeVoice(String text) =>
    text.toLowerCase().replaceAll(_other, ' ').trim();

/// Ändern, Nein und Nochmal zählen, sobald sie im Satz vorkommen. Ja nur, wenn
/// der Satz allein aus Ja-Wörtern besteht – so wird nichts versehentlich gesendet.
VoiceCommand classifyVoice(String text) {
  final normalized = normalizeVoice(text);
  if (normalized.isEmpty) return VoiceCommand.none;
  final padded = ' $normalized ';
  bool has(List<String> list) => list.any((w) => padded.contains(' $w '));
  if (has(voiceEdit)) return VoiceCommand.edit;
  if (has(voiceNo)) return VoiceCommand.no;
  if (has(voiceAgain)) return VoiceCommand.again;
  final yesWords = voiceYes.expand((w) => w.split(' ')).toSet();
  final words = normalized.split(' ');
  if (words.every(yesWords.contains) && words.any((w) => w != 'bitte')) {
    return VoiceCommand.yes;
  }
  return VoiceCommand.none;
}

bool cancelsDictation(String text) =>
    voiceCancelDictation.contains(normalizeVoice(text));
