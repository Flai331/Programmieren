import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/absturz.dart';
import 'package:morgenpost/protokoll.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => Protokoll.testSpeicher = []);
  tearDown(() => Protokoll.testSpeicher = null);

  test('Liegengebliebene Marke wird beim nächsten Start als Absturz gemeldet', () async {
    SharedPreferences.setMockInitialValues({});
    // Während der Arbeit steht die Marke, danach ist sie weg
    await mitSchritt('Senden an den Netzwerkdrucker', () async {
      final p = await SharedPreferences.getInstance();
      expect(p.getString('schritt_app'), contains('Netzwerkdrucker'));
    });
    expect((await SharedPreferences.getInstance()).getString('schritt_app'), isNull);

    // „Absturz“: Marke bleibt stehen
    final jetzt = DateTime(2026, 12, 2, 8);
    SharedPreferences.setMockInitialValues({
      'schritt_app': jsonEncode({'t': jetzt.subtract(const Duration(minutes: 1)).toIso8601String(), 'was': 'Senden an den Netzwerkdrucker'}),
      // Hintergrund läuft vielleicht noch gerade – erst nach 15 min melden
      'schritt_hg': jsonEncode({'t': jetzt.subtract(const Duration(minutes: 2)).toIso8601String(), 'was': 'Erstellen der Ausgabe'}),
    });
    await abstuerzePruefen(jetzt: jetzt);
    final e = await Protokoll.lesen();
    expect(e.length, 1);
    expect(e.single.fehler, isTrue);
    expect(e.single.bereich, 'Absturz');
    expect(e.single.text, contains('Senden an den Netzwerkdrucker'));
    final p = await SharedPreferences.getInstance();
    expect(p.getString('schritt_app'), isNull);
    expect(p.getString('schritt_hg'), isNotNull);

    await abstuerzePruefen(jetzt: jetzt.add(const Duration(minutes: 20)));
    expect((await Protokoll.lesen()).first.bereich, 'Hintergrund');
  });

  test('Androids Abbruchgründe verständlich', () {
    final t = absturzText({
      'zeit': DateTime(2026, 12, 2, 7, 41).millisecondsSinceEpoch,
      'grund': 3,
      'wichtig': 100,
      'speicherKb': 512000,
      'text': 'lmk',
      'prozess': 'de.klaas.morgenpost',
    }, zuletzt: 'Umwandeln für den Drucker (Raster, 300 dpi)');
    expect(t, contains('zu wenig Arbeitsspeicher'));
    expect(t, contains('im Vordergrund'));
    expect(t, contains('500 MB'));
    expect(t, contains('lief gerade: Umwandeln'));
    expect(absturzText({'zeit': 1, 'grund': 10}), isNull); // vom Nutzer beendet
    expect(absturzText({'zeit': 1, 'grund': 16}), isNull); // Update installiert
  });

  test('Absturz beim Rastern → nächstes Mal kleinere Auflösung', () async {
    final jetzt = DateTime(2026, 12, 2, 10, 30);
    for (final erwartet in [200, 150, 150]) {
      final p = await SharedPreferences.getInstance();
      await p.setString('schritt_app',
          jsonEncode({'t': jetzt.toIso8601String(), 'was': 'Umwandeln für den Drucker (Raster, 300 dpi → 600 dpi)'}));
      await abstuerzePruefen(jetzt: jetzt);
      expect(p.getInt('raster_grenze'), erwartet);
    }
  });
}
