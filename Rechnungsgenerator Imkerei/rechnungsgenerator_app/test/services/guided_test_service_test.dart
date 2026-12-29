import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:beebrain/models/device_test_list.dart';
import 'package:beebrain/models/screen_registry.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/guided_test_service.dart';
import 'package:beebrain/services/personalization_service.dart';

// Ein Gastgeber, der nur mitschreibt, wohin die App gesprungen ist.
class MerkendesHost implements ScreenHost {
  final List<String> gesprungen = [];

  @override
  void goToScreen(String key, {String? invoiceStatusFilter}) {
    gesprungen.add(key);
  }

  @override
  String get invoiceFilter => '';
}

// Baut eine Zeile der Prüfliste mit der Nummer und dem Ziel.
GuidedTestStep schritt(String nr, [String screen = '']) => GuidedTestStep(
      DeviceTestLine(
        number: nr,
        star: false,
        action: 'Tun $nr',
        expected: 'Soll $nr',
        screen: screen,
      ),
      screen,
    );

// Die Schritte 1.1 bis 1.n, jede mit einem eigenen Ziel.
List<GuidedTestStep> schritte(int n) => [
      for (var i = 1; i <= n; i++) schritt('1.$i', 'bildschirm_$i'),
    ];

// Der Stand wird nach dem Schreiben in die Datenbank gemerkt. Bis dahin
// wartet der Test, sonst läuft der Speicherabgang nach dem Schließen der
// Datenbank ins Leere.
Future<void> warteAufStand(
  PersonalizationService einstellungen,
  String wert,
) async {
  for (var i = 0; i < 500; i++) {
    if (einstellungen.text(AppTexts.guidedTestAt, '') == wert) return;
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
  fail('Der Stand wurde nicht gespeichert: erwartet "$wert"');
}

/// Der geführte Durchgang schreibt seinen Stand in die Einstellungen. Die
/// Tests bekommen dafür eine Datenbank im Speicher, nicht die der App.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final einstellungen = PersonalizationService();
  late GuidedTestService dienst;
  late MerkendesHost host;

  setUp(() async {
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 7),
    );
    await DatabaseService.createPersonalizationTables(db);
    einstellungen.databaseOverride = db;
    dienst = GuidedTestService.fuerTests();
    host = MerkendesHost();
    dienst.setHost(host);
    addTearDown(() async {
      dienst.removeHost(host);
      dienst.dispose();
      einstellungen.databaseOverride = null;
      einstellungen.resetForTests();
      await db.close();
    });
  });

  group('Starten', () {
    test('eine leere Schrittliste startet nichts', () {
      dienst.starten(const []);

      expect(dienst.laeuft, isFalse,
          reason: 'ohne Zeilen gibt es nichts durchzugehen');
    });

    test('nach dem Start stehen Anfang, Stelle und Anzahl richtig', () {
      dienst.starten(schritte(3));

      expect(dienst.laeuft, isTrue,
          reason: 'nach dem Start läuft der Durchgang');
      expect(dienst.schritt!.line.number, '1.1',
          reason: 'ohne Nummer beginnt er bei der ersten Zeile');
      expect(dienst.stelle, 1,
          reason: 'die Anzeige beginnt bei 1, nicht bei 0');
      expect(dienst.anzahl, 3,
          reason: 'die Anzahl ist die Zahl der Schritte');
    });

    test('mit abNummer beginnt er genau an dieser Zeile', () {
      dienst.starten(schritte(4), abNummer: '1.3');

      expect(dienst.schritt!.line.number, '1.3',
          reason: 'die gesuchte Zeile ist die aktuelle');
      expect(dienst.stelle, 3,
          reason: 'die Anzeige zählt ab der Stelle der Zeile');
    });

    test('eine unbekannte abNummer beginnt bei der ersten Zeile', () {
      // Ausdrücklich so gewollt: Die Prüfliste wächst, eine gestrichene
      // Zeile darf den Durchgang nicht ins Leere laufen lassen.
      dienst.starten(schritte(4), abNummer: '9.9');

      expect(dienst.laeuft, isTrue,
          reason: 'eine fehlende Nummer bricht den Start nicht ab');
      expect(dienst.stelle, 1,
          reason: 'eine unbekannte Nummer zählt wie keine');
      expect(dienst.schritt!.line.number, '1.1',
          reason: 'dann gilt die erste Zeile');
    });

    test('der Start springt auf den Bildschirm der ersten Zeile', () {
      dienst.starten(schritte(2));

      expect(host.gesprungen, ['bildschirm_1'],
          reason: 'die App geht zum Ziel der Zeile, an der es losgeht');
    });
  });

  group('Blättern', () {
    test('weiter geht eine Zeile vor, zurueck wieder zurück', () async {
      dienst.starten(schritte(3));

      dienst.weiter();
      await warteAufStand(einstellungen, '1.2');
      expect(dienst.stelle, 2,
          reason: 'weiter geht genau eine Zeile vor');
      expect(dienst.schritt!.line.number, '1.2',
          reason: 'die Zeile wechselt mit der Stelle');

      dienst.zurueck();
      await warteAufStand(einstellungen, '1.1');
      expect(dienst.stelle, 1,
          reason: 'zurueck geht genau eine Zeile zurück');
      expect(dienst.schritt!.line.number, '1.1',
          reason: 'die Zeile ist wieder die erste');
    });

    test('zurueck an der ersten Zeile ändert nichts', () {
      dienst.starten(schritte(3));

      dienst.zurueck();

      expect(dienst.stelle, 1,
          reason: 'vor der ersten Zeile gibt es nichts mehr');
      expect(dienst.amAnfang, isTrue,
          reason: 'an der ersten Zeile ist man am Anfang');
    });

    test('weiter über die letzte Zeile hinaus setzt durch', () async {
      dienst.starten(schritte(2));
      dienst.weiter();
      await warteAufStand(einstellungen, '1.2');

      dienst.weiter();
      await warteAufStand(einstellungen, '');

      expect(dienst.durch, isTrue,
          reason: 'über das Ende hinaus ist der Durchgang geschafft');
      expect(dienst.schritt, isNull,
          reason: 'im Schlussbild gibt es keine Zeile mehr');
    });

    test('von durch aus bringt zurueck auf die letzte Zeile', () async {
      dienst.starten(schritte(2));
      dienst.weiter();
      await warteAufStand(einstellungen, '1.2');
      dienst.weiter();
      await warteAufStand(einstellungen, '');

      dienst.zurueck();
      await warteAufStand(einstellungen, '1.2');

      expect(dienst.durch, isFalse,
          reason: 'zurück aus dem Schlussbild ist man nicht mehr durch');
      expect(dienst.schritt, isNotNull,
          reason: 'die letzte Zeile steht wieder da');
      expect(dienst.schritt!.line.number, '1.2',
          reason: 'es ist die letzte Zeile, nicht eine andere');
    });
  });

  group('Beenden und Umklappen', () {
    test('beenden setzt laeuft auf false und anzahl auf 0', () {
      dienst.starten(schritte(3));

      dienst.beenden();

      expect(dienst.laeuft, isFalse,
          reason: 'nach dem Beenden läuft nichts mehr');
      expect(dienst.anzahl, 0,
          reason: 'die Schrittliste wird mit dem Ende geleert');
    });

    test('umklappen schaltet klein hin und her', () {
      expect(dienst.klein, isFalse,
          reason: 'das Band ist anfangs aufgeklappt');

      dienst.umklappen();
      expect(dienst.klein, isTrue,
          reason: 'das erste Umklappen klappt zu');

      dienst.umklappen();
      expect(dienst.klein, isFalse,
          reason: 'das zweite Umklappen klappt wieder auf');
    });
  });

  group('Horcher', () {
    test('jeder Schritt meldet sich bei den Horchern', () async {
      var zaehler = 0;
      dienst.addListener(() => zaehler++);

      dienst.starten(schritte(3));
      expect(zaehler, greaterThan(0),
          reason: 'der Start meldet sich bei den Horchern');

      var nach = zaehler;
      dienst.weiter();
      await warteAufStand(einstellungen, '1.2');
      expect(zaehler, greaterThan(nach),
          reason: 'weiter meldet sich bei den Horchern');

      nach = zaehler;
      dienst.zurueck();
      await warteAufStand(einstellungen, '1.1');
      expect(zaehler, greaterThan(nach),
          reason: 'zurueck meldet sich bei den Horchern');

      nach = zaehler;
      dienst.umklappen();
      expect(zaehler, greaterThan(nach),
          reason: 'umklappen meldet sich bei den Horchern');

      nach = zaehler;
      dienst.beenden();
      expect(zaehler, greaterThan(nach),
          reason: 'beenden meldet sich bei den Horchern');
    });
  
    test('removeHost räumt nur den eigenen Gastgeber ab', () {
      // Flutter baut den neuen Bildschirm auf, ehe es den alten
      // abräumt. Räumte removeHost blind, löschte der alte den
      // neuen Gastgeber — und nichts spränge mehr.
      final alt = MerkendesHost();
      final neu = MerkendesHost();
      dienst.setHost(alt);
      dienst.setHost(neu);
      dienst.removeHost(alt);

      dienst.starten([schritt('11', 'honiglager')]);
      expect(neu.gesprungen, ['honiglager'],
          reason: 'Der neue Gastgeber ist noch angemeldet');
      expect(alt.gesprungen, isEmpty,
          reason: 'Der alte bekommt nichts mehr');
    });
  });
}