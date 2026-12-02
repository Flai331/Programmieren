import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams, XFile;

import '../services/pdf_label_service.dart';

/// Einen Etikettenbogen bauen und weitergeben.
///
/// Viermal gebraucht — am Eimer, am Volk, im Honiglager und am Ort — und
/// darum einmal geschrieben. Vier Abschriften desselben Wegs laufen
/// auseinander, und dann heißt die Datei an einer Stelle anders als an den
/// drei übrigen.
///
/// Wirft weiter, wenn etwas schiefgeht: Was der Imker dann zu sehen
/// bekommt, entscheidet der Bildschirm, der ihn gerufen hat — dort steht
/// der Platz für die Meldung.
Future<void> shareLabels(List<LabelSpec> etiketten,
    {required String dateiname, required String betreff}) async {
  final doc = await PdfLabelService().labelSheet(etiketten);
  final bytes = await doc.save();
  final ordner = await getTemporaryDirectory();
  final datei = File('${ordner.path}/$dateiname.pdf');
  await datei.writeAsBytes(bytes);
  await SharePlus.instance.share(ShareParams(
    files: [XFile(datei.path, mimeType: 'application/pdf')],
    subject: betreff,
  ));
}
