import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/order_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'invoice_edit_screen.dart';
import 'invoice_list_screen.dart';
import 'order_edit_screen.dart';

/// Die Bestellungen: wer will was bis wann.
///
/// Eine Karte je Merkzettel, der dringendste oben. Zwei Knöpfe entscheiden,
/// wie ein Vorgang zu Ende geht: **Rechnung daraus machen** für den
/// gewöhnlichen Weg, **erledigt** für den Direktverkauf ohne Beleg. Ohne
/// den zweiten zöge sich die Liste mit Vorgängen zu, die längst vom Tisch
/// sind.
///
/// Ein dritter Knopf, **ausgeliefert**, beendet nichts: Er hält fest, dass
/// die Ware raus ist, während die Rechnung noch fehlt. Der Merkzettel bleibt
/// dann unter „offen" und trägt die Marke „Rechnung fehlt" – genau damit er
/// weiter daran erinnert (siehe [OrderService.needsInvoice]).
///
/// Die Bestellungen, die vor dieser Trennung als Dokument angelegt wurden,
/// stehen weiter in der Belegliste – im Menü oben führt ein Weg dorthin.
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

  /// Wie lange die Rechnung schon fehlt – `null`, wenn nicht ausgeliefert.
  /// Einmal in `_load` gerechnet, wo die Uhrzeit liegt.
  final int? invoiceWaitDays;

  const _Karte({
    required this.order,
    required this.items,
    required this.customer,
    required this.due,
    required this.invoice,
    required this.coverage,
    required this.invoiceWaitDays,
  });

  bool get isInvoiced => invoice != null;

  /// Ware raus, Rechnung fehlt. Siehe [OrderService.needsInvoice] – hier
  /// ohne die Rechnungsliste, weil [invoice] sie schon beantwortet hat.
  bool get needsInvoice =>
      order.isDelivered && !order.isDone && !isInvoiced;

  /// Fehlt für irgendeine Zeile etwas im Lager?
  bool get isShort => coverage.any((d) => d.isShort);

  /// Die Zeilen, für die nicht genug da ist – für den Hinweis an der Karte.
  String get shortLabel => coverage
      .where((d) => d.isShort)
      .map((d) => '${d.item.label}: ${d.missing.toStringAsFixed(0)} fehlen')
      .join(' · ');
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
          invoiceWaitDays: OrderService.invoiceWaitDays(o, heute),
        );
      }

      final offen = OrderService.open(alle, rechnungen).map(karte).toList();
      final fertig =
          OrderService.settled(alle, rechnungen).map(karte).toList();

      if (!mounted) return;
      setState(() {
        _offen = offen;
        _erledigt = fertig;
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
      _snack(luecken.isEmpty
          ? 'Rechnung ${ergebnis.invoice.invoiceNumber} angelegt.'
          : 'Rechnung ${ergebnis.invoice.invoiceNumber} angelegt – '
              '${luecken.length == 1 ? 'eine Zeile' : '${luecken.length} Zeilen'} '
              'ohne Preis: kein passender Artikel.');
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => InvoiceEditScreen(invoiceId: ergebnis.invoice.id),
      ));
      await _load();
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'Orders._zurRechnung');
      _snack('Fehler: $e', err: true);
    }
  }

  Future<void> _erledigtSetzen(_Karte karte, bool erledigt) async {
    await _orders.setDone(karte.order, erledigt);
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
      _snack(geliefert
          ? 'Ausgeliefert am ${AppUtils.formatDate(neu.deliveredAt!)} – '
              'die Rechnung fehlt noch.'
          : 'Lieferung zurückgenommen.');
    }
    await _load();
  }

  Future<void> _loeschen(_Karte karte) async {
    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bestellung löschen?'),
        content: Text('${karte.customer}: '
            '${OrderService.summaryOf(karte.items)}'),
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

  void _oeffneBelege() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const InvoiceListScreen(initialDocType: 'order'),
    ));
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: err ? Colors.red : null),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bestellungen'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Neu laden',
          ),
          PopupMenuButton<String>(
            onSelected: (wahl) {
              if (wahl == 'belege') _oeffneBelege();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'belege',
                child: Text('Frühere Bestellungen (Belege)'),
              ),
            ],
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
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: Text('offen (${_offen.length})',
                            style: const TextStyle(fontSize: 11)),
                        selected: _nurOffen,
                        onSelected: (_) => setState(() => _nurOffen = true),
                        selectedColor: _peach,
                        labelStyle: TextStyle(
                            color: _nurOffen ? Colors.white : null,
                            fontWeight: _nurOffen ? FontWeight.w600 : null),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(
                            'alle (${_offen.length + _erledigt.length})',
                            style: const TextStyle(fontSize: 11)),
                        selected: !_nurOffen,
                        onSelected: (_) => setState(() => _nurOffen = false),
                        selectedColor: _peach,
                        labelStyle: TextStyle(
                            color: !_nurOffen ? Colors.white : null,
                            fontWeight: !_nurOffen ? FontWeight.w600 : null),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: sichtbar.isEmpty
                      ? _leer()
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            padding:
                                const EdgeInsets.fromLTRB(16, 8, 16, 96),
                            children: [
                              for (final k in sichtbar) _karte(k),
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
              const Icon(Icons.shopping_basket_outlined,
                  size: 40, color: _muted),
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
                  child: Text(k.customer,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis),
                ),
                if (k.isInvoiced)
                  _marke('abgerechnet', _ok)
                else if (k.order.isDone)
                  _marke('erledigt', _ok)
                else if (k.needsInvoice)
                  _marke('Rechnung fehlt', draengt ? _warn : _amber),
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
            Row(
              children: [
                Icon(
                    k.order.isDelivered
                        ? Icons.local_shipping_outlined
                        : Icons.event_outlined,
                    size: 13,
                    color: _dueColor(k.due)),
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
                // Der geplante Termin nur, wenn er vom Wunsch abweicht –
                // sonst stünde zweimal dasselbe Datum da.
                if (k.order.plannedDate != null &&
                    k.order.wantedBy != null &&
                    k.order.plannedDate != k.order.wantedBy)
                  Text(
                    'geplant: '
                    '${AppUtils.formatDate(k.order.plannedDate!)}',
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
              ],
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
            // Die Fehlmenge nur, solange die Gläser noch hier stehen: nach
            // der Lieferung wäre „12 fehlen" eine Falschaussage.
            if (k.isShort && !erledigt && !k.order.isDelivered) ...[
              const SizedBox(height: 4),
              Text(k.shortLabel,
                  style: const TextStyle(
                      fontSize: 10, color: _warn, fontWeight: FontWeight.w600)),
            ],
            if ((k.order.note ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(k.order.note!,
                  style: const TextStyle(
                      fontSize: 11, color: _muted, height: 1.35)),
            ],
            const SizedBox(height: 2),
            Row(
              children: [
                // Drei Textknöpfe passen auf einem schmalen Handy nicht in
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
                          label: const Text('Rechnung daraus machen',
                              style: TextStyle(fontSize: 11)),
                        ),
                        if (k.order.isDelivered)
                          TextButton(
                            onPressed: () => _geliefertSetzen(k, false),
                            child: const Text('nicht geliefert',
                                style: TextStyle(fontSize: 11)),
                          )
                        else
                          TextButton(
                            onPressed: () => _geliefertSetzen(k, true),
                            child: const Text('ausgeliefert',
                                style: TextStyle(fontSize: 11)),
                          ),
                        TextButton(
                          onPressed: () => _erledigtSetzen(k, true),
                          child: const Text('erledigt',
                              style: TextStyle(fontSize: 11)),
                        ),
                      ] else if (k.order.isDone && !k.isInvoiced)
                        TextButton(
                          onPressed: () => _erledigtSetzen(k, false),
                          child: const Text('wieder offen',
                              style: TextStyle(fontSize: 11)),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _aendern(k.order),
                  icon: const Icon(Icons.edit_outlined,
                      size: 18, color: _muted),
                  tooltip: 'Ändern',
                ),
                IconButton(
                  onPressed: () => _loeschen(k),
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: _muted),
                  tooltip: 'Löschen',
                ),
              ],
            ),
          ],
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
        child: Text(text,
            style: TextStyle(
                fontSize: 10, color: farbe, fontWeight: FontWeight.w700)),
      );
}
