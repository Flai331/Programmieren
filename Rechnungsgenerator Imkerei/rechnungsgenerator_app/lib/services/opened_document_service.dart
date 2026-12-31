import 'dart:io';

import 'package:flutter/services.dart';

import 'backup_service.dart';
import 'file_picking.dart';
import 'import_service.dart';

/// Was in einer von außen angetippten Datei steckt.
enum OpenedKind {
  /// Eine BeeBrain-Sicherung — gehört auf den Sicherungsbildschirm.
  backup,

  /// Eine Vorlage aus dem Rechnungsgenerator — gehört zu „Daten
  /// übernehmen".
  template,

  /// Weder noch. Dann sagt der Bildschirm, der sie bekommt, warum.
  unknown,
}

/// Eine Datei, die der Imker außerhalb von BeeBrain angetippt hat.
///
/// „Öffnen mit" in der Dateien-App, ein Anhang in der Mail: Android
/// startet BeeBrain und legt die Datei bereit; hier wird sie abgeholt.
///
/// **Angetippt heißt nicht eingespielt.** Diese Stelle liest nur und
/// sagt, was es ist. Was damit geschieht, entscheidet der Bildschirm —
/// und beim Zurücklesen einer Sicherung erst der Imker, nach der
/// Rückfrage. Eine Datei, die von selbst alles überschreibt, wäre eine
/// Falle.
class OpenedDocumentService {
  /// Offen, damit der Test den Kanal fälschen kann — wie bei
  /// [FilePicking].
  static const MethodChannel channel = MethodChannel('beebrain/opened');

  const OpenedDocumentService();

  /// Die wartende Datei — und zwar nur einmal.
  ///
  /// Null heißt: Es wartet keine. Das ist der Normalfall bei jedem
  /// gewöhnlichen Start und keine Meldung wert.
  Future<PickedFile?> take() async {
    try {
      final antwort = await channel.invokeMethod<Map<Object?, Object?>>('take');
      if (antwort == null) return null;
      return PickedFile.fromChannel(antwort);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      // Auf dem Rechner und im Test gibt es kein „Öffnen mit".
      return null;
    }
  }

  /// Den Inhalt lesen. Null heißt: Die Datei war nicht lesbar.
  Future<String?> readText(PickedFile datei) async {
    try {
      return await File(datei.path).readAsString();
    } catch (_) {
      return null;
    }
  }

  /// Was der Text ist.
  ///
  /// Die Sicherung wird am Kennzeichen erkannt, nicht am ganzen Aufbau:
  /// Eine aus einer neueren Fassung gehört trotzdem auf den
  /// Sicherungsbildschirm, damit der Imker den Satz liest, der zu ihr
  /// gehört. Erst danach wird gefragt, ob es eine Vorlage ist — und
  /// zwar mit derselben Regel, nach der „Daten übernehmen" prüft.
  static OpenedKind kindOf(String text) {
    if (BackupService.hasMarker(text)) return OpenedKind.backup;
    try {
      ImportParser.decode(text);
      return OpenedKind.template;
    } catch (_) {
      return OpenedKind.unknown;
    }
  }
}
