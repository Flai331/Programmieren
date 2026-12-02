import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/feedback_service.dart';
import '../utils/file_storage.dart';
import 'database_service.dart';
import 'file_picking.dart';

/// Die Ablage: hinterlegte Dateien anlegen, umbenennen, umsortieren,
/// löschen.
///
/// Zwei Dinge gehören zu jeder Datei, und sie müssen zusammenbleiben: die
/// Zeile in der Datenbank und die Kopie auf der Platte. Darum geht beides
/// über diesen Dienst und nicht an zwei Stellen von Hand — eine Zeile ohne
/// Datei ist nichts, und eine Datei ohne Zeile liegt für immer unsichtbar
/// im Speicher.
class FileService {
  final DatabaseService _db;

  FileService([DatabaseService? db]) : _db = db ?? DatabaseService();

  Future<List<StoredFileModel>> loadAll() => _db.getAllStoredFiles();

  /// Die Mappen, in denen etwas liegt — ohne Doppelte, alphabetisch.
  ///
  /// Rein gerechnet und ohne Datenbank: Die Filter-Chips fragen nicht
  /// nach, sie sehen auf die Liste, die sie schon hat.
  static List<String> folders(List<StoredFileModel> dateien) {
    final gesehen = <String>{for (final d in dateien) d.folder};
    final liste = gesehen.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return liste;
  }

  /// Was beim Hinterlegen zur Auswahl steht: die Mappen, die es gibt, und
  /// dahinter die Vorschläge, die noch fehlen.
  ///
  /// Groß- und Kleinschreibung zählt beim Vergleich nicht: „druckvorlagen"
  /// und „Druckvorlagen" wären zwei Chips für dieselbe Mappe.
  static List<String> folderChoices(List<StoredFileModel> dateien) {
    final vorhanden = folders(dateien);
    final klein = {for (final m in vorhanden) m.toLowerCase()};
    return [
      ...vorhanden,
      for (final vorschlag in FileFolders.suggestions)
        if (!klein.contains(vorschlag.toLowerCase())) vorschlag,
    ];
  }

  /// Nur die Dateien einer Mappe — oder alle, wenn [mappe] `null` ist.
  static List<StoredFileModel> inFolder(
          List<StoredFileModel> dateien, String? mappe) =>
      mappe == null
          ? dateien
          : [for (final d in dateien) if (d.folder == mappe) d];

  /// Legt eine ausgesuchte Datei ab: Kopie auf die Platte, Zeile in die
  /// Datenbank.
  Future<StoredFileModel> add(
    PickedFile gewaehlt, {
    required String folder,
    String? note,
  }) async {
    final name = gewaehlt.name.trim();
    if (name.isEmpty) {
      throw const FileInputException('Diese Datei hat keinen Namen.');
    }
    final aufDerPlatte =
        await FileStorage.save(gewaehlt.path, displayName: name);
    final eintrag = StoredFileModel(
      id: const Uuid().v4(),
      name: name,
      folder: FileFolders.normalize(folder),
      fileName: aufDerPlatte,
      mime: gewaehlt.mime,
      sizeBytes: gewaehlt.sizeBytes > 0
          ? gewaehlt.sizeBytes
          : await FileStorage.size(aufDerPlatte),
      note: _leerIstNull(note),
      createdAt: DateTime.now(),
    );
    await _db.insertStoredFile(eintrag);
    FeedbackService.logUserAction('Datei hinterlegt', context: {
      'mappe': eintrag.folder,
      'name': eintrag.name,
    });
    return eintrag;
  }

  /// Benennt die Datei um — den Anzeigenamen, nicht die Datei auf der
  /// Platte.
  ///
  /// Die Endung bleibt dran, auch wenn der neue Name keine mitbringt: Nach
  /// ihr entscheidet sich, ob die Datei druckbar ist, und „Preisliste"
  /// ohne `.pdf` wäre plötzlich eine Datei, die niemand mehr drucken
  /// kann.
  Future<StoredFileModel> rename(StoredFileModel datei, String? name) async {
    final neu = (name ?? '').trim();
    if (neu.isEmpty) {
      throw const FileInputException('Wie soll die Datei heißen?');
    }
    final geaendert = datei.copyWith(name: _mitEndung(neu, datei.name));
    await _db.updateStoredFile(geaendert);
    FeedbackService.logUserAction('Datei umbenannt',
        context: {'name': geaendert.name});
    return geaendert;
  }

  /// Legt die Datei in eine andere Mappe. Die Datei selbst bleibt liegen,
  /// wo sie liegt: Die Mappe ist eine Angabe, kein Verzeichnis.
  Future<StoredFileModel> move(StoredFileModel datei, String? folder) async {
    final geaendert =
        datei.copyWith(folder: FileFolders.normalize(folder));
    await _db.updateStoredFile(geaendert);
    FeedbackService.logUserAction('Datei verschoben',
        context: {'mappe': geaendert.folder});
    return geaendert;
  }

  /// Ändert die Notiz. Leer heißt: keine.
  Future<StoredFileModel> setNote(
      StoredFileModel datei, String? note) async {
    final notiz = _leerIstNull(note);
    final geaendert = datei.copyWith(note: notiz, clearNote: notiz == null);
    await _db.updateStoredFile(geaendert);
    return geaendert;
  }

  /// Nimmt die Datei weg — Kopie **und** Zeile.
  ///
  /// Erst die Datei, dann die Zeile: Bricht etwas dazwischen ab, bleibt
  /// eine Zeile ohne Datei, und das sagt der Bildschirm. Umgekehrt bliebe
  /// eine Datei ohne Zeile liegen, die niemand mehr sieht und niemand
  /// mehr löschen kann.
  Future<void> delete(StoredFileModel datei) async {
    await FileStorage.delete(datei.fileName);
    await _db.deleteStoredFile(datei.id);
    FeedbackService.logUserAction('Datei gelöscht',
        context: {'name': datei.name});
  }

  /// Den neuen Namen mit der Endung des alten, wenn er selbst keine hat.
  static String _mitEndung(String neu, String alt) {
    if (neu.contains('.')) return neu;
    final punkt = alt.lastIndexOf('.');
    if (punkt <= 0 || punkt == alt.length - 1) return neu;
    return '$neu${alt.substring(punkt)}';
  }

  static String? _leerIstNull(String? wert) {
    final getrimmt = (wert ?? '').trim();
    return getrimmt.isEmpty ? null : getrimmt;
  }
}
