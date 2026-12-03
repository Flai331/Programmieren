import '../models/models.dart';
import '../utils/app_utils.dart';
import 'document_service.dart';
import 'order_service.dart';
import 'stock_service.dart';

/// Eine Sorte in einer Größe, über **alle** Bestellungen und **alle**
/// passenden Lagerposten zusammengezogen.
///
/// Das ist der Topf, aus dem geschöpft wird: „Sommerblüte 500 g". Wieviel
/// liegt drin, wieviel ist schon zugesagt, wieviel bleibt frei.
class JarPool {
  /// Sortenschlüssel, siehe [HoneyVarieties] – dieselben Kürzel wie am
  /// Eimer, am Lagerposten und an der Bestellzeile.
  final String variety;

  /// Wie die Sorte heißt. Kommt von der Bestellzeile oder vom Lagerposten,
  /// damit „Sonstige" ihren freien Namen behält.
  final String varietyLabel;

  final int jarSizeG;

  /// Summe **aller** Lagerposten mit dieser Sorte und Größe. `null`, wenn
  /// keiner geführt wird – dann weiß die App nichts.
  ///
  /// Die Summe über alle und nicht der erste Treffer: `stock_items` hat
  /// keine Eindeutigkeit auf Sorte und Füllgewicht, und wer „Sommerblüte
  /// 500 g" in zwei Glasformen führt, hat zwei Posten. Nur den ersten zu
  /// zählen hieße, die Hälfte des Lagers zu übersehen – und zwar nach
  /// unten, also in Richtung einer Warnung, die nicht stimmt.
  final double? inStock;

  /// Gläser aus allen offenen Bestellungen.
  final int promised;

  const JarPool({
    required this.variety,
    required this.varietyLabel,
    required this.jarSizeG,
    required this.inStock,
    required this.promised,
  });

  /// Wieviel frei zum Verkauf bleibt. `null`, wenn der Posten nicht
  /// geführt wird – dann ist die Frage nicht beantwortbar.
  double? get free {
    final da = inStock;
    return da == null ? null : da - promised;
  }

  /// Mehr versprochen als da? Nur beurteilbar, wenn der Posten geführt
  /// wird – dieselbe Regel wie in [OrderCoverage.isShort]. Ein
  /// unbekannter Posten ist Unwissen und keine Fehlmenge.
  bool get isOversold {
    final rest = free;
    return rest != null && rest < 0;
  }

  /// Wird die Sorte in dieser Größe überhaupt im Lager geführt?
  bool get isTracked => inStock != null;

  /// „Sommerblüte 500 g" – wie überall. [JarSizes.labelOf] schreibt die
  /// Größe, damit „1 kg" nicht an einer Stelle „1000 g" heißt.
  String get label => '$varietyLabel ${JarSizes.labelOf(jarSizeG)}';

  /// „48 Gläser · 4 Kartons" – die Kartonzahl nur, wenn für die Größe
  /// eine hinterlegt ist.
  String get promisedLabel => _mitKartons(promised);

  /// „60 versprochen" – die kurze Form für die Lagerzeile, wo das
  /// Versprochene und das Freie nebeneinander stehen und beides lesbar
  /// bleiben muss.
  ///
  /// Ohne Kartonzahl mit Absicht: Gepackt wird das Freie, nicht das
  /// Versprochene.
  String get promisedShort => '${_ganz(promised)} versprochen';

  /// „60 Gläser · 5 Kartons", oder „nicht im Lager geführt".
  String get stockLabel {
    final da = inStock;
    if (da == null) return 'nicht im Lager geführt';
    return _mitKartons(da);
  }

  /// „12 frei · 1 Karton", „20 zu viel" oder „–" ohne Lagerposten.
  ///
  /// **„Frei" steht an seiner Zahl**, nicht am Ende der Zeile: „12 Gläser ·
  /// 1 Karton frei" liest sich, als wäre ein Karton frei – frei sind alle
  /// zwölf.
  ///
  /// „Zu viel" statt einer Zahl mit Minus: Ein „−20 frei" muss man erst
  /// lesen, ein „20 zu viel" nicht.
  String get freeLabel {
    final rest = free;
    if (rest == null) return '–';
    if (rest < 0) return '${_ganz(-rest)} zu viel';
    final kartons = CartonSizes.label(rest.floor(), jarSizeG);
    final frei = '${_ganz(rest)} frei';
    return kartons == null ? frei : '$frei · $kartons';
  }

  /// „Nur noch 8 frei – 12 bestellt" / „8 zu viel versprochen".
  /// Der Satz, der beim Eintippen einer Bestellzeile dasteht.
  String warnungFuer(int bestellt) {
    final rest = free;
    if (rest == null) return 'nicht im Lager geführt';
    if (rest < 0) return '${_ganz(-rest)} mehr versprochen als da';
    return 'nur noch ${_ganz(rest)} frei – $bestellt bestellt';
  }

  String _mitKartons(num menge) {
    final ganz = menge.floor();
    final stueck = '${_ganz(menge)} ${ganz == 1 ? 'Glas' : 'Gläser'}';
    final kartons = CartonSizes.label(ganz, jarSizeG);
    return kartons == null ? stueck : '$stueck · $kartons';
  }

  /// Ganze Zahlen ohne Komma. Der Bestand ist eine Kommazahl, weil das
  /// Lager auch Kilo führt – bei Gläsern ist die Nachkommastelle fast
  /// immer eine Null, und „60,0 Gläser" liest sich falsch.
  static String _ganz(num wert) {
    final d = wert.toDouble();
    return d == d.roundToDouble()
        ? d.toStringAsFixed(0)
        : AppUtils.formatNumber(d);
  }
}

/// Was insgesamt versprochen ist und was frei bleibt.
///
/// **Die Rechnung, die vorher fehlte.** [OrderService.coverage] hält jede
/// Bestellzeile einzeln gegen das Lager – und jede sieht dabei den ganzen
/// Bestand. Drei Bestellungen über je 20 Gläser bei 24 im Lager: jede
/// einzelne meldet „genug da", in Summe fehlen 36. Hier werden die
/// Versprechen zuerst zusammengezogen und **dann** gegen den Bestand
/// gehalten.
///
/// Rein: Listen rein, Töpfe raus – keine Datenbank, keine Oberfläche, wie
/// [DocumentService] und [StockService.buildBalances]. Die Bildschirme
/// haben diese Listen ohnehin im Speicher.
///
/// **Gebucht wird hier nichts.** Eine Bestellung legt weiter keine
/// Lagerbewegung an; gebucht wird beim Abfüllen und an der Rechnung. Das
/// ist Auskunft, kein Buchungsvorgang – und eine Bestellung, die nichts
/// bucht, kann auch nichts doppelt buchen.
class JarAvailability {
  /// Alle Töpfe, zu denen es Versprechen oder gefüllte Gläser gibt.
  ///
  /// Gezählt werden die **offenen** Bestellungen, genau die aus
  /// [OrderService.open] – dieselbe Menge, die die Bestellliste zeigt. Das
  /// ist auch sachlich richtig: eine abgerechnete Bestellung ist aus dem
  /// Lager gebucht, eine ausgelieferte **ohne** Rechnung noch nicht, und
  /// deren Gläser stehen zwar im Bestand, sind aber beim Kunden.
  ///
  /// [exceptOrderId] klammert eine Bestellung aus. Beim **Ändern** einer
  /// Bestellung darf sie sich nicht selbst als versprochen zählen, sonst
  /// warnt der Bildschirm vor genau der Bestellung, die man gerade
  /// ansieht.
  ///
  /// Sortiert: überversprochene zuerst – das ist, was man sehen muss –,
  /// dann nach Sorte und Größe.
  static List<JarPool> pools({
    required List<OrderModel> orders,
    required List<OrderItemModel> items,
    required List<InvoiceModel> invoices,
    required List<StockBalance> stock,
    String? exceptOrderId,
  }) {
    final offen = {
      for (final o in OrderService.open(orders, invoices))
        if (o.id != exceptOrderId) o.id,
    };

    final versprochen = <String, int>{};
    final namen = <String, String>{};
    for (final zeile in items) {
      if (!offen.contains(zeile.orderId)) continue;
      if (zeile.jarSizeG <= 0 || zeile.jars <= 0) continue;
      final schluessel = _schluessel(zeile.variety, zeile.jarSizeG);
      versprochen[schluessel] = (versprochen[schluessel] ?? 0) + zeile.jars;
      namen[schluessel] ??= zeile.varietyLabel;
    }

    final bestand = <String, double>{};
    for (final posten in stock) {
      final item = posten.item;
      if (!item.isFilledJar) continue;
      final sorte = item.variety;
      if (sorte == null) continue;
      final schluessel = _schluessel(sorte, item.jarSizeG!);
      bestand[schluessel] = (bestand[schluessel] ?? 0) + posten.quantity;
      namen[schluessel] ??= HoneyVarieties.labelOf(sorte);
    }

    final toepfe = <JarPool>[
      for (final schluessel in {...versprochen.keys, ...bestand.keys})
        JarPool(
          variety: _sorteAus(schluessel),
          varietyLabel: namen[schluessel] ?? _sorteAus(schluessel),
          jarSizeG: _groesseAus(schluessel),
          inStock: bestand[schluessel],
          promised: versprochen[schluessel] ?? 0,
        ),
    ];

    toepfe.sort((a, b) {
      if (a.isOversold != b.isOversold) return a.isOversold ? -1 : 1;
      final sorte = a.varietyLabel.compareTo(b.varietyLabel);
      return sorte != 0 ? sorte : a.jarSizeG.compareTo(b.jarSizeG);
    });
    return toepfe;
  }

  /// Der Topf zu einer Sorte und Größe – `null`, wenn es ihn nicht gibt.
  static JarPool? poolFor(
      List<JarPool> pools, String variety, int jarSizeG) {
    for (final topf in pools) {
      if (topf.variety == variety && topf.jarSizeG == jarSizeG) return topf;
    }
    return null;
  }

  /// Die überversprochenen – für die Warnung auf dem Startbildschirm.
  static List<JarPool> oversold(List<JarPool> pools) =>
      pools.where((t) => t.isOversold).toList();

  /// Wieviele Gläser insgesamt versprochen sind, über alle Töpfe.
  static int totalPromised(List<JarPool> pools) =>
      pools.fold(0, (summe, t) => summe + t.promised);

  /// „128 Gläser" – die Kopfzeile über der Karte.
  ///
  /// **Ohne Kartonzahl**, obwohl die Einzelzeilen eine haben: Über
  /// verschiedene Glasgrößen hinweg gibt es keine Kartonzahl, die stimmt.
  /// 60 Gläser à 500 g und 12 à 1 kg sind fünf plus zwei Kartons, nicht
  /// sechs – und eine Zahl, die sich zusammengerechnet nennt, aber keine
  /// Summe ist, wäre schlimmer als keine.
  static String totalLabel(List<JarPool> pools) {
    final gesamt = totalPromised(pools);
    return '$gesamt ${gesamt == 1 ? 'Glas' : 'Gläser'}';
  }

  /// Die alten Bestell-**Belege**, die in dieser Rechnung fehlen.
  ///
  /// Ihre Posten sind Freitext mit Preis („Honig Sommerblüte 500g, 24 ×
  /// 5,80 €"); Sorte und Füllgewicht ließen sich daraus nur raten. Sie
  /// werden darum nicht mitgezählt – und das muss **dastehen**: eine Summe,
  /// die zu klein ist und sich vollständig gibt, ist schlimmer als keine.
  static int uncountedDocs(List<InvoiceModel> invoices) {
    var zahl = 0;
    for (final dok in invoices) {
      if (!dok.isOrder) continue;
      if (DocumentService.invoiceFrom(dok, invoices) != null) continue;
      zahl++;
    }
    return zahl;
  }

  /// Der Satz dazu – `null`, wenn es keine gibt.
  static String? uncountedLabel(List<InvoiceModel> invoices) {
    final zahl = uncountedDocs(invoices);
    if (zahl == 0) return null;
    final belege = zahl == 1
        ? '1 alter Bestell-Beleg ist'
        : '$zahl alte Bestell-Belege sind';
    return '$belege hier nicht mitgerechnet – '
        'ihre Posten tragen keine Sorte und Größe.';
  }

  /// Sorte und Größe in einen Schlüssel. Ein Trennzeichen, das in keinem
  /// Sortenschlüssel vorkommt ([PersonalizationService] schreibt sie
  /// kleingeschrieben mit Unterstrichen).
  static String _schluessel(String variety, int jarSizeG) =>
      '$variety|$jarSizeG';

  static String _sorteAus(String schluessel) =>
      schluessel.substring(0, schluessel.lastIndexOf('|'));

  static int _groesseAus(String schluessel) =>
      int.parse(schluessel.substring(schluessel.lastIndexOf('|') + 1));
}
