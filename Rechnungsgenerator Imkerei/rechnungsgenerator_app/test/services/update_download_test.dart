import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:beebrain/services/update_service.dart';

/// Ist das geladene Paket vollständig?
///
/// Die Frage sieht klein aus und ist der häufigste Fehlschlag am
/// Bienenstand: bricht die Verbindung mitten im Laden ab, endet der
/// Datenstrom **ohne Fehler**. Ohne Prüfung ginge ein halbes APK an Android,
/// und Android sagt dazu nur „App wurde nicht installiert" – ohne Grund.
///
/// Der Gegenspieler ist ein echter `HttpServer` auf 127.0.0.1, der eine
/// Länge ankündigt und weniger schickt.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  UpdateInfo fassung({required String url, required int groesse}) => UpdateInfo(
        buildNumber: 49,
        tag: 'build-49',
        downloadUrl: url,
        sizeInBytes: groesse,
        notes: '',
      );

  group('Die Regel selbst', () {
    test('gleich viele Bytes wie angekündigt ist vollständig', () {
      expect(UpdateService.isComplete(loaded: 100, expected: 100), isTrue);
    });

    test('zu wenige Bytes ist nicht vollständig', () {
      expect(UpdateService.isComplete(loaded: 99, expected: 100), isFalse);
    });

    test('zu viele Bytes ist auch nicht in Ordnung', () {
      // Mehr als angekündigt heißt: etwas stimmt nicht. Durchwinken wäre
      // bequem und würde einen echten Fehler verstecken.
      expect(UpdateService.isComplete(loaded: 101, expected: 100), isFalse);
    });

    test('ohne angekündigte Länge gilt das Geladene', () {
      // Niemand hat eine Länge genannt – dann lässt sich nichts prüfen, und
      // eine erfundene Grenze wäre schlimmer als keine.
      expect(UpdateService.isComplete(loaded: 1, expected: 0), isTrue);
      expect(UpdateService.isComplete(loaded: 0, expected: 0), isTrue);
      expect(UpdateService.isComplete(loaded: 7, expected: -1), isTrue);
    });
  });

  group('Das Paket vom vorigen Versuch', () {
    late Directory ordner;

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('beebrain-update-');
    });

    tearDown(() async {
      if (await ordner.exists()) await ordner.delete(recursive: true);
    });

    test('eine Datei in der angekündigten Länge gilt', () async {
      final datei = File('${ordner.path}/voll.apk');
      await datei.writeAsBytes(List.filled(2048, 7));

      expect(
          await UpdateService()
              .fileIsComplete(datei.path, fassung(url: 'x:', groesse: 2048)),
          isTrue);
    });

    test('eine zu kurze Datei gilt nicht', () async {
      final datei = File('${ordner.path}/halb.apk');
      await datei.writeAsBytes(List.filled(1000, 7));

      expect(
          await UpdateService()
              .fileIsComplete(datei.path, fassung(url: 'x:', groesse: 2048)),
          isFalse);
    });

    test('was nicht da ist, gilt nicht', () async {
      expect(
          await UpdateService().fileIsComplete(
              '${ordner.path}/gibt-es-nicht.apk',
              fassung(url: 'x:', groesse: 2048)),
          isFalse);
    });
  });

  group('Herunterladen', () {
    late Directory ordner;
    HttpServer? server;

    setUp(() async {
      ordner = await Directory.systemTemp.createTemp('beebrain-dl-');
      // `TestWidgetsFlutterBinding` legt eine Umleitung über jeden
      // `HttpClient`, die stumm mit 400 antwortet – gedacht dafür, dass ein
      // Widget-Test nicht versehentlich ins Netz greift. Hier ist das Netz
      // aber der Prüfstand: ein eigener Server auf 127.0.0.1. Ohne diese
      // Zeile wäre jeder Download gescheitert, und der Test für das halbe
      // Paket wäre aus dem falschen Grund grün.
      HttpOverrides.global = null;
      // `download` legt die Datei in das Zwischenverzeichnis. Im Test gibt es
      // kein Android, also antwortet hier ein Kanal mit einem echten Ordner.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              (ruf) async =>
                  ruf.method == 'getTemporaryDirectory' ? ordner.path : null);
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'), null);
      await server?.close(force: true);
      if (await ordner.exists()) await ordner.delete(recursive: true);
    });

    /// Ein Server, der [angekuendigt] Bytes ankündigt und [geschickt] sendet.
    ///
    /// [angekuendigt] von -1 heißt: keine Länge im Kopf, der Körper kommt in
    /// Stücken und endet sauber – der stille Fall.
    Future<String> liefert({
      required int angekuendigt,
      required int geschickt,
    }) async {
      final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server = s;
      s.listen((anfrage) async {
        anfrage.response.contentLength = angekuendigt;
        anfrage.response.add(List.filled(geschickt, 42));
        // Ohne `force` wartet Dart darauf, dass die angekündigte Länge noch
        // kommt. Abschneiden ist hier genau der Fall, den es zu prüfen gilt.
        await anfrage.response.close().catchError((_) {});
      });
      return 'http://${s.address.address}:${s.port}/BeeBrain-build-49.apk';
    }

    test('ein vollständiges Paket kommt mit Pfad zurück', () async {
      final url = await liefert(angekuendigt: 2048, geschickt: 2048);

      final pfad = await UpdateService()
          .download(fassung(url: url, groesse: 2048));

      expect(pfad, isNotNull);
      expect(await File(pfad!).length(), 2048);
    });

    test('ein abgebrochenes Paket gibt null und bleibt nicht liegen',
        () async {
      final url = await liefert(angekuendigt: 2048, geschickt: 900);

      final pfad = await UpdateService()
          .download(fassung(url: url, groesse: 2048));

      expect(pfad, isNull, reason: 'ein halbes Paket ist kein Paket');
      expect(await File('${ordner.path}/build-49.apk').exists(), isFalse,
          reason: 'sonst würde es beim nächsten Tippen wieder installiert');
    });

    test('ein stilles Ende zu früh gilt auch als abgebrochen', () async {
      // Der gefährliche Fall, und der einzige, den das Lesen selbst nicht
      // meldet: kein `Content-Length` im Kopf, der Körper kommt in Stücken
      // und wird **sauber** beendet – nur zu früh. Dann endet `await for`
      // ohne Fehler, und die Länge aus dem Release ist das einzige Maß. So
      // verhält sich ein Netz mit einem Zwischenspeicher davor.
      final url = await liefert(angekuendigt: -1, geschickt: 900);

      final pfad =
          await UpdateService().download(fassung(url: url, groesse: 2048));

      expect(pfad, isNull,
          reason: 'die Länge aus dem Release ist hier das einzige Maß');
      expect(await File('${ordner.path}/build-49.apk').exists(), isFalse);
    });

    test('der Fortschritt zählt bis zur angekündigten Länge', () async {
      final url = await liefert(angekuendigt: 2048, geschickt: 2048);
      final stufen = <int>[];

      await UpdateService().download(
        fassung(url: url, groesse: 2048),
        onProgress: (_, geladen, gesamt) {
          stufen.add(geladen);
          expect(gesamt, 2048);
        },
      );

      expect(stufen, isNotEmpty);
      expect(stufen.last, 2048);
    });
  });
}
