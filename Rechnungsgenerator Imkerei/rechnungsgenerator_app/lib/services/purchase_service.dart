import '../models/models.dart';
import 'stock_service.dart';

/// Was im Jahr auf einen Lieferanten entfiel.
class SupplierSpend {
  /// Wie der Imker ihn geschrieben hat. Leer heißt „ohne Namen".
  final String supplier;

  /// Brutto, wie auf den Rechnungen.
  final double total;

  /// Wie viele Einkäufe dahinterstehen.
  final int count;

  const SupplierSpend({
    required this.supplier,
    required this.total,
    required this.count,
  });
}

/// Ein Posten, dessen Einkaufspreis sich mit dieser Lieferung ändern würde.
class PriceUpdate {
  final StockItemModel item;

  /// Was bisher am Posten stand – null, wenn dort nie ein Preis war.
  final double? oldPrice;

  /// Der neue Preis je Einheit, **netto**.
  final double newPrice;

  const PriceUpdate({
    required this.item,
    required this.oldPrice,
    required this.newPrice,
  });
}

/// Die Einkäufe: was im Jahr zusammengekommen ist, wieviel Vorsteuer darin
/// steckt, was noch offen ist – und was auf wen entfiel.
///
/// Reine Rechnungen auf einer Liste, die der Bildschirm ohnehin im Speicher
/// hat: kein Zustand, keine Abfrage, ohne Oberfläche prüfbar. Wie
/// [DocumentService] für die Belege, die der Imker ausstellt.
///
/// Den Lieferanten-Namen liest hier niemand zusammen: der steht in
/// `purchases.supplier`, und die Auswahl (`NameFields.supplier`) holt ihn
/// sich von dort – mitsamt Umbenennen und Löschen.
class PurchaseService {
  const PurchaseService._();

  /// Die Einkäufe eines Jahres, der neueste zuerst.
  static List<PurchaseModel> ofYear(List<PurchaseModel> alle, int jahr) {
    final treffer = alle.where((e) => e.date.year == jahr).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return treffer;
  }

  /// Was im Jahr eingekauft wurde, brutto.
  static double yearTotal(List<PurchaseModel> alle, int jahr) =>
      _sum(ofYear(alle, jahr), (e) => e.totalGross);

  /// Die Vorsteuer des Jahres – was das Finanzamt zurückgibt.
  ///
  /// Je Einkauf aus seinem eigenen Satz gerechnet und dann summiert, nicht
  /// ein Satz auf die Jahressumme: 19 % beim Glashändler und 7 % beim
  /// Zucker stehen auf verschiedenen Rechnungen.
  static double vatTotal(List<PurchaseModel> alle, int jahr) =>
      _sum(ofYear(alle, jahr), (e) => e.vat);

  /// Was im Jahr noch nicht bezahlt ist, brutto.
  static double openTotal(List<PurchaseModel> alle, int jahr) =>
      _sum(ofYear(alle, jahr).where((e) => !e.paid), (e) => e.totalGross);

  /// Die Jahre, in denen eingekauft wurde, das neueste zuerst.
  static List<int> years(List<PurchaseModel> alle) {
    final jahre = {for (final e in alle) e.date.year}.toList()
      ..sort((a, b) => b.compareTo(a));
    return jahre;
  }

  /// Was im Jahr auf welchen Lieferanten entfiel, der größte zuerst.
  ///
  /// Groß- und Kleinschreibung entscheidet nicht über zwei Zeilen –
  /// geschrieben wird, wie der Imker es zuerst getippt hat. Einkäufe ohne
  /// Lieferanten stehen zusammen in einer Zeile mit leerem Namen: sie
  /// wegzulassen hieße, dass die Zeilen nicht die Jahressumme ergeben.
  static List<SupplierSpend> bySupplier(List<PurchaseModel> alle, int jahr) {
    final zeilen = <String, SupplierSpend>{};
    for (final e in ofYear(alle, jahr)) {
      final name = (e.supplier ?? '').trim();
      final schluessel = name.toLowerCase();
      final bisher = zeilen[schluessel];
      zeilen[schluessel] = SupplierSpend(
        supplier: bisher?.supplier ?? name,
        total: (bisher?.total ?? 0) + e.totalGross,
        count: (bisher?.count ?? 0) + 1,
      );
    }
    final liste = zeilen.values.toList()
      ..sort((a, b) {
        final nach = b.total.compareTo(a.total);
        return nach != 0 ? nach : a.supplier.compareTo(b.supplier);
      });
    return liste;
  }

  /// Welche Posten nach dieser Lieferung einen anderen Preis hätten.
  ///
  /// Grundlage des Lagerwerts ist [StockItemModel.pricePerUnit], und der
  /// steht **netto**: Die Vorsteuer bekommt der Imker zurück, sie gehört
  /// nicht in den Wert des Regals. Darum geht der Zeilenpreis durch
  /// [PurchaseModel.netOf].
  ///
  /// Gefragt wird nur, wo es etwas zu fragen gibt: eine Zeile ohne Preis
  /// oder ohne Menge sagt nichts über den Preis, und ein Unterschied unter
  /// einem halben Cent ist keiner. Stehen zwei Zeilen zum selben Posten,
  /// zählt die letzte – das ist die, die der Imker zuletzt getippt hat.
  static List<PriceUpdate> priceUpdates({
    required PurchaseModel purchase,
    required List<PurchaseLine> lines,
    required List<StockItemModel> items,
  }) {
    final gefragt = <String, PriceUpdate>{};
    for (final zeile in lines) {
      final preis = zeile.unitCost;
      if (preis == null || zeile.quantity == 0) continue;
      StockItemModel? posten;
      for (final p in items) {
        if (p.id == zeile.itemId) {
          posten = p;
          break;
        }
      }
      if (posten == null) continue;
      final neu = purchase.netOf(preis);
      final alt = posten.pricePerUnit;
      if (alt != null && (alt - neu).abs() < 0.005) {
        gefragt.remove(posten.id);
        continue;
      }
      gefragt[posten.id] =
          PriceUpdate(item: posten, oldPrice: alt, newPrice: neu);
    }
    return gefragt.values.toList(growable: false);
  }

  static double _sum(
          Iterable<PurchaseModel> liste, double Function(PurchaseModel) wert) =>
      liste.fold(0.0, (summe, e) => summe + wert(e));
}
