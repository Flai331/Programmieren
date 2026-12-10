import 'catalog_entry_model.dart';
import 'hive_action_model.dart';
import 'honey_bucket_model.dart';
import 'jar_size.dart';

/// Imkerei: Ein Posten im Lager – Honig, Gläser, Futter, Material.
///
/// Der Bestand steht bewusst NICHT in diesem Modell: Er ergibt sich aus der
/// Summe aller Bewegungen (siehe StockMovementModel und StockService). So kann
/// kein zweiter Wahrheitsstand entstehen, und zu jedem Bestand gibt es eine
/// Begründung in der Historie.
class StockItemModel {
  final String id;
  final String name;

  /// Siehe [StockCategories].
  final String category;

  /// Einheit des Bestands, z.B. 'kg', 'Stk', 'l', 'ml'.
  final String unit;

  /// Mindestbestand. Wird er unterschritten, warnt die App.
  /// Null bedeutet: keine Warnung für diesen Posten.
  final double? minQuantity;

  /// Einkaufs- bzw. Herstellungspreis je Einheit – Grundlage des Lagerwerts.
  final double? pricePerUnit;

  /// Honigsorte, nur bei abgefüllten Gläsern gesetzt (siehe HoneyVarieties).
  /// Material-Posten lassen das Feld leer.
  final String? variety;

  /// Füllgewicht eines Glases in Gramm, z.B. 500. Nur bei Glas-Posten.
  /// Macht aus kg im Eimer eine Gläserzahl beim Abfüllen.
  final int? jarSizeG;

  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const StockItemModel({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    this.minQuantity,
    this.pricePerUnit,
    this.variety,
    this.jarSizeG,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  String get categoryLabel => StockCategories.labelOf(category);

  /// Hat der Imker selbst einen Namen gegeben?
  ///
  /// Nur Leerzeichen zählen nicht als Name: Ein Feld, in dem versehentlich
  /// ein Leerzeichen steht, soll sich nicht anders verhalten als ein leeres.
  bool get hasCustomName => name.trim().isNotEmpty;

  /// Wie der Posten angezeigt wird.
  ///
  /// Der getippte Name, wenn einer dasteht – sonst der aus Warengruppe,
  /// Sorte und Größe **gerechnete**. Gerechnet und nicht gespeichert: Wer
  /// die Größe eines namenlosen Postens auf 250 g ändert, ändert damit
  /// seinen Namen. Ein gespeicherter Name bliebe stehen und wäre ab dann
  /// falsch – genau die zweite Wahrheit, die niemand pflegt.
  ///
  /// Darum ist der Name auch kein Pflichtfeld mehr: „Glas 500 g" und
  /// „Honigglas 500 g" von Hand auseinanderzuhalten war eine Arbeit, die
  /// die App selbst erledigen kann – sie kennt Warengruppe, Größe und
  /// Sorte ohnehin.
  String get displayName => hasCustomName ? name.trim() : derivedName;

  /// Der gerechnete Name dieses Postens, ohne Rücksicht auf [name].
  String get derivedName => describe(
        category,
        varietyLabel:
            variety == null ? null : HoneyVarieties.labelOf(variety!),
        sizeG: jarSizeG,
      );

  /// Wie ein Posten mit diesen Angaben heißt.
  ///
  /// **Eine Quelle für zwei Dinge:** So heißt ein Posten ohne eigenen
  /// Namen, und so benennt der Abfüll-Dialog einen Posten, den es noch
  /// nicht gibt (siehe `BookingService`). Liefen die beiden auseinander,
  /// suchte die App einen Posten, der anders heißt, als er beim Anlegen
  /// genannt wird – und der Imker fände den Zusammenhang nicht.
  ///
  /// [varietyLabel] ist die Sorte, wie sie geschrieben wird – beim freien
  /// „Sonstiges" also „Methonig" und nicht der Schlüssel dahinter.
  static String describe(
    String category, {
    String? varietyLabel,
    int? sizeG,
  }) {
    final teile = <String>[StockCategories.labelOf(category)];
    if (varietyLabel != null && varietyLabel.trim().isNotEmpty) {
      teile.add(varietyLabel.trim());
    }
    if (sizeG != null) teile.add(JarSizes.labelOf(sizeG));
    return teile.join(' ');
  }

  /// Die Zeile unter dem Namen: woran man den Posten erkennt.
  ///
  /// Bei einem gerechneten Namen nur die Warengruppe – Größe und Sorte
  /// stehen schon im Namen, und zweimal dasselbe ist kein Hinweis, sondern
  /// Lärm. Bei einem selbst getippten Namen („Deutsches Einheitsglas
  /// TO82") kommen sie dazu, denn dort steckt sie niemand hinein.
  /// [withCategory] `false` lässt die Warengruppe weg – für eine Liste,
  /// die ohnehin nur eine zeigt. Dort steht sie sonst in jeder Zeile und
  /// schiebt das, was den Posten unterscheidet, aus dem Bild.
  String subtitleLabel({bool withCategory = true}) {
    if (!hasCustomName) return withCategory ? categoryLabel : '';
    final teile = <String>[if (withCategory) categoryLabel];
    if (jarSizeG != null) teile.add(JarSizes.labelOf(jarSizeG!));
    if (variety != null) teile.add(HoneyVarieties.labelOf(variety!));
    return teile.join(' · ');
  }

  bool get hasMinimum => minQuantity != null && minQuantity! > 0;

  /// Hat der Posten ein Füllgewicht? Gilt für gefüllte wie für leere
  /// Gläser – das Füllgewicht allein sagt noch nicht, ob Honig drin ist.
  bool get hasJarSize => jarSizeG != null && jarSizeG! > 0;

  /// Abgefüllter Honig: ein Glas einer Sorte in einer Größe. Steht in der
  /// Warengruppe Honig, weil es Ware ist und keine Verpackung.
  bool get isFilledJar => category == StockCategories.honey && hasJarSize;

  /// Leergut: Gläser einer Größe, noch ohne Inhalt. Beim Abfüllen gehen sie
  /// ab, während die gefüllten zugehen – aber nur, wenn sie geführt werden.
  bool get isEmptyJar => category == StockCategories.jars && hasJarSize;

  /// Ein Etikett für eine Sorte in einer Größe. Die Sorte gehört dazu: ein
  /// Sommerblüten-Etikett klebt nicht auf einem Rapsglas.
  bool get isLabel => category == StockCategories.labels && hasJarSize;

  /// Ein Gewährverschluss für eine Glasgröße – sortenunabhängig.
  bool get isSeal => category == StockCategories.seals && hasJarSize;

  /// Füllgewicht in kg, z.B. 0,5 bei einem 500-g-Glas.
  double? get jarSizeKg => jarSizeG == null ? null : jarSizeG! / 1000;

  /// Vergleichsname für den Abgleich mit Packlisten und Rechnungsposten.
  ///
  /// Über [displayName] und nicht über [name]: Ein Posten ohne eigenen
  /// Namen soll unter dem gefunden werden, der an ihm steht. Für einen
  /// Posten mit getipptem Namen ändert sich dadurch nichts.
  String get matchKey => normalizeName(displayName);

  /// Namen vergleichbar machen: Groß-/Kleinschreibung, Umlaute und
  /// Mehrfach-Leerzeichen sollen keinen Unterschied machen. „Mittelwände"
  /// und „mittelwaende" sind derselbe Posten.
  static String normalizeName(String raw) {
    final lower = raw.trim().toLowerCase();
    final ohneUmlaute = lower
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss');
    return ohneUmlaute.replaceAll(RegExp(r'\s+'), ' ');
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'unit': unit,
        'min_quantity': minQuantity,
        'price_per_unit': pricePerUnit,
        'variety': variety,
        'jar_size_g': jarSizeG,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory StockItemModel.fromMap(Map<String, dynamic> m) => StockItemModel(
        id: m['id'] as String,
        name: (m['name'] as String?) ?? '',
        category: (m['category'] as String?) ?? StockCategories.other,
        unit: (m['unit'] as String?) ?? 'Stk',
        minQuantity: (m['min_quantity'] as num?)?.toDouble(),
        pricePerUnit: (m['price_per_unit'] as num?)?.toDouble(),
        variety: m['variety'] as String?,
        jarSizeG: (m['jar_size_g'] as num?)?.toInt(),
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] != null
            ? DateTime.parse(m['updated_at'] as String)
            : null,
      );

  StockItemModel copyWith({
    String? id,
    String? name,
    String? category,
    String? unit,
    double? minQuantity,
    double? pricePerUnit,
    String? variety,
    int? jarSizeG,
    String? note,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      StockItemModel(
        id: id ?? this.id,
        name: name ?? this.name,
        category: category ?? this.category,
        unit: unit ?? this.unit,
        minQuantity: minQuantity ?? this.minQuantity,
        pricePerUnit: pricePerUnit ?? this.pricePerUnit,
        variety: variety ?? this.variety,
        jarSizeG: jarSizeG ?? this.jarSizeG,
        note: note ?? this.note,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Warengruppen des Lagers.
class StockCategories {
  static const String honey = 'honig';
  static const String jars = 'glaeser';

  /// Etiketten. Eigene Warengruppe und nicht mehr bei den Gläsern: ein
  /// Etikett gehört zu einer Sorte, ein leeres Glas zu keiner. Nur so kann
  /// die Abfüll-Vorgabe das Etikett der abgefüllten Sorte finden.
  static const String labels = 'etiketten';

  /// Gewährverschlüsse. Je Glasgröße, nicht je Sorte – ein 500-g-Verschluss
  /// passt auf jeden Honig.
  static const String seals = 'verschluesse';

  /// Kartons zum Ausliefern. Wie die Verschlüsse **je Glasgröße**: ein
  /// Karton für 1-kg-Gläser ist ein anderer als einer für 250-g-Gläser.
  ///
  /// Darum trägt ein Karton-Posten seine Glasgröße in `jarSizeG`, und
  /// daran findet ihn die Auslieferung: Wieviele Gläser hineingehen, steht
  /// in [CartonSizes]. Fehlt der Posten, wird nichts gebucht und nichts
  /// erfunden.
  static const String cartons = 'kartons';

  static const String feed = 'futter';
  static const String treatment = 'behandlung';

  /// Mittelwände. Eigene Warengruppe und nicht bei den Waben: Mittelwände
  /// werden nach **Kilo** gehandelt – wieviele Platten ein Kilo ergibt,
  /// hängt vom Rähmchenmaß ab (Zander 12–16, Deutsch-Normal 14–17, Dadant
  /// 10–12). Rähmchen dagegen zählt man in Stück. Eine Gruppe könnte nur
  /// eine der beiden Einheiten vorbelegen.
  static const String foundation = 'mittelwaende';

  static const String combs = 'waben';
  static const String hiveParts = 'beuten';
  static const String tools = 'werkzeug';
  static const String other = 'sonstiges';

  /// Reihenfolge der Auswahl in der Werkseinstellung.
  static const List<String> defaultAll = [
    honey,
    jars,
    labels,
    seals,
    cartons,
    feed,
    treatment,
    foundation,
    combs,
    hiveParts,
    tools,
    other,
  ];

  static const Map<String, String> defaultLabels = {
    honey: 'Honig',
    jars: 'Gläser (Leergut)',
    labels: 'Etiketten',
    seals: 'Gewährverschlüsse',
    cartons: 'Kartons',
    feed: 'Futter',
    treatment: 'Behandlungsmittel',
    foundation: 'Mittelwände',
    combs: 'Waben & Rähmchen',
    hiveParts: 'Beuten & Zubehör',
    tools: 'Werkzeug',
    other: 'Sonstiges',
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.stockCategory,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String category) => catalog.labelOf(category);

  /// Die Einheit für alles, was man zählt – ein Glas, ein Etikett, ein
  /// Rähmchen.
  static const String piece = 'Stk';

  /// Einheiten, die schon eine Stückzahl meinen.
  ///
  /// Gegen diese Liste wird geprüft, bevor etwas richtiggestellt wird: wer
  /// „Gläser" oder „St." geschrieben hat, meinte dasselbe und soll nicht
  /// überschrieben werden.
  static const List<String> pieceUnits = [
    'stk',
    'stk.',
    'st',
    'st.',
    'stück',
    'stueck',
    'glas',
    'gläser',
    'glaeser',
    'x',
  ];

  static bool isPieceUnit(String unit) =>
      pieceUnits.contains(unit.trim().toLowerCase());

  /// Vorbelegte Einheit eines Postens.
  ///
  /// Die Warengruppe allein reicht nicht: in der Gruppe Honig liegen zwei
  /// verschiedene Dinge. Loser Honig im Eimer wird in **kg** gewogen,
  /// abgefüllte Gläser werden in **Stück** gezählt – „24 kg Blütenhonig"
  /// und „24 Gläser Blütenhonig" sind nicht dasselbe, und am Glas ist die
  /// Stückzahl das, was zählt. Beides unterscheidet sich genau darin, ob
  /// eine Glasgröße am Posten steht.
  ///
  /// Die übrigen Vorgaben folgen dem Handel: Futtersirup und Futterteig
  /// werden in kg verkauft (Apiinvert 2,5/16/28 kg), nie in Litern;
  /// Behandlungsmittel werden in ml dosiert (200 ml je Zarge beim
  /// Liebig-Dispenser), auch wenn der Kanister einen Liter fasst;
  /// Mittelwände werden nach Kilo gehandelt.
  static String defaultUnitOf(String category, {bool hasJarSize = false}) =>
      switch (category) {
        honey when hasJarSize => piece,
        honey => 'kg',
        feed => 'kg',
        foundation => 'kg',
        treatment => 'ml',
        _ => piece,
      };

  /// Alle Einheiten, die [defaultUnitOf] je vorschlägt.
  ///
  /// Daran erkennt die Maske, ob in der Einheit noch ein Vorschlag steht
  /// oder etwas Selbstgeschriebenes: Nur ein Vorschlag darf beim Wechsel
  /// der Warengruppe stillschweigend ersetzt werden.
  static Set<String> get defaultUnits => {
        for (final c in defaultAll) ...[
          defaultUnitOf(c),
          defaultUnitOf(c, hasJarSize: true),
        ],
      };

  /// Warengruppe, aus der eine Maßnahme ihr Material nimmt.
  ///
  /// Grundlage für den Buchungsvorschlag nach dem Speichern einer Maßnahme:
  /// Eine Fütterung zehrt am Futter, eine Varroabehandlung am
  /// Behandlungsmittel, eine Honigernte füllt den Honigbestand auf.
  static String? forActionType(String actionType) => switch (actionType) {
        HiveActionTypes.harvest => honey,
        HiveActionTypes.feeding => feed,
        HiveActionTypes.varroa => treatment,
        HiveActionTypes.combs => combs,
        _ => null,
      };
}
