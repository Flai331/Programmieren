/// Imkerei: eine Datei, die in der App liegt.
///
/// Seine Worte: „Ich will Dateien wie Druckvorlagen und sonstiges in der
/// App hinterlegen können." Hinterlegt wird eine **Kopie**: Das Original
/// bleibt dort liegen, wo es hergeholt wurde, und die Kopie liegt im
/// App-Verzeichnis, wo kein anderes Programm an sie kommt — und wo eine
/// Deinstallation sie mitnimmt.
///
/// Zwei Namen stehen hier, und sie sind mit Absicht nicht derselbe:
/// [name] ist der Anzeigename und umbenennbar, [fileName] die UUID auf der
/// Platte. Der Anzeigename darf doppelt vorkommen, Sonderzeichen tragen
/// und sich ändern; der Dateiname darf das nicht.
class StoredFileModel {
  final String id;

  /// Wie die Datei in der App heißt — mit Endung, denn nach ihr
  /// entscheidet sich, ob sie druckbar ist (`PrintService.kindOf`).
  final String name;

  /// Die Mappe. Freier Text: Was es gibt, steht in den Dateien selbst,
  /// nicht in einer Liste im Code. Siehe [FileFolders].
  final String folder;

  /// Der Name auf der Platte, aus `FileStorage.save`.
  final String fileName;

  /// Was die Auswahl gemeldet hat — für den Teilen-Dialog. Oft
  /// `application/octet-stream`, und darum keine Grundlage für eine
  /// Entscheidung.
  final String? mime;

  final int sizeBytes;

  /// „von Etikettendruck Müller", „gilt bis 2027" — das, was in einem Jahr
  /// die Frage beantwortet, warum diese Datei hier liegt.
  final String? note;

  final DateTime createdAt;

  const StoredFileModel({
    required this.id,
    required this.name,
    required this.folder,
    required this.fileName,
    this.mime,
    this.sizeBytes = 0,
    this.note,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'folder': folder,
        'file_name': fileName,
        'mime': mime,
        'size_bytes': sizeBytes,
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory StoredFileModel.fromMap(Map<String, dynamic> m) => StoredFileModel(
        id: m['id'] as String,
        name: ((m['name'] as String?) ?? '').trim().isEmpty
            ? 'Datei'
            : (m['name'] as String).trim(),
        folder: FileFolders.normalize(m['folder'] as String?),
        fileName: (m['file_name'] as String?) ?? '',
        mime: m['mime'] as String?,
        sizeBytes: (m['size_bytes'] as num?)?.toInt() ?? 0,
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  StoredFileModel copyWith({
    String? id,
    String? name,
    String? folder,
    String? fileName,
    String? mime,
    int? sizeBytes,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
  }) =>
      StoredFileModel(
        id: id ?? this.id,
        name: name ?? this.name,
        folder: folder ?? this.folder,
        fileName: fileName ?? this.fileName,
        mime: mime ?? this.mime,
        sizeBytes: sizeBytes ?? this.sizeBytes,
        note: clearNote ? null : (note ?? this.note),
        createdAt: createdAt ?? this.createdAt,
      );
}

/// Die Mappen der Ablage.
///
/// **Freier Text, kein festes Verzeichnis.** Beim Hinterlegen stehen die
/// Mappen zur Auswahl, die es schon gibt, dazu die drei Vorschläge hier
/// und ein Feld für eine neue. So kostet „Preislisten" keine neue Fassung
/// der App. Anders als bei [CashSources] steht in der Datenbank darum auch
/// kein Schlüssel, sondern der Text selbst — eine Mappe lässt sich
/// umbenennen, und dann heißen die Dateien darin eben anders.
class FileFolders {
  FileFolders._();

  static const String printTemplates = 'Druckvorlagen';
  static const String certificates = 'Bescheinigungen';
  static const String other = 'Sonstiges';

  /// Was ohne eigenes Zutun angeboten wird.
  static const List<String> suggestions = [
    printTemplates,
    certificates,
    other,
  ];

  /// Ohne Mappe liegt eine Datei in „Sonstiges" — nicht in keiner. Eine
  /// Datei ohne Mappe wäre in der Liste nirgends zu finden.
  static String normalize(String? folder) {
    final text = (folder ?? '').trim();
    return text.isEmpty ? other : text;
  }
}
