import 'catalog_entry_model.dart';
import 'hive_action_model.dart';

/// Imkerei: Eine Lagerbewegung – Zugang, Abgang oder Korrektur.
///
/// [quantity] ist vorzeichenbehaftet: positiv bei Zugang, negativ bei Abgang.
/// Der Bestand eines Postens ist damit schlicht die Summe seiner Bewegungen,
/// ohne Fallunterscheidung in der Abfrage.
class StockMovementModel {
  final String id;
  final String itemId;
  final DateTime date;

  /// Vorzeichenbehaftete Menge in der Einheit des Postens.
  final double quantity;

  /// Siehe [StockReasons].
  final String reason;

  /// Der Ort, an dem diese Menge zu- oder abgegangen ist — der Ortsname aus
  /// `places`, wie am Eimer (`honey_buckets.location`).
  ///
  /// **Daraus ergibt sich der Bestand je Ort**, als Summe der Buchungen
  /// eines Ortes. Darum steht er hier und nicht als Zahl an einer
  /// Ortszeile: eine gespeicherte Menge je Ort wäre eine zweite Wahrheit,
  /// die beim ersten vergessenen Nachtragen auseinanderläuft.
  ///
  /// Null bei allem, was vor Schema v28 gebucht wurde, und bei Buchungen,
  /// bei denen kein Ort angegeben wurde. Das bleibt sichtbar als „ohne
  /// Ort" und wird nicht auf einen Ort geraten.
  final String? place;

  final String? note;

  /// Maßnahme, aus der die Bewegung entstanden ist (Ernte, Fütterung,
  /// Behandlung). Null bei von Hand erfassten Bewegungen.
  final String? hiveActionId;

  /// Rechnung, über die der Abgang verkauft wurde.
  final String? invoiceId;

  /// Einkauf, aus dem der Zugang kam. Die Posten eines Einkaufs *sind* diese
  /// Buchungen – siehe `PurchaseModel`.
  final String? purchaseId;

  /// Abfüllung, aus der die Buchung entstand – die Verlaufszeile am Eimer.
  ///
  /// Damit lässt sich eine Abfüllung zurückdrehen, ohne im Lager zu raten.
  /// Null bei allem, was nicht aus einer Abfüllung kommt – und bei
  /// Abfüllungen, die vor Schema v18 gebucht wurden.
  final String? honeyEventId;

  /// Merkzettel, der ohne Rechnung abgehakt wurde und dabei seine Gläser
  /// ausgebucht hat.
  ///
  /// Der Direktverkauf an der Tür: Geld in die Hand, kein Beleg. Damit der
  /// Haken wieder weggehen kann und die Gläser zurückkommen, muss die
  /// Buchung sagen, zu welchem Merkzettel sie gehört – über die Notiz zu
  /// raten wäre an zwei gleichen Bestellungen desselben Tages nicht zu
  /// unterscheiden. Null bei allem, was nicht aus einem abgehakten
  /// Merkzettel kommt.
  final String? orderId;

  /// Kunde, an den die Ware abgegeben wurde.
  ///
  /// Für den Abgang ohne Beleg: ein Kasten Gläser an den Hofladen, zwei
  /// Eimer an den Kollegen. Ohne das stünde der Name in der Notiz, und
  /// beim Umbenennen des Kunden liefe er auseinander.
  ///
  /// Null bei allem, was nicht an jemanden ging — Schwund, Eigenbedarf,
  /// Verbrauch — und bei Abgängen, die vor Schema v26 gebucht wurden. Wer
  /// über eine Rechnung oder einen Merkzettel abgeht, hat seinen Kunden
  /// dort stehen: siehe [invoiceId] und [orderId].
  final String? customerId;

  /// Die Umlagerung, zu der diese Zeile gehört — beide Hälften tragen
  /// dieselbe Kennung.
  ///
  /// Eine Umlagerung ist ein Abgang **und** ein Zugang über dieselbe Menge.
  /// Ohne diese Kennung ließe sich eine Hälfte einzeln löschen, und dann
  /// hätte sich der Gesamtbestand geändert, obwohl nur etwas umgestellt
  /// wurde. Mit ihr geht die Umlagerung ganz oder nicht.
  ///
  /// Null bei allem, was keine Umlagerung ist.
  final String? transferId;

  /// Preis je Einheit, brutto, wie auf der Rechnung des Händlers. Nur bei
  /// einem Einkauf gesetzt: eine Ernte hat keinen Einkaufspreis.
  final double? unitCost;

  final DateTime createdAt;

  const StockMovementModel({
    required this.id,
    required this.itemId,
    required this.date,
    required this.quantity,
    required this.reason,
    this.place,
    this.note,
    this.hiveActionId,
    this.invoiceId,
    this.purchaseId,
    this.honeyEventId,
    this.orderId,
    this.customerId,
    this.transferId,
    this.unitCost,
    required this.createdAt,
  });

  bool get isInbound => quantity > 0;

  /// Eine Hälfte einer Umlagerung? Dann gehört die andere dazu.
  bool get isTransfer => transferId != null;

  String get reasonLabel => StockReasons.labelOf(reason);

  /// Stammt die Bewegung aus einer Maßnahme, einer Rechnung, einem Einkauf,
  /// einer Abfüllung oder einem abgehakten Merkzettel? Solche Buchungen
  /// gehören zu ihrem Ursprung und werden dort geändert, nicht im Lager –
  /// sonst liefen Beleg und Bestand auseinander.
  bool get isLinked =>
      hiveActionId != null ||
      invoiceId != null ||
      purchaseId != null ||
      honeyEventId != null ||
      orderId != null;

  /// Die Zeilensumme im Einkauf: Menge mal Preis je Einheit, brutto. Null,
  /// wenn kein Preis dransteht.
  ///
  /// Mit dem Betrag der Menge gerechnet, nicht mit dem Vorzeichen: ein
  /// Zugang ist positiv, aber eine Rückgabe wäre negativ – und ein
  /// negativer Betrag ist etwas anderes als eine Zeile über 0 €.
  double? get lineTotal =>
      unitCost == null ? null : quantity.abs() * unitCost!;

  Map<String, dynamic> toMap() => {
        'id': id,
        'item_id': itemId,
        'date': date.toIso8601String(),
        'quantity': quantity,
        'reason': reason,
        'place': place,
        'note': note,
        'hive_action_id': hiveActionId,
        'invoice_id': invoiceId,
        'purchase_id': purchaseId,
        'honey_event_id': honeyEventId,
        'order_id': orderId,
        'customer_id': customerId,
        'transfer_id': transferId,
        'unit_cost': unitCost,
        'created_at': createdAt.toIso8601String(),
      };

  factory StockMovementModel.fromMap(Map<String, dynamic> m) =>
      StockMovementModel(
        id: m['id'] as String,
        itemId: m['item_id'] as String,
        date: DateTime.parse(m['date'] as String),
        quantity: (m['quantity'] as num?)?.toDouble() ?? 0,
        reason: (m['reason'] as String?) ?? StockReasons.correction,
        // Leerer Text ist kein Ort: Eine Spalte, in der '' steht, soll sich
        // nicht anders verhalten als eine, die fehlt.
        place: _ortOderNull(m['place'] as String?),
        note: m['note'] as String?,
        hiveActionId: m['hive_action_id'] as String?,
        invoiceId: m['invoice_id'] as String?,
        purchaseId: m['purchase_id'] as String?,
        honeyEventId: m['honey_event_id'] as String?,
        orderId: m['order_id'] as String?,
        customerId: m['customer_id'] as String?,
        transferId: m['transfer_id'] as String?,
        unitCost: (m['unit_cost'] as num?)?.toDouble(),
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  /// Ein Ortsname ohne Inhalt ist keiner.
  static String? _ortOderNull(String? wert) {
    final sauber = (wert ?? '').trim();
    return sauber.isEmpty ? null : sauber;
  }

  StockMovementModel copyWith({
    String? id,
    String? itemId,
    DateTime? date,
    double? quantity,
    String? reason,
    String? place,
    String? note,
    String? hiveActionId,
    String? invoiceId,
    String? purchaseId,
    String? honeyEventId,
    String? orderId,
    String? customerId,
    String? transferId,
    double? unitCost,
    DateTime? createdAt,
  }) =>
      StockMovementModel(
        id: id ?? this.id,
        itemId: itemId ?? this.itemId,
        date: date ?? this.date,
        quantity: quantity ?? this.quantity,
        reason: reason ?? this.reason,
        place: place ?? this.place,
        note: note ?? this.note,
        hiveActionId: hiveActionId ?? this.hiveActionId,
        invoiceId: invoiceId ?? this.invoiceId,
        purchaseId: purchaseId ?? this.purchaseId,
        honeyEventId: honeyEventId ?? this.honeyEventId,
        orderId: orderId ?? this.orderId,
        customerId: customerId ?? this.customerId,
        transferId: transferId ?? this.transferId,
        unitCost: unitCost ?? this.unitCost,
        createdAt: createdAt ?? this.createdAt,
      );
}

/// Buchungsgründe. Sie tragen die Bedeutung einer Bewegung – das Vorzeichen
/// der Menge allein sagt nur, in welche Richtung es ging.
class StockReasons {
  /// Einkauf oder Herstellung.
  static const String purchase = 'zugang';

  /// Honigernte aus einem Volk.
  static const String harvest = 'ernte';

  /// Verkauf, in der Regel über eine Rechnung.
  static const String sale = 'verkauf';

  /// Verbrauch am Volk: Futter, Behandlungsmittel, Material.
  static const String consumption = 'verbrauch';

  /// Eigenbedarf, Geschenke, Verkostung.
  static const String ownUse = 'eigenbedarf';

  /// Bruch, Verderb, Verlust.
  static const String loss = 'schwund';

  /// Inventur: der gezählte Bestand weicht ab.
  static const String correction = 'korrektur';

  /// Umlagerung: dieselbe Ware, ein anderer Ort.
  ///
  /// Sie entsteht immer **paarweise** — ein Abgang am alten Ort, ein Zugang
  /// am neuen, über dieselbe Menge. Damit bleibt der Gesamtbestand gleich
  /// und nur der Bestand je Ort ändert sich. Siehe `StockService.transfer`.
  static const String transfer = 'umlagerung';

  /// Abfüllung: Honig aus dem Eimer wird zu Gläsern. Erzeugt einen Zugang
  /// beim Glas-Posten und, falls geführt, einen Abgang bei den leeren
  /// Gläsern.
  static const String bottling = 'abfuellung';

  /// Reihenfolge der Auswahl in der Werkseinstellung.
  static const List<String> defaultAll = [
    purchase,
    harvest,
    sale,
    consumption,
    ownUse,
    loss,
    bottling,
    transfer,
    correction,
  ];

  static const Map<String, String> defaultLabels = {
    purchase: 'Zugang',
    harvest: 'Ernte',
    sale: 'Verkauf',
    consumption: 'Verbrauch',
    ownUse: 'Eigenbedarf',
    loss: 'Schwund',
    correction: 'Korrektur',
    bottling: 'Abfüllung',
    transfer: 'Umlagerung',
  };

  /// In welche Richtung jeder Grund von Haus aus zählt.
  ///
  /// Abfüllung, Umlagerung und Korrektur zählen in beide: die Abfüllung
  /// nimmt Honig aus dem Eimer und legt Gläser ins Regal, die Umlagerung
  /// nimmt an einem Ort weg und legt am anderen hin, und eine Inventur kann
  /// in jede Richtung ausgehen. Ein selbst angelegter Grund muss seine
  /// Richtung mitsagen, sonst könnte das Lager ihn nicht einordnen.
  static const Map<String, String> defaultDirections = {
    purchase: CatalogDirections.inbound,
    harvest: CatalogDirections.inbound,
    sale: CatalogDirections.outbound,
    consumption: CatalogDirections.outbound,
    ownUse: CatalogDirections.outbound,
    loss: CatalogDirections.outbound,
    bottling: CatalogDirections.both,
    transfer: CatalogDirections.both,
    correction: CatalogDirections.both,
  };

  static final SimpleCatalog catalog = SimpleCatalog(
    name: Catalogs.stockReason,
    defaultKeys: defaultAll,
    defaultLabels: defaultLabels,
  );

  static List<String> get all => catalog.keys;

  static String labelOf(String reason) => catalog.labelOf(reason);

  /// Die Richtung eines Grundes.
  ///
  /// Ohne Angabe „beide Richtungen": lieber in beiden Auswahllisten
  /// auftauchen als in keiner und damit unerreichbar sein.
  static String directionOf(String reason) =>
      catalog.directionOf(reason) ??
      defaultDirections[reason] ??
      CatalogDirections.both;

  /// Gründe für einen Zugang, in der Reihenfolge der Auswahl.
  static List<String> get inbound => [
        for (final grund in catalog.keys)
          if (CatalogDirections.countsInbound(directionOf(grund))) grund,
      ];

  /// Gründe für einen Abgang.
  static List<String> get outbound => [
        for (final grund in catalog.keys)
          if (CatalogDirections.countsOutbound(directionOf(grund))) grund,
      ];

  /// Die Gründe, die man **selbst** wählen kann – wie [inbound] und
  /// [outbound], nur ohne die Umlagerung.
  ///
  /// Die Umlagerung entsteht paarweise: ein Abgang am alten Ort, ein Zugang
  /// am neuen, mit einer gemeinsamen Kennung. Eine Hälfte von Hand wäre
  /// eine Umlagerung ohne Gegenstück – sie würde den Gesamtbestand ändern,
  /// obwohl beim Umlagern nichts zu- oder abgeht. Darum steht sie in der
  /// Auswahl nicht, und der eigene Weg dafür ist „Umlagern" am Posten.
  static List<String> get manualInbound => _ohneUmlagerung(inbound);
  static List<String> get manualOutbound => _ohneUmlagerung(outbound);

  static List<String> _ohneUmlagerung(List<String> gruende) =>
      [for (final g in gruende) if (g != transfer) g];

  /// Grund, mit dem eine Maßnahme ins Lager gebucht wird.
  static String forActionType(String actionType) =>
      actionType == HiveActionTypes.harvest ? harvest : consumption;
}
