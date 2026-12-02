import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:morgenpost/drucker.dart';

import 'drucker_test.dart' show antwort;

/// Drucker mit ipps haben ein selbst ausgestelltes Zertifikat. Dieser Test
/// erzeugt so eines (openssl, beim Testlauf), startet damit einen echten
/// HTTPS-Server und spricht ihn über [druckerClient] an.
void main() {
  late Directory ordner;
  var openssl = true;
  setUpAll(() async {
    ordner = await Directory.systemTemp.createTemp('tls');
    try {
      final r = await Process.run('openssl', [
        'req',
        '-x509',
        '-newkey',
        'rsa:2048',
        '-nodes',
        '-days',
        '1',
        '-subj',
        '/CN=Drucker',
        '-keyout',
        '${ordner.path}/key.pem',
        '-out',
        '${ordner.path}/cert.pem',
      ]);
      openssl = r.exitCode == 0;
    } catch (_) {
      openssl = false;
    }
  });
  tearDownAll(() => ordner.delete(recursive: true));

  test('ipps mit selbst ausgestelltem Zertifikat im Heimnetz', () async {
    if (!openssl) {
      markTestSkipped('openssl fehlt');
      return;
    }
    final kontext = SecurityContext()
      ..useCertificateChain('${ordner.path}/cert.pem')
      ..usePrivateKey('${ordner.path}/key.pem');
    final server = await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, kontext);
    server.listen((r) async {
      await r.fold<List<int>>([], (a, b) => a..addAll(b));
      r.response.headers.contentType = ContentType('application', 'ipp');
      r.response.add(antwort(
          0,
          (a) => a
            ..wert(IppTag.printer, IppTag.text, 'printer-make-and-model', ['TLS-Drucker'])
            ..wert(IppTag.printer, IppTag.mime, 'document-format-supported', ['application/pdf'])));
      await r.response.close();
    });
    addTearDown(server.close);

    final info = await druckerPruefen('ipps://127.0.0.1:${server.port}/ipp/print');
    expect(info.name, 'TLS-Drucker');

    // Ein normaler Client lehnt das Zertifikat ab – genau das war vorher das Problem
    final c = HttpClient();
    addTearDown(c.close);
    await expectLater(c.getUrl(Uri.parse('https://127.0.0.1:${server.port}/')).then((r) => r.close()),
        throwsA(isA<HandshakeException>()));
  });
}
