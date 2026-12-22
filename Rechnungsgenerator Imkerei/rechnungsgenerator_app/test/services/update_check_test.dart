import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/services/update_service.dart';

/// Was beim Nachfragen bei GitHub herauskommt.
///
/// Geprüft wird gegen einen echten `HttpServer` auf 127.0.0.1, nicht gegen
/// GitHub: Ein Test, der ins Netz greift, ist am Bienenstand kein Test,
/// sondern ein Zufall. Die Antworten, auf die es ankommt, lassen sich so
/// genau herstellen — auch die, die bei GitHub nur alle paar Monate kommt
/// (zu viele Anfragen).
///
/// Wichtig ist dabei weniger die Zahl als der Satz daneben: Was hier als
/// `detail` zurückkommt, steht hinterher auf dem Handy. Ein nackter
/// Socket-Fehler hilft dort niemandem.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;
  late String adresse;
  late List<HttpHeaders> koepfe;

  /// Eine Veröffentlichung, wie GitHub sie liefert.
  Map<String, dynamic> release(int nummer, {bool mitPaket = true}) => {
        'tag_name': 'build-$nummer',
        'body': 'Was neu ist in $nummer',
        'assets': [
          if (mitPaket)
            {
              'name': 'BeeBrain-build-$nummer.apk',
              'browser_download_url':
                  'https://example.invalid/BeeBrain-build-$nummer.apk',
              'size': 42 * 1024 * 1024,
            },
          {
            'name': 'BeeBrain-Test-build-$nummer.apk',
            'browser_download_url':
                'https://example.invalid/BeeBrain-Test-build-$nummer.apk',
            'size': 42 * 1024 * 1024,
          },
        ],
      };

  /// Der Server antwortet auf jede Anfrage mit [status] und [koerper].
  Future<void> antwortet(int status, String koerper) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    adresse = 'http://${server.address.address}:${server.port}/releases/latest';
    server.listen((anfrage) async {
      koepfe.add(anfrage.headers);
      anfrage.response.statusCode = status;
      anfrage.response.write(koerper);
      await anfrage.response.close();
    });
  }

  setUp(() {
    koepfe = [];
    // `TestWidgetsFlutterBinding` legt eine Umleitung über jeden `HttpClient`,
    // die stumm mit 400 antwortet. Hier ist das Netz aber der Prüfstand.
    HttpOverrides.global = null;
  });

  tearDown(() async {
    await server.close(force: true);
  });

  group('Was GitHub antwortet', () {
    test('eine höhere Nummer heißt: es gibt etwas Neues', () async {
      await antwortet(200, jsonEncode(release(99)));

      final ergebnis =
          await UpdateService().check(installedBuild: 90, url: adresse);

      expect(ergebnis.status, UpdateStatus.available);
      expect(ergebnis.info?.buildNumber, 99);
      expect(ergebnis.info?.tag, 'build-99');
      expect(ergebnis.info?.notes, 'Was neu ist in 99');
    });

    test('dieselbe Nummer heißt: alles aktuell', () async {
      await antwortet(200, jsonEncode(release(90)));

      final ergebnis =
          await UpdateService().check(installedBuild: 90, url: adresse);

      expect(ergebnis.status, UpdateStatus.upToDate);
      expect(ergebnis.info?.buildNumber, 90,
          reason: 'die Fassung wird auch dann mitgegeben, damit die '
              'Oberfläche sagen kann, welche das ist');
    });

    test('eine ältere Veröffentlichung ist kein Update', () async {
      // Kommt vor, wenn eine Veröffentlichung zurückgezogen wurde. Dann
      // zurückzufallen wäre schlimmer als nichts zu tun.
      await antwortet(200, jsonEncode(release(80)));

      final ergebnis =
          await UpdateService().check(installedBuild: 90, url: adresse);

      expect(ergebnis.status, UpdateStatus.upToDate);
    });

    test('noch gar nichts veröffentlicht', () async {
      await antwortet(404, '{"message":"Not Found"}');

      final ergebnis = await UpdateService().check(url: adresse);

      expect(ergebnis.status, UpdateStatus.noRelease);
      expect(ergebnis.detail, 'Es ist noch keine Fassung veröffentlicht.');
    });

    test('eine Veröffentlichung ohne Paket sagt das, statt zu schweigen',
        () async {
      // Nur das Test-Paket hängt dran, die echte App findet nichts. Das ist
      // kein Fehler, aber auch kein Update — und der Imker soll erfahren,
      // warum nichts passiert.
      await antwortet(200, jsonEncode(release(99, mitPaket: false)));

      final ergebnis =
          await UpdateService().check(installedBuild: 90, url: adresse);

      expect(ergebnis.status, UpdateStatus.noRelease);
      expect(ergebnis.detail, contains('kein installierbares'));
      expect(ergebnis.info, isNull);
    });
  });

  group('Wenn GitHub nicht mitspielt', () {
    test('zu viele Anfragen nennt die Wartezeit', () async {
      // Ohne Zugangsschlüssel erlaubt GitHub 60 Anfragen je Stunde. Wer das
      // ausreizt, bekommt 403 — und soll lesen, dass es in einer Stunde
      // wieder geht, nicht eine Zahl.
      await antwortet(403, '{"message":"API rate limit exceeded"}');

      final ergebnis = await UpdateService().check(url: adresse);

      expect(ergebnis.status, UpdateStatus.failed);
      expect(ergebnis.detail, contains('In einer Stunde'));
    });

    test('429 wird genauso behandelt wie 403', () async {
      await antwortet(429, '{"message":"Too Many Requests"}');

      final ergebnis = await UpdateService().check(url: adresse);

      expect(ergebnis.status, UpdateStatus.failed);
      expect(ergebnis.detail, contains('In einer Stunde'));
    });

    test('jede andere Zahl wird wörtlich genannt', () async {
      await antwortet(500, 'kaputt');

      final ergebnis = await UpdateService().check(url: adresse);

      expect(ergebnis.status, UpdateStatus.failed);
      expect(ergebnis.detail, 'GitHub antwortete mit 500.');
    });

    test('eine Antwort, die keine Veröffentlichung ist', () async {
      // `releases/latest` gibt ein Objekt zurück. Kommt eine Liste, hat
      // jemand die Adresse verwechselt — raten hilft da nicht.
      await antwortet(200, '[{"tag_name":"build-99"}]');

      final ergebnis = await UpdateService().check(url: adresse);

      expect(ergebnis.status, UpdateStatus.failed);
      expect(ergebnis.detail, 'Unerwartete Antwort von GitHub.');
    });

    test('Text, der gar kein JSON ist, stürzt nicht ab', () async {
      // So sieht die Anmeldeseite eines Hotel-WLANs aus, das sich
      // dazwischenschaltet.
      await antwortet(200, '<html>Bitte anmelden</html>');

      final ergebnis = await UpdateService().check(url: adresse);

      expect(ergebnis.status, UpdateStatus.failed);
      expect(ergebnis.detail, isNotNull);
    });

    test('kein Netz heißt offline, nicht fehlgeschlagen', () async {
      // Der Unterschied zählt: Offline ist am Bienenstand der Normalfall und
      // bekommt einen anderen Satz als ein echter Fehler.
      await antwortet(200, jsonEncode(release(99)));
      final tot = 'http://${server.address.address}:${server.port}/x';
      await server.close(force: true);
      // Für das tearDown: der Server ist schon zu, ein zweites Schließen
      // stört nicht.
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

      final ergebnis = await UpdateService().check(url: tot);

      expect(ergebnis.status, UpdateStatus.offline);
      expect(ergebnis.detail, 'Keine Verbindung zu GitHub.');
    });
  });

  group('Was mitgeschickt wird', () {
    test('GitHub bekommt einen Namen und die gewünschte Fassung der API',
        () async {
      // Ohne User-Agent weist GitHub jede Anfrage ab — dann käme nie ein
      // Update an, und niemand wüsste warum.
      await antwortet(200, jsonEncode(release(99)));

      await UpdateService().check(installedBuild: 90, url: adresse);

      expect(koepfe, hasLength(1));
      final kopf = koepfe.single;
      expect(kopf.value(HttpHeaders.userAgentHeader), startsWith('BeeBrain/'));
      expect(kopf.value(HttpHeaders.acceptHeader),
          'application/vnd.github+json');
    });

    test('nichts über den Benutzer geht mit', () async {
      // Das Repository ist öffentlich, die Anfrage geht ohne Zugangsschlüssel
      // hinaus. Ein Token im APK ließe sich auslesen, eine Kennung des
      // Geräts hat dort erst recht nichts zu suchen.
      await antwortet(200, jsonEncode(release(99)));

      await UpdateService().check(installedBuild: 90, url: adresse);

      final kopf = koepfe.single;
      expect(kopf.value(HttpHeaders.authorizationHeader), isNull);
      expect(kopf.value(HttpHeaders.cookieHeader), isNull);
    });
  });
}
