import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams, XFile;

import '../services/backup_service.dart';

/// Eine Sicherung schreiben und weitergeben.
///
/// Dasselbe Muster wie [shareLabels] in `label_sharing.dart`: Die Datei
/// entsteht im Zwischenordner, der Teilen-Dialog nimmt sie mit. Wohin sie
/// geht — Mail, Wolke, Stick — entscheidet der Imker dort. Android räumt
/// den Zwischenordner selbst wieder auf; eine Sicherung, die nur dort
/// liegt, ist keine.
///
/// Gibt die Größe in Bytes zurück, damit der Bildschirm sie nennen kann.
/// Wirft weiter: Was der Imker zu sehen bekommt, entscheidet der
/// Bildschirm, der gerufen hat.
Future<int> shareBackup() async {
  final text = await const BackupService().export();
  final ordner = await getTemporaryDirectory();
  final datei = File(
      '${ordner.path}/${BackupService.fileNameFor(DateTime.now())}');
  await datei.writeAsString(text);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(datei.path, mimeType: 'application/json')],
    subject: 'BeeBrain-Sicherung',
  ));
  return datei.length();
}

/// Eine Größe in Bytes als Satzstück: „148 KB", „2,4 MB".
///
/// Steht hier und nicht im Bildschirm, weil derselbe Satz an zwei Stellen
/// gebraucht wird — nach dem Sichern und vor dem Zurücklesen.
String readableBytes(int bytes) {
  if (bytes < 1024) return '$bytes Bytes';
  // Die Grenze liegt an der **gerundeten** Zahl, nicht am rohen Wert:
  // Sonst stünde bei 1.048.575 Bytes „1024 KB" da – eine Zahl, die es in
  // dieser Einheit nicht geben darf.
  final kb = (bytes / 1024).round();
  if (kb < 1024) return '$kb KB';
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1).replaceAll('.', ',')} MB';
}
