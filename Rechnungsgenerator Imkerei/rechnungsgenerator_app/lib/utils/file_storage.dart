import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Ablage für Dateien, die der Imker selbst hinterlegt — Druckvorlagen,
/// Bescheinigungen, was sonst aufbewahrt werden soll.
///
/// Zwilling von [PhotoStorage], mit einem Unterschied, der zählt: Auf der
/// Platte steht **nie** der Anzeigename. Zwei „Preisliste.pdf" würden sich
/// sonst überschreiben, und ein Name aus einer fremden App darf keinen
/// Pfadtrenner mitbringen — „../../datenbank.db" wäre ein Weg aus dem
/// Ordner heraus. Gespeichert wird eine UUID mit der Endung des
/// Anzeigenamens; der Name selbst steht in der Datenbank.
///
/// Gemerkt wird auch hier nur der Dateiname, nicht der ganze Pfad: Das
/// App-Verzeichnis bekommt bei iOS-Updates eine neue UUID, und
/// gespeicherte absolute Pfade zeigen danach ins Leere.
///
/// Die Kopie liegt in der App. Kein anderes Programm kommt an sie, und bei
/// einer Deinstallation ist sie weg — das Original bleibt dort liegen, wo
/// es hergeholt wurde.
class FileStorage {
  FileStorage._();

  static const String folder = 'app_files';

  /// Der Nachsatz, der überall dabeistehen muss, wo von hinterlegten
  /// Dateien die Rede ist.
  ///
  /// Er steht hier und nicht in den Bildschirmen, weil er dort dreimal
  /// hingeschrieben war und darum dreimal dasselbe Falsche sagte: „eine
  /// Neuinstallation nimmt sie mit" — was sich wie „behält sie" liest,
  /// während das Gegenteil gemeint war. Ein Satz an einer Stelle kann nur
  /// einmal falsch werden, und ein Test, der ihn sieht, sieht ihn überall.
  static const String lossNote =
      'wird die App gelöscht und neu installiert, sind die Kopien weg';

  /// Nur für Tests: der Ordner, in dem die Ablage liegt.
  ///
  /// Ohne diesen Sitz wäre die Ablage ungeprüft — `path_provider` hat im
  /// Test kein Verzeichnis. [PhotoStorage] hat denselben Sitz, aus
  /// demselben Grund.
  @visibleForTesting
  static Directory? baseForTests;

  static Future<Directory> _dir() async {
    final base = baseForTests ?? await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, folder));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Kopiert [sourcePath] in die Ablage und liefert den Dateinamen auf der
  /// Platte — eine UUID mit der Endung von [displayName].
  static Future<String> save(String sourcePath,
      {required String displayName}) async {
    final dir = await _dir();
    final name = '${const Uuid().v4()}${_extension(displayName, sourcePath)}';
    await File(sourcePath).copy(p.join(dir.path, name));
    return name;
  }

  /// Die Endung, die der Anzeigename trägt — und wenn er keine hat, die des
  /// Quellpfads. Hat keiner von beiden eine, bleibt es ohne: Eine erfundene
  /// Endung wäre eine Behauptung über den Inhalt.
  ///
  /// [p.extension] gibt „" statt des ganzen Namens zurück, wenn kein Punkt
  /// darin steht — anders als `AppUtils.getFileExtension`.
  static String _extension(String displayName, String sourcePath) {
    final vomNamen = p.extension(displayName);
    if (vomNamen.isNotEmpty) return vomNamen;
    return p.extension(sourcePath);
  }

  /// Vollständiger Pfad zu einem gespeicherten Dateinamen.
  static Future<String> resolve(String fileName) async {
    final dir = await _dir();
    return p.join(dir.path, p.basename(fileName));
  }

  /// Der Inhalt — oder `null`, wenn die Datei nicht mehr da ist.
  ///
  /// Weg sein kann sie: Eine Deinstallation nimmt sie mit, eine Sicherung
  /// bringt sie nicht zurück. Die Zeile in der Datenbank bleibt stehen,
  /// und der Bildschirm sagt es, statt beim Antippen umzufallen.
  static Future<Uint8List?> read(String fileName) async {
    final datei = File(await resolve(fileName));
    if (!await datei.exists()) return null;
    return datei.readAsBytes();
  }

  /// Wie groß die Kopie ist — 0, wenn sie nicht mehr da ist.
  static Future<int> size(String fileName) async {
    try {
      final datei = File(await resolve(fileName));
      return await datei.exists() ? await datei.length() : 0;
    } catch (_) {
      return 0;
    }
  }

  /// Ist die Datei noch da?
  static Future<bool> exists(String fileName) async =>
      File(await resolve(fileName)).exists();

  /// Löscht eine Datei. Fehlt sie, passiert nichts.
  static Future<void> delete(String fileName) async {
    try {
      final datei = File(await resolve(fileName));
      if (await datei.exists()) await datei.delete();
    } catch (_) {
      // Eine Datei, die nicht weggeht, darf das Löschen der Zeile nicht
      // verhindern: Sonst bleibt beides stehen.
    }
  }

  /// Räumt die ganze Ablage. Für „alle Daten löschen".
  ///
  /// Wirft nie: Auf dem Rechner und im Test gibt es kein
  /// App-Verzeichnis, und „alle Daten löschen" soll daran nicht
  /// scheitern. Der Test setzt [baseForTests] und prüft darum wirklich,
  /// dass hinterher nichts mehr liegt.
  static Future<void> deleteAll() async {
    try {
      final dir = await _dir();
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {
      // Siehe oben.
    }
  }
}
