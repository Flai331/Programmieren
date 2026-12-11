import 'stock_item_model.dart';

/// Ein Knopf in der Schnellrechnung: ein Posten, wie er schon auf einer
/// Rechnung stand oder in der Artikelliste steht.
///
/// Nichts davon ist gespeichert. Welche Posten die üblichen sind, wird aus
/// den Rechnungen abgelesen, die ohnehin da sind – eine Favoritenliste wäre
/// eine zweite Wahrheit, die man pflegen müsste und die beim ersten
/// Preiswechsel falsch dasteht.
class QuickItem {
  /// Was auf der Rechnung steht.
  final String description;

  /// Die Einheit, z.B. „Stk" oder „kg".
  final String unit;

  /// Preis je Einheit, in der Art, in der die Rechnung rechnet (brutto, wenn
  /// die Rechnung brutto rechnet).
  final double price;

  /// Steuersatz in Prozent.
  final double taxRate;

  /// Was ein Tipp auf den Knopf dazulegt.
  ///
  /// Die Menge, mit der dieser Posten am häufigsten verkauft wurde – wer
  /// Honig immer im Zwölferkarton abgibt, legt mit einem Tipp zwölf Gläser
  /// dazu und nicht eines. Ohne Vergangenheit: die Menge aus der
  /// Artikelliste, und sonst eins.
  final double step;

  /// Wie oft dieser Posten auf einer Rechnung stand. 0 heißt: steht nur in
  /// der Artikelliste.
  final int uses;

  /// Wann er zuletzt auf einer Rechnung stand – `null`, wenn noch nie.
  final DateTime? lastUsed;

  /// Steht in der Artikelliste. Dann gilt deren Preis, denn der ist der
  /// gepflegte.
  final bool fromArticle;

  /// Zu welchem Preis er zuletzt wirklich verkauft wurde – nur gesetzt, wenn
  /// er vom [price] abweicht.
  ///
  /// Steht am Knopf als kleine Zeile. Stillschweigend den einen oder den
  /// anderen Preis zu nehmen wäre in jedem Fall mal falsch; so sieht man den
  /// Unterschied, bevor die Rechnung steht.
  final double? lastPrice;

  /// Dieser Kunde hatte den Posten schon. Solche Knöpfe stehen vorn.
  final bool forCustomer;

  const QuickItem({
    required this.description,
    required this.unit,
    required this.price,
    required this.taxRate,
    this.step = 1,
    this.uses = 0,
    this.lastUsed,
    this.fromArticle = false,
    this.lastPrice,
    this.forCustomer = false,
  });

  /// Woran zwei Posten als derselbe erkannt werden: Name und Einheit.
  ///
  /// Der Preis gehört nicht dazu. „Glas 500 g" zu 5,00 € und zu 5,50 € ist
  /// derselbe Artikel zu zwei Zeitpunkten, nicht zwei Artikel.
  static String keyOf(String description, String unit) =>
      '${StockItemModel.normalizeName(description)}|'
      '${StockItemModel.normalizeName(unit)}';

  String get key => keyOf(description, unit);

  QuickItem copyWith({
    double? price,
    double? step,
    int? uses,
    DateTime? lastUsed,
    bool? fromArticle,
    double? lastPrice,
    bool clearLastPrice = false,
    bool? forCustomer,
  }) =>
      QuickItem(
        description: description,
        unit: unit,
        price: price ?? this.price,
        taxRate: taxRate,
        step: step ?? this.step,
        uses: uses ?? this.uses,
        lastUsed: lastUsed ?? this.lastUsed,
        fromArticle: fromArticle ?? this.fromArticle,
        lastPrice: clearLastPrice ? null : (lastPrice ?? this.lastPrice),
        forCustomer: forCustomer ?? this.forCustomer,
      );

  @override
  String toString() => 'QuickItem($description, $price $unit, $uses×)';
}
