import 'year_day.dart';

/// Was der Imker draußen gesehen hat: „Raps, Hausstand, blüht an — 28.4.2026".
///
/// Mit Jahr, anders als der eingetragene Zeitraum: Eine Beobachtung ist ein
/// Ereignis und kein wiederkehrender Tag. Erst aus mehreren Jahren wird ein
/// Zeitraum, und der wird gerechnet (`BloomWindow`) und nicht gespeichert.
class BloomSighting {
  final String id;

  /// Die Pflanze — derselbe Name wie am Zeitraum.
  final String plant;

  /// Der Stand, an dem er es gesehen hat. Hier **nicht** optional: Man
  /// sieht eine Blüte immer an einem Ort, und ein Mittelwert über zwei
  /// Stände mit verschiedenen Lagen wäre falsch.
  final String location;

  /// [begins] oder [ends].
  final String kind;

  /// Nur die Blüte fängt an.
  static const String begins = 'beginn';

  /// Nur die Blüte ist vorbei.
  static const String ends = 'ende';

  static const List<String> kinds = [begins, ends];

  /// Unbekanntes gilt als Beginn — eine Zeile aus einer neueren Fassung
  /// soll den Kalender nicht umbringen, und „irgendwann blühte es" ist die
  /// harmlosere Lesart.
  static String normalizeKind(String? wert) {
    final text = (wert ?? '').trim();
    return kinds.contains(text) ? text : begins;
  }

  static String kindLabel(String kind) =>
      kind == ends ? 'verblüht' : 'blüht an';

  /// Der Tag, an dem er es gesehen hat — mit Jahr.
  final DateTime seenOn;

  final String? note;

  final DateTime createdAt;

  const BloomSighting({
    required this.id,
    required this.plant,
    required this.location,
    required this.kind,
    required this.seenOn,
    this.note,
    required this.createdAt,
  });

  /// Der Tag ohne Jahr — damit lassen sich zwei Jahre vergleichen.
  YearDay get day => YearDay.of(seenOn);

  bool get isBegin => kind == begins;

  Map<String, dynamic> toMap() => {
        'id': id,
        'plant': plant,
        'location': location,
        'kind': kind,
        'seen_on': seenOn.toIso8601String(),
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  /// Eine Zeile ohne Pflanze, Stand oder lesbares Datum ist keine
  /// Beobachtung — dann wird geworfen statt eine erfunden.
  ///
  /// Geworfen und nicht null: `DatabaseService.readList` fängt es und
  /// vermerkt die Zeile, statt sie stillschweigend zu verschlucken.
  static BloomSighting fromMap(Map<String, dynamic> m) {
    final name = (m['plant'] as String?)?.trim() ?? '';
    final ort = (m['location'] as String?)?.trim() ?? '';
    final tag = DateTime.tryParse((m['seen_on'] as String?) ?? '');
    if (name.isEmpty || ort.isEmpty || tag == null) {
      throw FormatException('Beobachtung unvollständig: '
          'Pflanze "$name", Stand "$ort", Tag ${m['seen_on']}');
    }
    return BloomSighting(
      id: m['id'] as String,
      plant: name,
      location: ort,
      kind: normalizeKind(m['kind'] as String?),
      seenOn: tag,
      note: m['note'] as String?,
      createdAt: DateTime.parse(m['created_at'] as String),
    );
  }
}
