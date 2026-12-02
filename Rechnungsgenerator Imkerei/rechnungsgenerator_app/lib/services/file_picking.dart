import 'package:flutter/services.dart';

/// Eine Datei, die der Imker gerade ausgesucht hat.
///
/// [path] zeigt in den Zwischenordner der App — eine Kopie, die Android
/// irgendwann wegräumt. Wer sie behalten will, legt sie mit
/// `FileStorage.save` ab; was dort auf der Platte landet, trägt einen
/// anderen Namen als [name].
class PickedFile {
  /// Der Pfad der Kopie im Zwischenordner.
  final String path;

  /// Der Name, den die andere App anzeigt: „Preisliste 2027.pdf".
  final String name;

  /// Was die Auswahl gemeldet hat. Oft `application/octet-stream` und
  /// darum nichts, worauf sich eine Entscheidung stützen sollte — gedruckt
  /// wird nach der Endung, siehe `PrintService.kindOf`.
  final String? mime;

  final int sizeBytes;

  const PickedFile({
    required this.path,
    required this.name,
    this.mime,
    this.sizeBytes = 0,
  });

  /// Was der Kanal liefert. Fehlt der Pfad, ist die Zeile unbrauchbar.
  static PickedFile? fromChannel(Object? eintrag) {
    if (eintrag is! Map) return null;
    final pfad = (eintrag['path'] as String?) ?? '';
    if (pfad.isEmpty) return null;
    final name = ((eintrag['name'] as String?) ?? '').trim();
    return PickedFile(
      path: pfad,
      name: name.isEmpty ? 'Datei' : name,
      mime: eintrag['mime'] as String?,
      sizeBytes: (eintrag['size'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Die Auswahl ging nicht — mit dem Satz für den Imker.
///
/// Dasselbe Muster wie `CashInputException` und `HoneyInputException`: Der
/// Bildschirm zeigt die Meldung, ohne sie sich selbst auszudenken.
class FileInputException implements Exception {
  final String message;
  const FileInputException(this.message);
  @override
  String toString() => message;
}

/// Dateien aussuchen — über eigenes Kotlin, nicht über ein Paket.
///
/// Der Grund steht in `FileChooser.kt`: `file_picker` ist in diesem
/// Projekt an AGP 9 gescheitert. Android öffnet dafür
/// `ACTION_OPEN_DOCUMENT`; eine neue Berechtigung braucht das nicht, weil
/// der Imker die Datei selbst aussucht.
///
/// **Abbrechen ist kein Fehler**, sondern eine leere Liste. Wer den Wähler
/// zumacht, hat nichts falsch gemacht.
class FilePicking {
  /// Offen, damit der Test den Kanal fälschen kann — wie bei
  /// `BucketScanService`.
  static const MethodChannel channel = MethodChannel('beebrain/files');

  const FilePicking();

  Future<List<PickedFile>> pick() async {
    try {
      final antwort = await channel.invokeMethod<List<Object?>>('pick');
      if (antwort == null) return const [];
      return [
        for (final eintrag in antwort) ?PickedFile.fromChannel(eintrag),
      ];
    } on PlatformException catch (fehler) {
      throw FileInputException(_satz(fehler));
    } on MissingPluginException {
      // Auf dem Rechner und im Test gibt es den Wähler nicht. Das ist kein
      // Fall für „unbekannter Fehler" — es ist der Hinweis, wo es geht.
      throw const FileInputException(
          'Dateien aussuchen geht nur in der App auf dem Handy.');
    }
  }

  static String _satz(PlatformException fehler) {
    switch (fehler.code) {
      case 'kein_waehler':
        return 'Auf diesem Gerät bietet keine App Dateien zum Auswählen '
            'an. Ein Dateimanager aus dem Play Store bringt den Wähler '
            'mit.';
      case 'schon_offen':
        return 'Der Dateiwähler ist schon auf.';
      default:
        final grund = (fehler.message ?? '').trim();
        return grund.isEmpty
            ? 'Die Auswahl ging nicht.'
            : 'Die Auswahl ging nicht: $grund';
    }
  }
}
