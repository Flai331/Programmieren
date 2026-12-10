import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/feedback_service.dart';
import '../utils/invoice_number_generator.dart';
import 'database_service.dart';
import 'document_service.dart';
import 'personalization_service.dart';
import 'stock_service.dart';

/// Wie dringend ein Merkzettel ist.
///
/// Vier Stufen der Dringlichkeit, weil sie verschieden aussehen sollen und
/// nicht alle vier „irgendwann" heißen, dazu zwei Fälle ohne Dringlichkeit:
/// terminlos und schon geliefert.
enum OrderDue {
  /// Der Termin ist vorbei. Das ist der Fall, der oben stehen muss.
  overdue,

  /// Heute.
  today,

  /// In den nächsten sieben Tagen.
  thisWeek,

  /// Später.
  later,

  /// Kein Termin angegeben – „wenn du wieder abfüllst".
  none,

  /// Die Ware ist raus. Der Termin hat sich damit erledigt, auch ein
  /// längst vergangener: zu liefern ist nichts mehr.
  ///
  /// Was jetzt noch aussteht, ist die **Rechnung** – und das ist eine
  /// andere Frage, die [OrderService.needsInvoice] beantwortet, weil
  /// dafür die Rechnungen bekannt sein müssen.
  delivered;

  /// Was in der Liste darüber steht.
  String get label => switch (this) {
    OrderDue.overdue => 'überfällig',
    OrderDue.today => 'heute',
    OrderDue.thisWeek => 'diese Woche',
    OrderDue.later => 'später',
    OrderDue.none => 'kein Termin',
    OrderDue.delivered => 'ausgeliefert',
  };

  /// Drängt es? Daran hängt die Farbe.
  bool get isUrgent => this == OrderDue.overdue || this == OrderDue.today;
}

/// Eine Zeile des Merkzettels gegen das Lager gehalten.
///
/// Nur Auskunft: der Merkzettel bucht nichts. Gebucht wird beim Abfüllen
/// (dann kommen die Gläser ins Regal) und an der Rechnung (dann gehen sie
/// wieder raus). Eine Bestellung, die nichts bucht, kann auch nichts
/// doppelt buchen.
class OrderCoverage {
  final OrderItemModel item;

  /// Der Lagerposten mit genau dieser Sorte und Größe – `null`, wenn es ihn
  /// nicht gibt. Dann weiß die App nichts, und das ist keine Fehlmenge.
  final StockBalance? balance;

  const OrderCoverage({required this.item, this.balance});

  /// Wieviele Gläser im Lager liegen; `null`, wenn der Posten fehlt.
  double? get available => balance?.quantity;

  bool get isUnknown => balance == null;

  /// Reicht es nicht? Nur beurteilbar, wenn der Posten geführt wird.
  bool get isShort {
    final da = available;
    if (da == null) return false;
    return da < item.jars;
  }

  /// Wieviele Gläser fehlen, 0 wenn genug da oder nicht beurteilbar.
  double get missing => isShort ? item.jars - available! : 0;

  /// „12 von 24 da", „nicht im Lager geführt".
  String get stockLabel {
    final da = available;
    if (da == null) return 'nicht im Lager geführt';
    return '${_ganz(da)} von ${item.jars} da';
  }

  static String _ganz(double wert) =>
      wert == wert.roundToDouble() ? wert.toStringAsFixed(0) : wert.toString();
}

/// Eine Bestellzeile mit dem Posten, aus dem ihre Gläser gehen.
///
/// Entsteht nur, wenn der Posten geführt wird: Was die App nicht kennt,
/// kann sie nicht ausbuchen – und geraten wird nicht.
class OrderSaleLine {
  final OrderItemModel item;
  final StockBalance balance;

  const OrderSaleLine({required this.item, required this.balance});

  int get jars => item.jars;

  /// „Sommerblüte 500 g · 12 Gläser"
  String get label => '${item.label} · ${item.jarsLabel}';

  /// Der Bestand, nachdem gebucht ist. Darf negativ werden.
  double get afterwards => balance.quantity - jars;

  /// Geht der Bestand damit unter null?
  ///
  /// Kein Grund abzulehnen – die Gläser sind weg, und ein Minus ist die
  /// Wahrheit über eine Buchung, die anderswo fehlt. Es muss nur vorher
  /// dastehen.
  bool get goesNegative => afterwards < 0;

  /// „im Lager liegen 4 – der Bestand geht auf −2"
  String get warning =>
      'im Lager liegen '
      '${OrderCoverage._ganz(balance.quantity)} – der Bestand geht auf '
      '${OrderCoverage._ganz(afterwards).replaceFirst('-', '−')}';
}

/// Die Kartons, die mit einer Lieferung aus dem Lager gehen.
///
/// Eine Zeile je **Glasgröße** und nicht je Bestellzeile: Zwei Sorten in
/// 500-g-Gläsern reisen in denselben Kartons, und wer sie getrennt
/// rechnete, bekäme für 6 + 6 Gläser zwei Kartons statt einem.
///
/// Entsteht nur, wenn beides dasteht: ein Lagerposten der Warengruppe
/// [StockCategories.cartons] mit dieser Glasgröße **und** eine Zahl in
/// [CartonSizes]. Fehlt eines, gibt es keine Zeile – geraten wird nicht.
class OrderCartonLine {
  /// Der Karton-Posten, aus dem gebucht wird.
  final StockBalance balance;

  /// Für welche Glasgröße – in Gramm.
  final int jarSizeG;

  /// Wieviele Gläser dieser Größe rausgehen.
  final int jars;

  /// Wieviele Kartons dafür gebraucht werden.
  final int cartons;

  const OrderCartonLine({
    required this.balance,
    required this.jarSizeG,
    required this.jars,
    required this.cartons,
  });

  /// „500 g · 2 Kartons für 18 Gläser"
  String get label =>
      '${JarSizes.labelOf(jarSizeG)} · '
      '${cartons == 1 ? '1 Karton' : '$cartons Kartons'} für $jars Gläser';

  /// Der Bestand, nachdem gebucht ist. Darf negativ werden – wie bei den
  /// Gläsern ist ein Minus die Wahrheit über eine Buchung, die anderswo
  /// fehlt.
  double get afterwards => balance.quantity - cartons;

  bool get goesNegative => afterwards < 0;

  /// „im Lager liegen 1 – der Bestand geht auf −1"
  String get warning =>
      'im Lager liegen '
      '${OrderCoverage._ganz(balance.quantity)} – der Bestand geht auf '
      '${OrderCoverage._ganz(afterwards).replaceFirst('-', '−')}';
}

/// Gläser und Kartons einer Bestellung als zwei Zahlen.
///
/// Getrennt, weil es zwei Mengen sind: „12 Gläser und 1 Karton".
/// Zusammenaddiert stünde dort 13, und das wäre keine Menge, die es gibt.
///
/// Dient beiden Richtungen – was ausgebucht wird und was beim Wiederöffnen
/// zurückkommt. Der Satz dafür steht einmal da und nicht an jeder Meldung
/// neu.
class OrderStockAmount {
  final int jars;
  final int cartons;

  const OrderStockAmount({this.jars = 0, this.cartons = 0});

  bool get isEmpty => jars == 0 && cartons == 0;

  /// „12 Gläser und 1 Karton" – leer, wenn nichts gebucht war.
  String get label {
    if (isEmpty) return '';
    final teile = <String>[
      if (jars > 0) '$jars ${jars == 1 ? 'Glas' : 'Gläser'}',
      if (cartons > 0) '$cartons ${cartons == 1 ? 'Karton' : 'Kartons'}',
    ];
    return teile.join(' und ');
  }
}

/// Die Rechnungsposten, die aus einem Merkzettel würden – und was dabei
/// ohne Preis bleibt.
class OrderDraft {
  final List<InvoiceItemModel> items;

  /// Die Zeilen, zu denen kein Artikel passte. Die stehen mit 0,00 € auf der
  /// Rechnung, und der Imker muss den Preis eintragen.
  ///
  /// Geraten wird nicht: ein erfundener Preis sähe auf der Rechnung aus wie
  /// ein geprüfter. Eine 0,00 € fällt auf.
  final List<OrderItemModel> withoutPrice;

  const OrderDraft({required this.items, required this.withoutPrice});

  bool get hasGaps => withoutPrice.isNotEmpty;
}

/// Die Bestellung als Merkzettel: wer will was bis wann.
///
/// Die Rechnungen stehen hier als Liste und werden nicht abgefragt – der
/// Bildschirm hat sie ohnehin im Speicher. Damit ist alles Rechnen hier
/// ohne Oberfläche und ohne Datenbank prüfbar, wie bei [DocumentService]
/// und [PurchaseService].
class OrderService {
  final DatabaseService _db;

  OrderService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Die Rechnung, die aus [order] entstanden ist – `null`, wenn es keine
  /// gibt.
  ///
  /// Dieselbe Regel wie an den alten Bestell-Belegen
  /// ([DocumentService.invoiceFrom]): die Rechnung zeigt über
  /// [InvoiceModel.sourceId] auf ihre Quelle. Der Dokumenttyp wird dabei
  /// geprüft – ein Angebot, das aus derselben Quelle entstünde, rechnet
  /// nichts ab.
  static InvoiceModel? invoiceOf(OrderModel order, List<InvoiceModel> alle) {
    for (final dokument in alle) {
      if (dokument.isInvoice && dokument.sourceId == order.id) return dokument;
    }
    return null;
  }

  /// Ist aus dem Merkzettel eine Rechnung geworden?
  static bool isInvoiced(OrderModel order, List<InvoiceModel> alle) =>
      invoiceOf(order, alle) != null;

  /// Ist der Merkzettel vom Tisch?
  ///
  /// Zwei Wege führen dahin: eine Rechnung daraus, oder der Haken „erledigt"
  /// für den Direktverkauf ohne Beleg. Abgeleitet, nicht gespeichert – wird
  /// die Rechnung gelöscht, ist der Merkzettel von selbst wieder offen.
  ///
  /// **„Ausgeliefert" ist absichtlich kein dritter Weg.** Die Ware ist dann
  /// raus, aber nichts ist abgerechnet; der Merkzettel bleibt offen und
  /// nagt weiter, bis eine Rechnung auf ihn zeigt oder jemand ihn abhakt.
  /// Genau das soll er – sonst verschwände er mit der Lieferung aus der
  /// Liste und die Rechnung mit ihm.
  ///
  /// **„Wartet auf Barzahlung" ist auch keiner.** Die Gläser sind dann
  /// schon ausgebucht, aber das Geld ist nicht da; der Merkzettel bleibt
  /// offen und nagt – nur mit einem anderen Satz, siehe [waitsForCash].
  static bool isSettled(OrderModel order, List<InvoiceModel> alle) =>
      order.isDone || isInvoiced(order, alle);

  /// Ist die Ware raus, aber die Rechnung fehlt noch?
  ///
  /// Wer von Hand abhakt, meint „kein Beleg nötig" – das ist dann keine
  /// fehlende Rechnung mehr, sondern eine, die es nie geben sollte.
  ///
  /// Wartet die Bestellung auf Bargeld, fehlt auch keine Rechnung: dort ist
  /// abgemacht, dass bar bezahlt wird, und was aussteht, ist das Geld.
  /// Beides nebeneinander zu zeigen hieße, zweimal zu etwas zu drängen, von
  /// dem nur eines gemeint ist.
  static bool needsInvoice(OrderModel order, List<InvoiceModel> alle) =>
      order.isDelivered &&
      !order.isDone &&
      !order.isCashPending &&
      !isInvoiced(order, alle);

  /// Die Ware ist raus und ausgebucht, es fehlt nur noch das Bargeld.
  ///
  /// Der zweite Stand, der nagt – und der andere Satz dazu. Kommt eine
  /// Rechnung dazwischen, zählt sie: dann sagt die Rechnung, was bezahlt
  /// ist, und nicht mehr der Merkzettel.
  static bool waitsForCash(OrderModel order, List<InvoiceModel> alle) =>
      order.isCashPending && !isInvoiced(order, alle);

  /// Die offenen Merkzettel, der dringendste zuerst.
  static List<OrderModel> open(
    List<OrderModel> alle,
    List<InvoiceModel> rechnungen,
  ) => sorted(alle.where((o) => !isSettled(o, rechnungen)));

  /// Die erledigten – für den Filter „alle" und zum Nachschauen.
  static List<OrderModel> settled(
    List<OrderModel> alle,
    List<InvoiceModel> rechnungen,
  ) => sorted(alle.where((o) => isSettled(o, rechnungen)));

  /// Nach Termin: der früheste zuerst, Terminlose ans Ende.
  ///
  /// Terminlose nach hinten und nicht nach vorn: ein Merkzettel ohne Datum
  /// drängt nicht, und oben steht, was drängt. Unter Gleichen entscheidet,
  /// was zuerst aufgeschrieben wurde.
  ///
  /// Gerechnet wird mit [OrderModel.sortDate], nicht mit `dueDate`: ist die
  /// Ware raus, zählt der Liefertag, weil seitdem die Rechnung fehlt.
  static List<OrderModel> sorted(Iterable<OrderModel> alle) {
    final liste = alle.toList();
    liste.sort((a, b) {
      final ta = a.sortDate;
      final tb = b.sortDate;
      if (ta == null && tb == null) return a.createdAt.compareTo(b.createdAt);
      if (ta == null) return 1;
      if (tb == null) return -1;
      final nachTermin = ta.compareTo(tb);
      return nachTermin != 0 ? nachTermin : a.createdAt.compareTo(b.createdAt);
    });
    return liste;
  }

  /// Wie dringend der Merkzettel ist, gemessen an [heute].
  ///
  /// [heute] wird übergeben und nicht hier geholt: so ist jeder Rand
  /// prüfbar, und der Bildschirm fragt einmal nach der Uhrzeit statt je
  /// Karte. Gerechnet wird in ganzen Tagen – eine Bestellung, die heute
  /// fällig ist, ist um 23 Uhr nicht überfällig.
  /// Die Lieferung wird **zuerst** geprüft: ist die Ware raus, ist kein
  /// Termin mehr fällig, auch ein vergangener nicht. Sonst stünde an einer
  /// gelieferten Bestellung weiter „überfällig" und meinte etwas, das längst
  /// geschehen ist.
  static OrderDue dueOf(OrderModel order, DateTime heute) {
    if (order.isDelivered) return OrderDue.delivered;
    final termin = order.dueDate;
    if (termin == null) return OrderDue.none;
    final tage = _tagDifferenz(termin, heute);
    if (tage < 0) return OrderDue.overdue;
    if (tage == 0) return OrderDue.today;
    if (tage <= 7) return OrderDue.thisWeek;
    return OrderDue.later;
  }

  /// Wie lange die Rechnung schon fehlt, in ganzen Tagen – `null`, wenn
  /// nichts ausgeliefert wurde.
  ///
  /// In ganzen Tagen wie [dueOf]: eine Lieferung von gestern Abend ist einen
  /// Tag her, auch wenn seitdem erst zehn Stunden vergangen sind.
  static int? invoiceWaitDays(OrderModel order, DateTime heute) {
    final geliefert = order.deliveredAt;
    if (geliefert == null) return null;
    return -_tagDifferenz(geliefert, heute);
  }

  /// Drängt die fehlende Rechnung? Ab [OrderInvoiceDeadline.days] Tagen –
  /// von Haus aus fünf, einstellbar.
  static bool invoiceOverdue(int tage) => tage >= OrderInvoiceDeadline.days;

  /// „Rechnung fehlt seit 6 Tagen".
  ///
  /// Einmal geschrieben, weil die Bestellliste und der Start-Bildschirm
  /// denselben Satz sagen sollen – sie standen bei den Terminen schon
  /// zweimal da und liefen auseinander.
  static String invoiceWaitLabel(int tage) => switch (tage) {
    <= 0 => 'Rechnung fehlt – heute ausgeliefert',
    1 => 'Rechnung fehlt seit einem Tag',
    _ => 'Rechnung fehlt seit $tage Tagen',
  };

  /// Wie lange auf das Bargeld gewartet wird, in ganzen Tagen – `null`,
  /// wenn nicht darauf gewartet wird.
  ///
  /// Gerechnet wird vom Tag, an dem „wartet auf Barzahlung" gesetzt wurde,
  /// und nicht vom Liefertag: beides kann auseinanderliegen, und gewartet
  /// wird seit der Abmachung.
  static int? cashWaitDays(OrderModel order, DateTime heute) {
    final seit = order.cashPendingAt;
    if (seit == null) return null;
    return -_tagDifferenz(seit, heute);
  }

  /// Drängt das fehlende Bargeld? Dieselbe Frist wie bei der Rechnung –
  /// eine zweite Einstellung dafür wäre eine Zahl zu viel.
  static bool cashOverdue(int tage) => invoiceOverdue(tage);

  /// „Bargeld fehlt seit 6 Tagen".
  static String cashWaitLabel(int tage) => switch (tage) {
    <= 0 => 'Bargeld fehlt – seit heute',
    1 => 'Bargeld fehlt seit einem Tag',
    _ => 'Bargeld fehlt seit $tage Tagen',
  };

  static int _tagDifferenz(DateTime termin, DateTime heute) {
    final a = DateTime(termin.year, termin.month, termin.day);
    final b = DateTime(heute.year, heute.month, heute.day);
    return a.difference(b).inDays;
  }

  /// „24 × Sommerblüte 500 g · 12 × Raps 250 g" – der Merkzettel in einer
  /// Zeile, für die Liste.
  static String summaryOf(List<OrderItemModel> zeilen) =>
      zeilen.map((z) => z.summary).join(' · ');

  /// Wieviele Gläser insgesamt – für die Karte in der Liste.
  static int jarsOf(List<OrderItemModel> zeilen) =>
      zeilen.fold(0, (summe, z) => summe + z.jars);

  /// Je Zeile der passende Lagerposten und ob der Bestand reicht.
  ///
  /// Gesucht wird über **Sorte und Füllgewicht**, nicht über den Namen:
  /// genau so findet das Abfüllen seinen Posten
  /// ([HoneyService.planBookings]). Ein Namensvergleich würde „Honig
  /// Sommerblüte 500g" und „Sommerblüte, 500 g" für zwei Dinge halten.
  static List<OrderCoverage> coverage(
    List<OrderItemModel> zeilen,
    List<StockBalance> bestand,
  ) {
    return [
      for (final zeile in zeilen)
        OrderCoverage(item: zeile, balance: _posten(zeile, bestand)),
    ];
  }

  static StockBalance? _posten(
    OrderItemModel zeile,
    List<StockBalance> bestand,
  ) {
    for (final b in bestand) {
      if (b.item.isFilledJar &&
          b.item.variety == zeile.variety &&
          b.item.jarSizeG == zeile.jarSizeG) {
        return b;
      }
    }
    return null;
  }

  /// Die Rechnungsposten aus den Zeilen.
  ///
  /// Preis, Einheit, Beschreibung **und Steuersatz** kommen aus dem
  /// passenden Artikel – dort pflegt der Imker seine Preise, und der
  /// Honigsatz (7 %) steht am Artikel, nicht am Dokument. Passt kein
  /// Artikel, steht die Zeile mit 0,00 € da und in
  /// [OrderDraft.withoutPrice]; sie fehlt aber nicht: die Gläser sind
  /// bestellt, auch wenn der Preis noch eingetragen werden muss.
  ///
  /// Die Menge ist die **Anzahl Gläser**, nicht 1: der Artikel beschreibt
  /// ein Glas, und `quantity` der Artikelzeile ist seine Vorschlagsmenge,
  /// die hier nichts zu sagen hat.
  static OrderDraft invoiceLines(
    List<OrderItemModel> zeilen,
    List<InvoiceItemModel> artikel, {
    String invoiceId = '',
  }) {
    final posten = <InvoiceItemModel>[];
    final ohnePreis = <OrderItemModel>[];

    for (final zeile in zeilen) {
      final treffer = _artikel(zeile, artikel);
      if (treffer == null) ohnePreis.add(zeile);
      posten.add(
        InvoiceItemModel(
          id: const Uuid().v4(),
          invoiceId: invoiceId,
          description: treffer?.description ?? zeile.label,
          quantity: zeile.jars.toDouble(),
          unit: treffer?.unit ?? 'Glas',
          price: treffer?.price ?? 0,
          taxRate: treffer?.taxRate ?? 0,
          createdAt: DateTime.now(),
        ),
      );
    }
    return OrderDraft(items: posten, withoutPrice: ohnePreis);
  }

  /// Der Artikel zu einer Zeile.
  ///
  /// Hier **muss** über den Namen gegangen werden: ein Artikel hat keine
  /// Sorte und keine Größe, er ist eine Zeile Text mit einem Preis. Gesucht
  /// wird darum nach einer Beschreibung, in der Sorte und Größe beide
  /// vorkommen – „Honig Sommerblüte 500 g" passt, „Sommerblüte 250 g"
  /// nicht. Bei mehreren Treffern gewinnt der kürzeste: er enthält am
  /// wenigsten, was nicht gesucht war.
  static InvoiceItemModel? _artikel(
    OrderItemModel zeile,
    List<InvoiceItemModel> artikel,
  ) {
    final sorte = zeile.varietyLabel.toLowerCase();
    // „500 g" und „500g" sind dasselbe Glas, mit und ohne Leerzeichen.
    final groesse = '${zeile.jarSizeG}g';
    InvoiceItemModel? beste;
    for (final a in artikel) {
      final text = a.description.toLowerCase();
      final ohneLeer = text.replaceAll(' ', '');
      if (!text.contains(sorte)) continue;
      if (!ohneLeer.contains(groesse)) continue;
      if (beste == null || a.description.length < beste.description.length) {
        beste = a;
      }
    }
    return beste;
  }

  // ── Mit der Datenbank ──

  /// Anlegen: Merkzettel und Zeilen in einem Schritt.
  Future<OrderModel> create({
    required String customerId,
    required List<OrderItemModel> items,
    DateTime? wantedBy,
    DateTime? plannedDate,
    String? note,
  }) async {
    final jetzt = DateTime.now();
    final order = OrderModel(
      id: const Uuid().v4(),
      customerId: customerId,
      wantedBy: wantedBy,
      plannedDate: plannedDate,
      note: _leerIstNull(note),
      createdAt: jetzt,
    );
    await _db.insertOrder(order);
    await _db.replaceOrderItems(order.id, items);
    FeedbackService.logUserAction(
      'Bestellung angelegt',
      context: {'zeilen': items.length.toString()},
    );
    return order;
  }

  /// Ändern: dieselben Felder, dieselben Zeilen.
  Future<OrderModel> update(
    OrderModel order, {
    required String customerId,
    required List<OrderItemModel> items,
    DateTime? wantedBy,
    DateTime? plannedDate,
    String? note,
  }) async {
    final notiz = _leerIstNull(note);
    final neu = order.copyWith(
      customerId: customerId,
      wantedBy: wantedBy,
      clearWantedBy: wantedBy == null,
      plannedDate: plannedDate,
      clearPlannedDate: plannedDate == null,
      note: notiz,
      clearNote: notiz == null,
      updatedAt: DateTime.now(),
    );
    await _db.updateOrder(neu);
    await _db.replaceOrderItems(neu.id, items);
    return neu;
  }

  /// Welche Gläser beim Abhaken aus dem Lager gehen.
  ///
  /// Nichts wird dafür neu gerechnet: [coverage] paart jede Zeile schon mit
  /// ihrem Posten – über Sorte **und** Größe, nicht über den Namen wie bei
  /// der Rechnung. Zeilen ohne Posten und Zeilen über null Gläser fallen
  /// heraus; sie buchen nichts, und das steht im Blatt daneben.
  static List<OrderSaleLine> saleLines(List<OrderCoverage> coverage) => [
    for (final c in coverage)
      if (c.balance != null && c.item.jars > 0)
        OrderSaleLine(item: c.item, balance: c.balance!),
  ];

  /// Welche Kartons mit der Lieferung aus dem Lager gehen.
  ///
  /// Gerechnet wird aus den **Bestellzeilen** und nicht aus [saleLines]: Der
  /// Karton wird gebraucht, weil Gläser rausgehen, und nicht, weil deren
  /// Posten im Lager geführt wird. Sonst reiste eine Sorte, die niemand im
  /// Bestand führt, ohne Karton.
  ///
  /// **Hier wird aufgerundet**, anders als in [CartonSizes.label]. Das ist
  /// kein Widerspruch, sondern eine andere Frage: `label` sagt, wieviele
  /// **volle** Kartons eine Menge ergibt („4 Kartons + 1"), und darf
  /// deshalb nicht runden. Hier geht es darum, wieviele Kartons vom Stapel
  /// genommen werden – und für 49 Gläser sind das fünf, auch wenn der
  /// fünfte halb leer bleibt.
  static List<OrderCartonLine> cartonLines(
    List<OrderItemModel> zeilen,
    List<StockBalance> bestand,
  ) {
    final glaeser = <int, int>{};
    for (final zeile in zeilen) {
      if (zeile.jars <= 0) continue;
      glaeser[zeile.jarSizeG] = (glaeser[zeile.jarSizeG] ?? 0) + zeile.jars;
    }
    final kartons = <OrderCartonLine>[];
    for (final groesse in glaeser.keys.toList()..sort()) {
      final jeKarton = CartonSizes.per(groesse);
      if (jeKarton == null) continue;
      final posten = _kartonPosten(groesse, bestand);
      if (posten == null) continue;
      final anzahl = glaeser[groesse]!;
      kartons.add(
        OrderCartonLine(
          balance: posten,
          jarSizeG: groesse,
          jars: anzahl,
          // Aufgerundet ohne Fließkomma: (a + b − 1) ~/ b.
          cartons: (anzahl + jeKarton - 1) ~/ jeKarton,
        ),
      );
    }
    return kartons;
  }

  /// Der Karton-Posten für eine Glasgröße – `null`, wenn keiner geführt
  /// wird. Gesucht wird über Warengruppe **und** Füllgewicht, wie bei den
  /// Gewährverschlüssen: eine Sorte hat ein Karton nicht.
  static StockBalance? _kartonPosten(int jarSizeG, List<StockBalance> bestand) {
    for (final b in bestand) {
      if (b.item.category == StockCategories.cartons &&
          b.item.jarSizeG == jarSizeG) {
        return b;
      }
    }
    return null;
  }

  /// Die Gläser und Kartons einer Bestellung ausbuchen.
  ///
  /// Eine Stelle für beide Wege, die buchen – „ohne Rechnung erledigt" und
  /// „wartet auf Barzahlung". Dieselbe Buchung zweimal hinzuschreiben wäre
  /// ein Fehler, auch wenn beide Fassungen stimmten: die zweite läuft
  /// irgendwann der ersten davon.
  ///
  /// Frühere Buchungen desselben Merkzettels weichen in jedem Fall den
  /// neuen: Was an einer Bestellung hängt, ist genau das, was zuletzt
  /// bestätigt wurde – ein zweites Bestätigen zählt nicht doppelt, und ein
  /// Wechsel vom einen Weg auf den anderen bucht nicht obendrauf.
  Future<void> _bookSale(
    OrderModel order, {
    required List<OrderSaleLine> lines,
    required List<OrderCartonLine> cartons,
    required String reasonNote,
    DateTime? date,
  }) async {
    await _db.deleteStockMovementsForOrder(order.id);
    final stock = StockService(_db);
    final tag = date ?? DateTime.now();
    for (final zeile in lines) {
      await stock.book(
        itemId: zeile.balance.item.id,
        quantity: -zeile.jars.toDouble(),
        reason: StockReasons.sale,
        date: tag,
        note: '$reasonNote · ${zeile.item.label}',
        orderId: order.id,
      );
    }
    for (final karton in cartons) {
      await stock.book(
        itemId: karton.balance.item.id,
        quantity: -karton.cartons.toDouble(),
        reason: StockReasons.sale,
        date: tag,
        note: '$reasonNote · ${karton.label}',
        orderId: order.id,
      );
    }
  }

  /// Ohne Rechnung vom Tisch: abhaken **und** die Gläser ausbuchen.
  ///
  /// Der Direktverkauf an der Tür war bis hierher der einzige Weg, bei dem
  /// die Ware weggeht und das Lager es nicht erfährt. Seit es die Zahl
  /// „frei zum Verkauf" gibt ([JarAvailability]), ist das nicht nur eine
  /// Lücke im Bestand, sondern eine falsche Auskunft: Die Gläser stünden
  /// hinterher wieder als verkäuflich da.
  ///
  /// [lines] ist, was der Imker im Blatt bestätigt hat – leer heißt „nur
  /// abhaken", etwa weil er die Gläser längst von Hand ausgebucht hat.
  /// [cartons] genauso: was leer bleibt, wird nicht gebucht.
  Future<OrderModel> settleWithoutInvoice(
    OrderModel order, {
    List<OrderSaleLine> lines = const [],
    List<OrderCartonLine> cartons = const [],
    DateTime? date,
  }) async {
    await _bookSale(
      order,
      lines: lines,
      cartons: cartons,
      reasonNote: 'Direktverkauf',
      date: date,
    );
    return setDone(order, true);
  }

  /// Geliefert und ausgebucht, das Bargeld kommt noch.
  ///
  /// Der dritte Weg aus einer Bestellung, und der einzige, der die Ware
  /// ausbucht **ohne** den Merkzettel vom Tisch zu nehmen: Die Gläser sind
  /// weg – das muss das Lager wissen, sonst stünden sie weiter als
  /// verkäuflich da ([JarAvailability]) – aber bezahlt ist noch nichts, und
  /// solange nagt der Zettel weiter.
  ///
  /// Zweimal setzen schiebt das Datum **nicht** nach vorn: Gewartet wird
  /// seit der Abmachung, und wer die Kartonzahl berichtigt, soll damit nicht
  /// die Wartezeit zurückstellen.
  ///
  /// Gedacht für einen Merkzettel, der **ausgeliefert** ist – der Bildschirm
  /// bietet den Weg erst dann an. Hier wird es nicht erzwungen und
  /// `deliveredAt` auch nicht nebenbei gesetzt: Was der Imker über die
  /// Lieferung festgehalten hat, gehört ihm, und eine Lieferung, die sich
  /// selbst einträgt, stünde später als seine Eingabe da.
  Future<OrderModel> markCashPending(
    OrderModel order, {
    List<OrderSaleLine> lines = const [],
    List<OrderCartonLine> cartons = const [],
    DateTime? date,
  }) async {
    await _bookSale(
      order,
      lines: lines,
      cartons: cartons,
      reasonNote: 'Barverkauf',
      date: date,
    );
    final neu = order.copyWith(
      cashPendingAt: order.cashPendingAt ?? (date ?? DateTime.now()),
      updatedAt: DateTime.now(),
    );
    await _db.updateOrder(neu);
    FeedbackService.logUserAction('Bestellung wartet auf Barzahlung');
    return neu;
  }

  /// Zurück auf offen – und die Gläser und Kartons zurück ins Lager.
  ///
  /// Nimmt beide Haken weg, „erledigt" und „wartet auf Barzahlung": Was hier
  /// zurückgenommen wird, ist der ganze Abgang, und ein stehengebliebener
  /// zweiter Stand hieße, die Bestellung sei noch halb raus.
  ///
  /// Gibt zurück, was zurückkommt, damit der Bildschirm es sagen kann –
  /// Gläser und Kartons getrennt.
  Future<OrderStockAmount> reopenWithoutInvoice(OrderModel order) async {
    final gebucht = await _db.getStockMovementsForOrder(order.id);
    await _db.deleteStockMovementsForOrder(order.id);
    final kartonIds = <String>{
      for (final posten in await _db.getAllStockItems())
        if (posten.category == StockCategories.cartons) posten.id,
    };
    var glaeser = 0;
    var kartons = 0;
    for (final b in gebucht) {
      final menge = b.quantity.abs().round();
      if (kartonIds.contains(b.itemId)) {
        kartons += menge;
      } else {
        glaeser += menge;
      }
    }
    final neu = order.copyWith(
      clearDoneAt: true,
      clearCashPendingAt: true,
      updatedAt: DateTime.now(),
    );
    await _db.updateOrder(neu);
    FeedbackService.logUserAction('Bestellung wieder offen');
    return OrderStockAmount(jars: glaeser, cartons: kartons);
  }

  /// Von Hand abhaken – oder den Haken wieder wegnehmen.
  Future<OrderModel> setDone(OrderModel order, bool erledigt) async {
    final neu = order.copyWith(
      doneAt: erledigt ? DateTime.now() : null,
      clearDoneAt: !erledigt,
      updatedAt: DateTime.now(),
    );
    await _db.updateOrder(neu);
    FeedbackService.logUserAction(
      erledigt ? 'Bestellung erledigt' : 'Bestellung wieder offen',
    );
    return neu;
  }

  /// Die Lieferung festhalten – oder zurücknehmen.
  ///
  /// Zwilling von [setDone], mit einem Unterschied: hier ist nichts vom
  /// Tisch. Der Merkzettel bleibt offen, bis eine Rechnung daraus wird.
  Future<OrderModel> setDelivered(OrderModel order, bool geliefert) async {
    final neu = order.copyWith(
      deliveredAt: geliefert ? DateTime.now() : null,
      clearDeliveredAt: !geliefert,
      updatedAt: DateTime.now(),
    );
    await _db.updateOrder(neu);
    FeedbackService.logUserAction(
      geliefert ? 'Bestellung ausgeliefert' : 'Lieferung zurückgenommen',
    );
    return neu;
  }

  /// Macht aus dem Merkzettel eine Rechnung: eigene Nummer, Stand
  /// „Entwurf", Posten aus den Zeilen und den Preisen der Artikelliste.
  ///
  /// Der Merkzettel bleibt stehen. Er ist der Grund, aus dem die Rechnung
  /// kam, und über [InvoiceModel.sourceId] gilt er von da an als
  /// abgerechnet – ohne dass irgendwo ein Stand dafür gespeichert wird.
  ///
  /// Die Rechnung kommt als Entwurf: Preise und Nummer will der Imker sehen,
  /// bevor sie raus geht. Was dabei ohne Preis blieb, steht im Ergebnis.
  Future<OrderInvoice> toInvoice(OrderModel order) async {
    final zeilen = await _db.getOrderItems(order.id);
    final artikel = await _db.getAllArticles();
    final kunde = await _db.getCustomer(order.customerId);
    final firmen = await _db.getAllCompanies();

    final format = PersonalizationService().text(
      AppTexts.invoiceNumberPattern,
      InvoiceNumberGenerator.defaultPattern,
    );
    final nummer = InvoiceNumberGenerator.generate(
      pattern: format,
      existingNumbers: await _db.getAllInvoiceNumbers(),
      customerName: kunde?.name,
      customerNumber: kunde?.customerNumber,
    );

    final kennung = const Uuid().v4();
    final entwurf = invoiceLines(zeilen, artikel, invoiceId: kennung);
    final summen = DocumentService.totals(entwurf.items, isGrossPrice: true);

    final rechnung = InvoiceModel(
      id: kennung,
      invoiceNumber: nummer,
      companyId: firmen.isNotEmpty ? firmen.first.id : 'default',
      customerId: order.customerId,
      date: DateTime.now(),
      paymentTerms: 14,
      // Der Satz am Dokument ist nur die Vorbelegung für neue Posten; was
      // gerechnet wird, steht an den Posten selbst.
      taxRate: entwurf.items.isNotEmpty ? entwurf.items.first.taxRate : 0,
      subtotal: summen['subtotal']!,
      vat: summen['vat']!,
      total: summen['total']!,
      status: 'draft',
      documentType: 'invoice',
      // Der Liefertermin ist eine Tatsache über diesen Vorgang – ihn beim
      // Umwandeln wegzuwerfen hieße, ihn zu vergessen. Der **wirkliche**
      // Liefertag geht dabei vor: wurde schon ausgeliefert, ist er die
      // Tatsache und der geplante nur noch der Plan, der es war.
      deliveryDate: order.deliveredAt ?? order.plannedDate ?? order.wantedBy,
      sourceId: order.id,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await _db.insertInvoice(rechnung);
    for (final posten in entwurf.items) {
      await _db.insertInvoiceItem(posten);
    }

    FeedbackService.logUserAction(
      'Rechnung aus Bestellung',
      context: {
        'posten': entwurf.items.length.toString(),
        'ohnePreis': entwurf.withoutPrice.length.toString(),
      },
    );
    return OrderInvoice(invoice: rechnung, draft: entwurf);
  }

  Future<void> delete(OrderModel order) => _db.deleteOrder(order.id);

  static String? _leerIstNull(String? wert) {
    final getrimmt = (wert ?? '').trim();
    return getrimmt.isEmpty ? null : getrimmt;
  }
}

/// Was beim Umwandeln herauskam: die Rechnung und was dabei ohne Preis blieb.
class OrderInvoice {
  final InvoiceModel invoice;
  final OrderDraft draft;

  const OrderInvoice({required this.invoice, required this.draft});
}
