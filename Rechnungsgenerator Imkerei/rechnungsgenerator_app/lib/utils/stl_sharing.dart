import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams, XFile;

/// Eine STL-Datei weitergeben — an den Rechner, in die Cloud, an den Drucker.
///
/// Gedruckt wird nicht hier: Ein 3D-Drucker hängt nicht am Handy, und der
/// Weg geht über den Slicer. Darum endet die App mit der Datei, und das ist
/// auch alles, was sie verspricht.
Future<void> shareStl(Uint8List bytes, {required String dateiname}) async {
  final ordner = await getTemporaryDirectory();
  final datei = File('${ordner.path}/$dateiname.stl');
  await datei.writeAsBytes(bytes);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(datei.path, mimeType: 'model/stl')],
    subject: dateiname,
  ));
}
