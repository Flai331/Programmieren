import 'dart:convert';

import 'catalog_entry_model.dart';
import 'move_place.dart';

/// Imkerei: Maßnahme an einem Volk – der Verlauf einer Stockkarte.
///
/// Deckt die in der Projektplanung genannten Arbeiten ab: Durchsicht,
/// Fütterung, Varroabehandlung, Honigernte, Schwarmkontrolle,
/// Königinnenzucht und Wabenerneuerung.
class HiveActionModel {
  final String id;
  final String hiveId;
  final DateTime date;

  /// Siehe [HiveActionTypes].
  final String type;

  final String? note;

  // ── Durchsicht / Schwarmkontrolle ───────────────────────────
  /// Anzahl Brutwaben
  final int? broodFrames;

  /// Anzahl besetzter Waben
  final int? beeFrames;

  /// Sanftmut 1 (stechlustig) – 5 (sehr sanft)
  final int? temper;

  final bool? queenSeen;
  final bool? swarmCells;

  // ── Fütterung / Ernte / Behandlung ──────────────────────────
  /// Menge, z.B. 5 (kg Futter) oder 12.5 (kg Honig)
  final double? amount;

  /// Einheit zur [amount], z.B. 'kg', 'l', 'ml'
  final String? unit;

  /// Eingesetztes Mittel, z.B. 'Ameisensäure 60%'
  final String? treatment;

  // ── Königin ─────────────────────────────────────────────────
  /// Was an der Königin geschehen ist – siehe [QueenSteps].
  ///
  /// Eine eigene Spalte und keine Notiz: Aus einer Notiz lässt sich nicht
  /// ablesen, ob eine Königin schon begattet ist, und genau danach fragt man
  /// am Stand.
  final String? queenStep;

  // ── Ableger / Schwarm ───────────────────────────────────────
  /// Waben, die bei der Ablegerbildung aus diesem Volk gegangen sind.
  ///
  /// Steht am **Muttervolk**, nicht am Ableger: Dort ist es die Schwächung,
  /// und die will man beim nächsten Griff ins Volk wissen.
  final int? framesTaken;

  /// Die Art des Ablegers, der bei dieser Maßnahme entstand – siehe
  /// [NucleusKinds]. Null bei allem, was kein Ableger ist.
  ///
  /// Steht an der **Maßnahme** und nicht am Ableger: Wie ein Volk entstanden
  /// ist, gehört zu dem Tag, an dem es entstand. Ein Flugling ist vier Wochen
  /// später ein Wirtschaftsvolk – die Art ist Geschichte, kein Zustand.
  final String? nucleusKind;

  /// Das Volk, das bei dieser Maßnahme entstand.
  ///
  /// Dadurch kommen die **Spendervölker** eines Ablegers zusammen: Werden
  /// aus drei Völkern Waben genommen, steht an jedem der drei eine Maßnahme,
  /// und alle drei zeigen hierher. Die Wabenzahl steht je Spender in
  /// [framesTaken] – eine zweite Liste am Ableger wäre dieselbe Zahl
  /// zweimal.
  final String? targetHiveId;

  // ── Umzug ───────────────────────────────────────────────────
  /// Der Stand, an dem das Volk vor diesem Umzug stand.
  ///
  /// Leer heißt „stand ohne Stand", `null` heißt „diese Maßnahme ist kein
  /// Umzug" — oder sie stammt aus Build 84, wo die Herkunft noch im
  /// Notiztext stand.
  final String? fromLocation;

  /// Der Aufstellungsort vor dem Umzug.
  final String? fromPosition;

  /// Die Nummer vor dem Umzug.
  final int? fromNumber;

  /// Lokale Dateipfade der angehängten Fotos
  final List<String> photoPaths;

  /// Id der Saison-Aufgabe, die mit dieser Maßnahme erledigt wurde
  /// (siehe SeasonCatalog). Null bei frei erfassten Maßnahmen.
  ///
  /// Nötig, weil mehrere Saison-Aufgaben dieselbe Maßnahmenart nutzen –
  /// „Drohnenrahmen einsetzen" und „Alte Waben austauschen" sind beide
  /// eine Wabenerneuerung im Frühjahr.
  final String? seasonTask;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const HiveActionModel({
    required this.id,
    required this.hiveId,
    required this.date,
    required this.type,
    this.note,
    this.broodFrames,
    this.beeFrames,
    this.temper,
    this.queenSeen,
    this.swarmCells,
    this.amount,
    this.unit,
    this.treatment,
    this.queenStep,
    this.framesTaken,
    this.nucleusKind,
    this.targetHiveId,
    this.fromLocation,
    this.fromPosition,
    this.fromNumber,
    this.photoPaths = const [],
    this.seasonTask,
    required this.createdAt,
    this.updatedAt,
  });

  String get typeLabel => HiveActionTypes.labelOf(type);

  bool get hasPhotos => photoPaths.isNotEmpty;

  /// Der Platz, von dem ein Umzug weggeführt hat.
  ///
  /// `null`, wenn keine der drei Herkunftsspalten gefüllt ist — bei jeder
  /// Maßnahme, die kein Umzug ist, und bei Umzügen aus Build 84: Dort stand
  /// die Herkunft nur im Notiztext, und ein für Menschen geschriebener Satz
  /// wird hier nicht zerlegt.
  MovePlace? get origin {
    if (fromLocation == null && fromPosition == null && fromNumber == null) {
      return null;
    }
    return MovePlace(
      location: (fromLocation ?? '').trim(),
      position: (fromPosition ?? '').trim(),
      number: fromNumber,
    );
  }

  /// Einzeilige Zusammenfassung für Timeline und Stockkarte.
  ///
  /// Beispiele: „12,5 kg", „Ameisensäure 60% · 200 ml",
  /// „6 Brutwaben · 10 Waben besetzt · Königin gesehen".
  String get summary {
    final parts = <String>[];

    // Beim Umzug ist die Herkunft das Einzige, was die Zeile erzählt: Wo das
    // Volk jetzt steht, steht am Volk; woher es kam, nur hier.
    final her = origin;
    if (her != null) parts.add('Von ${her.label}');

    if ((treatment ?? '').isNotEmpty) parts.add(treatment!);
    // Die Ablegerart zuerst: Sie sagt, was da überhaupt gemacht wurde, und
    // die Wabenzahl dahinter sagt, wie viel.
    if ((nucleusKind ?? '').isNotEmpty) {
      parts.add(NucleusKinds.labelOf(nucleusKind!));
    }
    if ((queenStep ?? '').isNotEmpty) parts.add(QueenSteps.labelOf(queenStep!));
    if (amount != null) parts.add(_formatAmount(amount!, unit));
    // „3 Waben abgegeben" und nicht „3 Waben": die Zahl steht am
    // Muttervolk, und dort sind Waben sonst das, was drin ist.
    if (framesTaken != null) parts.add('$framesTaken Waben abgegeben');
    if (broodFrames != null) parts.add('$broodFrames Brutwaben');
    if (beeFrames != null) parts.add('$beeFrames Waben besetzt');
    if (queenSeen == true) parts.add('Königin gesehen');
    if (swarmCells == true) parts.add('Schwarmzellen');
    if (temper != null) parts.add('Sanftmut $temper/5');

    if (parts.isEmpty) return (note ?? '').trim();
    return parts.join(' · ');
  }

  static String _formatAmount(double value, String? unit) {
    final rounded = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1).replaceAll('.', ',');
    return unit == null || unit.isEmpty ? rounded : '$rounded $unit';
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'hive_id': hiveId,
        'date': date.toIso8601String(),
        'type': type,
        'note': note,
        'brood_frames': broodFrames,
        'bee_frames': beeFrames,
        'temper': temper,
        'queen_seen': _boolToDb(queenSeen),
        'swarm_cells': _boolToDb(swarmCells),
        'amount': amount,
        'unit': unit,
        'treatment': treatment,
        'queen_step': queenStep,
        'frames_taken': framesTaken,
        'nucleus_kind': nucleusKind,
        'target_hive_id': targetHiveId,
        'from_location': fromLocation,
        'from_position': fromPosition,
        'from_number': fromNumber,
        'photo_paths': photoPaths.isEmpty ? null : jsonEncode(photoPaths),
        'season_task': seasonTask,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory HiveActionModel.fromMap(Map<String, dynamic> m) => HiveActionModel(
        id: m['id'] as String,
        hiveId: m['hive_id'] as String,
        date: DateTime.parse(m['date'] as String),
        type: (m['type'] as String?) ?? HiveActionTypes.other,
        note: m['note'] as String?,
        broodFrames: m['brood_frames'] as int?,
        beeFrames: m['bee_frames'] as int?,
        temper: m['temper'] as int?,
        queenSeen: _boolFromDb(m['queen_seen']),
        swarmCells: _boolFromDb(m['swarm_cells']),
        amount: (m['amount'] as num?)?.toDouble(),
        unit: m['unit'] as String?,
        treatment: m['treatment'] as String?,
        queenStep: m['queen_step'] as String?,
        framesTaken: m['frames_taken'] as int?,
        nucleusKind: m['nucleus_kind'] as String?,
        targetHiveId: m['target_hive_id'] as String?,
        fromLocation: m['from_location'] as String?,
        fromPosition: m['from_position'] as String?,
        fromNumber: m['from_number'] as int?,
        photoPaths: _photosFromDb(m['photo_paths']),
        seasonTask: m['season_task'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] != null
            ? DateTime.parse(m['updated_at'] as String)
            : null,
      );

  static int? _boolToDb(bool? v) => v == null ? null : (v ? 1 : 0);

  static bool? _boolFromDb(Object? v) => v == null ? null : (v as int) == 1;

  static List<String> _photosFromDb(Object? raw) {
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw as String);
      if (decoded is List) {
        return decoded.whereType<String>().toList(growable: false);
      }
    } catch (_) {
      // Beschädigter Eintrag darf die Maßnahme nicht unlesbar machen.
    }
    return const [];
  }

  HiveActionModel copyWith({
    String? id,
    String? hiveId,
    DateTime? date,
    String? type,
    String? note,
    int? broodFrames,
    int? beeFrames,
    int? temper,
    bool? queenSeen,
    bool? swarmCells,
    double? amount,
    String? unit,
    String? treatment,
    String? queenStep,
    int? framesTaken,
    String? nucleusKind,
    String? targetHiveId,
    String? fromLocation,
    String? fromPosition,
    int? fromNumber,
    List<String>? photoPaths,
    String? seasonTask,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      HiveActionModel(
        id: id ?? this.id,
        hiveId: hiveId ?? this.hiveId,
        date: date ?? this.date,
        type: type ?? this.type,
        note: note ?? this.note,
        broodFrames: broodFrames ?? this.broodFrames,
        beeFrames: beeFrames ?? this.beeFrames,
        temper: temper ?? this.temper,
        queenSeen: queenSeen ?? this.queenSeen,
        swarmCells: swarmCells ?? this.swarmCells,
        amount: amount ?? this.amount,
        unit: unit ?? this.unit,
        treatment: treatment ?? this.treatment,
        queenStep: queenStep ?? this.queenStep,
        framesTaken: framesTaken ?? this.framesTaken,
        nucleusKind: nucleusKind ?? this.nucleusKind,
        targetHiveId: targetHiveId ?? this.targetHiveId,
        fromLocation: fromLocation ?? this.fromLocation,
        fromPosition: fromPosition ?? this.fromPosition,
        fromNumber: fromNumber ?? this.fromNumber,
        photoPaths: photoPaths ?? this.photoPaths,
        seasonTask: seasonTask ?? this.seasonTask,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Maßnahmen-Typen samt Beschriftung und passenden Eingabefeldern.
class HiveActionTypes {
  static const String inspection = 'durchsicht';
  static const String feeding = 'fuetterung';
  static const String varroa = 'varroa';
  static const String harvest = 'honigernte';

  /// Stockwaage von Hand: was die Kofferwaage am Volk zeigt, in kg.
  ///
  /// Eine eigene Art und keine Notiz an der Durchsicht: Aus einer Notiz
  /// lässt sich nicht rechnen, und genau das ist der Zweck – siehe
  /// [HiveWeighing].
  static const String weighing = 'wiegen';
  static const String swarm = 'schwarmkontrolle';
  static const String queen = 'koenigin';

  /// Am **Muttervolk**: aus diesem Volk wurde ein Ableger gebildet.
  ///
  /// Eine eigene Art und keine Notiz an der Durchsicht, weil hier etwas
  /// steht, was sonst nirgends steht: wie viele Waben rausgegangen sind.
  /// Das Volk selbst, das dabei entstand, ist ein Volk mit `motherId` –
  /// siehe `HiveLineage`.
  static const String nucleus = 'ableger';

  static const String combs = 'wabenerneuerung';
  static const String other = 'sonstiges';

  /// Das Volk hat den Platz gewechselt: anderer Stand, andere Reihe, andere
  /// Nummer.
  ///
  /// Eine eigene Art, weil der Umzug sonst spurlos wäre: Der neue Ort steht
  /// am Volk, aber **wo es vorher stand**, steht nach dem Speichern nirgends
  /// mehr. Das lässt sich nicht ableiten, also wird es als Maßnahme
  /// festgehalten — der Satz dazu kommt aus [HiveMove.traceNote].
  static const String moved = 'umgesetzt';

  /// Reihenfolge der Auswahl in der Werkseinstellung.
  static const List<String> defaultAll = [
    inspection,
    feeding,
    varroa,
    harvest,
    weighing,
    swarm,
    queen,
    nucleus,
    combs,
    other,
    moved,
  ];

  static const Map<String, String> defaultLabels = {
    inspection: 'Durchsicht',
    feeding: 'Fütterung',
    varroa: 'Varroabehandlung',
    harvest: 'Honigernte',
    weighing: 'Wiegen',
    swarm: 'Schwarmkontrolle',
    queen: 'Königin',
    nucleus: 'Ableger gebildet',
    combs: 'Wabenerneuerung',
    other: 'Sonstiges',
    moved: 'Umgesetzt',
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.hiveActionType,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String type) => catalog.labelOf(type);

  /// Eine selbst angelegte Maßnahmenart ist ein schlichter Eintrag: ohne
  /// Einheit, ohne Mengen- und Wabenzählung und ohne Lagerbuchung. Das
  /// entscheidet der Code unten, nicht das Verzeichnis – diese Eigenschaften
  /// hängen daran, was die Maßnahme tut, nicht daran, wie sie heißt.

  /// Vorbelegte Einheit für die Mengenangabe.
  static String defaultUnitOf(String type) => switch (type) {
        feeding => 'kg',
        harvest => 'kg',
        weighing => 'kg',
        varroa => 'ml',
        _ => '',
      };

  /// Typen mit Waben-/Brutzählung und Sanftmut.
  static bool hasColonyMetrics(String type) =>
      type == inspection || type == swarm;

  /// Typen mit Mengenangabe.
  static bool hasAmount(String type) =>
      type == feeding || type == harvest || type == varroa ||
      type == weighing;

  /// Typen mit Angabe des eingesetzten Mittels.
  static bool hasTreatment(String type) => type == varroa;

  /// Typen mit einem Schritt an der Königin – siehe [QueenSteps].
  static bool hasQueenStep(String type) => type == queen;

  /// Typen, bei denen Waben aus dem Volk gegangen sind.
  static bool hasFramesTaken(String type) => type == nucleus;
}

/// Was an der Königin geschehen ist: der Weg von der Zelle bis zur
/// legenden Königin.
///
/// **Ein Verzeichnis und keine feste Liste**, weil jeder anders züchtet: wer
/// Königinnen zukauft, braucht „Zelle gegeben" nie und blendet es aus; wer
/// mit Begattungskästchen arbeitet, braucht jeden Schritt.
///
/// Warum überhaupt ein Feld und nicht die Notiz: Aus einer Notiz lässt sich
/// nicht ablesen, ob eine Königin schon begattet ist. Am Stand ist das die
/// Frage, mit der man vor dem Volk steht.
class QueenSteps {
  QueenSteps._();

  static const String cellGiven = 'zelle_gegeben';
  static const String hatched = 'geschluepft';
  static const String introduced = 'zugesetzt';
  static const String mated = 'begattet';
  static const String marked = 'gezeichnet';
  static const String laying = 'weiselrichtig';
  static const String replaced = 'umgeweiselt';
  static const String queenless = 'weisellos';

  /// Reihenfolge der Auswahl in der Werkseinstellung: der Weg, den eine
  /// Königin nimmt. „Umgeweiselt" und „weisellos" stehen am Ende, weil sie
  /// nicht Teil des Wegs sind, sondern ihn beenden.
  static const List<String> defaultAll = [
    cellGiven,
    hatched,
    introduced,
    mated,
    marked,
    laying,
    replaced,
    queenless,
  ];

  static const Map<String, String> defaultLabels = {
    cellGiven: 'Zelle gegeben',
    hatched: 'geschlüpft',
    introduced: 'zugesetzt',
    mated: 'begattet',
    marked: 'gezeichnet',
    laying: 'weiselrichtig gesehen',
    replaced: 'umgeweiselt',
    queenless: 'weisellos',
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.queenStep,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String step) => catalog.labelOf(step);

  /// Schritte, nach denen eine **neue** Königin im Volk sitzt.
  ///
  /// Nur dann zieht die App Jahrgang und Herkunft ans Volk nach: Das Volk
  /// führt die Königin, die es jetzt hat, die Maßnahmen führen die
  /// Geschichte. „Begattet" und „gezeichnet" sind dieselbe Königin, die
  /// schon dasteht – da wäre ein Nachziehen eine Änderung ohne Anlass.
  ///
  /// Das entscheidet der Code und nicht das Verzeichnis: Es hängt daran,
  /// was der Schritt bedeutet, nicht daran, wie er heißt. Ein selbst
  /// angelegter Schritt zieht darum nichts nach.
  static bool bringsNewQueen(String? step) =>
      step == introduced || step == replaced;
}

/// Die Arten, auf die ein Ableger entstehen kann.
///
/// Ein Verzeichnis und keine feste Liste: Jeder Betrieb macht andere, und wer
/// nie einen Flugling bildet, blendet ihn aus. Was hier steht, ist nur ein
/// **Etikett an der Maßnahme** – die App rechnet nichts daraus. Wie viele
/// Spendervölker eine Art braucht, weiß der Imker; die App schreibt es ihm
/// nicht vor.
class NucleusKinds {
  NucleusKinds._();

  static const String brood = 'brutableger';
  static const String collectedBrood = 'sammelbrutableger';
  static const String flyer = 'flugling';
  static const String shakenSwarm = 'fegling';
  static const String broodling = 'brutling';
  static const String intermediate = 'zwischenableger';
  static const String weakened = 'schroepfableger';
  static const String matingUnit = 'begattungseinheit';

  /// Reihenfolge der Werkseinstellung: die gebräuchlichsten zuerst, dann die
  /// Arten, bei denen das Volk am Platz geteilt wird, zuletzt das
  /// Begattungskästchen.
  static const List<String> defaultAll = [
    brood,
    collectedBrood,
    shakenSwarm,
    flyer,
    broodling,
    weakened,
    intermediate,
    matingUnit,
  ];

  static const Map<String, String> defaultLabels = {
    brood: 'Brutableger',
    collectedBrood: 'Sammelbrutableger',
    shakenSwarm: 'Fegling (Kunstschwarm)',
    flyer: 'Flugling',
    broodling: 'Brutling',
    weakened: 'Schröpfableger',
    intermediate: 'Zwischenableger',
    matingUnit: 'Begattungskästchen',
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.nucleusKind,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String kind) => catalog.labelOf(kind);
}
