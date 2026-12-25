import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Was Android über eine rückwärtige Kamera weiß.
///
/// [naheCm] ist die kleinste Entfernung, auf die diese Linse scharf stellt,
/// in ganzen Zentimetern gerechnet. `null` heißt: das Gerät hat keine Zahl
/// geliefert — Fixfokus oder nicht gemeldet. Geraten wird nie.
class LensInfo {
  const LensInfo({this.naheCm, this.brennweiteMm});

  final double? naheCm;
  final double? brennweiteMm;
}

/// Die Angaben zu den Linsen, von Android über den Kanal `beebrain/lens`.
///
/// Gibt eine Karte nach Kamerakennung zurück. Außerhalb von Android, im Test
/// und bei jedem Fehler kommt eine **leere** Karte — ohne Meldung. Die Lupe
/// zeigt dann die Linsen wie bisher, nur ohne Zahlen.
class LensInfoService {
  LensInfoService._();

  /// Der Name des Kanals. Er steht zwangsläufig zweimal – hier und in
  /// `LensInfo.kt` –, weil die beiden Seiten verschiedene Sprachen sind.
  /// Damit die zweite Stelle nicht unbemerkt abweicht, prüft der Test den
  /// Kotlin-Text gegen **diesen** Wert.
  static const String kanalName = 'beebrain/lens';

  static const MethodChannel _kanal = MethodChannel(kanalName);

  /// Test-Naht: ersetzt das Abfragen. Im Betrieb bleibt sie `null`.
  @visibleForTesting
  static Future<Map<String, LensInfo>> Function()? holenOverride;

  /// Test-Naht: ob hier Android läuft. Im Betrieb `null` — dann gilt
  /// [Platform.isAndroid].
  @visibleForTesting
  static bool? androidOverride;

  static bool get _android => androidOverride ?? Platform.isAndroid;

  /// Die Angaben aller rückwärtigen Linsen, nach Kennung.
  static Future<Map<String, LensInfo>> holen() async {
    final naht = holenOverride;
    if (naht != null) return naht();
    if (!_android) return const {};

    try {
      final roh = await _kanal.invokeMethod<List<Object?>>('linsen');
      return _lesen(roh);
    } catch (_) {
      // Jeder Fehler – fehlender Kanal, Absage des Geräts, Unsinn in der
      // Antwort – heißt dasselbe: keine Angaben. Die Lupe bleibt benutzbar.
      return const {};
    }
  }

  /// Die Karten aus dem Kanal in [LensInfo] übersetzen. Ein Eintrag ohne
  /// Kennung fällt weg; eine Zahl, die nicht über null liegt, auch.
  static Map<String, LensInfo> _lesen(List<Object?>? roh) {
    final ergebnis = <String, LensInfo>{};
    for (final eintrag in roh ?? const <Object?>[]) {
      final karte = (eintrag as Map).cast<String, Object?>();
      final id = karte['id'] as String?;
      if (id == null || id.isEmpty) continue;
      final nahe = (karte['naheCm'] as num?)?.toDouble();
      final brenn = (karte['brennweiteMm'] as num?)?.toDouble();
      ergebnis[id] = LensInfo(
        naheCm: nahe != null && nahe > 0 ? nahe : null,
        brennweiteMm: brenn,
      );
    }
    return ergebnis;
  }
}
