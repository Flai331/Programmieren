import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:morgenpost/bilder.dart';
import 'package:xml/xml.dart';
import 'package:morgenpost/feeds.dart';

Uint8List testFoto(int w, int h) {
  final b = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final r = math.sqrt(math.pow(x - w / 2, 2) + math.pow(y - h / 2, 2));
      final v = (255 * (r / w)).clamp(0, 255).toInt();
      b.setPixelRgb(x, y, v, v, 255 - v);
    }
  }
  return img.encodeJpg(b);
}

void main() {
  test('Bildadresse aus Feeds', () {
    String? lies(String xml) => bildAdresse(XmlDocument.parse(xml).rootElement);
    expect(
        lies('<item xmlns:media="http://search.yahoo.com/mrss/"><media:content url="https://x.de/a.jpg" medium="image" width="300"/>'
            '<media:content url="https://x.de/b.jpg" medium="image" width="1200"/></item>'),
        'https://x.de/b.jpg');
    expect(lies('<item><enclosure url="https://x.de/c.jpeg" type="image/jpeg"/></item>'), 'https://x.de/c.jpeg');
    expect(lies('<item><enclosure url="https://x.de/podcast.mp3" type="audio/mpeg"/></item>'), isNull);
    expect(lies('<item><description>&lt;p&gt;&lt;img src="https://x.de/d.png?w=1&amp;h=2"&gt;Text&lt;/p&gt;</description></item>'),
        'https://x.de/d.png?w=1&h=2');
  });

  test('Foto wird beschnitten und verkleinert, in Farbe', () {
    final f = alsFoto(testFoto(2000, 3000), breite: 800, hoechstensHoch: .72);
    expect(f, isNotNull);
    final b = img.decodeJpg(f!)!;
    expect(b.width, 800);
    expect(b.height, closeTo(800 * .72, 2));
    final p = b.getPixel(5, 5);
    expect((p.b - p.r).abs(), greaterThan(20)); // Farbe bleibt erhalten
    expect(alsFoto(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test('Bilder einsetzen: Aufmacher groß, Artikel klein, Fehler übersprungen', () async {
    final d = await Directory.systemTemp.createTemp('bilder');
    final foto = testFoto(900, 600);
    final c = MockClient((r) async => r.url.path.contains('kaputt')
        ? http.Response('nein', 404)
        : http.Response.bytes(foto, 200, headers: {'content-type': 'image/jpeg'}));
    final inhalt = <String, dynamic>{
      'aufmacher': {'titel': 'A', 'ids': [0, 1]},
      'rubriken': [
        {
          'name': 'R',
          'artikel': [
            {'titel': 'B', 'ids': [2]},
            {'titel': 'C', 'ids': [3]},
          ],
        },
      ],
    };
    final meldungen = [
      {'id': 0, 'quelle': 'Q0', 'bild': 'https://x.de/kaputt.jpg'},
      {'id': 1, 'quelle': 'Q1', 'bild': 'https://x.de/gut.jpg'},
      {'id': 2, 'quelle': 'Q2', 'bild': 'https://x.de/zwei.jpg'},
      {'id': 3, 'quelle': 'Q3'},
    ];
    final n = await bilderEinsetzen(inhalt, meldungen, '2026-11-29', client: c, ordner: d);
    expect(n, 2);
    final auf = inhalt['aufmacher'] as Map;
    expect(auf['bild_quelle'], 'Q1');
    expect(File(auf['bild'] as String).existsSync(), isTrue);
    final artikel = ((inhalt['rubriken'] as List).first as Map)['artikel'] as List;
    expect((artikel[0] as Map)['bild'], isNotNull);
    expect((artikel[1] as Map)['bild'], isNull);
    await d.delete(recursive: true);
  });
}
