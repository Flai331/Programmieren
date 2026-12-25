// Dieser Test braucht die Testhaken des Linsendienstes.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';

import 'package:beebrain/services/lens_info_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Linsendienst — ohne Kamera und ohne Bildschirm.
///
/// Geprüft wird, was Dart aus der Antwort des Kanals macht, und dass ein
/// Fehler nie bis zum Imker kommt: Dann ist die Liste leer, und die Lupe
/// zeigt die Linsen ohne Zahlen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kanal = MethodChannel(LensInfoService.kanalName);
  final binde = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Was der Kanal antwortet – oder der Fehler, den er wirft.
  void antworten(Future<Object?> Function(MethodCall aufruf) antwort) {
    binde.setMockMethodCallHandler(kanal, antwort);
  }

  setUp(() {
    LensInfoService.holenOverride = null;
    LensInfoService.androidOverride = true;
  });

  tearDown(() {
    LensInfoService.holenOverride = null;
    LensInfoService.androidOverride = null;
    binde.setMockMethodCallHandler(kanal, null);
  });

  test('ohne Android wird der Kanal gar nicht gefragt', () async {
    LensInfoService.androidOverride = false;
    var gefragt = 0;
    antworten((_) async {
      gefragt++;
      return [];
    });

    final info = await LensInfoService.holen();

    expect(info, isEmpty,
        reason: 'Außerhalb von Android gibt es keine Linsen, also keine '
            'Angaben.');
    expect(gefragt, 0,
        reason: 'Auf dem Rechner gibt es den Kanal nicht; fragen zu wollen '
            'wäre nur ein Fehler, der nichts bringt.');
  });

  test('die Karten werden nach Kennung übersetzt', () async {
    antworten((_) async => [
          {'id': '0', 'naheCm': 4.0, 'brennweiteMm': 4.2},
          {'id': '2', 'naheCm': null, 'brennweiteMm': 2.2},
        ]);

    final info = await LensInfoService.holen();

    expect(info['0']?.naheCm, 4.0,
        reason: 'Die Naheinstellgrenze der Linse 0 muss ankommen.');
    expect(info['0']?.brennweiteMm, 4.2);
    expect(info['2']?.naheCm, isNull,
        reason: 'Eine fehlende Zahl bleibt fehlend – sie wird nicht geraten.');
    expect(info['2']?.brennweiteMm, 2.2);
  });

  test('eine Karte ohne Kennung fällt weg, statt eine leere Taste anzulegen',
      () async {
    antworten((_) async => [
          {'id': '', 'naheCm': 4.0, 'brennweiteMm': null},
          {'naheCm': 5.0, 'brennweiteMm': null},
          {'id': '1', 'naheCm': 12.0, 'brennweiteMm': null},
        ]);

    final info = await LensInfoService.holen();

    expect(info.keys, ['1'],
        reason: 'Nur die Karte mit Kennung zählt; die anderen würden nie '
            'zu einer Linse passen.');
  });

  test('eine Naheinstellgrenze von null oder darunter gilt als unbekannt',
      () async {
    antworten((_) async => [
          {'id': '0', 'naheCm': 0, 'brennweiteMm': null},
          {'id': '1', 'naheCm': -3, 'brennweiteMm': null},
        ]);

    final info = await LensInfoService.holen();

    expect(info['0']?.naheCm, isNull,
        reason: 'Null heißt Fixfokus – als Zahl dürfte „0 cm“ nie erscheinen.');
    expect(info['1']?.naheCm, isNull,
        reason: 'Eine negative Entfernung gibt es nicht; sie ist Unsinn.');
  });

  test('eine leere Antwort ergibt eine leere Karte', () async {
    antworten((_) async => <Object?>[]);
    expect(await LensInfoService.holen(), isEmpty);
  });

  test('keine Antwort ergibt eine leere Karte', () async {
    antworten((_) async => null);
    expect(await LensInfoService.holen(), isEmpty,
        reason: 'Ein Nichts von Android ist dasselbe wie keine Linse.');
  });

  test('ein Fehler im Kanal ergibt eine leere Karte und wirft nicht',
      () async {
    antworten((_) async =>
        throw PlatformException(code: 'kaputt', message: 'Kamera antwortet '
            'nicht'));

    final info = await LensInfoService.holen();

    expect(info, isEmpty,
        reason: 'Ein Fehler darf die Lupe nicht abbrechen. Leere Angaben '
            'heißen nur: die Linsen ohne Zahlen.');
  });

  test('fehlt der Kanal ganz, ergibt das ebenfalls eine leere Karte',
      () async {
    // Kein Handler gesetzt: der Kanal meldet „nicht vorhanden“.
    expect(await LensInfoService.holen(), isEmpty,
        reason: 'Fehlt die Kotlin-Seite, darf die Lupe trotzdem laufen.');
  });

  test('eine Naht ersetzt das Abfragen vollständig', () async {
    LensInfoService.holenOverride = () async =>
        {'7': const LensInfo(naheCm: 9)};

    final info = await LensInfoService.holen();

    expect(info['7']?.naheCm, 9);
  });

  group('Der Kotlin-Gegenpart', () {
    final kotlin = File('android/app/src/main/kotlin/com/klaasotte/beebrain/'
        'LensInfo.kt');
    final activity = File('android/app/src/main/kotlin/com/klaasotte/'
        'beebrain/MainActivity.kt');

    test('beide Dateien sind da, wo sie erwartet werden', () {
      expect(kotlin.existsSync(), isTrue,
          reason: 'Ohne die Datei prüft dieser Test nichts: ${kotlin.path}');
      expect(activity.existsSync(), isTrue);
    });

    test('der Kanalname stimmt auf beiden Seiten überein', () {
      // Geprüft wird gegen den Wert, den Dart wirklich benutzt – nicht
      // gegen eine dritte Abschrift im Test. Wird der Name auf einer Seite
      // geändert und auf der anderen vergessen, fällt genau das hier auf.
      expect(
        kotlin.readAsStringSync(),
        contains('const val KANAL = "${LensInfoService.kanalName}"'),
        reason: 'Stimmt der Name nicht, findet Dart die Kotlin-Seite nie '
            'und die Lupe zeigt stillschweigend keine Zahlen.',
      );
    });

    test('die Activity registriert den Kanal mit der Methode linsen', () {
      final text = activity.readAsStringSync();
      expect(text, contains('LensInfo.KANAL'),
          reason: 'Ohne Registrierung in MainActivity gibt es keinen Kanal.');
      expect(text, contains('"linsen" -> antwort.success(LensInfo.linsen(this))'),
          reason: 'Der Name der Methode muss genau der sein, den Dart ruft.');
    });

    test('die Naheinstellgrenze wird nur bei Werten über null gerechnet', () {
      expect(kotlin.readAsStringSync(), contains('takeIf { it > 0f }'),
          reason: 'Fixfokus hat den Wert 0. Ohne diese Prüfung entstünde '
              'eine Division durch null – oder eine erfundene Zahl.');
    });
  });
}
