import 'catalog_entry_model.dart';
import 'place_name.dart';

/// Imkerei: Ein Eimer Honig – ein Einzelstück mit eigener Geschichte.
///
/// Anders als Gläser sind Eimer nicht untereinander gleich: Jeder hat seine
/// Sorte, sein Erntedatum, seinen Wassergehalt, seinen Zustand und seinen
/// Platz im Keller. Deshalb ist der Eimer ein eigener Datensatz und keine
/// Menge auf einem Lagerposten.
///
/// Der aktuelle Inhalt steht bewusst NICHT als Feld in der Datenbank: Er
/// ergibt sich aus der Einwaage minus allem, was abgefüllt wurde (siehe
/// [HoneyBucketEventModel]). Zustand und Platz dagegen stehen als Spalte am
/// Eimer – sie werden direkt gesetzt und nicht aus etwas anderem errechnet.
/// Jede Änderung schreibt zusätzlich ein Ereignis, damit „wann wurde gerührt"
/// beantwortbar bleibt.
class HoneyBucketModel {
  final String id;

  /// Genau das, was von Hand auf dem Eimer steht, z.B. 'SO-042'.
  final String code;

  /// Laufende Nummer, global eindeutig – nicht je Sorte.
  ///
  /// Dadurch genügen die drei Ziffern zur Identifikation, auch wenn das
  /// Sortenkürzel auf dem Eimer verwischt ist. Das ist Absicht und der Grund
  /// für die globale Zählung.
  final int number;

  /// Sortenschlüssel, siehe [HoneyVarieties].
  final String variety;

  /// Freier Sortenname – nur bei [HoneyVarieties.other] gesetzt.
  final String? varietyName;

  /// Woher der Honig kommt, siehe [HoneyOrigins]. Leer bei Eimern aus der
  /// Zeit vor dieser Angabe – die lesen sich als „geschleudert".
  final String? origin;

  /// Freier Name der Herkunft – bei [HoneyOrigins.other]: Reste, Methonig.
  final String? originName;

  /// Wer geschleudert hat; bei Zukauf: von wem. Freitext mit Vorschlägen,
  /// kein Stammdatensatz – ein Kollege ist kein Kunde.
  final String? beekeeper;

  /// Das eine Datum am Eimer. Wie es heißt, entscheidet die Herkunft:
  /// Schleuderdatum, Kaufdatum, sonst schlicht Datum. Der Spaltenname
  /// bleibt `harvest_date` – er steht so in den Daten auf dem Gerät.
  final DateTime harvestDate;

  /// Gebindegröße in kg, z.B. 25. Nur zur Einordnung, nicht zur Rechnung.
  final double? bucketSizeKg;

  /// Einwaage beim Anlegen in kg. Grundlage des Inhalts.
  final double filledKg;

  /// Wassergehalt in Prozent, z.B. 17.2.
  final double? waterContent;

  /// Siehe [HoneyStates].
  final String state;

  /// Grob kristallin oder kandiert, siehe [HoneyCrystallization]; null, wenn
  /// der Honig in Ordnung ist.
  ///
  /// Steht neben dem Zustand statt in der Kette: das ist kein Arbeitsschritt,
  /// sondern etwas, das dazwischenkommt. Der Weg zurück ist das Melitherm.
  final String? crystallization;

  /// Der Name des Ortes, an dem der Eimer steht – „Keller Regal",
  /// „Wärmeschrank".
  ///
  /// Der Text ist der Verweis auf [PlaceModel.name]: Umbenennen zieht über
  /// [NameFields.storagePlace] mit. Zur Wahl stehen nur Orte, an denen
  /// etwas liegen kann ([PlaceModel.stores]).
  final String? location;

  /// Die Platznummer in diesem Ort – das Fach im Regal, die Palette.
  ///
  /// Sie beginnt in jedem Ort wieder bei 1 und wird immer selbst getippt.
  /// Eine Zahl und kein Freitext: „Regal 1" gehört in den Ortsnamen, die 1
  /// darin ist der Platz.
  final int? placeNumber;

  /// Was die Lieferung gekostet hat, brutto in Euro – nur bei zugekauftem
  /// Honig. Der Preis je Kilo steht nicht daneben, er ist abgeleitet:
  /// siehe [pricePerKg].
  final double? priceTotal;

  /// Die Lieferung, aus der dieser Eimer kam – siehe [PurchaseModel].
  ///
  /// Nur bei zugekauftem Honig gesetzt, und nur, wenn er über den Einkauf
  /// eingetragen wurde: Ein Eimer, der von Hand angelegt wird, hat keinen
  /// Beleg, und die App erfindet keinen. Wird die Lieferung gelöscht,
  /// bleibt der Eimer stehen und verliert nur diese Spur – der Honig im
  /// Keller verschwindet nicht mit dem Beleg.
  final String? purchaseId;

  /// Dateiname des Fotos vom handgeschriebenen Etikett (siehe PhotoStorage).
  final String? labelPhoto;

  final String? note;

  final DateTime createdAt;
  final DateTime? updatedAt;

  const HoneyBucketModel({
    required this.id,
    required this.code,
    required this.number,
    required this.variety,
    this.varietyName,
    this.origin,
    this.originName,
    this.beekeeper,
    required this.harvestDate,
    this.bucketSizeKg,
    required this.filledKg,
    this.waterContent,
    required this.state,
    this.crystallization,
    this.location,
    this.placeNumber,
    this.priceTotal,
    this.purchaseId,
    this.labelPhoto,
    this.note,
    required this.createdAt,
    this.updatedAt,
  });

  /// Sortenname zum Anzeigen: das Verzeichnis, bei 'Sonstige' der freie Name.
  String get varietyLabel {
    if (variety == HoneyVarieties.other) {
      final eigen = (varietyName ?? '').trim();
      if (eigen.isNotEmpty) return eigen;
    }
    return HoneyVarieties.labelOf(variety);
  }

  String get stateLabel => HoneyStates.labelOf(state);

  /// Die Herkunft, mit der zu rechnen ist – leer heißt „geschleudert".
  String get originKey => HoneyOrigins.normalize(origin);

  /// Herkunft zum Anzeigen: das Verzeichnis, bei „Sonstiges" der freie Name.
  String get originLabel {
    if (originKey == HoneyOrigins.other) {
      final eigen = (originName ?? '').trim();
      if (eigen.isNotEmpty) return eigen;
    }
    return HoneyOrigins.labelOf(originKey);
  }

  /// „Keller Regal · 1" – wo der Eimer steht, in einer Zeile. Leer, wenn
  /// nichts vermerkt ist; was dann dasteht, entscheidet der Bildschirm.
  String get placeLabel => PlaceName.numbered(location, placeNumber);

  /// Was das Kilo gekostet hat, oder `null`.
  ///
  /// Abgeleitet und nicht gespeichert: gespeichert ist der Preis der
  /// Lieferung, und der ändert sich nicht, wenn die Einwaage berichtigt
  /// wird – der Kilopreis schon.
  double? get pricePerKg {
    final preis = priceTotal;
    if (preis == null || filledKg <= 0) return null;
    return preis / filledKg;
  }

  /// Wie das Datum an diesem Eimer heißt.
  String get dateLabel => HoneyOrigins.dateLabelOf(origin);

  /// Eine Zeile für den Kopf des Eimers: „Gekauft von Imkerei Degen".
  ///
  /// Ohne Imker bleibt es bei der Herkunft allein – „von" ohne Namen wäre
  /// ein angefangener Satz.
  String get originPhrase {
    final wer = (beekeeper ?? '').trim();
    return wer.isEmpty ? originLabel : '$originLabel von $wer';
  }

  /// Ist an diesem Eimer etwas zu tun?
  ///
  /// Der Zustand sagt das meiste, eine gesetzte Markierung kommt dazu. Die
  /// Wärmeschrank-Uhr kennt das Modell nicht – die steckt im Verlauf, deshalb
  /// liegt jener Teil beim HoneyService.
  bool get needsAttention =>
      HoneyStates.needsAttention(state) || crystallization != null;

  bool get isEmpty => HoneyStates.normalize(state) == HoneyStates.empty;

  /// Steht der Eimer neben der Kette? Leer, oder für etwas anderes als Gläser
  /// bestimmt – in beiden Fällen wartet kein Haken mehr.
  bool get isAside => HoneyStates.isAside(HoneyStates.normalize(state));

  /// Was auf den Eimer zu malen ist, z.B. 'SO-042  [||]'.
  String get labelHint {
    final striche = HoneyStates.strokeHint(state);
    return striche.isEmpty ? code : '$code  [$striche]';
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'code': code,
        'number': number,
        'variety': variety,
        'variety_name': varietyName,
        'origin': origin,
        'origin_name': originName,
        'beekeeper': beekeeper,
        'harvest_date': harvestDate.toIso8601String(),
        'bucket_size_kg': bucketSizeKg,
        'filled_kg': filledKg,
        'water_content': waterContent,
        'state': state,
        'crystallization': crystallization,
        'location': location,
        'place_number': placeNumber,
        'price_total': priceTotal,
        'purchase_id': purchaseId,
        'label_photo': labelPhoto,
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt?.toIso8601String(),
      };

  factory HoneyBucketModel.fromMap(Map<String, dynamic> m) => HoneyBucketModel(
        id: m['id'] as String,
        code: (m['code'] as String?) ?? '',
        number: (m['number'] as num?)?.toInt() ?? 0,
        variety: (m['variety'] as String?) ?? HoneyVarieties.other,
        varietyName: m['variety_name'] as String?,
        // Nicht normalisiert gelesen: leer bleibt leer. Dass leer
        // „geschleudert" heißt, sagt [originKey] – so bleibt sichtbar, ob
        // am Eimer wirklich etwas steht.
        origin: m['origin'] as String?,
        originName: m['origin_name'] as String?,
        beekeeper: m['beekeeper'] as String?,
        harvestDate: DateTime.parse(m['harvest_date'] as String),
        bucketSizeKg: (m['bucket_size_kg'] as num?)?.toDouble(),
        filledKg: (m['filled_kg'] as num?)?.toDouble() ?? 0,
        waterContent: (m['water_content'] as num?)?.toDouble(),
        state: HoneyStates.normalize(
            (m['state'] as String?) ?? HoneyStates.extracted),
        crystallization: m['crystallization'] as String?,
        location: m['location'] as String?,
        placeNumber: (m['place_number'] as num?)?.toInt(),
        priceTotal: (m['price_total'] as num?)?.toDouble(),
        purchaseId: m['purchase_id'] as String?,
        labelPhoto: m['label_photo'] as String?,
        note: m['note'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
        updatedAt: m['updated_at'] != null
            ? DateTime.parse(m['updated_at'] as String)
            : null,
      );

  /// Eine Kopie mit geänderten Feldern.
  ///
  /// [clearCrystallization] gibt es, weil `null` hier „unverändert" heißt: zum
  /// Löschen der Markierung – nach dem Melitherm – braucht es einen eigenen
  /// Schalter.
  HoneyBucketModel copyWith({
    String? id,
    String? code,
    int? number,
    String? variety,
    String? varietyName,
    String? origin,
    String? originName,
    bool clearOriginName = false,
    String? beekeeper,
    bool clearBeekeeper = false,
    DateTime? harvestDate,
    double? bucketSizeKg,
    bool clearBucketSizeKg = false,
    double? filledKg,
    double? waterContent,
    bool clearWaterContent = false,
    String? state,
    String? crystallization,
    bool clearCrystallization = false,
    String? location,
    bool clearLocation = false,
    int? placeNumber,
    bool clearPlaceNumber = false,
    double? priceTotal,
    bool clearPriceTotal = false,
    String? purchaseId,
    bool clearPurchaseId = false,
    String? labelPhoto,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      HoneyBucketModel(
        id: id ?? this.id,
        code: code ?? this.code,
        number: number ?? this.number,
        variety: variety ?? this.variety,
        varietyName: varietyName ?? this.varietyName,
        origin: origin ?? this.origin,
        // Wechselt die Herkunft weg von „Sonstiges", muss der freie Name
        // weg – sonst stünde „Methonig" an einem gekauften Eimer.
        originName: clearOriginName ? null : (originName ?? this.originName),
        beekeeper: clearBeekeeper ? null : (beekeeper ?? this.beekeeper),
        harvestDate: harvestDate ?? this.harvestDate,
        // Gebinde und Wassergehalt sind freiwillige Angaben, und was
        // freiwillig war, muss wieder weggehen können – siehe
        // [HoneyService.correctAmounts].
        bucketSizeKg:
            clearBucketSizeKg ? null : (bucketSizeKg ?? this.bucketSizeKg),
        filledKg: filledKg ?? this.filledKg,
        waterContent:
            clearWaterContent ? null : (waterContent ?? this.waterContent),
        state: state ?? this.state,
        crystallization: clearCrystallization
            ? null
            : (crystallization ?? this.crystallization),
        location: clearLocation ? null : (location ?? this.location),
        // Die Nummer geht mit dem Ort: eine 1 ohne Keller ist kein Platz.
        placeNumber: (clearLocation || clearPlaceNumber)
            ? null
            : (placeNumber ?? this.placeNumber),
        priceTotal: clearPriceTotal ? null : (priceTotal ?? this.priceTotal),
        // Die Spur zur Lieferung muss sich lösen lassen: Wird der Beleg
        // gelöscht, bleibt der Eimer – siehe [purchaseId].
        purchaseId: clearPurchaseId ? null : (purchaseId ?? this.purchaseId),
        labelPhoto: labelPhoto ?? this.labelPhoto,
        note: clearNote ? null : (note ?? this.note),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

/// Ein Ereignis am Eimer – Zustandswechsel, Abfüllung, Platzwechsel, Notiz.
///
/// Ein Protokoll mit typabhängig leeren Spalten, wie es `hive_actions` schon
/// für die Stockkarte eines Volkes verwendet. Ein Eimer bekommt damit
/// denselben nachvollziehbaren Verlauf.
class HoneyBucketEventModel {
  final String id;
  final String bucketId;
  final DateTime date;

  /// Siehe [HoneyEventKinds].
  final String kind;

  /// Bei [HoneyEventKinds.state]: der neue Zustand.
  final String? state;

  /// Bei [HoneyEventKinds.bottling]: entnommene Menge in kg.
  final double? removedKg;

  /// Bei [HoneyEventKinds.bottling]: Lagerposten, in den abgefüllt wurde.
  final String? jarItemId;

  /// Bei [HoneyEventKinds.bottling]: Anzahl der gefüllten Gläser.
  final int? jarCount;

  /// Bei [HoneyEventKinds.location]: der Name des neuen Ortes.
  ///
  /// Nur der Name, nicht die ganze Zeile: Bis Build 62 stand hier
  /// „Keller · Regal 1" als ein Text, und das Zurücknehmen schrieb diesen
  /// Text in den Ort des Eimers zurück – danach stand dort „Keller · Regal
  /// 1 · Regal 1". Die Nummer steht jetzt daneben.
  final String? location;

  /// Bei [HoneyEventKinds.location]: die Platznummer im neuen Ort.
  final int? placeNumber;

  final String? note;

  /// Dateiname eines Fotos zum Ereignis (siehe PhotoStorage).
  final String? photo;

  final DateTime createdAt;

  const HoneyBucketEventModel({
    required this.id,
    required this.bucketId,
    required this.date,
    required this.kind,
    this.state,
    this.removedKg,
    this.jarItemId,
    this.jarCount,
    this.location,
    this.placeNumber,
    this.note,
    this.photo,
    required this.createdAt,
  });

  bool get isBottling => kind == HoneyEventKinds.bottling;

  /// Der Rest, der nie Ware war – siehe [HoneyEventKinds.remainder].
  bool get isRemainder => kind == HoneyEventKinds.remainder;

  /// Einzeilige Zusammenfassung für den Verlauf.
  String get summary => switch (kind) {
        HoneyEventKinds.state => HoneyStates.labelOf(state ?? ''),
        HoneyEventKinds.bottling => _bottlingSummary,
        HoneyEventKinds.withdrawal => _kgSummary('Entnahme'),
        HoneyEventKinds.remainder => _kgSummary('Rest'),
        HoneyEventKinds.location => _platz,
        _ => (note ?? '').trim(),
      };

  /// Der Platz im Verlauf, wie das Schild am Eimer ihn zeigt. Ein Strich,
  /// wenn der Eimer nirgends mehr steht – das ist die Auskunft, nicht eine
  /// leere Zeile.
  String get _platz {
    final zeile = PlaceName.numbered(location, placeNumber);
    return zeile.isEmpty ? '–' : zeile;
  }

  String get _bottlingSummary {
    final teile = <String>[];
    if (jarCount != null) teile.add('$jarCount Gläser');
    if (removedKg != null) teile.add('${_kg(removedKg!)} kg');
    return teile.isEmpty ? 'Abfüllung' : teile.join(' · ');
  }

  /// „5 kg" oder „5 kg · Met" – die Menge zuerst, denn sie ist der Grund,
  /// warum die Zeile dasteht.
  ///
  /// Ohne sie stand im Verlauf einer Entnahme bisher nur der Freitext; eine
  /// Entnahme ohne Notiz war eine leere Zeile.
  String _kgSummary(String ohneAlles) {
    final menge = removedKg == null ? null : '${_kg(removedKg!)} kg';
    final text = (note ?? '').trim();
    if (menge == null) return text.isEmpty ? ohneAlles : text;
    return text.isEmpty ? menge : '$menge · $text';
  }

  static String _kg(double v) => v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1).replaceAll('.', ',');

  Map<String, dynamic> toMap() => {
        'id': id,
        'bucket_id': bucketId,
        'date': date.toIso8601String(),
        'kind': kind,
        'state': state,
        'removed_kg': removedKg,
        'jar_item_id': jarItemId,
        'jar_count': jarCount,
        'location': location,
        'place_number': placeNumber,
        'note': note,
        'photo': photo,
        'created_at': createdAt.toIso8601String(),
      };

  factory HoneyBucketEventModel.fromMap(Map<String, dynamic> m) =>
      HoneyBucketEventModel(
        id: m['id'] as String,
        bucketId: m['bucket_id'] as String,
        date: DateTime.parse(m['date'] as String),
        kind: (m['kind'] as String?) ?? HoneyEventKinds.note,
        state: m['state'] as String?,
        removedKg: (m['removed_kg'] as num?)?.toDouble(),
        jarItemId: m['jar_item_id'] as String?,
        jarCount: (m['jar_count'] as num?)?.toInt(),
        location: m['location'] as String?,
        placeNumber: (m['place_number'] as num?)?.toInt(),
        note: m['note'] as String?,
        photo: m['photo'] as String?,
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

/// Arten von Eimer-Ereignissen.
class HoneyEventKinds {
  static const String state = 'zustand';
  static const String bottling = 'abfuellung';
  static const String location = 'platz';
  static const String note = 'notiz';

  /// Honig, der ohne Gläser aus dem Eimer geht – Met, Fassware, Futterhonig.
  ///
  /// Benutzt dieselbe Spalte `removed_kg` wie die Abfüllung, aber ohne
  /// Glasgröße und ohne Lagerbuchung. Eine eigene Art, damit die Statistik
  /// „abgefüllt" nicht plötzlich Honig zählt, der nie in ein Glas kam.
  static const String withdrawal = 'entnahme';

  /// Der Rest, der im Eimer bleibt und doch keiner ist: Tara, weil der Eimer
  /// mitgewogen wurde, und die Rückstellprobe.
  ///
  /// Eine eigene Art neben [bottling] und [withdrawal], weil dieser Honig
  /// weder verkauft wird noch als Met oder Futter weggeht – er war nie Ware.
  /// Die Statistik „abgefüllt" darf ihn nicht mitzählen, und unter
  /// „entnommen" sähe er aus wie Met.
  static const String remainder = 'rest';

  /// Markierung gesetzt oder entfernt – grob kristallin, kandiert.
  static const String crystallization = 'kristall';

  /// Eine Zahl am Eimer ist berichtigt worden – Einwaage, Gebinde,
  /// Wassergehalt.
  ///
  /// Eine eigene Art und keine Notiz, weil diese Zeile etwas **erklärt**:
  /// Aus der Einwaage wird der Inhalt gerechnet, und wer sie ändert,
  /// verschiebt damit den Füllstand jedes Tages davor. Ohne die Zeile
  /// springt der Balken, und niemand weiß warum. Im `note` steht, was sich
  /// geändert hat – „Einwaage 25 kg → 23,4 kg".
  static const String correction = 'berichtigung';

  /// Eimer in den Wärmeschrank gestellt; `date` ist der Startpunkt der Uhr.
  static const String warmerIn = 'waermeschrank_ein';

  /// Eimer herausgenommen. Die Zahl dieser Zeilen entscheidet, ob der nächste
  /// Durchgang 48 oder 24 Stunden braucht – siehe [HoneyWarmer].
  static const String warmerOut = 'waermeschrank_aus';

  static const Map<String, String> _labels = {
    state: 'Zustand',
    bottling: 'Abfüllung',
    withdrawal: 'Entnahme',
    remainder: 'Rest',
    location: 'Platz',
    note: 'Notiz',
    correction: 'Berichtigung',
    crystallization: 'Markierung',
    warmerIn: 'In den Wärmeschrank',
    warmerOut: 'Aus dem Wärmeschrank',
  };

  static String labelOf(String kind) => _labels[kind] ?? kind;
}

/// Honigsorten mit ihren Kürzeln.
///
/// Festes Verzeichnis im Code, wie [SeasonCatalog]: Die Kürzel stehen mit
/// Permanentmarker auf Eimern im Keller. Verschöbe sich ein Kürzel, zeigte
/// jeder alte Eimer plötzlich auf die falsche Sorte. Neue Sorten kommen
/// unten dazu, bestehende werden nie umbenannt.
class HoneyVarieties {
  static const String spring = 'FR';
  static const String summer = 'SO';
  static const String rape = 'RA';
  static const String lime = 'LI';
  static const String forest = 'WA';
  static const String acacia = 'AK';
  static const String chestnut = 'ED';
  static const String heather = 'HE';

  /// Alles andere – der Name wird am Eimer frei eingetragen.
  static const String other = 'XX';

  /// Reihenfolge der Auswahl in der Werkseinstellung.
  static const List<String> defaultAll = [
    spring,
    summer,
    rape,
    lime,
    forest,
    acacia,
    chestnut,
    heather,
    other,
  ];

  static const Map<String, String> defaultLabels = {
    spring: 'Frühjahrsblüte',
    summer: 'Sommerblüte',
    rape: 'Raps',
    lime: 'Linde',
    forest: 'Wald',
    acacia: 'Akazie',
    chestnut: 'Edelkastanie',
    heather: 'Heide',
    other: 'Sonstige',
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.honeyVariety,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String variety) => catalog.labelOf(variety);

  static bool isKnown(String variety) => catalog.isKnown(variety);
}

/// Woher der Honig im Eimer kommt.
///
/// Drei Werkseinträge, eigene lassen sich anlegen wie bei den Sorten. Anders
/// als die Sorten sind das keine Kürzel auf dem Eimer, sondern eine Angabe
/// in der App – umbenennen ist darum harmlos.
///
/// Daran hängt zweierlei: wie das eine Datum am Eimer heißt
/// ([dateLabelOf]), und ob der Imker daneben als „von wem" gelesen wird.
class HoneyOrigins {
  /// Selbst geschleudert – mit Schleuderdatum.
  static const String extracted = 'geschleudert';

  /// Bei einem Kollegen gekauft – mit Kaufdatum und dessen Namen.
  static const String bought = 'gekauft';

  /// Alles andere: Reste, Methonig, Rührhonig aus zwei Eimern. Der Name
  /// wird frei eingetragen, wie bei [HoneyVarieties.other].
  static const String other = 'sonstiges';

  static const List<String> defaultAll = [extracted, bought, other];

  static const Map<String, String> defaultLabels = {
    extracted: 'Geschleudert',
    bought: 'Gekauft',
    other: 'Sonstiges',
  };

  /// Wie das Datum am Eimer heißt – je Herkunft.
  ///
  /// Ein Eimer hat ein Datum, und es bedeutet je nach Herkunft etwas
  /// anderes. Eine zweite Datumsspalte bliebe bei den eigenen Eimern immer
  /// leer.
  static const Map<String, String> defaultDateLabels = {
    extracted: 'Schleuderdatum',
    bought: 'Kaufdatum',
    other: 'Datum',
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.honeyOrigin,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String origin) => catalog.labelOf(origin);

  static bool isKnown(String origin) => catalog.isKnown(origin);

  /// Eine leere Herkunft heißt „geschleudert".
  ///
  /// Das ist keine erfundene Angabe: vor dieser Änderung hieß das Feld am
  /// Eimer „Schleuderdatum", jeder Eimer war also einer, den der Imker
  /// selbst geschleudert hat. Die Daten trugen die Angabe schon, sie stand
  /// nur nirgends. Darum wird auch kein `UPDATE` auf die alten Zeilen
  /// gefahren – gelesen wird, was sie bedeuten.
  static String normalize(String? origin) {
    final wert = (origin ?? '').trim();
    return wert.isEmpty ? extracted : wert;
  }

  /// Die Beschriftung des Datums. Bei einer selbst angelegten Herkunft
  /// bleibt es beim schlichten „Datum": was der Imker sich ausdenkt, kann
  /// die App nicht benennen.
  static String dateLabelOf(String? origin) =>
      defaultDateLabels[normalize(origin)] ?? 'Datum';
}

/// Der Weg des Honigs im Eimer – eine Hakenliste, keine Auswahl.
///
/// Die drei Schritte bauen aufeinander auf: gerührt kann nicht sein, was nicht
/// geimpft war. Darum trägt ein Eimer nur EINEN Wert – den weitesten
/// erreichten Schritt – und welche Haken sitzen, ergibt sich daraus. Hakt man
/// einen Schritt an, haken sich die vorherigen mit. Abgeleitet, nicht
/// gespeichert.
///
/// Aus demselben Grund gibt es „noch zu impfen" und „noch zu rühren" nicht
/// mehr als eigene Zustände: ein leeres Kästchen sagt das schon.
///
/// Neben der Kette stehen die Abzweige aus [defaultAside]: der leergeräumte
/// Eimer und der Honig, der nicht in Gläser geht. In sie führt kein Haken,
/// aus ihnen keiner heraus – sie werden gesetzt, nicht abgehakt.
///
/// Grob kristalliner und kandierter Honig sind keine Schritte, sondern ein
/// Zustand, der dazwischenkommt – sie stehen als [HoneyCrystallization] neben
/// der Liste. Der Weg zurück ist das Melitherm, nach dem der Honig im selben
/// Zustand ist wie frisch geschleuderter.
///
/// Zu jedem Zustand gehört eine Strichzahl für das Kästchen, das von Hand
/// auf den Eimer gemalt wird. Die App liest diese Striche nicht – sie führt
/// den Zustand selbst und bleibt die Wahrheit. Die Striche sind allein für
/// das Auge am Regal.
class HoneyStates {
  // ── Werkseinstellung ────────────────────────────────────────────
  //
  // Die Schlüssel sind und bleiben Konstanten: der Code verweist auf sie,
  // sie stehen in der Datenbank, und [empty] setzt der Dienst selbst.
  // Änderbar ist, was darum herum steht – Beschriftung, Reihenfolge, Striche,
  // Farbe –, und das kommt aus dem Verzeichnis.

  /// Frisch geschleudert – oder aus dem Melitherm. Derselbe Zustand.
  static const String extracted = 'geschleudert';

  /// Geimpft. Ab hier wird täglich gerührt, hier ruht nichts.
  static const String seeded = 'geimpft';

  /// Fertig gerührt und abfüllfertig sind dasselbe – seit Schema v15 ein
  /// einziger Haken, [readyToBottle]. Der Schlüssel bleibt stehen, weil er in
  /// Verlaufszeilen und in Sicherungen steht; [legacy] bildet ihn ab.
  static const String stirred = 'geruehrt';

  static const String readyToBottle = 'abfuellfertig';

  /// Leergeräumt. Kein Haken zum Antippen: das setzt der HoneyService selbst,
  /// sobald nichts mehr im Eimer ist. Deshalb steht dieser Zustand außerhalb
  /// der Kette und lässt sich nicht umsortieren – nur umbenennen.
  static const String empty = 'leer';

  /// Bestimmt für etwas anderes als Gläser – Met, Fassware, Verkauf im Eimer.
  /// Wofür genau, steht als Freitext in der Verlaufszeile.
  static const String otherUse = 'andere_nutzung';

  /// Kein Speisehonig mehr: Wassergehalt, HMF, Rückstände.
  static const String feedHoney = 'futterhonig';

  /// Die Kette, mit der die App ausgeliefert wird.
  static const List<String> defaultSteps = [
    extracted,
    seeded,
    readyToBottle,
  ];

  /// Die Zustände neben der Kette, in der Reihenfolge, in der sie hinter den
  /// Haken stehen. Kein Haken führt hinein und keiner heraus: [empty] setzt
  /// der Dienst selbst, die beiden anderen setzt der Imker von Hand.
  static const List<String> defaultAside = [empty, otherUse, feedHoney];

  static const Map<String, String> defaultLabels = {
    extracted: 'geschleudert / Melitherm',
    seeded: 'geimpft – täglich rühren',
    stirred: 'fertig gerührt',
    readyToBottle: 'fertig gerührt – abfüllfertig',
    empty: 'abgefüllt, leer',
    otherUse: 'nicht zum Abfüllen',
    feedHoney: 'Futter-/Backhonig',
  };

  static const Map<String, int> defaultColors = {
    extracted: 0xFF60a5fa, // blau – frisch, noch zu impfen
    seeded: 0xFFf59e0b, // gelb – wartet täglich auf mich
    stirred: 0xFF4ade80, // grün – auf gutem Weg (Altwert)
    readyToBottle: 0xFF22c55e, // grün – fertig
    empty: 0xFF8a8a94, // grau – erledigt
    otherUse: 0xFFa78bfa, // violett – geht einen anderen Weg
    feedHoney: 0xFFb08968, // braun – kein Speisehonig mehr
  };

  /// Was für die Zustände neben der Kette auf den Eimer kommt. Bei den Haken
  /// folgen die Striche aus der Hakenzahl, hier nicht: ein Buchstabe malt
  /// sich so schnell wie ein Strich und ist auf dem Deckel sofort zu lesen.
  static const Map<String, String> defaultMarks = {
    empty: '✕',
    otherUse: 'N',
    feedHoney: 'F',
  };

  /// Welche Schritte von Haus aus auf eine Arbeit warten.
  static const Set<String> defaultNeedsAttention = {extracted, seeded};

  /// Farbe für einen Schritt, den es in der Werkseinstellung nicht gibt.
  static const int fallbackColor = 0xFF8a8a94;

  // ── Was gerade gilt ─────────────────────────────────────────────

  static List<String> _steps = defaultSteps;
  static Map<String, CatalogEntry> _eintraege = const {};

  /// Das geladene Verzeichnis übernehmen. Ruft der PersonalizationService
  /// beim Start und nach jeder Änderung.
  ///
  /// Ein Verzeichnis ohne jeden Kettenschritt wäre eine unbenutzbare App,
  /// deshalb bleibt dann die Werkseinstellung stehen.
  static void apply(List<CatalogEntry> eintraege) {
    final sortiert = [...eintraege]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _eintraege = {for (final e in sortiert) e.key: e};
    final schritte = sortiert
        .where((e) => !e.archived && !isAside(e.key))
        .map((e) => e.key)
        .toList(growable: false);
    _steps = schritte.isEmpty ? defaultSteps : schritte;
  }

  /// Zurück auf die Werkseinstellung – für „Zurücksetzen" und für Tests.
  static void useDefaults() {
    _steps = defaultSteps;
    _eintraege = const {};
  }

  /// Die Haken, in der Reihenfolge der Arbeit.
  static List<String> get steps => _steps;

  /// Jeder Wert, den ein Eimer tragen kann: die Haken und die Abzweige.
  ///
  /// Die Abzweige stehen immer darin, auch wenn das Verzeichnis sie nicht
  /// kennt – sonst könnte der Dienst einen leergeräumten Eimer nicht mehr
  /// ablegen.
  static List<String> get all => [..._steps, ...defaultAside];

  /// Steht dieser Zustand neben der Kette?
  ///
  /// Dann wartet kein Haken mehr, und der Honig geht nicht in Gläser: er ist
  /// abgefüllt ([empty]) oder für etwas anderes bestimmt.
  static bool isAside(String state) => defaultAside.contains(state);

  static String labelOf(String state) {
    final schluessel = normalize(state);
    return _eintraege[schluessel]?.label ??
        defaultLabels[schluessel] ??
        schluessel;
  }

  /// Zustandswerte aus älteren Fassungen auf die heutige Kette abbilden.
  ///
  /// Die Migration auf Schema v6 schreibt die Datenbank einmalig um. Diese
  /// Abbildung ist der Gürtel dazu: taucht doch ein alter Wert auf – aus einer
  /// Sicherung, aus einem Gerät, das die Migration nie gesehen hat –, fällt er
  /// nicht als unbekannter Zustand durch.
  ///
  /// Dass `grob` und `fest` hier beide auf [extracted] zeigen, verliert die
  /// Information, DASS der Honig kristallin war. Genau deshalb setzt die
  /// Migration zusätzlich die Spalte `crystallization`; eine Abbildung von
  /// Zeichenkette auf Zeichenkette kann das nicht leisten.
  static const Map<String, String> legacy = {
    'frisch': extracted,
    'zu_impfen': extracted,
    'zu_ruehren': seeded,
    'grob': extracted,
    'fest': extracted,
    // Seit v15 ein Haken mit 'abfuellfertig'.
    stirred: readyToBottle,
  };

  /// Einen gespeicherten Wert auf einen heute gültigen bringen.
  ///
  /// Unbekanntes wird zum ersten Haken: lieber behaupten, es sei noch nichts
  /// getan, als Arbeit als erledigt ausgeben, die niemand getan hat.
  static String normalize(String state) {
    if (isAside(state) || _steps.contains(state)) return state;
    // Ein ausgeblendeter Schritt steht nicht mehr in der Kette, bleibt an
    // alten Eimern aber gültig und behält seine Beschriftung.
    if (_eintraege.containsKey(state)) return state;
    final abgebildet = legacy[state];
    if (abgebildet != null) return abgebildet;
    return _steps.first;
  }

  /// Wie viele Haken sitzen? 1 bis zur Länge der Kette.
  ///
  /// Der erste Haken sitzt immer – der Eimer existiert, weil geschleudert
  /// wurde. Ein Eimer neben der Kette zählt als voll abgehakt: an ihm wartet
  /// keine Arbeit mehr, und „1 von 3" wäre für einen fertig gerührten Eimer,
  /// der als Fassware weggeht, einfach falsch.
  static int ticksOf(String state) {
    final wert = normalize(state);
    if (isAside(wert)) return _steps.length;
    final i = _steps.indexOf(wert);
    return i < 0 ? 1 : i + 1;
  }

  /// Welcher Haken-Stand gilt, wenn bei [current] Haken das Kästchen
  /// [tapped] angetippt wird? Null heißt: alles bleibt, wie es ist.
  ///
  /// Die Regel in einem Satz: ein leeres Kästchen hakt alles bis dorthin mit
  /// an, ein gesetztes nimmt sich selbst und alles danach wieder weg. Beides
  /// folgt daraus, dass die Kette keine Lücken kennt – wer rührt, hat vorher
  /// geimpft. Kästchen 1 bleibt stehen: geschleudert ist der Honig, sonst
  /// gäbe es den Eimer nicht.
  ///
  /// Reine Rechnung, damit die Regel ohne Oberfläche prüfbar ist.
  static int? ticksAfterTap({required int current, required int tapped}) {
    if (tapped > current) return tapped;
    if (tapped <= 1) return null;
    return tapped - 1;
  }

  /// Der Zustand, der zu `anzahl` Haken gehört; 1 ist der erste Haken.
  ///
  /// Unter 1 gibt es nichts, deshalb die Klammer: Haken 1 lässt sich nicht
  /// abhaken.
  static String stateForTicks(int anzahl) =>
      _steps[anzahl.clamp(1, _steps.length) - 1];

  /// Ist `schritt` erledigt, wenn der Eimer auf `state` steht?
  static bool isDone(String state, String schritt) =>
      ticksOf(state) >= ticksOf(schritt);

  /// Der nächste Schritt, null am Ende der Kette.
  ///
  /// Nach dem letzten Haken kommt nichts mehr zum Anhaken: was folgt, ist das
  /// Abfüllen, und [empty] setzt der Dienst selbst.
  static String? next(String state) {
    final i = _steps.indexOf(normalize(state));
    if (i < 0 || i + 1 >= _steps.length) return null;
    return _steps[i + 1];
  }

  /// Wartet dieser Zustand auf eine Arbeit von mir?
  ///
  /// Von Haus aus: [extracted] heißt „noch zu impfen", [seeded] heißt „täglich
  /// rühren" – und das bleibt Arbeit, bis der nächste Haken sitzt.
  static bool needsAttention(String state) {
    final wert = normalize(state);
    return _eintraege[wert]?.needsAttention ??
        defaultNeedsAttention.contains(wert);
  }

  /// Striche für das handgemalte Kästchen auf dem Eimer.
  ///
  /// Ohne eigene Angabe im Verzeichnis: ein Strich je erledigtem Haken. Damit
  /// wachsen die Striche von selbst mit der Kette, auch bei einem Schritt, den
  /// du erst hinzugefügt hast – und der abfüllfertige Eimer trägt die drei
  /// Striche, die heute schon auf ihm stehen.
  static String strokeHint(String state) {
    final wert = normalize(state);
    final eigene = _eintraege[wert]?.marks;
    if (eigene != null) return eigene;
    if (isAside(wert)) return defaultMarks[wert] ?? '';
    return '|' * ticksOf(wert);
  }

  /// Farbe zur Anzeige, als ARGB-Wert. Bewusst eine Zahl statt `Color`.
  static int colorOf(String state) {
    final wert = normalize(state);
    return _eintraege[wert]?.color ??
        defaultColors[wert] ??
        fallbackColor;
  }
}

/// Grob kristalliner und kandierter Honig.
///
/// Kein Arbeitsschritt, sondern ein Zustand, der dazwischenkommt – deshalb
/// eine Markierung neben der Hakenliste und kein Haken in der Kette. Der Weg
/// zurück ist das Melitherm: danach ist der Honig im selben Zustand wie frisch
/// geschleuderter, also wieder auf dem ersten Haken.
///
/// Bewusst nicht auf den Eimer gemalt: kandierten Honig sieht man durch den
/// Eimer, dafür braucht es keinen Strich.
class HoneyCrystallization {
  static const String coarse = 'grob';
  static const String solid = 'fest';

  static const List<String> defaultAll = [coarse, solid];

  static const Map<String, String> defaultLabels = {
    coarse: 'grob kristallin',
    solid: 'kandiert / fest',
  };

  /// Rot, wie die Abzweige vorher: da ist etwas schiefgegangen.
  static const int defaultColor = 0xFFff6b7a;

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.honeyCrystallization,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String value) => catalog.labelOf(value);

  static bool isKnown(String value) => catalog.isKnown(value);

  static int colorOf(String value) => catalog.colorOf(value) ?? defaultColor;
}

/// Ab welchem Rest ein Eimer als leer durchgeht.
///
/// Der Anlass, in seinen Worten: „Wenn ich etwas weniger Gläser als Kilo im
/// Eimer sind rausbekommen, weil der Eimer mit gewogen wurde und ich auch
/// immer eine Rückstellprobe habe, ist der Eimer trotzdem leer." Die Einwaage
/// enthält also Tara, und ein Löffel geht ins Glas im Regal – beides kommt
/// nie in ein Verkaufsglas.
///
/// Gerechnet wird in Kilogramm und nicht in Prozent: Ein Hobbock wiegt leer
/// ungefähr ein Kilo, ob 10 kg oder 25 kg hineingehen. Die Zahl ist
/// einstellbar wie die Wärmeschrank-Stunden – sie entscheidet nur, ob der
/// Haken im Abfüll-Dialog **vorbelegt** ist; gesetzt wird er vom Imker.
/// Gerechnet wird in Gramm wie bei den Glasgrößen – so ist die Einstellung
/// eine ganze Zahl und die Zeile in den Einstellungen dieselbe wie bei den
/// Wärmeschrank-Stunden.
class BucketRemainder {
  /// Ein Kilo Tara plus eine halbe Rückstellprobe.
  static const int defaultG = 1500;

  static int _g = defaultG;

  /// Die eingestellte Grenze in Gramm, siehe [AppNumbers]. Von Haus aus 1500.
  static int get grams => _g;

  /// Dieselbe Grenze in Kilogramm – damit rechnet der Eimer.
  static double get kg => _g / 1000;

  /// Die Einstellung übernehmen. Unbrauchbares fällt auf die Vorgabe zurück:
  /// Eine Grenze von null wäre keine, und eine von 50 kg erklärte jeden
  /// vollen Eimer für leer.
  static void apply(double? value) {
    if (value == null || value.isNaN) {
      _g = defaultG;
      return;
    }
    final gerundet = value.round();
    _g = (gerundet < 1 || gerundet > 25000) ? defaultG : gerundet;
  }

  static void useDefaults() => _g = defaultG;

  /// Sieht dieser Rest nach Tara und Rückstellprobe aus?
  ///
  /// Nur das – eine Vermutung für die Vorbelegung des Hakens. Ein Rest von
  /// null ist keiner: da ist der Eimer von sich aus leer, und es gibt nichts
  /// zu buchen.
  static bool looksLikeTare(double restKg) => restKg > 0 && restKg <= kg;
}

/// Die Wärmeschrank-Uhr eines Eimers.
///
/// Ein reiner Wert ohne Datenbankzugriff, damit die Rechnung ohne Gerät
/// prüfbar bleibt. Gespeichert wird nur, WANN der Eimer hineingestellt wurde –
/// als Ereigniszeile im Eimer-Verlauf. Fälligkeit und Restzeit ergeben sich
/// daraus.
///
/// Die Uhr hängt ausdrücklich nicht an der Hakenliste: ein Haken beschreibt
/// den Honig und heißt nicht, dass der Eimer im Schrank steht. Gestartet wird
/// sie von Hand.
class HoneyWarmer {
  /// Beim ersten Mal braucht ein Eimer 48 Stunden.
  static const int defaultFirstHours = 48;

  /// War er schon einmal drin, genügen 24.
  static const int defaultRepeatHours = 24;

  /// Ab hier steht er zu lange drin.
  ///
  /// Ideal sind 35–38 °C, und 40 °C sollen nie überschritten werden – darüber
  /// gehen Diastase und Invertase kaputt. Üblich ist ein Tag, bei großen oder
  /// stark kristallisierten Eimern 36–48 h. 72 h lässt den großen Eimer in
  /// Ruhe und fängt das Vergessen ab: bei 40 °C über mehrere Tage reißt der
  /// HMF die Grenzwerte.
  static const int defaultMaxHours = 72;

  static int _firstHours = defaultFirstHours;
  static int _repeatHours = defaultRepeatHours;
  static int _maxHours = defaultMaxHours;

  /// Die eingestellten Stunden, siehe [AppNumbers]. Von Haus aus 48, 24, 72.
  static int get firstHours => _firstHours;
  static int get repeatHours => _repeatHours;
  static int get maxHours => _maxHours;

  /// Die Einstellung übernehmen. Unbrauchbares fällt auf die Vorgabe zurück –
  /// eine Uhr mit null Stunden wäre keine.
  static void apply({
    double? firstHours,
    double? repeatHours,
    double? maxHours,
  }) {
    _firstHours = _stunden(firstHours, defaultFirstHours);
    _repeatHours = _stunden(repeatHours, defaultRepeatHours);
    _maxHours = _stunden(maxHours, defaultMaxHours);
  }

  static void useDefaults() {
    _firstHours = defaultFirstHours;
    _repeatHours = defaultRepeatHours;
    _maxHours = defaultMaxHours;
  }

  static int _stunden(double? wert, int vorgabe) {
    if (wert == null || wert.isNaN) return vorgabe;
    final gerundet = wert.round();
    return (gerundet < 1 || gerundet > 500) ? vorgabe : gerundet;
  }

  /// Wann der Eimer hineingestellt wurde.
  final DateTime startedAt;

  /// Wie lange er diesmal braucht – [firstHours] oder [repeatHours].
  final int requiredHours;

  const HoneyWarmer({required this.startedAt, required this.requiredHours});

  /// Die Stundenzahl für den nächsten Durchgang.
  ///
  /// `wasInBefore` kommt aus dem Eimer-Verlauf: stand der Eimer schon einmal
  /// im Schrank, ist er durchgewärmt und braucht weniger.
  static int hoursFor({required bool wasInBefore}) =>
      wasInBefore ? repeatHours : firstHours;

  /// Die laufende Uhr eines Eimers, aus seinem Verlauf gelesen.
  ///
  /// Null heißt: es läuft keine – entweder stand der Eimer noch nie im
  /// Schrank, oder er ist wieder heraus. Gespeichert sind nur die beiden
  /// Zeilen `waermeschrank_ein` und `_aus`; alles andere ergibt sich daraus,
  /// deshalb braucht die Uhr keine Spalte.
  ///
  /// Die Stundenzahl kommt aus der Notiz der Zeile („36 h"). Dort stand sie
  /// schon immer, damit der Verlauf lesbar bleibt – jetzt ist sie auch die
  /// Wahrheit, denn seit die Dauer beim Einstellen eingegeben werden kann,
  /// lässt sie sich nicht mehr nachrechnen. Alte Zeilen ohne lesbare Notiz
  /// fallen auf [hoursFor] zurück: für sie war die Rechnung richtig.
  ///
  /// Reine Rechnung ohne Datenbank: dieselben Zeilen ergeben immer dieselbe
  /// Uhr.
  static HoneyWarmer? fromEvents(List<HoneyBucketEventModel> events) {
    HoneyBucketEventModel? ein;
    for (final e in events) {
      if (e.kind != HoneyEventKinds.warmerIn) continue;
      if (ein == null || e.date.isAfter(ein.date)) ein = e;
    }
    if (ein == null) return null;

    final hinein = ein.date;
    // Nach dem Herausnehmen läuft keine Uhr mehr.
    final wiederHeraus = events.any((e) =>
        e.kind == HoneyEventKinds.warmerOut && !e.date.isBefore(hinein));
    if (wiederHeraus) return null;

    final schonEinmal = events.any((e) =>
        e.kind == HoneyEventKinds.warmerOut && e.date.isBefore(hinein));
    return HoneyWarmer(
      startedAt: hinein,
      requiredHours: hoursFromNote(ein.note) ??
          hoursFor(wasInBefore: schonEinmal),
    );
  }

  /// Ist das eine Wärmeschrankdauer? Null heißt nein.
  ///
  /// Unter einer Stunde und über 500 ist keine Dauer, sondern ein Tippfehler.
  /// Dieselbe Grenze gilt für die Eingabe im Einstell-Bogen und für die Zahl,
  /// die später aus der Notiz gelesen wird – darum steht sie nur hier.
  static int? validHours(int? hours) {
    if (hours == null || hours < 1 || hours > 500) return null;
    return hours;
  }

  /// Die Stundenzahl aus der Notiz einer Einstell-Zeile – „36 h" ergibt 36.
  ///
  /// Null heißt: da stand keine Zahl, die eine Uhr sein könnte.
  static int? hoursFromNote(String? note) {
    final treffer = RegExp(r'^\s*(\d+)\s*h\s*$').firstMatch(note ?? '');
    if (treffer == null) return null;
    return validHours(int.tryParse(treffer.group(1)!));
  }

  /// Stand der Eimer schon einmal im Wärmeschrank? Entscheidet über die
  /// Stundenzahl des nächsten Durchgangs.
  static bool wasInBeforeFrom(List<HoneyBucketEventModel> events) =>
      events.any((e) => e.kind == HoneyEventKinds.warmerOut);

  /// Wann er fertig ist.
  DateTime get dueAt => startedAt.add(Duration(hours: requiredHours));

  /// Wann er zu lange drinsteht.
  ///
  /// Gerechnet wird ab dem Hineinstellen und gegen [maxHours] – nicht gegen
  /// [requiredHours]: „fertig" und „zu lange" sind zwei verschiedene
  /// Zeitpunkte, und der zweite schützt den Honig.
  DateTime get tooLongAt => startedAt.add(Duration(hours: maxHours));

  /// Steht er zu lange drin? Bei einer Höchstdauer unter der Fertigzeit
  /// käme die Warnung vor dem „fertig" – unsinnig, aber nicht falsch: dann
  /// hat der Imker sie selbst so eingestellt.
  bool isTooLong(DateTime now) => !now.isBefore(tooLongAt);

  /// Wie lange er schon drin steht.
  Duration elapsed(DateTime now) => now.difference(startedAt);

  /// Wie lange noch – negativ, wenn er überfällig ist.
  Duration remaining(DateTime now) => dueAt.difference(now);

  bool isDue(DateTime now) => !now.isBefore(dueAt);

  /// „noch 34 h", „noch 45 min", „seit 3 h fällig".
  ///
  /// Stunden und Minuten, keine Tage: eine 48-Stunden-Uhr in Tagen zu lesen
  /// hilft am Wärmeschrank niemandem.
  String readableRemaining(DateTime now) {
    if (isDue(now)) {
      final ueber = -remaining(now).inMinutes;
      return ueber < 60 ? 'fällig' : 'seit ${ueber ~/ 60} h fällig';
    }
    final rest = remaining(now);
    if (rest.inMinutes < 60) return 'noch ${rest.inMinutes} min';
    return 'noch ${rest.inHours} h';
  }

  /// „einem Tag", „3 Tagen", „30 Stunden" – im Dativ, für „seit …".
  ///
  /// Hier doch in Tagen, anders als in [readableRemaining]: Diese Zahl steht
  /// in der Meldung „steht seit 3 Tagen im Wärmeschrank", und die liest der
  /// Imker nicht am Schrank, sondern irgendwo anders. „seit 72 Stunden" muss
  /// man dort erst umrechnen.
  static String readableDuration(int hours) {
    if (hours % 24 == 0 && hours >= 24) {
      final tage = hours ~/ 24;
      return tage == 1 ? 'einem Tag' : '$tage Tagen';
    }
    return hours == 1 ? 'einer Stunde' : '$hours Stunden';
  }
}
