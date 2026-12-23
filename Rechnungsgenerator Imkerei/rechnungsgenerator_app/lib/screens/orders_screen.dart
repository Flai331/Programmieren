import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/document_service.dart';
import '../services/jar_availability_service.dart';
import '../services/order_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../utils/status_style.dart';
import '../widgets/zeile_mit_anhang.dart';
import 'invoice_edit_screen.dart';
import 'order_edit_screen.dart';

/// **Alle** Bestellungen: wer will was bis wann.
///
/// Eine Karte je Merkzettel, der dringendste oben. Zwei Knöpfe entscheiden,
/// wie ein Vorgang zu Ende geht: **Rechnung daraus machen** für den
/// gewöhnlichen Weg, **erledigt** für den Direktverkauf ohne Beleg. Ohne
/// den zweiten zöge sich die Liste mit Vorgängen zu, die längst vom Tisch
/// sind.
///
/// Zwei weitere Knöpfe beenden **nichts**, und das ist Absicht.
/// **Ausgeliefert** hält fest, dass die Ware raus ist, während die Rechnung
/// noch fehlt; der Merkzettel bleibt unter „offen" und trägt die Marke
/// „Rechnung fehlt" (siehe [OrderService.needsInvoice]). **Wartet auf
/// Barzahlung** geht einen Schritt weiter: Die Gläser und die Kartons gehen
/// aus dem Lager – sonst stünden sie weiter als verkäuflich da – aber
/// bezahlt ist nichts, und die Marke sagt „wartet auf Bargeld" (siehe
/// [OrderService.waitsForCash]). Erst „bar bezahlt" nimmt den Zettel vom
/// Tisch, und „zurücknehmen" holt den ganzen Abgang zurück.
///
/// **Die alten Bestell-Belege stehen hier mit**, unten in ihrer eigenen
/// Gruppe (siehe [_Beleg]). Sie standen einmal in der Belegliste, und wer
/// dort eine gerade gespeicherte Bestellung suchte, fand eine leere Liste:
/// Zwei Orte für eine Sache heißt, am falschen zu suchen. Es gibt jetzt
/// einen Ort, und von hier führt kein Weg mehr zu einer zweiten Liste.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

/// Was die Liste über einen Merkzettel weiß – einmal gerechnet, nicht je
/// Karte neu.
class _Karte {
  final OrderModel order;
  final List<OrderItemModel> items;
  final String customer;
  final OrderDue due;
  final InvoiceModel? invoice;
  final List<OrderCoverage> coverage;

  /// Die Kartons, die mit der Lieferung rausgehen – leer, wenn keine
  /// geführt werden. Einmal in `_load` gerechnet, wie die Deckung.
  final List<OrderCartonLine> cartons;

  /// Wie lange die Rechnung schon fehlt – `null`, wenn nicht ausgeliefert.
  /// Einmal in `_load` gerechnet, wo die Uhrzeit liegt.
  final int? invoiceWaitDays;

  /// Wie lange auf das Bargeld gewartet wird – `null`, wenn nicht darauf
  /// gewartet wird.
  final int? cashWaitDays;

  const _Karte({
    required this.order,
    required this.items,
    required this.customer,
    required this.due,
    required this.invoice,
    required this.coverage,
    required this.cartons,
    required this.invoiceWaitDays,
    required this.cashWaitDays,
  });

  bool get isInvoiced => invoice != null;

  /// Ware raus, Rechnung fehlt. Siehe [OrderService.needsInvoice] – hier
  /// ohne die Rechnungsliste, weil [invoice] sie schon beantwortet hat.
  bool get needsInvoice =>
      order.isDelivered && !order.isDone && !order.isCashPending && !isInvoiced;

  /// Ware raus und ausgebucht, das Bargeld fehlt. Siehe
  /// [OrderService.waitsForCash].
  bool get waitsForCash => order.isCashPending && !isInvoiced;

  /// Fehlt für irgendeine Zeile etwas im Lager?
  bool get isShort => coverage.any((d) => d.isShort);

  /// Die Zeilen, für die nicht genug da ist – für den Hinweis an der Karte.
  String get shortLabel => coverage
      .where((d) => d.isShort)
      .map((d) => '${d.item.label}: ${d.missing.toStringAsFixed(0)} fehlen')
      .join(' · ');
}

/// Ein alter Bestell-Beleg, wie er in dieser Liste steht.
///
/// **Kein Merkzettel.** Er trägt eine Nummer (`BE-…`), Posten mit Preisen,
/// eine Summe und ein PDF – und darum weder den Liefer-Haken noch die
/// Lagerauskunft, die ein Merkzettel hat. So wurden Bestellungen angelegt,
/// bevor sie Merkzettel wurden.
///
/// Umgeschrieben wird er **nicht**: Aus „Honig Sommerblüte 500g, 24 ×
/// 5,80 €" ließen sich Sorte und Glasgröße nur raten, und Nummer und Preise
/// gingen dabei verloren. Er bleibt ein Beleg und steht nur hier statt in
/// der Belegliste – damit es einen Ort für Bestellungen gibt und nicht zwei.
class _Beleg {
  final InvoiceModel doc;
  final String customer;

  /// Die Rechnung, die daraus wurde – `null`, solange keine da ist.
  ///
  /// Abgelesen wie am Merkzettel und nicht gespeichert
  /// ([DocumentService.invoiceFrom]): löschte man die Rechnung wieder, wäre
  /// der Beleg von selbst wieder offen.
  final InvoiceModel? invoice;

  const _Beleg({
    required this.doc,
    required this.customer,
    required this.invoice,
  });

  /// Vom Tisch? Nur, wenn eine Rechnung darauf zeigt.
  ///
  /// Die eigenen Stände des Belegs („offen / bereit / geliefert") sagen
  /// dazu nichts: „geliefert" heißt, die Ware ist raus – dieselbe
  /// Unterscheidung, die am Merkzettel [OrderService.needsInvoice] trifft.
  bool get isSettled => invoice != null;
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _warn = Color(0xFFff6b6b);
  static const _ok = Color(0xFF22c55e);
  static const _amber = Color(0xFFf59e0b);

  final _db = DatabaseService();
  final _orders = OrderService();

  /// `true` zeigt nur die offenen – so öffnet die Liste.
  bool _nurOffen = true;

  List<_Karte> _offen = const [];
  List<_Karte> _erledigt = const [];

  /// Die alten Bestell-Belege, getrennt wie die Merkzettel: einer ohne
  /// Rechnung darauf ist eine offene Bestellung und zählt mit.
  List<_Beleg> _belegeOffen = const [];
  List<_Beleg> _belegeFertig = const [];

  /// Was insgesamt versprochen ist und was frei bleibt – über **alle**
  /// offenen Bestellungen zusammen.
  ///
  /// Die Karte darunter zeigt je Bestellung „12 von 24 da"; das beruhigt
  /// zu Unrecht, weil jede Bestellung dabei denselben Bestand sieht. Erst
  /// diese Zahlen sagen, ob der Bestand für **alle** reicht.
  List<JarPool> _toepfe = const [];

  /// Der Satz über die alten Bestell-Belege, die hier nicht mitgerechnet
  /// werden können – `null`, wenn es keine gibt.
  String? _nichtGezaehlt;

  /// Führt der Betrieb überhaupt Kartons im Lager?
  ///
  /// Daran hängt, ob im Blatt der Hinweis steht, für welche Glasgröße
  /// **kein** Karton gebucht wird. Wer keine Kartons führt, soll den Satz
  /// nicht an jeder Bestellung lesen – er würde etwas vermissen lassen, was
  /// er nie eingerichtet hat.
  bool _fuehrtKartons = false;

  bool _laedt = true;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Bestellungen');
    _load();
  }

  Future<void> _load() async {
    try {
      final alle = await _db.getAllOrders();
      final zeilen = await _db.getAllOrderItems();
      final rechnungen = await _db.getAllInvoices();
      final kunden = await _db.getAllCustomers();
      final bestand = await StockService().loadBalances();

      final nachKunde = {for (final k in kunden) k.id: k.name};
      final nachOrder = <String, List<OrderItemModel>>{};
      for (final z in zeilen) {
        nachOrder.putIfAbsent(z.orderId, () => []).add(z);
      }
      final heute = DateTime.now();

      _Karte karte(OrderModel o) {
        final meine = nachOrder[o.id] ?? const <OrderItemModel>[];
        return _Karte(
          order: o,
          items: meine,
          customer: nachKunde[o.customerId] ?? 'Unbekannter Kunde',
          due: OrderService.dueOf(o, heute),
          invoice: OrderService.invoiceOf(o, rechnungen),
          coverage: OrderService.coverage(meine, bestand),
          cartons: OrderService.cartonLines(meine, bestand),
          invoiceWaitDays: OrderService.invoiceWaitDays(o, heute),
          cashWaitDays: OrderService.cashWaitDays(o, heute),
        );
      }

      // Keine zusätzliche Abfrage: alle vier Listen liegen schon hier.
      final toepfe = JarAvailability.pools(
        orders: alle,
        items: zeilen,
        invoices: rechnungen,
        stock: bestand,
      );

      final offen = OrderService.open(alle, rechnungen).map(karte).toList();
      final fertig = OrderService.settled(alle, rechnungen).map(karte).toList();

      // Die alten Bestell-Belege liegen in derselben Abfrage, die schon
      // gelaufen ist – eine zweite braucht es nicht. Das Neueste zuerst:
      // ein Beleg hat keinen Termin, nach dem man ihn ordnen könnte, er ist
      // Geschichte, und Geschichte liest man von hinten.
      final belege = [
        for (final dok in rechnungen)
          if (dok.isOrder)
            _Beleg(
              doc: dok,
              customer: nachKunde[dok.customerId] ?? 'Unbekannter Kunde',
              invoice: DocumentService.invoiceFrom(dok, rechnungen),
            ),
      ]..sort((a, b) => b.doc.date.compareTo(a.doc.date));

      if (!mounted) return;
      setState(() {
        _offen = offen;
        _erledigt = fertig;
        _belegeOffen = belege.where((b) => !b.isSettled).toList();
        _belegeFertig = belege.where((b) => b.isSettled).toList();
        _toepfe = toepfe;
        _fuehrtKartons = bestand.any(
          (b) => b.item.category == StockCategories.cartons,
        );
        _nichtGezaehlt = JarAvailability.uncountedLabel(rechnungen);
        _laedt = false;
      });
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'Orders._load');
      if (mounted) setState(() => _laedt = false);
    }
  }

  Future<void> _neu() async {
    final angelegt = await Navigator.of(context).push<OrderModel>(
      MaterialPageRoute(builder: (_) => const OrderEditScreen()),
    );
    if (angelegt != null) await _load();
  }

  Future<void> _aendern(OrderModel order) async {
    final geaendert = await Navigator.of(context).push<OrderModel>(
      MaterialPageRoute(builder: (_) => OrderEditScreen(order: order)),
    );
    if (geaendert != null) await _load();
  }

  /// Die Rechnung daraus machen – und sie gleich öffnen.
  ///
  /// Sie kommt als Entwurf: Preise und Nummer will der Imker sehen, bevor
  /// sie raus geht. Blieb eine Zeile ohne Preis, steht das in der Meldung –
  /// geraten wird nichts.
  Future<void> _zurRechnung(_Karte karte) async {
    final schon = karte.invoice;
    if (schon != null) {
      _snack('Dazu gibt es schon ${schon.invoiceNumber}.');
      return;
    }
    try {
      final ergebnis = await _orders.toInvoice(karte.order);
      if (!mounted) return;
      final luecken = ergebnis.draft.withoutPrice;
      _snack(
        luecken.isEmpty
            ? 'Rechnung ${ergebnis.invoice.invoiceNumber} angelegt.'
            : 'Rechnung ${ergebnis.invoice.invoiceNumber} angelegt – '
                  '${luecken.length == 1 ? 'eine Zeile' : '${luecken.length} Zeilen'} '
                  'ohne Preis: kein passender Artikel.',
      );
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => InvoiceEditScreen(invoiceId: ergebnis.invoice.id),
        ),
      );
      await _load();
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'Orders._zurRechnung');
      _snack('Fehler: $e', err: true);
    }
  }

  /// Ohne Rechnung vom Tisch – erst vorlegen, dann buchen.
  ///
  /// Seine Frage war: „Es gibt auch Bestellungen, für die ich keine Rechnung
  /// erzeugen muss." Den Haken gab es schon; was fehlte, war die Buchung.
  /// Der Direktverkauf an der Tür war der einzige Weg, bei dem die Gläser
  /// weggehen und das Lager es nicht erfährt – und seit die Liste „frei zum
  /// Verkauf" rechnet, ist das nicht nur eine Lücke, sondern eine falsche
  /// Auskunft.
  Future<void> _ohneRechnungErledigen(_Karte karte) async {
    await _ausbuchen(
      karte,
      title: 'Ohne Rechnung vom Tisch',
      intro:
          'Geld in die Hand, kein Beleg. Der Merkzettel verschwindet '
          'aus „offen“.',
      bookLabel: 'Abhaken und buchen',
      onlyLabel: 'nur abhaken, nichts buchen',
      logContext: 'Orders._ohneRechnungErledigen',
      doneWithout: 'Vom Tisch – im Lager wurde nichts gebucht.',
      buchen: (zeilen, kartons) => _orders.settleWithoutInvoice(
        karte.order,
        lines: zeilen,
        cartons: kartons,
      ),
    );
  }

  /// Geliefert und ausgebucht, das Bargeld kommt noch.
  ///
  /// Seine Frage war: „Ich will eine Bestellung auf nicht bezahlt setzen
  /// können, die Gläser sollen aber schon rausgebucht werden." Genau das
  /// macht dieser Weg – und darum bleibt der Merkzettel unter „offen"
  /// stehen: Was aussteht, ist nicht die Ware, sondern das Geld.
  Future<void> _barzahlungAbwarten(_Karte karte) async {
    await _ausbuchen(
      karte,
      title: 'Wartet auf Barzahlung',
      intro:
          'Die Ware ist raus und wird ausgebucht, bezahlt ist noch '
          'nichts. Der Merkzettel bleibt unter „offen“, bis das Geld da '
          'ist.',
      bookLabel: 'Ausbuchen und auf Geld warten',
      onlyLabel: 'nur vormerken, nichts buchen',
      logContext: 'Orders._barzahlungAbwarten',
      doneWithout: 'Vorgemerkt – im Lager wurde nichts gebucht.',
      buchen: (zeilen, kartons) =>
          _orders.markCashPending(karte.order, lines: zeilen, cartons: kartons),
    );
  }

  /// Der gemeinsame Ablauf der beiden Wege, die ausbuchen.
  ///
  /// Vorgelegt wird in beiden Fällen, weil es den Fall gibt, dass er die
  /// Gläser längst von Hand ausgebucht hat. Ohne „nichts buchen" wäre die
  /// Doppelbuchung nicht vermeidbar.
  Future<void> _ausbuchen(
    _Karte karte, {
    required String title,
    required String intro,
    required String bookLabel,
    required String onlyLabel,
    required String logContext,
    required String doneWithout,
    required Future<OrderModel> Function(
      List<OrderSaleLine> lines,
      List<OrderCartonLine> cartons,
    )
    buchen,
  }) async {
    final zeilen = OrderService.saleLines(karte.coverage);
    final wahl = await showModalBottomSheet<_Abhaken>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _DoneSheet(
        karte: karte,
        lines: zeilen,
        cartons: karte.cartons,
        showCartonGaps: _fuehrtKartons,
        title: title,
        intro: intro,
        bookLabel: bookLabel,
        onlyLabel: onlyLabel,
      ),
    );
    if (wahl == null || !mounted) return;

    final bucht = wahl == _Abhaken.buchen;
    try {
      await buchen(bucht ? zeilen : const [], bucht ? karte.cartons : const []);
      final menge = OrderStockAmount(
        jars: zeilen.fold<int>(0, (s, z) => s + z.jars),
        cartons: karte.cartons.fold<int>(0, (s, k) => s + k.cartons),
      );
      _snack(
        bucht && !menge.isEmpty
            ? '${menge.label} aus dem Lager gebucht.'
            : doneWithout,
      );
    } catch (e) {
      FeedbackService.logError(e.toString(), context: logContext);
      _snack('Fehler: $e', err: true);
    }
    await _load();
  }

  /// Das Bargeld ist da: abhaken, die Buchungen bleiben stehen.
  Future<void> _barBezahlt(_Karte karte) async {
    try {
      await _orders.setDone(karte.order, true);
      _snack('Bar bezahlt – vom Tisch. Die Lagerbuchungen bleiben stehen.');
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'Orders._barBezahlt');
      _snack('Fehler: $e', err: true);
    }
    await _load();
  }

  /// Zurück auf offen – und sagen, was dabei ins Lager zurückkommt.
  Future<void> _wiederOeffnen(_Karte karte) async {
    try {
      final zurueck = await _orders.reopenWithoutInvoice(karte.order);
      _snack(
        zurueck.isEmpty
            ? 'Wieder offen.'
            : 'Wieder offen – ${zurueck.label} kommen zurück ins Lager.',
      );
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'Orders._wiederOeffnen');
      _snack('Fehler: $e', err: true);
    }
    await _load();
  }

  /// Die Lieferung festhalten – und dabei sagen, dass es *nicht* vorbei ist.
  ///
  /// Der Satz in der Meldung ist der Punkt: Wer „ausgeliefert" antippt,
  /// könnte sonst glauben, der Vorgang sei abgeschlossen. Er bleibt offen,
  /// bis die Rechnung da ist.
  Future<void> _geliefertSetzen(_Karte karte, bool geliefert) async {
    final neu = await _orders.setDelivered(karte.order, geliefert);
    if (mounted) {
      _snack(
        geliefert
            ? 'Ausgeliefert am ${AppUtils.formatDate(neu.deliveredAt!)} – '
                  'die Rechnung fehlt noch.'
            : 'Lieferung zurückgenommen.',
      );
    }
    await _load();
  }

  Future<void> _loeschen(_Karte karte) async {
    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bestellung löschen?'),
        content: Text(
          '${karte.customer}: '
          '${OrderService.summaryOf(karte.items)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen', style: TextStyle(color: _warn)),
          ),
        ],
      ),
    );
    if (sicher != true) return;
    await _orders.delete(karte.order);
    if (mounted) _snack('Bestellung gelöscht.');
    await _load();
  }

  /// Einen alten Beleg öffnen – in seinem Editor, mit Nummer, Liefertermin
  /// und Posten. Was ein Beleg kann, kann er dort; hier steht er nur, damit
  /// man ihn findet.
  Future<void> _oeffneBeleg(_Beleg beleg) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InvoiceEditScreen(invoiceId: beleg.doc.id),
      ),
    );
    await _load();
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: err ? Colors.red : null),
    );
  }

  // ── Versprochen und frei ───────────────────────────────────────
  //
  // Die Karte, die es vorher nicht gab. Die Zeilenauskunft an jeder
  // Bestellung („12 von 24 da") hält **eine** Bestellung gegen den
  // Bestand – und jede sieht dabei den ganzen Bestand. Drei Bestellungen
  // über je 20 Gläser bei 24 im Lager: jede einzelne meldet „genug da",
  // und in Summe fehlen 36. Hier stehen die Versprechen zusammengezogen.

  /// Nur Töpfe, zu denen etwas versprochen ist.
  ///
  /// Ein Lagerposten ohne Bestellung wäre hier Lärm: Was im Lager liegt,
  /// steht im Lager, und diese Karte handelt von Zusagen.
  List<JarPool> get _versprochen =>
      _toepfe.where((t) => t.promised > 0).toList();

  Widget _toepfeKarte() {
    final toepfe = _versprochen;
    final satz = _nichtGezaehlt;
    if (toepfe.isEmpty && satz == null) return const SizedBox.shrink();

    final zuViel = JarAvailability.oversold(toepfe);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  zuViel.isEmpty
                      ? Icons.inventory_2_outlined
                      : Icons.warning_amber_rounded,
                  size: 16,
                  color: zuViel.isEmpty ? _peach : _warn,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Versprochen und frei',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (toepfe.isNotEmpty)
                  Text(
                    JarAvailability.totalLabel(toepfe),
                    style: const TextStyle(
                      fontSize: 11,
                      color: _muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            if (zuViel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                zuViel.length == 1
                    ? 'Bei einer Sorte ist mehr versprochen als da ist.'
                    : 'Bei ${zuViel.length} Sorten ist mehr versprochen '
                          'als da ist.',
                style: const TextStyle(
                  fontSize: 11,
                  color: _warn,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            for (final topf in toepfe) ...[
              const SizedBox(height: 8),
              _topfZeile(topf),
            ],
            if (satz != null) ...[
              const SizedBox(height: 10),
              Text(satz, style: const TextStyle(fontSize: 10, color: _muted)),
            ],
          ],
        ),
      ),
    );
  }

  /// Eine Sorte in einer Größe: oben der Name und was frei bleibt, darunter
  /// klein, woraus sich das ergibt.
  ///
  /// Die Herkunft der Zahl steht mit da, weil „12 frei" ohne „48
  /// versprochen, 60 da" eine Behauptung wäre, die man nicht nachrechnen
  /// kann.
  Widget _topfZeile(JarPool topf) {
    final farbe = topf.isOversold ? _warn : (topf.isTracked ? _ok : _muted);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: topf.isOversold
              ? _warn.withAlpha(120)
              : const Color(0x14ffffff),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  topf.label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                topf.freeLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: farbe,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${topf.promisedLabel} versprochen · ${topf.stockLabel}',
            style: const TextStyle(fontSize: 10, color: _muted),
          ),
        ],
      ),
    );
  }

  Color _dueColor(OrderDue due) => switch (due) {
    OrderDue.overdue => _warn,
    OrderDue.today => _amber,
    // „ausgeliefert" und „kein Termin" drängen nicht – was an einer
    // ausgelieferten Bestellung drängt, ist die Rechnung, und die hat
    // ihre eigene Zeile.
    _ => _muted,
  };

  @override
  Widget build(BuildContext context) {
    final sichtbar = _nurOffen ? _offen : [..._offen, ..._erledigt];
    final belege = _nurOffen
        ? _belegeOffen
        : [..._belegeOffen, ..._belegeFertig];
    // Die Zahlen an den Umschaltern sagen etwas über den ganzen Haufen –
    // sonst zählten sie eine Bestellung nicht mit, die danebensteht.
    final offenGesamt = _offen.length + _belegeOffen.length;
    final alleGesamt = offenGesamt + _erledigt.length + _belegeFertig.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bestellungen'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Neu laden',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _neu,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Bestellung'),
      ),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  // Umbruch statt Nebeneinander: Bei großer Schrift passen beide Chips sonst nicht mehr in eine Zeile.
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(
                          'offen ($offenGesamt)',
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: _nurOffen,
                        onSelected: (_) => setState(() => _nurOffen = true),
                        selectedColor: _peach,
                        labelStyle: TextStyle(
                          color: _nurOffen ? Colors.white : null,
                          fontWeight: _nurOffen ? FontWeight.w600 : null,
                        ),
                      ),
                      ChoiceChip(
                        label: Text(
                          'alle ($alleGesamt)',
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: !_nurOffen,
                        onSelected: (_) => setState(() => _nurOffen = false),
                        selectedColor: _peach,
                        labelStyle: TextStyle(
                          color: !_nurOffen ? Colors.white : null,
                          fontWeight: !_nurOffen ? FontWeight.w600 : null,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: sichtbar.isEmpty && belege.isEmpty
                      ? _leer()
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
                            // „Bestellung" wird mit ihr größer und deckte sonst die letzte Karte zu.
                            padding: EdgeInsets.fromLTRB(
                              16,
                              8,
                              16,
                              fabPadding(context),
                            ),
                            children: [
                              _toepfeKarte(),
                              for (final k in sichtbar) _karte(k),
                              if (belege.isNotEmpty) ...[
                                _belegUeberschrift(),
                                for (final b in belege) _belegKarte(b),
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _leer() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.shopping_basket_outlined, size: 40, color: _muted),
          const SizedBox(height: 12),
          Text(
            _nurOffen
                ? 'Keine offenen Bestellungen.'
                : 'Noch keine Bestellung aufgeschrieben.',
            style: const TextStyle(color: _muted, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          const Text(
            'Kunde, Sorte, Menge, Termin – mehr braucht eine '
            'Bestellung nicht.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  Widget _karte(_Karte k) {
    final erledigt = k.order.isDone || k.isInvoiced;
    // Ist die Ware raus, steht hier der Liefertag: der Wunschtermin hat
    // sich damit erledigt, und `due` sagt dazu „ausgeliefert".
    final termin = k.order.deliveredAt ?? k.order.dueDate;
    final wartet = k.needsInvoice ? (k.invoiceWaitDays ?? 0) : null;
    final draengt = wartet != null && OrderService.invoiceOverdue(wartet);
    // Dasselbe Spiel für das Bargeld. Beides kann nicht gleichzeitig
    // dastehen: `needsInvoice` schließt den Barfall aus.
    final bar = k.waitsForCash ? (k.cashWaitDays ?? 0) : null;
    final barDraengt = bar != null && OrderService.cashOverdue(bar);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    k.customer,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (k.isInvoiced)
                  _marke('abgerechnet', _ok)
                else if (k.order.isDone)
                  _marke('erledigt', _ok)
                else if (k.needsInvoice)
                  _marke('Rechnung fehlt', draengt ? _warn : _amber)
                else if (k.waitsForCash)
                  _marke('wartet auf Bargeld', barDraengt ? _warn : _amber),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              k.items.isEmpty
                  ? 'keine Zeilen'
                  : OrderService.summaryOf(k.items),
              style: const TextStyle(fontSize: 12, height: 1.35),
            ),
            const SizedBox(height: 6),
            // Der geplante Termin rechts wird nicht gekürzt. Bei großer
            // Schrift steht er unter dem Wunschtermin.
            ZeileMitAnhang(
              engerAls: 300,
              abstand: 4,
              inhalt: Row(
                children: <Widget>[
                  Icon(
                    k.order.isDelivered
                        ? Icons.local_shipping_outlined
                        : Icons.event_outlined,
                    size: 13,
                    color: _dueColor(k.due),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      termin == null
                          ? k.due.label
                          : '${AppUtils.formatDate(termin)} · ${k.due.label}',
                      style: TextStyle(
                        fontSize: 11,
                        color: _dueColor(k.due),
                        fontWeight: k.due.isUrgent ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                ],
              ),
              // Der geplante Termin nur, wenn er vom Wunsch abweicht –
              // sonst stünde zweimal dasselbe Datum da.
              anhang:
                  k.order.plannedDate != null &&
                      k.order.wantedBy != null &&
                      k.order.plannedDate != k.order.wantedBy
                  ? Text(
                      'geplant: '
                      '${AppUtils.formatDate(k.order.plannedDate!)}',
                      style: const TextStyle(fontSize: 10, color: _muted),
                    )
                  : const SizedBox.shrink(),
            ),
            if (wartet != null) ...[
              const SizedBox(height: 4),
              Text(
                OrderService.invoiceWaitLabel(wartet),
                style: TextStyle(
                  fontSize: 11,
                  color: draengt ? _warn : _amber,
                  fontWeight: draengt ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
            if (bar != null) ...[
              const SizedBox(height: 4),
              Text(
                OrderService.cashWaitLabel(bar),
                style: TextStyle(
                  fontSize: 11,
                  color: barDraengt ? _warn : _amber,
                  fontWeight: barDraengt ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
            // Die Fehlmenge nur, solange die Gläser noch hier stehen: nach
            // der Lieferung wäre „12 fehlen" eine Falschaussage.
            if (k.isShort && !erledigt && !k.order.isDelivered) ...[
              const SizedBox(height: 4),
              Text(
                k.shortLabel,
                style: const TextStyle(
                  fontSize: 10,
                  color: _warn,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if ((k.order.note ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                k.order.note!,
                style: const TextStyle(
                  fontSize: 11,
                  color: _muted,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 2),
            Row(
              children: [
                // Die Textknöpfe passen auf einem schmalen Handy nicht in
                // eine Zeile. Im `Wrap` fließen sie in eine zweite, statt
                // überzulaufen; Ändern und Löschen bleiben rechts.
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!erledigt) ...[
                        TextButton.icon(
                          onPressed: () => _zurRechnung(k),
                          icon: const Icon(Icons.receipt_outlined, size: 16),
                          label: const Text(
                            'Rechnung daraus machen',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        // Wartet die Bestellung auf Bargeld, ist die Ware
                        // raus und ausgebucht: Dann gibt es nur noch zwei
                        // Wege – das Geld ist da, oder der ganze Abgang
                        // wird zurückgenommen. „Ausgeliefert" und „ohne
                        // Rechnung erledigt" wären dort falsche
                        // Versprechen.
                        if (k.waitsForCash) ...[
                          TextButton(
                            onPressed: () => _barBezahlt(k),
                            child: const Text(
                              'bar bezahlt',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _wiederOeffnen(k),
                            child: const Text(
                              'zurücknehmen',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ] else ...[
                          if (k.order.isDelivered)
                            TextButton(
                              onPressed: () => _geliefertSetzen(k, false),
                              child: const Text(
                                'nicht geliefert',
                                style: TextStyle(fontSize: 11),
                              ),
                            )
                          else
                            TextButton(
                              onPressed: () => _geliefertSetzen(k, true),
                              child: const Text(
                                'ausgeliefert',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          // Der Knopf sagt, wofür er da ist: Seine Frage
                          // war, was mit Bestellungen ohne Rechnung
                          // passiert – „erledigt" allein beantwortet sie
                          // nicht.
                          TextButton(
                            onPressed: () => _ohneRechnungErledigen(k),
                            child: const Text(
                              'ohne Rechnung erledigt',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                          // Erst ausgeliefert, dann auf Geld warten: Das
                          // Blatt sagt „die Ware ist raus", und dieser Weg
                          // bucht sie aus. An einem Merkzettel, der noch
                          // nicht geliefert ist, wäre beides eine
                          // Behauptung – und die Karte stünde gleichzeitig
                          // auf „überfällig" und „wartet auf Bargeld".
                          if (k.order.isDelivered)
                            TextButton(
                              onPressed: () => _barzahlungAbwarten(k),
                              child: const Text(
                                'wartet auf Barzahlung',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ] else if (k.order.isDone && !k.isInvoiced)
                        TextButton(
                          onPressed: () => _wiederOeffnen(k),
                          child: const Text(
                            'wieder offen',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _aendern(k.order),
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: _muted,
                  ),
                  tooltip: 'Ändern',
                ),
                IconButton(
                  onPressed: () => _loeschen(k),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: _muted,
                  ),
                  tooltip: 'Löschen',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Die Überschrift über den alten Belegen.
  ///
  /// Sie sagt, warum diese Karten anders aussehen und weniger können als die
  /// darüber – ohne diesen Satz wirkt es wie ein Fehler.
  Widget _belegUeberschrift() => Padding(
    padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 1, color: Color(0x22ffffff)),
        const SizedBox(height: 12),
        Row(
          children: const [
            Icon(Icons.history, size: 14, color: _muted),
            SizedBox(width: 6),
            Text(
              'Frühere Bestell-Belege',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: _muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Vor der Umstellung als Dokument angelegt – mit Nummer und '
          'Preisen. Antippen zum Öffnen.',
          style: TextStyle(fontSize: 10, color: _muted, height: 1.4),
        ),
      ],
    ),
  );

  /// Ein alter Beleg in der Liste: lesend, und das Antippen führt in seinen
  /// Editor. Kein Liefer-Haken und kein „erledigt" – ein Beleg kennt die
  /// nicht, und ein Knopf, der nichts täte, wäre eine Lüge.
  Widget _belegKarte(_Beleg b) {
    final stand = b.doc.normalizedStatus;
    final termin = b.doc.deliveryDate;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _oeffneBeleg(b),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${b.doc.invoiceNumber} · ${b.customer}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppUtils.formatCurrency(b.doc.total),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _peach,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _marke(
                    InvoiceModel.statusLabel(stand, b.doc.documentType),
                    StatusStyle.color(stand),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    termin == null
                        ? Icons.description_outlined
                        : Icons.event_outlined,
                    size: 13,
                    color: _muted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      termin == null
                          ? AppUtils.formatDate(b.doc.date)
                          : '${AppUtils.formatDate(b.doc.date)} · '
                                'Liefertermin ${AppUtils.formatDate(termin)}',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                ],
              ),
              if (b.invoice != null) ...[
                const SizedBox(height: 4),
                Text(
                  'abgerechnet · ${b.invoice!.invoiceNumber}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: _ok,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _marke(String text, Color farbe) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: farbe.withAlpha(38),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 10, color: farbe, fontWeight: FontWeight.w700),
    ),
  );
}

/// Was der Imker im Blatt entschieden hat.
enum _Abhaken {
  /// Abhaken und die Gläser ausbuchen.
  buchen,

  /// Nur abhaken – das Lager rührt die App nicht an.
  nur,
}

/// Das Blatt vor dem Ausbuchen – für beide Wege, die ausbuchen.
///
/// Es legt vor, was gebucht würde, und zwar vollständig: auch die Zeilen,
/// die **nicht** gebucht werden können, weil die App den Posten nicht führt.
/// Eine Liste, die nur die Treffer zeigt, sieht aus wie eine vollständige.
///
/// Ein Blatt und nicht zwei: Gezeigt wird in beiden Fällen dasselbe – die
/// Gläser, die Kartons und was dabei nicht gebucht werden kann. Nur die
/// Worte unterscheiden sich, und die kommen von außen.
class _DoneSheet extends StatelessWidget {
  final _Karte karte;
  final List<OrderSaleLine> lines;

  /// Die Kartons, die mitgehen – leer, wenn keine geführt werden.
  final List<OrderCartonLine> cartons;

  /// Ob der Hinweis auf Glasgrößen **ohne** Karton gezeigt wird. Nur, wenn
  /// der Betrieb Kartons führt – sonst fehlt nichts.
  final bool showCartonGaps;

  final String title;
  final String intro;
  final String bookLabel;
  final String onlyLabel;

  const _DoneSheet({
    required this.karte,
    required this.lines,
    required this.cartons,
    required this.showCartonGaps,
    required this.title,
    required this.intro,
    required this.bookLabel,
    required this.onlyLabel,
  });

  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _warn = Color(0xFFff6b6b);

  /// Zeilen, zu denen die App keinen Lagerposten kennt.
  List<OrderItemModel> get _ungebucht => [
    for (final d in karte.coverage)
      if (d.balance == null && d.item.jars > 0) d.item,
  ];

  /// Die Glasgrößen, für die **kein** Karton gebucht wird – weil kein
  /// Karton-Posten dieser Größe geführt wird oder in den Einstellungen
  /// keine Zahl dafür steht. Siehe [OrderService.cartonLines].
  List<String> get _ohneKarton {
    final gebucht = {for (final k in cartons) k.jarSizeG};
    final offen = <int>{
      for (final zeile in karte.items)
        if (zeile.jars > 0 && !gebucht.contains(zeile.jarSizeG)) zeile.jarSizeG,
    };
    return (offen.toList()..sort()).map(JarSizes.labelOf).toList();
  }

  @override
  Widget build(BuildContext context) {
    final menge = OrderStockAmount(
      jars: lines.fold<int>(0, (s, z) => s + z.jars),
      cartons: cartons.fold<int>(0, (s, k) => s + k.cartons),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  karte.customer,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              intro,
              style: const TextStyle(fontSize: 11, color: _muted, height: 1.35),
            ),
            const SizedBox(height: 14),
            Text(
              menge.isEmpty
                  ? 'Aus dem Lager geht nichts:'
                  : 'Aus dem Lager gehen ${menge.label}:',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            for (final z in lines)
              _zeile(z.label, z.goesNegative ? z.warning : null),
            for (final k in cartons)
              _zeile(k.label, k.goesNegative ? k.warning : null),
            for (final item in _ungebucht)
              _zeile(
                '${item.label} · ${item.jarsLabel}',
                'nicht im Lager geführt – wird nicht gebucht',
              ),
            // Was ohne Karton reist, muss dastehen: Sonst sucht er den
            // Abgang im Lager und findet keinen.
            if (showCartonGaps && _ohneKarton.isNotEmpty)
              _zeile(
                _ohneKarton.join(' · '),
                'kein Karton-Posten oder keine Kartongröße – '
                'es wird keiner gebucht',
              ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, _Abhaken.buchen),
              style: ElevatedButton.styleFrom(
                backgroundColor: _peach,
                foregroundColor: Colors.white,
              ),
              child: Text(bookLabel),
            ),
            const SizedBox(height: 6),
            // Für den Fall, dass er die Gläser längst von Hand ausgebucht
            // hat. Ohne diesen Knopf wäre die Doppelbuchung nicht
            // vermeidbar.
            TextButton(
              onPressed: () => Navigator.pop(context, _Abhaken.nur),
              child: Text(onlyLabel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Abbrechen', style: TextStyle(color: _muted)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _zeile(String text, String? hinweis) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('· $text', style: const TextStyle(fontSize: 12)),
        if (hinweis != null)
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 1),
            child: Text(
              hinweis,
              style: const TextStyle(fontSize: 10.5, color: _warn),
            ),
          ),
      ],
    ),
  );
}
