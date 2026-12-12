import 'year_day.dart';

/// Die Blütezeit einer Pflanze, so wie der Imker sie selbst eingetragen hat.
///
/// Das ist die **Grundlage**: Am ersten Tag weiß die App nichts über Raps,
/// und eine mitgelieferte Zahl wäre geraten — regionale Blütezeiten gehen
/// um Wochen auseinander. Also tippt er einmal „28.4. bis 20.5." ein, und
/// ab da steht etwas im Kalender.
///
/// Beobachtungen ([BloomSighting]) berichtigen diesen Zeitraum über die
/// Jahre, überschreiben ihn aber nicht: Beides bleibt sichtbar, damit
/// niemand rätselt, woher eine Zahl kommt. Was am Ende **gezeigt** wird,
/// rechnet `BloomWindow` aus und speichert es nirgends.
class BloomSpan {
  final String id;

  /// Die Pflanze — „Raps", „Linde". Ein Name aus der Auswahlliste
  /// `NameFields.plant`.
  final String plant;

  /// Der Stand, für den der Zeitraum gilt. Null heißt: überall, solange
  /// kein Eintrag für den Stand selbst dasteht. So muss er die Linde nicht
  /// für jeden Stand neu eintragen, kann es aber, wo sie früher blüht.
  final String? location;

  /// Erster Blühtag im Jahr.
  final YearDay from;

  /// Letzter Blühtag. Liegt er vor [from], läuft die Blüte über den
  /// Jahreswechsel — die Hasel von Dezember bis Februar.
  final YearDay to;

  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const BloomSpan({
    required this.id,
    required this.plant,
    this.location,
    required this.from,
    required this.to,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'plant': plant,
        'location': location,
        'from_day': from.stored,
        'to_day': to.stored,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  /// Eine Zeile ohne lesbare Tage ist kein Zeitraum — dann wird geworfen
  /// und **nicht** der 1. Januar erfunden.
  ///
  /// Geworfen und nicht null: `DatabaseService.readList` fängt es, vermerkt
  /// die Kennung der Zeile und lässt die übrigen durch. Ein stilles null
  /// wäre ein Eintrag, der im Kalender fehlt, ohne dass es jemand erfährt.
  static BloomSpan fromMap(Map<String, dynamic> m) {
    final von = YearDay.parse(m['from_day'] as String?);
    final bis = YearDay.parse(m['to_day'] as String?);
    if (von == null || bis == null) {
      throw FormatException(
          'Blütezeit ohne lesbare Tage: ${m['from_day']}–${m['to_day']}');
    }
    final name = (m['plant'] as String?)?.trim() ?? '';
    if (name.isEmpty) {
      throw const FormatException('Blütezeit ohne Pflanze');
    }
    final ort = (m['location'] as String?)?.trim();
    return BloomSpan(
      id: m['id'] as String,
      plant: name,
      location: (ort == null || ort.isEmpty) ? null : ort,
      from: von,
      to: bis,
      note: m['note'] as String?,
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: m['updated_at'] == null
          ? null
          : DateTime.parse(m['updated_at'] as String),
    );
  }
}
