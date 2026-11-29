import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Fehlerprotokoll auf dem Handy. Kein Server: Der Bericht wird nur geteilt,
/// wenn du ihn selbst über „Bericht teilen“ verschickst.
/// Enthält nie API-Schlüssel, Schichten oder Zeitungstexte.

class Eintrag {
  Eintrag(this.zeit, this.fehler, this.bereich, this.text);

  final DateTime zeit;
  final bool fehler;

  /// z. B. Quelle, KI, Wetter, Hintergrund, Druck, Update, App
  final String bereich;
  final String text;

  Map<String, dynamic> toJson() => {'t': zeit.toIso8601String(), 'f': fehler, 'b': bereich, 'x': text};

  static Eintrag? fromJson(Object? j) {
    if (j is! Map) return null;
    final t = DateTime.tryParse((j['t'] ?? '').toString());
    if (t == null) return null;
    return Eintrag(t, j['f'] == true, (j['b'] ?? '').toString(), (j['x'] ?? '').toString());
  }

  String get zeile {
    String z(int v) => v.toString().padLeft(2, '0');
    final d = zeit;
    return '${z(d.day)}.${z(d.month)}. ${z(d.hour)}:${z(d.minute)}  ${fehler ? 'FEHLER' : 'ok    '}  [$bereich] $text';
  }
}

/// Schwärzt alles, was wie ein API-Schlüssel aussieht.
String schwaerzen(String text) => text
    .replaceAll(RegExp(r'sk-ant-[A-Za-z0-9_\-]+'), 'sk-ant-•••')
    .replaceAll(RegExp(r'AIza[0-9A-Za-z_\-]{10,}'), 'AIza•••')
    .replaceAllMapped(RegExp(r'(key=)[^&\s]+'), (m) => '${m[1]}•••');

class Protokoll {
  static const _key = 'protokoll';
  static const maxEintraege = 300;

  /// Nur für Tests: Einträge im Speicher statt in SharedPreferences.
  static List<Eintrag>? testSpeicher;

  static Future<void> fehler(String bereich, Object text) => _schreibe(true, bereich, text);
  static Future<void> info(String bereich, Object text) => _schreibe(false, bereich, text);

  static Future<void> _schreibe(bool fehler, String bereich, Object text) async {
    var t = schwaerzen(text.toString().replaceFirst('Exception: ', '').trim());
    if (t.length > 600) t = '${t.substring(0, 600)} …';
    final e = Eintrag(DateTime.now(), fehler, bereich, t);
    final test = testSpeicher;
    if (test != null) {
      test.insert(0, e);
      return;
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.reload(); // Hintergrund und App schreiben beide
      final liste = p.getStringList(_key) ?? [];
      liste.insert(0, jsonEncode(e.toJson()));
      if (liste.length > maxEintraege) liste.removeRange(maxEintraege, liste.length);
      await p.setStringList(_key, liste);
    } catch (_) {
      // Protokollieren darf nie selbst einen Fehler auslösen
    }
  }

  static Future<List<Eintrag>> lesen() async {
    final test = testSpeicher;
    if (test != null) return List.of(test);
    final p = await SharedPreferences.getInstance();
    await p.reload();
    return (p.getStringList(_key) ?? [])
        .map((s) {
          try {
            return Eintrag.fromJson(jsonDecode(s));
          } catch (_) {
            return null;
          }
        })
        .whereType<Eintrag>()
        .toList();
  }

  static Future<void> leeren() async {
    if (testSpeicher != null) {
      testSpeicher!.clear();
      return;
    }
    final p = await SharedPreferences.getInstance();
    await p.remove(_key);
  }
}

/// Text zum Teilen: Kopf mit Geräte- und Einstellungsübersicht, dann die Einträge.
String berichtText({
  required String appVersion,
  required List<String> ueberblick,
  required List<Eintrag> eintraege,
  int max = 150,
}) {
  final b = StringBuffer()
    ..writeln('Morgenpost – Fehlerbericht')
    ..writeln('App-Version: $appVersion')
    ..writeln('System: ${_system()}')
    ..writeln('Erstellt: ${DateTime.now().toIso8601String().substring(0, 16).replaceFirst('T', ' ')}');
  for (final z in ueberblick) {
    b.writeln(z);
  }
  final fehler = eintraege.where((e) => e.fehler).length;
  b
    ..writeln()
    ..writeln('Einträge: ${eintraege.length} (davon $fehler Fehler), neueste zuerst:');
  for (final e in eintraege.take(max)) {
    b.writeln(e.zeile);
  }
  if (eintraege.length > max) b.writeln('… ${eintraege.length - max} ältere Einträge weggelassen');
  return schwaerzen(b.toString());
}

String _system() {
  try {
    return '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
  } catch (_) {
    return 'unbekannt';
  }
}
