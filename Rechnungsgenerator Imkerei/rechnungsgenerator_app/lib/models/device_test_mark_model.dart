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

  const DeviceTestMarkModel({
    required this.line,
    this.checked = false,
    this.note = '',
    this.photos = const [],
    this.changedAt,
  });

  /// Steht an der Zeile gar nichts?
  bool get isEmpty => !checked && note.trim().isEmpty && photos.isEmpty;

  Map<String, dynamic> toMap() => {
        'line': line,
        'checked': checked ? 1 : 0,
        'note': note.isEmpty ? null : note,
        'photos': photos.isEmpty ? null : jsonEncode(photos),
        'changed_at': changedAt?.toIso8601String(),
      };

  factory DeviceTestMarkModel.fromMap(Map<String, dynamic> m) =>
      DeviceTestMarkModel(
        line: m['line'] as String,
        checked: (m['checked'] as int?) == 1,
        note: (m['note'] as String?) ?? '',
        photos: _photosFromDb(m['photos']),
        changedAt: DateTime.tryParse((m['changed_at'] as String?) ?? ''),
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
  }) =>
      DeviceTestMarkModel(
        line: line,
        checked: checked ?? this.checked,
        note: note ?? this.note,
        photos: photos ?? this.photos,
        changedAt: changedAt ?? this.changedAt,
      );
}
