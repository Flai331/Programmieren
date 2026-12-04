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
    this.note,
    this.hiveActionId,
    this.invoiceId,
    this.purchaseId,
    this.honeyEventId,
    this.orderId,
    this.customerId,
    this.unitCost,
    required this.createdAt,
  });

  bool get isInbound => quantity > 0;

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
        'note': note,
        'hive_action_id': hiveActionId,
        'invoice_id': invoiceId,
        'purchase_id': purchaseId,
        'honey_event_id': honeyEventId,
        'order_id': orderId,
        'customer_id': customerId,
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
        note: m['note'] as String?,
        hiveActionId: m['hive_action_id'] as String?,
        invoiceId: m['invoice_id'] as String?,
        purchaseId: m['purchase_id'] as String?,
        honeyEventId: m['honey_event_id'] as String?,
        orderId: m['order_id'] as String?,
        customerId: m['customer_id'] as String?,
        unitCost: (m['unit_cost'] as num?)?.toDouble(),
        createdAt: DateTime.parse(m['created_at'] as String),
      );

  StockMovementModel copyWith({
    String? id,
    String? itemId,
    DateTime? date,
    double? quantity,
    String? reason,
    String? note,
    String? hiveActionId,
    String? invoiceId,
    String? purchaseId,
    String? honeyEventId,
    String? orderId,
    String? customerId,
    double? unitCost,
    DateTime? createdAt,
  }) =>
      StockMovementModel(
        id: id ?? this.id,
        itemId: itemId ?? this.itemId,
        date: date ?? this.date,
        quantity: quantity ?? this.quantity,
        reason: reason ?? this.reason,
        note: note ?? this.note,
        hiveActionId: hiveActionId ?? this.hiveActionId,
        invoiceId: invoiceId ?? this.invoiceId,
        purchaseId: purchaseId ?? this.purchaseId,
        honeyEventId: honeyEventId ?? this.honeyEventId,
        orderId: orderId ?? this.orderId,
        customerId: customerId ?? this.customerId,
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
  };

  /// In welche Richtung jeder Grund von Haus aus zählt.
  ///
  /// Abfüllung und Korrektur zählen in beide: die Abfüllung nimmt Honig aus
  /// dem Eimer und legt Gläser ins Regal, und eine Inventur kann in jede
  /// Richtung ausgehen. Ein selbst angelegter Grund muss seine Richtung
  /// mitsagen, sonst könnte das Lager ihn nicht einordnen.
  static const Map<String, String> defaultDirections = {
    purchase: CatalogDirections.inbound,
    harvest: CatalogDirections.inbound,
    sale: CatalogDirections.outbound,
    consumption: CatalogDirections.outbound,
    ownUse: CatalogDirections.outbound,
    loss: CatalogDirections.outbound,
    bottling: CatalogDirections.both,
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

  /// Grund, mit dem eine Maßnahme ins Lager gebucht wird.
  static String forActionType(String actionType) =>
      actionType == HiveActionTypes.harvest ? harvest : consumption;
}
