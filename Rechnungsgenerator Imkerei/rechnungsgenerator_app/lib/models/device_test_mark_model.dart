import 'dart:convert';

/// Was der Imker an einer Prüfzeile des Gerätetests vermerkt hat.
class DeviceTestMarkModel {
  /// Die Prüfnummer – dieselbe wie im Ausdruck.
  final String line;
  final bool checked;
  final String note;

  /// Dateinamen aus `PhotoStorage`.
  final List<String> photos;
  final DateTime? changedAt;

  /// Wohin diese Zeile gehört — selbst gesetzt, am Gerät.
  ///
  /// Leer heißt: nichts gesetzt, dann gilt, was in der Prüfliste steht.
  /// Was hier steht, schlägt beides: Wer am Gerät merkt, dass eine Zeile
  /// woanders geprüft wird, hat recht — er steht davor.
  final String screen;

  const DeviceTestMarkModel({
    required this.line,
    this.checked = false,
    this.note = '',
    this.photos = const [],
    this.changedAt,
    this.screen = '',
  });

  /// Steht an der Zeile gar nichts?
  ///
  /// Eine selbst gesetzte Zuordnung zählt mit: Sie ist eine Antwort auf
  /// die Liste und gehört ins Ergebnis, auch ohne Haken und Notiz.
  bool get isEmpty =>
      !checked && note.trim().isEmpty && photos.isEmpty && screen.isEmpty;

  Map<String, dynamic> toMap() => {
        'line': line,
        'checked': checked ? 1 : 0,
        'note': note.isEmpty ? null : note,
        'photos': photos.isEmpty ? null : jsonEncode(photos),
        'changed_at': changedAt?.toIso8601String(),
        'screen': screen.isEmpty ? null : screen,
      };

  factory DeviceTestMarkModel.fromMap(Map<String, dynamic> m) =>
      DeviceTestMarkModel(
        line: m['line'] as String,
        checked: (m['checked'] as int?) == 1,
        note: (m['note'] as String?) ?? '',
        photos: _photosFromDb(m['photos']),
        changedAt: DateTime.tryParse((m['changed_at'] as String?) ?? ''),
        screen: (m['screen'] as String?) ?? '',
      );

  static List<String> _photosFromDb(Object? raw) {
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw as String);
      if (decoded is List) {
        return decoded.whereType<String>().toList(growable: false);
      }
    } catch (_) {
      // Ein beschädigter Eintrag darf den Haken nicht unlesbar machen.
    }
    return const [];
  }

  DeviceTestMarkModel copyWith({
    bool? checked,
    String? note,
    List<String>? photos,
    DateTime? changedAt,
    String? screen,
  }) =>
      DeviceTestMarkModel(
        line: line,
        checked: checked ?? this.checked,
        note: note ?? this.note,
        photos: photos ?? this.photos,
        changedAt: changedAt ?? this.changedAt,
        screen: screen ?? this.screen,
      );
}
