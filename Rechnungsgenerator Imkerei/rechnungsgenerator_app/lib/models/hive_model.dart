import 'place_short.dart';

/// Imkerei: Volk (Hive) – ersetzt Papier-Stockkarten.
class HiveModel {
  final String id;
  final int? number;
  final String? name;

  /// Die Art: Wirtschaftsvolk, Ableger, MiniPlus – oder was der Imker
  /// selbst einträgt. `null`, solange nichts gesagt ist; siehe [HiveKinds].
  final String? kind;

  final String qrId;
  final int? queenYear;
  final String? queenOrigin;

  /// Standort – der Stand, an dem das Volk steht (z.B. „Hausstand").
  final String? location;

  /// Aufstellungsort – der Platz am Stand (z.B. „Reihe 2" oder „Platz 3").
  final String? position;

  final String status; // 'aktiv' | 'abgegeben' | 'eingegangen'
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const HiveModel({
    required this.id,
    this.number,
    this.name,
    this.kind,
    required this.qrId,
    this.queenYear,
    this.queenOrigin,
    this.location,
    this.position,
    this.status = 'aktiv',
    this.notes,
    required this.createdAt,
    this.updatedAt,
  });

  /// Name aus Nummer, Aufstellungsort und Standort, z.B. „1 WS Zuhause".
  ///
  /// Wird nicht gespeichert, sondern bei jedem Zugriff gebildet – ändert
  /// sich der Ort oder das Kürzel, ändert sich der Name automatisch mit.
  /// Das Kürzel steht am Aufstellungsort, nicht am Volk: siehe
  /// [PlaceShorts].
  String get derivedName => PlaceShorts.hiveName(number, position, location);

  /// Der anzuzeigende Name.
  ///
  /// Ein von Hand vergebener Name hat Vorrang; sonst der aus Standort und
  /// Aufstellungsort gebildete. So geht ein eigener Name nie verloren, nur
  /// weil der Standort wechselt.
  String get effectiveName {
    if ((name ?? '').trim().isNotEmpty) return name!.trim();
    if (derivedName.isNotEmpty) return derivedName;
    return number != null ? 'Volk #$number' : 'Volk';
  }

  /// Wird der Name aus Standort und Aufstellungsort gebildet?
  bool get usesDerivedName =>
      (name ?? '').trim().isEmpty && derivedName.isNotEmpty;

  /// Anzeige-Bezeichnung: „1 WS Zuhause", bei eigenem Namen „#5 · Lotte".
  ///
  /// Der gebildete Name trägt die Nummer schon – ein „#5" davor wäre sie
  /// ein zweites Mal, und an einem Stand mit eigener Zählung auch noch
  /// eine andere.
  String get displayLabel {
    final n = effectiveName;
    if (usesDerivedName) return n;
    final parts = <String>[];
    if (number != null) parts.add('#$number');
    if (n.isNotEmpty && n != 'Volk #$number' && n != 'Volk') parts.add(n);
    if (parts.isEmpty) parts.add('Volk');
    return parts.join(' · ');
  }

  bool get isActive => status == 'aktiv';

  Map<String, dynamic> toMap() => {
        'id': id,
        'number': number,
        'name': name,
        'kind': kind,
        'qr_id': qrId,
        'queen_year': queenYear,
        'queen_origin': queenOrigin,
        'location': location,
        'position': position,
        'status': status,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory HiveModel.fromMap(Map<String, dynamic> m) => HiveModel(
        id: m['id'] as String,
        number: m['number'] as int?,
        name: m['name'] as String?,
        kind: HiveKinds.normalize(m['kind'] as String?),
        qrId: m['qr_id'] as String,
        queenYear: m['queen_year'] as int?,
        queenOrigin: m['queen_origin'] as String?,
        location: m['location'] as String?,
        position: m['position'] as String?,
        status: (m['status'] as String?) ?? 'aktiv',
        notes: m['notes'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] != null
            ? DateTime.parse(m['updated_at'] as String)
            : null,
      );

  HiveModel copyWith({
    String? id,
    int? number,
    String? name,
    String? kind,
    String? qrId,
    int? queenYear,
    String? queenOrigin,
    String? location,
    String? position,
    String? status,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      HiveModel(
        id: id ?? this.id,
        number: number ?? this.number,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        qrId: qrId ?? this.qrId,
        queenYear: queenYear ?? this.queenYear,
        queenOrigin: queenOrigin ?? this.queenOrigin,
        location: location ?? this.location,
        position: position ?? this.position,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Die Art eines Volkes – Wirtschaftsvolk, Ableger, MiniPlus.
///
/// **Freier Text mit drei Vorschlägen**, wie die Mappen in der Ablage: Eine
/// vierte Art (Begattungskästchen, Kunstschwarm) kostet so keine neue
/// Fassung der App. Abgekürzt wird nur, was die App kennt – ein selbst
/// eingetragener Name steht so da, wie er getippt wurde. Geraten wird
/// nicht.
class HiveKinds {
  HiveKinds._();

  static const String production = 'Wirtschaftsvolk';
  static const String nucleus = 'Ableger';
  static const String miniplus = 'MiniPlus';

  /// Was zur Auswahl steht, bevor jemand etwas Eigenes einträgt.
  static const List<String> suggestions = [production, nucleus, miniplus];

  /// Wie die Völker heißen, an denen nichts eingetragen ist. Sie fallen
  /// nicht unter den Tisch: Sonst stimmte die Summe über der Spalte nicht,
  /// und man sähe nicht, dass noch etwas einzutragen ist.
  static const String unset = 'ohne Art';

  /// Leer heißt „nichts gesagt" und nicht „leerer Text".
  static String? normalize(String? wert) {
    final text = (wert ?? '').trim();
    return text.isEmpty ? null : text;
  }

  /// „WV", „Ableger", „MP" – die Kurzform für die schmale Spalte auf dem
  /// Start-Bildschirm.
  static String shortOf(String art) => switch (art) {
        production => 'WV',
        miniplus => 'MP',
        _ => art,
      };
}
