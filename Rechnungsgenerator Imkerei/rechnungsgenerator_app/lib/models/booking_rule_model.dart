import 'package:uuid/uuid.dart';

import 'catalog_entry_model.dart';
import 'stock_item_model.dart';
import 'stock_movement_model.dart';

/// Imkerei: Eine Zeile der Buchungsregeln – was bei einer Handlung aus dem
/// Lager geht oder hineinkommt.
///
/// **Es gibt keine eingebauten Regeln mehr.** Vorher kannte der Code vier
/// feste Rollen – Leergut, Etikett, Gewährverschluss, freier Posten – und
/// das gefüllte Glas stand überhaupt nicht in der Vorgabe, sondern fest im
/// Programm. Wer Etiketten nicht nach Sorte führt, konnte das nicht
/// einstellen; es war eine Entscheidung des Codes über eine Imkerei, die
/// er nicht kennt.
///
/// Jetzt ist jede dieser Zeilen eine Zeile wie jede andere, und die
/// Werkseinstellung ist nur noch ein Vorschlag, den man ändert.
///
/// Eine Zeile zeigt entweder auf einen **festen Posten** oder auf eine
/// **Warengruppe**. Bei der Warengruppe sagen zwei Haken, was der Vorgang
/// beisteuert:
///
/// * [matchSize] – „nimm die Größe aus dem Vorgang". Beim Abfüllen in
///   500-g-Gläser also das 500-g-Leergut.
/// * [matchVariety] – „nimm die Sorte aus dem Vorgang". Beim Abfüllen von
///   Sommerblüte also das Sommerblüten-Etikett. **Ohne** diesen Haken
///   gilt das Etikett für jeden Honig.
///
/// Eine Handlung, die weder Größe noch Sorte kennt – „Kerzen ziehen" etwa –
/// lässt beide Haken aus. **Und umgekehrt entscheiden die Haken, wonach
/// gefragt wird:** Verlangt keine Zeile einer Handlung eine Größe, fragt
/// „Handlung ausführen" auch nicht danach. So steht die Frage an einer
/// Stelle und nicht zweimal, und eine Handlung braucht kein eigenes Feld
/// dafür, das mit ihren Zeilen aus dem Takt geraten könnte.
///
/// So steht die Zeile auch da, wenn es den Posten noch gar nicht gibt –
/// und der Dialog kann sagen, was fehlt, statt es zu verschweigen.
class BookingRuleModel {
  final String id;

  /// Zu welcher Handlung die Zeile gehört, siehe [BookingActions].
  final String action;

  /// Für welche Glasgröße die Zeile gilt – **`null` heißt: für jede**.
  ///
  /// Eine Zeile ohne Größe ist der Weg, etwas einmal festzulegen statt je
  /// Größe: Das gefüllte Glas entsteht bei jedem Abfüllen, egal wie groß.
  /// Wer es für eine Größe anders will, schreibt daneben eine Zeile mit
  /// Größe.
  final int? scopeSizeG;

  /// Zielt die Zeile auf einen festen Posten oder auf eine Warengruppe?
  /// Siehe [BookingTargets].
  final String targetKind;

  /// Der feste Lagerposten – nur bei [BookingTargets.item] gesetzt.
  ///
  /// Ohne Fremdschlüssel in der Tabelle, mit Absicht: ein gelöschter Posten
  /// soll die Zeile sichtbar kaputt machen („Posten gelöscht") und nicht
  /// stillschweigend aus der Regel verschwinden.
  final String? itemId;

  /// Die Warengruppe – nur bei [BookingTargets.category] gesetzt.
  final String? category;

  /// Die Größe aus dem Vorgang übernehmen? Nur bei einer Warengruppe.
  final bool matchSize;

  /// Die Sorte aus dem Vorgang übernehmen? Nur bei einer Warengruppe.
  final bool matchVariety;

  /// Wieviel je Einheit des Vorgangs gebucht wird – je Glas beim Abfüllen.
  ///
  /// In der Regel 1. Zwei, wenn Vorder- und Rückenschild einzeln geführt
  /// werden; ein Zwölftel, wenn ein Karton zwölf Gläser fasst – deshalb
  /// eine Kommazahl und keine ganze.
  final double quantity;

  /// Zugang statt Abgang?
  final bool isInbound;

  /// Ist das die Ware, die bei der Handlung **entsteht**?
  ///
  /// Beim Abfüllen das gefüllte Glas. Der Eimer merkt sich diesen Posten,
  /// damit später am Eimer steht, wohin sein Honig gegangen ist – dafür
  /// muss eine Zeile sagen, welche von mehreren Zugangszeilen gemeint ist.
  /// Ein Abgang kann das nicht sein; [isComplete] besteht darauf.
  final bool isTarget;

  /// Mit welchem Buchungsgrund gebucht wird.
  ///
  /// `null` heißt: der Grund, den die Handlung mitbringt – beim Abfüllen
  /// also „Abfüllung". Wer den Schwund beim Abfüllen getrennt sehen will,
  /// setzt hier „Schwund" und findet ihn im Lager wieder.
  final String? reason;

  final int sortOrder;

  final DateTime createdAt;

  const BookingRuleModel({
    required this.id,
    required this.action,
    this.scopeSizeG,
    required this.targetKind,
    this.itemId,
    this.category,
    this.matchSize = false,
    this.matchVariety = false,
    this.quantity = 1,
    this.isInbound = false,
    this.isTarget = false,
    this.reason,
    this.sortOrder = 0,
    required this.createdAt,
  });

  /// Steht hier ein fester Posten – oder eine Warengruppe, die der Vorgang
  /// erst auflöst?
  bool get isItem => targetKind == BookingTargets.item;

  /// Gilt die Zeile für diese Größe?
  bool appliesTo(int? sizeG) => scopeSizeG == null || scopeSizeG == sizeG;

  /// Wieviel bei [units] Einheiten gebucht wird.
  double quantityFor(int units) => units * quantity;

  /// Passt dieser Posten zu dieser Zeile?
  ///
  /// [sizeG] und [variety] bringt der Vorgang mit. Fehlt, was ein Haken
  /// verlangt, passt **nichts** – lieber eine Zeile, die „fehlt" sagt, als
  /// eine, die irgendeinen Posten trifft.
  bool matches(
    StockItemModel posten, {
    int? sizeG,
    String? variety,
  }) {
    if (isItem) return posten.id == itemId;
    if (posten.category != category) return false;
    if (matchSize && (sizeG == null || posten.jarSizeG != sizeG)) return false;
    if (matchVariety && (variety == null || posten.variety != variety)) {
      return false;
    }
    return true;
  }

  /// Taugt die Zeile zum Buchen?
  ///
  /// Ein fester Posten ohne Posten tut es nicht – so eine Zeile entsteht,
  /// wenn der Posten gelöscht wurde. Eine Warengruppe ohne Gruppe ebenso.
  /// Und eine Ware, die bei einem **Abgang** entstehen soll, ist ein
  /// Widerspruch.
  bool get isComplete {
    if (quantity <= 0) return false;
    if (isTarget && !isInbound) return false;
    return isItem ? (itemId ?? '').isNotEmpty : (category ?? '').isNotEmpty;
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'action': action,
    'scope_size_g': scopeSizeG,
    'target_kind': targetKind,
    'item_id': itemId,
    'category': category,
    'match_size': matchSize ? 1 : 0,
    'match_variety': matchVariety ? 1 : 0,
    'quantity': quantity,
    'is_inbound': isInbound ? 1 : 0,
    'is_target': isTarget ? 1 : 0,
    'reason': reason,
    'sort_order': sortOrder,
    'created_at': createdAt.toIso8601String(),
  };

  factory BookingRuleModel.fromMap(Map<String, dynamic> m) => BookingRuleModel(
    id: m['id'] as String,
    action: (m['action'] as String?) ?? BookingActions.bottling,
    scopeSizeG: (m['scope_size_g'] as num?)?.toInt(),
    targetKind: (m['target_kind'] as String?) ?? BookingTargets.item,
    itemId: m['item_id'] as String?,
    category: m['category'] as String?,
    matchSize: (m['match_size'] as num?)?.toInt() == 1,
    matchVariety: (m['match_variety'] as num?)?.toInt() == 1,
    // Eine fehlende Menge als 1 lesen und nicht als 0: eine Zeile ohne
    // Menge ist ein Versehen, und 0 würde sie stillschweigend wirkungslos
    // machen.
    quantity: (m['quantity'] as num?)?.toDouble() ?? 1,
    isInbound: (m['is_inbound'] as num?)?.toInt() == 1,
    isTarget: (m['is_target'] as num?)?.toInt() == 1,
    reason: m['reason'] as String?,
    sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
    createdAt: m['created_at'] == null
        ? DateTime.now()
        : DateTime.parse(m['created_at'] as String),
  );

  BookingRuleModel copyWith({
    String? id,
    String? action,
    int? scopeSizeG,
    bool clearScopeSizeG = false,
    String? targetKind,
    String? itemId,
    bool clearItemId = false,
    String? category,
    bool clearCategory = false,
    bool? matchSize,
    bool? matchVariety,
    double? quantity,
    bool? isInbound,
    bool? isTarget,
    String? reason,
    bool clearReason = false,
    int? sortOrder,
    DateTime? createdAt,
  }) => BookingRuleModel(
    id: id ?? this.id,
    action: action ?? this.action,
    scopeSizeG: clearScopeSizeG ? null : (scopeSizeG ?? this.scopeSizeG),
    targetKind: targetKind ?? this.targetKind,
    itemId: clearItemId ? null : (itemId ?? this.itemId),
    category: clearCategory ? null : (category ?? this.category),
    matchSize: matchSize ?? this.matchSize,
    matchVariety: matchVariety ?? this.matchVariety,
    quantity: quantity ?? this.quantity,
    isInbound: isInbound ?? this.isInbound,
    isTarget: isTarget ?? this.isTarget,
    reason: clearReason ? null : (reason ?? this.reason),
    sortOrder: sortOrder ?? this.sortOrder,
    createdAt: createdAt ?? this.createdAt,
  );

  @override
  String toString() =>
      'BookingRuleModel($action/${scopeSizeG ?? 'alle'}, '
      '${isItem ? 'Posten $itemId' : 'Gruppe $category'}'
      '${matchSize ? '+Größe' : ''}${matchVariety ? '+Sorte' : ''}, '
      '${isInbound ? '+' : '−'}$quantity)';
}

/// Wobei gebucht wird – ein Verzeichnis wie die Buchungsgründe.
///
/// Ausgeliefert wird eine Handlung, das Abfüllen. Eigene kommen über
/// „Verzeichnisse" dazu: Wachs einschmelzen, Kerzen ziehen, Mittelwände
/// gießen – was in dieser Imkerei anfällt, weiß der Imker und nicht der
/// Code. Jede Handlung trägt ihre eigenen Buchungsregeln, und ausgeführt
/// wird sie unter „Handlung ausführen" im Lager.
class BookingActions {
  /// Honig aus dem Eimer in Gläser füllen.
  ///
  /// Die eine Handlung mit festem Ort: Sie braucht einen Eimer, aus dem der
  /// Honig kommt, und läuft darum am Eimer und nicht im Lager.
  static const String bottling = 'abfuellen';

  static const List<String> defaultAll = [bottling];

  static const Map<String, String> defaultLabels = {bottling: 'Abfüllen'};

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.bookingAction,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String action) => catalog.labelOf(action);

  /// Der Buchungsgrund, mit dem eine Handlung bucht, wenn die Zeile keinen
  /// eigenen nennt.
  ///
  /// Beim Abfüllen ist das die Abfüllung – ein Grund, der in beide
  /// Richtungen zählt. Jede andere Handlung bekommt den Grund, der zu ihrer
  /// Richtung passt: Was entsteht, ist Herstellung („Zugang"), was
  /// draufgeht, ist Verbrauch. Das ist nicht geraten, sondern die
  /// Bedeutung, die diese beiden Gründe ohnehin tragen – und wer es
  /// genauer will, setzt an der Zeile einen eigenen Grund.
  static String defaultReason(String action, {required bool isInbound}) =>
      action == bottling
      ? StockReasons.bottling
      : (isInbound ? StockReasons.purchase : StockReasons.consumption);
}

/// Die Werkseinstellung: ein Vorschlag, kein Gesetz.
///
/// Alles hier lässt sich ändern und löschen – das ist der ganze Zweck des
/// Umbaus. Was früher im Code stand, steht jetzt als Zeile in der
/// Datenbank, und diese Klasse sagt nur, wie die erste Fassung aussieht.
class BookingDefaults {
  /// Das gefüllte Glas, das beim Abfüllen entsteht.
  ///
  /// **Ohne Größe** – gilt also für jedes Abfüllen, in jede Größe. Vorher
  /// war das keine Zeile, sondern eine Annahme im Programm; wer sein
  /// Honigglas anders führt, hatte keine Handhabe.
  ///
  /// Mit Sorte: Ein Eimer Sommerblüte soll nicht in den Raps-Posten
  /// laufen. Das ist die eine Stelle, an der die Sorte wirklich zählt.
  static BookingRuleModel target() => BookingRuleModel(
    id: const Uuid().v4(),
    action: BookingActions.bottling,
    targetKind: BookingTargets.category,
    category: StockCategories.honey,
    matchSize: true,
    matchVariety: true,
    isInbound: true,
    isTarget: true,
    sortOrder: 0,
    createdAt: DateTime.now(),
  );

  /// Was je Glas dieser Größe abgeht: Leergut, Etikett, Verschluss.
  ///
  /// **Das Etikett ohne Sorte.** Ein Etikett hängt in den meisten
  /// Imkereien an der Größe, nicht am Honig – wer Sortenetiketten
  /// bedruckt, setzt den Haken selbst.
  static List<BookingRuleModel> forSize(int sizeG) => [
    _abgang(sizeG, StockCategories.jars, 1),
    _abgang(sizeG, StockCategories.labels, 2),
    _abgang(sizeG, StockCategories.seals, 3),
  ];

  static BookingRuleModel _abgang(int sizeG, String gruppe, int reihe) =>
      BookingRuleModel(
        id: const Uuid().v4(),
        action: BookingActions.bottling,
        scopeSizeG: sizeG,
        targetKind: BookingTargets.category,
        category: gruppe,
        matchSize: true,
        sortOrder: reihe,
        createdAt: DateTime.now(),
      );
}

/// Worauf eine Zeile zielt.
class BookingTargets {
  /// Genau dieser eine Lagerposten – Kartons, Spannringe, was sonst noch
  /// draufgeht.
  static const String item = 'posten';

  /// Irgendein Posten dieser Warengruppe; welcher, sagen die beiden Haken
  /// und der Vorgang.
  static const String category = 'gruppe';

  static const List<String> all = [category, item];

  static String labelOf(String kind) =>
      kind == item ? 'Fester Posten' : 'Warengruppe';
}
