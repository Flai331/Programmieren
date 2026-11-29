import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

import 'protokoll.dart';

/// Bilder für die Zeitung: das Foto zum Artikel aus dem Feed, in Farbe,
/// verkleinert und als JPEG abgelegt. Bilder kommen zusätzlich zum Text –
/// die Mindestmenge an Text bleibt gleich, die Zeitung wird dafür länger.

const _agent = 'Mozilla/5.0 (Linux; Android 14) Morgenpost/1.0';

Future<Uint8List?> holeBild(String url, http.Client c) async {
  try {
    final r = await c.get(Uri.parse(url), headers: {'User-Agent': _agent}).timeout(const Duration(seconds: 15));
    final typ = (r.headers['content-type'] ?? '').toLowerCase();
    if (r.statusCode != 200 || r.bodyBytes.length < 2000 || r.bodyBytes.length > 6 * 1024 * 1024) return null;
    if (typ.isNotEmpty && !typ.startsWith('image/') && !typ.contains('octet-stream')) return null;
    return r.bodyBytes;
  } catch (_) {
    return null;
  }
}

/// Foto für den Druck vorbereiten: höchstens [hoechstensHoch] so hoch wie
/// breit (zu hohe Bilder werden mittig beschnitten), auf [breite] Pixel
/// verkleinert, als JPEG. Null, wenn das Bild nicht lesbar oder zu klein ist.
Uint8List? alsFoto(Uint8List roh, {int breite = 1200, double hoechstensHoch = .75}) {
  img.Image? b;
  try {
    b = img.decodeImage(roh);
  } catch (_) {
    return null;
  }
  if (b == null || b.width < 240 || b.height < 140) return null;
  final maxH = (b.width * hoechstensHoch).round();
  if (b.height > maxH) b = img.copyCrop(b, x: 0, y: ((b.height - maxH) * .35).round(), width: b.width, height: maxH);
  if (b.width > breite) b = img.copyResize(b, width: breite, interpolation: img.Interpolation.average);
  return img.encodeJpg(b, quality: 84);
}

Future<Directory> bilderOrdner() async {
  final d = Directory('${(await getApplicationDocumentsDirectory()).path}/bilder');
  await d.create(recursive: true);
  return d;
}

/// Holt zu Aufmacher und den ersten Artikeln je ein Bild (aus den zugehörigen
/// Rohmeldungen), bereitet es als Foto auf und vermerkt den Dateipfad im
/// Inhalt (`bild`, `bild_quelle`). Fehler werden still übersprungen.
Future<int> bilderEinsetzen(
  Map<String, dynamic> inhalt,
  List<Map<String, dynamic>> meldungen,
  String datum, {
  required http.Client client,
  Directory? ordner,
  int weitere = 3,
}) async {
  Directory d;
  try {
    d = ordner ?? await bilderOrdner();
  } catch (_) {
    return 0;
  }
  final artikel = <(Map, bool)>[
    if (inhalt['aufmacher'] is Map) (inhalt['aufmacher'] as Map, true),
    for (final r in ((inhalt['rubriken'] as List?) ?? []).whereType<Map>())
      for (final a in ((r['artikel'] as List?) ?? []).whereType<Map>()) (a, false),
  ];
  final benutzt = <String>{};
  var anzahl = 0, klein = 0;
  for (final (art, gross) in artikel) {
    if (!gross && klein >= weitere) break;
    final ids = ((art['ids'] as List?) ?? []).whereType<num>().map((n) => n.toInt());
    for (final id in ids) {
      if (id < 0 || id >= meldungen.length) continue;
      final url = meldungen[id]['bild'] as String?;
      if (url == null || !benutzt.add(url)) continue;
      final roh = await holeBild(url, client);
      final foto = roh == null ? null : alsFoto(roh, breite: gross ? 1400 : 800, hoechstensHoch: gross ? .62 : .72);
      if (foto == null) continue;
      final f = File('${d.path}/$datum-${anzahl + 1}.jpg');
      await f.writeAsBytes(foto, flush: true);
      art['bild'] = f.path;
      art['bild_quelle'] = meldungen[id]['quelle'];
      anzahl++;
      if (!gross) klein++;
      break;
    }
  }
  // alte Bilder aufräumen (Ausgaben werden ohnehin nur begrenzt aufgehoben)
  try {
    final grenze = DateTime.now().subtract(const Duration(days: 45));
    for (final f in d.listSync().whereType<File>()) {
      if (f.statSync().modified.isBefore(grenze)) f.deleteSync();
    }
  } catch (_) {}
  if (anzahl > 0) await Protokoll.info('Bilder', '$anzahl Foto(s) gesetzt');
  return anzahl;
}
