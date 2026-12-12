import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'document_service.dart';

/// Ein gewählter Posten mit seiner Menge.
class QuickLine {
  final QuickItem item;
  final double quantity;

  const QuickLine({required this.item, required this.quantity});

  double get total => item.price * quantity;

  QuickLine withQuantity(double menge) =>
      QuickLine(item: item, quantity: menge);
}

/// Die Schnellrechnung: Kunde wählen, die üblichen Posten antippen, Rechnung
/// steht.
///
/// Welche Posten die üblichen sind, steht nirgends gespeichert – es wird aus
/// den Rechnungen abgelesen. Dasselbe gilt für die Menge je Tipp und für den
/// Preis: beides kommt aus dem, was schon verkauft wurde, und wird von der
/// Artikelliste überstimmt, wo es dort einen gepflegten Preis gibt.
class QuickInvoiceService {
  /// Was eine Rechnung in der Schnellrechnung ohne eigene Angabe trägt.
  static const int defaultPaymentTerms = 14;

  /// Der Steuersatz im Kopf der Rechnung, wenn die Posten verschiedene
  /// tragen.
  static const double mixedTaxRate = 19;

  /// Die Schnellrechnung rechnet brutto.
  ///
  /// Die Preise, die am Hoftor genannt werden, sind Ladenpreise. Netto zu
  /// rechnen hieße, aus 5,00 € auf dem Knopf 5,35 € auf der Rechnung zu
  /// machen.
  static const bool isGrossPrice = true;

  /// Die **Rechnungen** nach Kennung – Angebote und Bestellungen bleiben
  /// draußen.
  ///
  /// Eine Stelle für beide Ableitungen (die Knöpfe in der Schnellrechnung
  /// und die auf dem Startbildschirm): Ein Angebot ist kein Verkauf, und
  /// diese Regel zweimal hinzuschreiben hieße, dass sie einmal vergessen
  /// wird.
  static Map<String, InvoiceModel> _rechnungenNachKennung(
      List<InvoiceModel> invoices) {
    final rechnungen = <String, InvoiceModel>{};
    for (final beleg in invoices) {
      if (beleg.isInvoice) rechnungen[beleg.id] = beleg;
    }
    return rechnungen;
  }

  /// Die üblichen Posten, der häufigste zuerst.
  ///
  /// [invoices] und [items] sind alle Belege und alle Belegposten; gezählt
  /// werden nur die Posten von **Rechnungen** – ein Angebot ist kein
  /// Verkauf, und eine Bestellung ist einer, der noch nicht stattgefunden
  /// hat.
  ///
  /// [articles] ist die Artikelliste. Ein Artikel, der noch nie auf einer
  /// Rechnung stand, steht trotzdem als Knopf da: sonst käme ein neu
  /// angelegter Artikel nie zum Einsatz.
  ///
  /// Ist [customerId] gesetzt, stehen die Posten dieses Kunden vorn. Das ist
  /// der eigentliche Gewinn: beim Händler der Karton, beim Nachbarn das Glas.
  ///
  /// [limit] 0 oder kleiner heißt: alle.
  static List<QuickItem> suggest({
    required List<InvoiceModel> invoices,
    required List<InvoiceItemModel> items,
    List<InvoiceItemModel> articles = const [],
    String? customerId,
    int limit = 12,
  }) {
    final rechnungen = _rechnungenNachKennung(invoices);

    final gesammelt = <String, _Tally>{};
    for (final posten in items) {
      final beleg = rechnungen[posten.invoiceId];
      if (beleg == null) continue;
      if (posten.description.trim().isEmpty) continue;
      final schluessel = QuickItem.keyOf(posten.description, posten.unit);
      (gesammelt[schluessel] ??= _Tally(posten)).add(posten, beleg, customerId);
    }

    final vorschlaege = <String, QuickItem>{};
    for (final eintrag in gesammelt.entries) {
      vorschlaege[eintrag.key] = eintrag.value.toItem();
    }

    // Die Artikelliste zuletzt: ihr Preis ist der gepflegte und überstimmt
    // den, zu dem zuletzt verkauft wurde.
    for (final artikel in articles) {
      if (artikel.description.trim().isEmpty) continue;
      final schluessel =
          QuickItem.keyOf(artikel.description, artikel.unit);
      final bekannt = vorschlaege[schluessel];
      if (bekannt == null) {
        vorschlaege[schluessel] = QuickItem(
          description: artikel.description,
          unit: artikel.unit,
          price: artikel.price,
          taxRate: artikel.taxRate,
          step: artikel.quantity > 0 ? artikel.quantity : 1,
          fromArticle: true,
        );
        continue;
      }
      // Der zuletzt verkaufte Preis steht nur dabei, wenn er abweicht: ein
      // Hinweis, der dasselbe sagt wie der Preis darüber, ist keiner.
      final gleich = _sameMoney(artikel.price, bekannt.price);
      vorschlaege[schluessel] = bekannt.copyWith(
        price: artikel.price,
        fromArticle: true,
        lastPrice: gleich ? null : bekannt.price,
        clearLastPrice: gleich,
      );
    }

    final liste = vorschlaege.values.toList()
      ..sort((a, b) {
        if (a.forCustomer != b.forCustomer) return a.forCustomer ? -1 : 1;
        if (a.uses != b.uses) return b.uses.compareTo(a.uses);
        final aZeit = a.lastUsed;
        final bZeit = b.lastUsed;
        if (aZeit != null && bZeit != null && aZeit != bZeit) {
          return bZeit.compareTo(aZeit);
        }
        if (aZeit == null && bZeit != null) return 1;
        if (aZeit != null && bZeit == null) return -1;
        return a.description.toLowerCase().compareTo(
            b.description.toLowerCase());
      });

    if (limit <= 0 || liste.length <= limit) return liste;
    return liste.sublist(0, limit);
  }

  /// Die Kunden, bei denen zuletzt etwas abgerechnet wurde – der jüngste
  /// zuerst.
  ///
  /// Abgelesen, nicht gespeichert: wer oft kauft, steht oben, ohne dass
  /// irgendwo eine Rangliste gepflegt wird.
  static List<CustomerModel> recentCustomers({
    required List<InvoiceModel> invoices,
    required List<CustomerModel> customers,
    int limit = 6,
  }) {
    final zuletzt = <String, DateTime>{};
    for (final beleg in invoices) {
      if (!beleg.isInvoice) continue;
      final bisher = zuletzt[beleg.customerId];
      if (bisher == null || beleg.date.isAfter(bisher)) {
        zuletzt[beleg.customerId] = beleg.date;
      }
    }
    final gefunden = <CustomerModel>[];
    for (final kunde in customers) {
      if (zuletzt.containsKey(kunde.id)) gefunden.add(kunde);
    }
    gefunden.sort((a, b) => zuletzt[b.id]!.compareTo(zuletzt[a.id]!));
    if (limit <= 0 || gefunden.length <= limit) return gefunden;
    return gefunden.sublist(0, limit);
  }

  /// Die üblichen Paare aus Kunde und Posten – das häufigste zuerst.
  ///
  /// Für die Schnellknöpfe auf dem Startbildschirm des Handys. Abgelesen und
  /// nicht gepflegt, wie alles in diesem Dienst: Wer dem Hofladen jeden
  /// Monat einen Karton bringt, hat den Knopf dafür, ohne ihn anzulegen.
  ///
  /// Gezählt wird nur, was auf **Rechnungen** stand. Je Kunde kommt
  /// höchstens ein Paar heraus: Vier Knöpfe für vier Posten desselben
  /// Kunden wären kein Vorrat, sondern ein Posten-Menü.
  ///
  /// [customerNames] bildet Kundenkennung auf Namen ab. Ein Kunde ohne
  /// Namen bekommt keinen Knopf – ein Knopf, auf dem eine Kennung steht,
  /// sagt niemandem, was er tut.
  static List<HomeWidgetButton> suggestPairs({
    required List<InvoiceModel> invoices,
    required List<InvoiceItemModel> items,
    required Map<String, String> customerNames,
    int limit = 4,
  }) {
    final rechnungen = _rechnungenNachKennung(invoices);

    final gezaehlt = <String, _Pair>{};
    for (final posten in items) {
      final beleg = rechnungen[posten.invoiceId];
      if (beleg == null) continue;
      if (posten.description.trim().isEmpty) continue;
      final name = customerNames[beleg.customerId];
      if (name == null || name.trim().isEmpty) continue;
      final schluessel =
          '${beleg.customerId}@${QuickItem.keyOf(posten.description, posten.unit)}';
      (gezaehlt[schluessel] ??= _Pair(beleg.customerId, name.trim(), posten))
          .add(posten, beleg);
    }

    final liste = gezaehlt.values.toList()
      ..sort((a, b) {
        if (a.uses != b.uses) return b.uses.compareTo(a.uses);
        if (a.lastUsed != b.lastUsed) return b.lastUsed.compareTo(a.lastUsed);
        final kunde =
            a.customerName.toLowerCase().compareTo(b.customerName.toLowerCase());
        return kunde != 0
            ? kunde
            : a.description.toLowerCase().compareTo(b.description.toLowerCase());
      });

    final genommen = <String>{};
    final knoepfe = <HomeWidgetButton>[];
    for (final paar in liste) {
      if (limit > 0 && knoepfe.length >= limit) break;
      if (!genommen.add(paar.customerId)) continue;
      knoepfe.add(paar.toButton());
    }
    return knoepfe;
  }

  /// Die Vorbelegung vom Schnellknopf auf dem Startbildschirm: welche Menge
  /// auf welchem Knopf steht, wenn die Schnellrechnung aufgeht.
  ///
  /// Nur Posten, die auch unter [suggestions] stehen: Gezählt wird beim
  /// Anlegen über die angezeigten Knöpfe, und eine Menge ohne Knopf wäre
  /// eine Zahl, die niemand sieht. Eine Menge von null oder darunter
  /// bekommt keinen Eintrag – ein Knopf, der mit null dasteht, sähe aus wie
  /// gewählt.
  static Map<String, double> prefill({
    required List<QuickItem> suggestions,
    String? itemKey,
    double? quantity,
  }) {
    if (itemKey == null || itemKey.isEmpty) return const {};
    final menge = quantity ?? 1;
    if (menge <= 0) return const {};
    for (final vorschlag in suggestions) {
      if (vorschlag.key == itemKey) return {itemKey: menge};
    }
    return const {};
  }

  /// Aus den gewählten Posten die Rechnungsposten.
  ///
  /// Zeilen ohne Menge fallen heraus: ein Posten mit der Menge null stünde
  /// als Nullzeile auf der Rechnung beim Kunden.
  static List<InvoiceItemModel> toItems(
    List<QuickLine> lines, {
    required String invoiceId,
    DateTime? now,
  }) {
    final zeit = now ?? DateTime.now();
    return [
      for (final zeile in lines)
        if (zeile.quantity > 0)
          InvoiceItemModel(
            id: const Uuid().v4(),
            invoiceId: invoiceId,
            description: zeile.item.description,
            quantity: zeile.quantity,
            unit: zeile.item.unit,
            price: zeile.item.price,
            taxRate: zeile.item.taxRate,
            createdAt: zeit,
          ),
    ];
  }

  /// Der Steuersatz, der in den Kopf der Rechnung kommt.
  ///
  /// Tragen alle Posten denselben, ist es der; sonst die Vorgabe. Gerechnet
  /// wird ohnehin je Posten aus **dessen** Satz – siehe
  /// [DocumentService.totals] –, das Kopffeld ist die Vorgabe für Posten, die
  /// später von Hand dazukommen.
  static double headTaxRate(List<InvoiceItemModel> items) {
    if (items.isEmpty) return mixedTaxRate;
    final erster = items.first.taxRate;
    for (final posten in items) {
      if (!_sameMoney(posten.taxRate, erster)) return mixedTaxRate;
    }
    return erster;
  }

  /// Die Rechnung zu diesen Posten.
  ///
  /// Die Posten tragen schon ihre Kennung und die der Rechnung – sie kommen
  /// aus [toItems]. Gespeichert wird hier nichts; das tut der Bildschirm, der
  /// auch die Lagerbuchung anbietet.
  static InvoiceModel buildInvoice({
    required String id,
    required String invoiceNumber,
    required String companyId,
    required String customerId,
    required List<InvoiceItemModel> items,
    DateTime? now,
    int paymentTerms = defaultPaymentTerms,
    bool cashPaid = false,
  }) {
    final zeit = now ?? DateTime.now();
    final summen = DocumentService.totals(items, isGrossPrice: isGrossPrice);
    final beleg = InvoiceModel(
      id: id,
      invoiceNumber: invoiceNumber,
      companyId: companyId,
      customerId: customerId,
      date: zeit,
      paymentTerms: paymentTerms,
      taxRate: headTaxRate(items),
      subtotal: summen['subtotal']!,
      vat: summen['vat']!,
      total: summen['total']!,
      createdAt: zeit,
      updatedAt: zeit,
      headerTextSize: 24,
      isGrossPrice: isGrossPrice,
      status: InvoiceModel.initialStatusFor('invoice'),
      documentType: 'invoice',
    );
    // Bar bezahlt heißt bezahlt – dieselbe Regel wie im Editor und in der
    // Liste, darum von dort und nicht hier noch einmal.
    return DocumentService.withCashPaid(beleg, cashPaid);
  }

  /// Geldbeträge und Steuersätze auf den Cent genau vergleichen.
  ///
  /// Zwei Kommazahlen mit `==` zu vergleichen geht an 5,50 vorbei, sobald sie
  /// aus einer Rechnung kommt.
  static bool _sameMoney(double a, double b) => (a - b).abs() < 0.005;
}

/// Was beim Durchzählen der Rechnungsposten zu einem Posten zusammenkommt.
class _Tally {
  final String description;
  final String unit;
  double price;
  double taxRate;
  DateTime? lastUsed;
  int uses = 0;
  bool forCustomer = false;

  /// Wie oft welche Menge verkauft wurde.
  final Map<double, int> quantities = {};

  _Tally(InvoiceItemModel ersterPosten)
      : description = ersterPosten.description.trim(),
        unit = ersterPosten.unit,
        price = ersterPosten.price,
        taxRate = ersterPosten.taxRate;

  void add(InvoiceItemModel posten, InvoiceModel beleg, String? customerId) {
    uses++;
    if (posten.quantity > 0) {
      quantities[posten.quantity] = (quantities[posten.quantity] ?? 0) + 1;
    }
    if (customerId != null && beleg.customerId == customerId) {
      forCustomer = true;
    }
    // Preis und Steuersatz vom jüngsten Beleg: der ist der, der heute gilt.
    final bisher = lastUsed;
    if (bisher == null || !beleg.date.isBefore(bisher)) {
      lastUsed = beleg.date;
      price = posten.price;
      taxRate = posten.taxRate;
    }
  }

  /// Die Menge, mit der dieser Posten am häufigsten verkauft wurde.
  ///
  /// Bei Gleichstand die kleinere: zweimal tippen ist leichter, als eine zu
  /// große Menge wieder herunterzuzählen.
  double get step {
    double? beste;
    var haeufigkeit = 0;
    for (final eintrag in quantities.entries) {
      if (eintrag.value > haeufigkeit ||
          (eintrag.value == haeufigkeit &&
              beste != null &&
              eintrag.key < beste)) {
        beste = eintrag.key;
        haeufigkeit = eintrag.value;
      }
    }
    return beste ?? 1;
  }

  QuickItem toItem() => QuickItem(
        description: description,
        unit: unit,
        price: price,
        taxRate: taxRate,
        step: step,
        uses: uses,
        lastUsed: lastUsed,
        forCustomer: forCustomer,
      );
}

/// Was beim Durchzählen zu einem Paar aus Kunde und Posten zusammenkommt.
class _Pair {
  final String customerId;
  final String customerName;
  final String description;
  final String unit;
  int uses = 0;
  late DateTime lastUsed;

  /// Wie oft welche Menge an diesen Kunden ging.
  final Map<double, int> quantities = {};

  _Pair(this.customerId, this.customerName, InvoiceItemModel ersterPosten)
      : description = ersterPosten.description.trim(),
        unit = ersterPosten.unit;

  void add(InvoiceItemModel posten, InvoiceModel beleg) {
    uses++;
    if (posten.quantity > 0) {
      quantities[posten.quantity] = (quantities[posten.quantity] ?? 0) + 1;
    }
    if (uses == 1 || beleg.date.isAfter(lastUsed)) lastUsed = beleg.date;
  }

  /// Die Menge, mit der dieser Kunde diesen Posten am häufigsten bekam.
  ///
  /// Bei Gleichstand die kleinere – dieselbe Regel wie beim Knopf in der
  /// Schnellrechnung: zweimal tippen ist leichter, als herunterzuzählen.
  double get quantity {
    double? beste;
    var haeufigkeit = 0;
    for (final eintrag in quantities.entries) {
      if (eintrag.value > haeufigkeit ||
          (eintrag.value == haeufigkeit &&
              beste != null &&
              eintrag.key < beste)) {
        beste = eintrag.key;
        haeufigkeit = eintrag.value;
      }
    }
    return beste ?? 1;
  }

  HomeWidgetButton toButton() => HomeWidgetButton(
        customerId: customerId,
        customerName: customerName,
        itemKey: QuickItem.keyOf(description, unit),
        itemLabel: description,
        quantity: quantity,
      );
}
