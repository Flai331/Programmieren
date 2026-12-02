import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'protokoll.dart';

/// Abstürze ins Fehlerprotokoll bringen.
///
/// Stürzt die App hart ab (zu wenig Speicher, Fehler in Android selbst), kommt
/// sie nicht mehr dazu, etwas aufzuschreiben. Deshalb zweierlei:
/// - [mitSchritt] merkt sich vor heiklen Arbeiten (Zeitung setzen, PDF bauen,
///   an den Drucker senden), was gerade läuft. Bleibt die Marke stehen, war
///   die App mittendrin weg – das meldet [abstuerzePruefen] beim nächsten Start.
/// - Android sagt ab Version 11, warum die App zuletzt beendet wurde
///   (MainActivity.kt, Kanal `morgenpost/absturz`), Java-Abstürze mit Stack.

const _kanal = MethodChannel('morgenpost/absturz');

/// true in der Hintergrundaufgabe (eigene Marke, damit App und Hintergrund
/// sich nicht gegenseitig für abgestürzt halten)
bool imHintergrund = false;

String get _markenSchluessel => imHintergrund ? 'schritt_hg' : 'schritt_app';

Future<T> mitSchritt<T>(String was, Future<T> Function() arbeit) async {
  SharedPreferences? p;
  String? vorher;
  try {
    p = await SharedPreferences.getInstance();
    vorher = p.getString(_markenSchluessel);
    await p.setString(_markenSchluessel, jsonEncode({'t': DateTime.now().toIso8601String(), 'was': was}));
  } catch (_) {}
  try {
    return await arbeit();
  } finally {
    try {
      if (vorher == null) {
        await p?.remove(_markenSchluessel);
      } else {
        await p?.setString(_markenSchluessel, vorher);
      }
    } catch (_) {}
  }
}

Future<void> _rasterKleiner(SharedPreferences p) async {
  const stufen = [300, 200, 150];
  final jetzt = p.getInt('raster_grenze') ?? stufen.first;
  final neu = stufen.firstWhere((s) => s < jetzt, orElse: () => stufen.last);
  if (neu == jetzt) return;
  await p.setInt('raster_grenze', neu);
  await Protokoll.info('Druck', 'Nach dem Absturz beim Umwandeln wird künftig mit höchstens $neu dpi gerendert');
}

/// Android-Gründe (ApplicationExitInfo.REASON_*), die auf ein Problem hindeuten
const _gruende = {
  3: 'zu wenig Arbeitsspeicher – Android hat die App beendet',
  4: 'Absturz (Java/Kotlin)',
  5: 'Absturz im nativen Teil (z. B. PDF-/Bildverarbeitung)',
  6: 'App hat nicht mehr reagiert (ANR)',
  7: 'Start fehlgeschlagen',
  9: 'zu hoher Verbrauch – Android hat die App beendet',
};

String _uhr(DateTime d) =>
    '${d.day}.${d.month}. ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Beim Start der App: liegen gebliebene Marken und Androids Abbruchgründe
/// ins Protokoll schreiben (jeweils nur einmal).
Future<void> abstuerzePruefen({DateTime? jetzt}) async {
  final now = jetzt ?? DateTime.now();
  SharedPreferences p;
  try {
    p = await SharedPreferences.getInstance();
    await p.reload();
  } catch (_) {
    return;
  }
  String? zuletzt;

  // 1. Marken: App immer; Hintergrund nur, wenn die Aufgabe sicher vorbei ist
  for (final (schluessel, wo, alt) in [
    ('schritt_app', 'App', Duration.zero),
    ('schritt_hg', 'Hintergrund', const Duration(minutes: 15)),
  ]) {
    final roh = p.getString(schluessel);
    if (roh == null) continue;
    try {
      final j = jsonDecode(roh) as Map;
      final seit = DateTime.parse(j['t'] as String);
      if (now.difference(seit) < alt) continue;
      zuletzt = j['was'] as String?;
      // Beim Rastern abgestürzt (Speicher)? Nächstes Mal mit kleinerer Auflösung rendern.
      if ((zuletzt ?? '').startsWith('Umwandeln für den Drucker')) await _rasterKleiner(p);
      await Protokoll.fehler(
          wo == 'App' ? 'Absturz' : 'Hintergrund',
          '${wo == 'App' ? 'Die App' : 'Die Hintergrundaufgabe'} wurde beim ${j['was']} (${_uhr(seit)}) unerwartet '
          'beendet – abgestürzt oder von Android/dir geschlossen.');
    } catch (_) {}
    await p.remove(schluessel);
  }

  // 2. Java-Absturz mit Stack
  try {
    final t = await _kanal.invokeMethod<String>('javaAbsturz');
    if (t != null && t.trim().isNotEmpty) {
      final zeilen = t.split('\n');
      final ms = int.tryParse(zeilen.first);
      final wann = ms == null ? '' : '${_uhr(DateTime.fromMillisecondsSinceEpoch(ms))}: ';
      await Protokoll.fehler('Absturz', '$wann${zeilen.skip(1).join(' – ')}');
    }
  } catch (_) {}

  // 3. Androids Abbruchgründe seit dem letzten Blick
  try {
    final liste = await _kanal.invokeListMethod<Map>('beendet') ?? [];
    final gesehen = p.getInt('absturz_gesehen') ?? 0;
    var neuester = gesehen;
    for (final m in liste.reversed) {
      final zeit = (m['zeit'] as num?)?.toInt() ?? 0;
      if (zeit <= gesehen) continue;
      if (zeit > neuester) neuester = zeit;
      final text = absturzText(m, zuletzt: zuletzt);
      if (text != null) await Protokoll.fehler('Absturz', text);
    }
    // beim allerersten Mal nur merken, alte Geschichten nicht aufwärmen
    if (gesehen == 0 && neuester > 0) {
      await p.setInt('absturz_gesehen', neuester);
    } else if (neuester > gesehen) {
      await p.setInt('absturz_gesehen', neuester);
    }
  } catch (_) {}
}

/// Protokollzeile zu einem ApplicationExitInfo-Eintrag, null wenn harmlos
/// (selbst beendet, weggewischt, Update installiert …).
String? absturzText(Map m, {String? zuletzt}) {
  final grund = (m['grund'] as num?)?.toInt() ?? 0;
  final was = _gruende[grund];
  if (was == null) return null;
  final zeit = DateTime.fromMillisecondsSinceEpoch((m['zeit'] as num?)?.toInt() ?? 0);
  final teile = <String>[
    '${_uhr(zeit)}: $was',
    if ((m['prozess'] as String? ?? '').contains(':')) 'Prozess ${m['prozess']}',
    if ((m['wichtig'] as num?) != null) (m['wichtig'] as num) <= 200 ? 'im Vordergrund' : 'im Hintergrund',
    if (((m['speicherKb'] as num?) ?? 0) > 0) 'Speicher ${((m['speicherKb'] as num) / 1024).round()} MB',
    if ((m['text'] as String? ?? '').trim().isNotEmpty) '„${(m['text'] as String).trim()}“',
    if (zuletzt != null) 'lief gerade: $zuletzt',
    if ((m['spur'] as String? ?? '').trim().isNotEmpty)
      (m['spur'] as String).split('\n').where((z) => z.trim().isNotEmpty).take(8).join(' | '),
  ];
  return teile.join(' · ');
}
