import 'catalog_entry_model.dart';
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

  /// Die `id` des Volkes, aus dem dieses hier gebildet wurde – das
  /// Muttervolk eines Ablegers oder der Schwarmvater.
  ///
  /// `null` heißt „nicht von hier": ein zugekauftes Volk, ein fremder
  /// Schwarm, oder eines, das es schon gab, als die App dazukam. Eine
  /// Abstammung lässt sich nicht erraten, und ein falsches Muttervolk wäre
  /// schlimmer als keines.
  ///
  /// Kein Fremdschlüssel: `PRAGMA foreign_keys` ist in diesem Projekt aus.
  /// Wird das Muttervolk gelöscht, leert `DatabaseService.deleteHive` diese
  /// Spalte bei den Ablegern – sonst zeigte sie ins Leere.
  final String? motherId;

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
    this.motherId,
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
        'mother_id': motherId,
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
        motherId: m['mother_id'] as String?,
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
    String? motherId,

    /// Die Abstammung wieder wegnehmen. Ohne das ginge ein versehentlich
    /// gesetztes Muttervolk nur noch auf ein anderes zu ändern, nie zurück
    /// auf „nicht von hier" – und `null` heißt hier „unverändert".
    bool clearMotherId = false,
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
        motherId: clearMotherId ? null : (motherId ?? this.motherId),
        location: location ?? this.location,
        position: position ?? this.position,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Die Art eines Volkes – Wirtschaftsvolk, Ableger, Schwarm, MiniPlus.
///
/// **Ein Verzeichnis**, seit Build 95: umbenennen, umsortieren, ausblenden,
/// eigene dazunehmen. Die Reihenfolge ist die, in der die Arten unter einem
/// Stand in der Völkerliste stehen – wer MiniPlus zuerst sehen will, zieht
/// sie nach oben.
///
/// In `hives.kind` steht der **Schlüssel**, und der ist bei den vier ab
/// Werk ihr eigener Name („Wirtschaftsvolk"). Umbenennen ändert nur, was
/// dasteht; die Spalte bleibt, wie sie ist. Bei einer neu angelegten Art
/// vergibt das Verzeichnis den Schlüssel, und am Volk steht er — angezeigt
/// wird immer [labelOf]. Nur die Arten, die vor Build 95 frei eingetippt
/// wurden, sind ihr eigener Schlüssel; die Aussaat auf Datenbankversion 43
/// holt sie ins Verzeichnis.
class HiveKinds {
  HiveKinds._();

  static const String production = 'Wirtschaftsvolk';
  static const String nucleus = 'Ableger';

  /// Ein eingelogierter Schwarm – eigener oder fremder.
  ///
  /// Eine eigene Art und nicht „Ableger": Ein Ableger ist gemacht, ein
  /// Schwarm ist gekommen. Beim eigenen Schwarm steht das Muttervolk dabei,
  /// beim fremden nicht, und das ist der ganze Unterschied in den Daten.
  static const String swarm = 'Schwarm';

  static const String miniplus = 'MiniPlus';

  /// Die Werkseinstellung, in dieser Reihenfolge: das, womit man zu tun
  /// hat, zuerst.
  static const List<String> defaultAll = [
    production,
    nucleus,
    swarm,
    miniplus,
  ];

  /// Beschriftung wie Schlüssel: Der Schlüssel **ist** der Name der
  /// Werkseinstellung. Was der Imker daraus macht, steht im Verzeichnis.
  static const Map<String, String> defaultLabels = {
    production: production,
    nucleus: nucleus,
    swarm: swarm,
    miniplus: miniplus,
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.hiveKind,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  /// Die Arten in der Reihenfolge des Verzeichnisses.
  static List<String> get all => catalog.keys;

  /// Wie eine Art heißt. Eine, die nicht im Verzeichnis steht, heißt wie
  /// ihr Schlüssel – getippt ist getippt.
  static String labelOf(String kind) => catalog.labelOf(kind);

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
  ///
  /// Der eigene Name geht vor: Wer „MiniPlus" in „Kästchen" umbenannt hat,
  /// will nicht „MP" lesen. Gekürzt wird nur, was noch so heißt wie ab
  /// Werk.
  static String shortOf(String art) {
    final name = labelOf(art);
    if (name != defaultLabels[art]) return name;
    return switch (art) {
      production => 'WV',
      miniplus => 'MP',
      _ => name,
    };
  }
}

/// Wer von wem abstammt – gerechnet aus `motherId`, nicht gespeichert.
///
/// Die Spalte sagt nur, wo ein Volk herkommt. Wohin ein Volk Ableger
/// abgegeben hat, ist die andere Richtung derselben Angabe: Jede Liste
/// davon wäre eine zweite Wahrheit, die beim nächsten Löschen auseinander
/// läuft.
///
/// Gerechnet wird über die Liste, die der Bildschirm sowieso geladen hat –
/// kein eigener Griff in die Datenbank für etwas, das schon dasteht.
class HiveLineage {
  HiveLineage._();

  /// Das Volk, aus dem [hive] gebildet wurde, oder `null`.
  ///
  /// `null` auch dann, wenn die Spur auf ein Volk zeigt, das nicht in
  /// [alle] steht: Dann ist das Muttervolk gelöscht, und ein Name, der
  /// nirgends hinführt, wäre schlimmer als keiner.
  static HiveModel? motherOf(HiveModel hive, List<HiveModel> alle) {
    final id = hive.motherId;
    if (id == null) return null;
    for (final kandidat in alle) {
      if (kandidat.id == id) return kandidat;
    }
    return null;
  }

  /// Die Völker, die aus [hive] gebildet wurden – in der Reihenfolge der
  /// Nummern, wie die Völkerliste selbst.
  ///
  /// Kein `firstOrNull` und kein `where().toList()` mit Sortierung: `alle`
  /// kommt aus `getAllHives()` und ist schon nach Nummer sortiert.
  static List<HiveModel> childrenOf(HiveModel hive, List<HiveModel> alle) =>
      alle.where((k) => k.motherId == hive.id).toList(growable: false);

  /// Völker, die als Muttervolk in Frage kommen: alles außer dem Volk
  /// selbst und seinen eigenen Ablegern.
  ///
  /// Sonst könnte ein Volk sein eigener Ableger werden, oder zwei Völker
  /// einander – und die Abstammung liefe im Kreis.
  static List<HiveModel> possibleMothers(
    HiveModel? hive,
    List<HiveModel> alle,
  ) {
    if (hive == null) return alle;
    final verboten = <String>{hive.id};
    // Auch Enkel: ein Ableger des Ablegers darf nicht Mutter werden.
    var gewachsen = true;
    while (gewachsen) {
      gewachsen = false;
      for (final kandidat in alle) {
        final mutter = kandidat.motherId;
        if (mutter != null &&
            verboten.contains(mutter) &&
            verboten.add(kandidat.id)) {
          gewachsen = true;
        }
      }
    }
    return alle.where((k) => !verboten.contains(k.id)).toList(growable: false);
  }
}
