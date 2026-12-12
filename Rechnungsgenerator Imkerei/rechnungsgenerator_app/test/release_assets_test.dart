import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Wächter über die Pakete einer Veröffentlichung.
///
/// Jede Fassung, die auf einem Handy steht, sucht am Release **genau ein**
/// Paket für sich (`UpdateInfo.fromRelease`: `if (apks.length != 1) return
/// null`). Hängen zwei nicht-Test-Pakete daran, sagt sie „kein
/// installierbares Paket" — und kann sich nicht mehr selbst aktualisieren.
///
/// Genau das ist in Build 71 passiert: Dort kam ein zweites, kleineres
/// Paket dazu. Die Fassungen bis Build 70 standen damit fest und mussten von
/// Hand neu installiert werden. Der Quelltext hilft dagegen nicht, denn er
/// erreicht ein Gerät erst **nach** dem Update.
///
/// Darum wird hier die Werkbank geprüft und nicht die App: Der Workflow darf
/// nur ein echtes und ein Test-Paket anhängen.
void main() {
  /// Der Workflow liegt über dem App-Verzeichnis, in dem die Prüfungen
  /// laufen — dieselbe Höhe wie das Git-Verzeichnis.
  final datei = File('../../.github/workflows/beebrain-apk.yml');

  test('der Workflow ist da, wo er erwartet wird', () {
    expect(
      datei.existsSync(),
      isTrue,
      reason: 'Ohne die Datei prüft dieser Test nichts. Ist der Workflow '
          'umgezogen, muss der Pfad hier mitziehen: ${datei.path}',
    );
  });

  test('an die Veröffentlichung kommen genau zwei Pakete', () {
    final text = datei.readAsStringSync();
    final zeile = RegExp(r'gh release create [^\n]*').firstMatch(text);

    expect(zeile, isNotNull,
        reason: 'Der Schritt „Fassung veröffentlichen" legt das Release mit '
            '`gh release create` an. Fehlt die Zeile, wurde der Workflow '
            'umgebaut und dieser Test muss mitziehen.');

    // Die Variablen hinter dem Tag sind die Pakete.
    final pakete = RegExp(r'"\$([A-Z_]*APK)"')
        .allMatches(zeile!.group(0)!)
        .map((m) => m.group(1)!)
        .toList();

    expect(
      pakete,
      ['APK', 'TEST_APK'],
      reason: 'Genau ein echtes und ein Test-Paket. Ein zweites echtes '
          'Paket schneidet jede installierte Fassung von der '
          'Aktualisierung ab — siehe der Kommentar oben.',
    );
  });

  test('es gibt kein zweites Paket für nur eine Architektur', () {
    final text = datei.readAsStringSync().toLowerCase();

    // `-64bit-` im Dateinamen war der Name des zweiten Pakets. Taucht er
    // wieder auf, ist der Fehler von Build 71 zurück.
    expect(
      text.contains('beebrain-64bit-build'),
      isFalse,
      reason: 'Ein Paket „BeeBrain-64bit-build-N.apk" neben dem universalen '
          'ist genau der Fall, den die installierten Fassungen nicht '
          'auflösen können.',
    );
  });

  test('das Nachliefern zählt dieselben zwei Pakete auf', () {
    final text = datei.readAsStringSync();

    // Die Schleife, die einem schon vorhandenen Release fehlende Pakete
    // nachlegt. Stünde dort ein drittes, käme es auf dem Umweg doch an.
    final schleife =
        RegExp(r'for datei in ([^\n;]*); do').firstMatch(text);

    expect(schleife, isNotNull,
        reason: 'Der Workflow legt fehlende Pakete an einem vorhandenen '
            'Release nach. Fehlt die Schleife, muss dieser Test mitziehen.');

    final pakete = RegExp(r'"\$([A-Z_]*APK)"')
        .allMatches(schleife!.group(1)!)
        .map((m) => m.group(1)!)
        .toList();

    expect(pakete, ['APK', 'TEST_APK']);
  });

  test('die Tests laufen in der Zeitzone des Geräts', () {
    final text = datei.readAsStringSync();

    expect(
      text,
      contains('TZ=Europe/Berlin flutter test'),
      reason: 'Der Läufer steht auf UTC, und UTC hat keine Sommerzeit. Eine '
          'Datumsrechnung, die zwischen März und Oktober einen Tag '
          'verliert, wäre dort grün und erst am Gerät zu merken. Fällt '
          'diese Zeile weg, prüft der Zeitumstellungs-Test in '
          'season_plan_test.dart nichts mehr.',
    );
  });
}
