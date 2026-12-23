import 'package:flutter/material.dart';
import '../services/database_service.dart';
import '../services/document_service.dart';
import '../services/season_service.dart';
import '../services/todo_service.dart';
import '../build_info.dart';
import '../models/models.dart';
import '../utils/db_read_issues.dart';
import '../utils/feedback_service.dart';
import '../utils/utils.dart';
import '../services/honey_overview_service.dart';
import '../services/honey_service.dart';
import '../services/stock_service.dart';
import '../services/order_service.dart';
import '../services/dunning_service.dart';
import '../services/jar_availability_service.dart';
import '../widgets/zeile_mit_anhang.dart';
import 'db_issues_screen.dart';
import 'honey_bucket_screen.dart';
import 'hive_edit_screen.dart';
import 'honey_stock_screen.dart';
import 'invoice_edit_screen.dart';
import 'orders_screen.dart';
import 'scan_screen.dart';
import 'season_task_detail_screen.dart';
import 'stock_item_screen.dart';
import 'stock_screen.dart';

/// Eine offene Bestellung, wie der Start-Bildschirm sie zeigt.
///
/// Kunde, Zeilen und Dringlichkeit stehen hier schon fertig: gerechnet wird
/// beim Laden, einmal für alle, und nicht in jeder Zeile neu.
class _OrderNote {
  final OrderModel order;
  final String customer;

  /// „24 × Sommerblüte 500 g · 12 × Raps 250 g"
  final String summary;

  final OrderDue due;

  /// Wie lange die Rechnung schon fehlt – `null`, wenn nicht ausgeliefert
  /// oder nichts aussteht. Siehe [OrderService.needsInvoice].
  final int? invoiceWaitDays;

  const _OrderNote({
    required this.order,
    required this.customer,
    required this.summary,
    required this.due,
    this.invoiceWaitDays,
  });
}

/// Ergebnis eines Dashboard-Ladevorgangs.
///
/// Der Block oben UND die Listen darunter werden aus genau diesem Objekt
/// gerendert. Früher hielten die Kacheln ihren Wert in einem veränderlichen
/// Feld, das ein parallel laufender (älterer) Ladevorgang überschreiben
/// konnte – dadurch zeigten sie andere Zahlen als die Liste darunter.
class _DashboardStats {
  /// Gestellte Rechnungen – gezählt wie in der Rechnungsliste.
  final int sent;

  /// Davon überfällig: gestellt, nicht bezahlt, Zahlungsziel vorbei.
  ///
  /// Keine eigene Spalte, sondern gerechnet – siehe [DunningService]. Die
  /// Zeile führt in dieselbe Liste wie [sent], und dort steht an jeder
  /// Karte, seit wann sie überfällig ist.
  final int overdue;

  final List<InvoiceModel> openInvoices;
  final List<InvoiceModel> openQuotes;
  final List<InvoiceModel> doneQuotes;

  /// Die offenen Bestellungen – Merkzettel, aus denen noch keine Rechnung
  /// geworden ist und die auch nicht von Hand abgehakt wurden. „Erledigt"
  /// ist abgeleitet, nicht gespeichert – darum steht hier eine Liste und
  /// kein Zähler über einer Spalte.
  ///
  /// Die Zeile oben zeigt dieselbe Zahl: sie öffnet genau diese Liste, und
  /// was sie zählt, muss dort auch stehen. Die alten Bestell-**Belege** aus
  /// `invoices` kommen hier nicht vor; sie stehen in der Belegliste.
  final List<_OrderNote> openOrders;

  int get orders => openOrders.length;

  final Map<String, String> customerMap;

  /// Saison-Aufgaben, die diesen Monat anstehen und noch offene Völker haben.
  final List<SeasonTaskStatus> seasonOpen;

  /// Was an einzelnen Völkern zu tun ist – abgelaufene Takte und fehlende
  /// Einträge. Siehe [TodoService]: Nichts davon steht schon unter
  /// [seasonOpen], sonst stünde es zweimal da.
  final List<TodoItem> todo;

  /// Honig je Sorte: kg im Eimer und Gläser im Lager.
  final List<HoneyVarietyRow> honeyRows;

  /// Die aktiven Völker je Art, meistbesetzte zuerst. Völker ohne Art
  /// stehen als [HiveKinds.unset] mit drin – sonst stimmte die Summe
  /// nicht, und man sähe nicht, dass noch etwas einzutragen ist.
  final List<MapEntry<String, int>> hiveKinds;

  /// Alle aktiven Völker zusammen.
  final int hivesActive;

  /// Eimer, an denen etwas zu tun ist: impfen, rühren, oder weil der Honig
  /// grob geworden ist.
  final List<HoneyBucketStatus> honeyOpen;

  /// Was gerade im Wärmeschrank steht, als ein Satz – leer, wenn keine Uhr
  /// läuft. Siehe [HoneyService.warmerLine].
  final String warmerLine;

  /// Posten unter ihrem Mindestbestand, größte Fehlmenge zuerst.
  final List<StockBalance> stockLow;

  /// Orte, an denen der Mindestbestand **dieses Ortes** nicht erreicht ist.
  ///
  /// Nicht dasselbe wie [stockLow]: Dort geht es um „nachkaufen", hier um
  /// „nachlegen". Es kann genug im Haus sein und am Abfülltisch trotzdem
  /// fehlen – und dann ist der Weg in den Keller die Maßnahme, nicht die
  /// Bestellung beim Händler.
  final List<({StockBalance item, PlaceStock place})> refill;

  /// Sorten, bei denen mehr versprochen ist als im Lager liegt.
  ///
  /// Nicht dasselbe wie [stockLow]: Ein Mindestbestand ist eine Vorsorge,
  /// die man sich selbst gesetzt hat. Überversprochen heißt, eine Zusage
  /// an einen Kunden lässt sich nicht halten – und das muss ohne Suchen
  /// dastehen.
  final List<JarPool> oversold;

  const _DashboardStats({
    required this.sent,
    required this.overdue,
    required this.openInvoices,
    required this.openQuotes,
    required this.doneQuotes,
    required this.openOrders,
    required this.customerMap,
    required this.seasonOpen,
    required this.todo,
    required this.honeyRows,
    required this.hiveKinds,
    required this.hivesActive,
    required this.honeyOpen,
    required this.warmerLine,
    required this.stockLow,
    required this.refill,
    required this.oversold,
  });
}

class DashboardScreen extends StatefulWidget {
  /// Wechselt zu einem Tab in der Hauptnavigation
  /// (0=Start, 1=Völker, 2=Rechnungen, 3=Kunden, …).
  ///
  /// [invoiceStatusFilter] setzt beim Rechnungs-Tab direkt den Status-Filter,
  /// damit die Liste genau die Datensätze zeigt, die die Kachel gezählt hat.
  ///
  /// Für Angebote und Bestellungen gibt es hier keinen Dokumenttyp: in der
  /// Belegliste schaltet man selbst um, und die Bestellungen sind seit dem
  /// Merkzettel ein eigener Bildschirm.
  /// Weiter zu einem anderen Bildschirm – mit seinem Schlüssel, siehe
  /// `ScreenRegistry`. Bis Build 94 stand hier die Nummer des Reiters;
  /// seit die Leiste frei belegbar ist, gibt es keine feste Nummer mehr.
  final void Function(String screenKey, {String? invoiceStatusFilter})?
  onNavigate;
  const DashboardScreen({super.key, this.onNavigate});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _dbService = DatabaseService();
  late Future<_DashboardStats> _statsFuture;

  /// Zuletzt fertig geladener Stand – überbrückt das Neuladen, damit der
  /// Block beim Refresh nicht kurz auf „–" springt.
  _DashboardStats? _lastStats;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Dashboard');
    _statsFuture = FeedbackService.measure('Dashboard laden', _load);
  }

  /// Neu laden.
  ///
  /// Zurück kommt eine Future, die erst fällt, wenn die Zahlen da sind.
  /// Daran hängt der Ring am Finger: Schnappt er sofort zurück, sagt er
  /// „fertig", während noch gerechnet wird.
  Future<void> _reload() async {
    if (!mounted) return;
    final laden = FeedbackService.measure('Dashboard laden', _load);
    // Block und keine Pfeil-Funktion: Eine Pfeil-Funktion liefert die
    // zugewiesene Future zurück, und `setState` bricht bei einem
    // Future-Rückgabewert mit einer Assertion ab.
    setState(() {
      _statsFuture = laden;
    });
    try {
      await laden;
    } catch (_) {
      // Der Fehler steht im [FutureBuilder] darunter – hier noch einmal
      // geworfen wäre er zweimal gemeldet und einmal unbehandelt.
    }
  }

  Future<_DashboardStats> _load() async {
    final all = await _dbService.getAllInvoices();
    // Angebote zählen NICHT als Umsatz/Rechnung
    final invoices = all.where((i) => i.documentType == 'invoice').toList();
    final quotes = all.where((i) => i.documentType == 'quote').toList();
    final customers = await _dbService.getAllCustomers();
    final customerMap = {for (final c in customers) c.id: c.name};

    // Völker und Maßnahmen in **einem** Zug: Der Saisonplan, „Was ist zu
    // tun" und die Zählung je Art rechnen alle drei darauf. Dreimal geladen
    // wären es drei Stände, die auseinanderlaufen können.
    final jetzt = DateTime.now();
    final alleVoelker = await _dbService.getAllHives();
    final massnahmen = await _dbService.getAllHiveActions();

    // Saison: nur was jetzt ansteht und noch nicht überall erledigt ist.
    final saison = SeasonService.due(
      SeasonService.buildStatuses(
        hives: alleVoelker,
        actions: massnahmen,
        reference: jetzt,
      ),
    ).where((s) => s.openCount > 0).toList(growable: false);

    // Was ist zu tun: abgelaufene Takte und fehlende Einträge. Zeigt
    // bewusst nicht noch einmal, was oben schon als offen dasteht.
    final zuTun = TodoService.build(
      hives: alleVoelker,
      actions: massnahmen,
      reference: jetzt,
    );

    // Lager: Eimer, die auf den Imker warten, und knappe Posten.
    final honigDienst = HoneyService();
    final eimer = await honigDienst.loadBuckets();
    // Die laufenden Uhren des Wärmeschranks: Sie stehen im Verlauf, nicht
    // in einer Spalte, und werden darum hier gelesen wie alles andere.
    final uhren = await honigDienst.runningWarmers();
    final bestaende = await StockService().loadBalances();
    // Die Völker je Art. Gezählt wird, was aktiv ist: ein abgegebenes
    // Volk steht nicht mehr im Stand.
    final voelker = alleVoelker.where((v) => v.isActive).toList();
    final jeArt = <String, int>{};
    for (final volk in voelker) {
      final art = volk.kind ?? HiveKinds.unset;
      jeArt[art] = (jeArt[art] ?? 0) + 1;
    }
    final artZeilen = jeArt.entries.toList()
      ..sort((a, b) {
        // „ohne Art" zuletzt: Das ist keine Art, sondern eine Lücke.
        if ((a.key == HiveKinds.unset) != (b.key == HiveKinds.unset)) {
          return a.key == HiveKinds.unset ? 1 : -1;
        }
        final anzahl = b.value.compareTo(a.value);
        return anzahl != 0 ? anzahl : a.key.compareTo(b.key);
      });

    // normalizedStatus: dieselbe Zählung wie in der Rechnungsliste.
    final sent = invoices.where((inv) => inv.normalizedStatus == 'sent').length;

    // Dashboard-Listen: nur offene + abgearbeitete Angebote
    int byDate(InvoiceModel a, InvoiceModel b) => b.date.compareTo(a.date);
    final openInvoices = invoices.where((i) => i.isOpen).toList()..sort(byDate);
    final openQuotes =
        quotes
            .where(
              (q) =>
                  q.normalizedStatus == 'draft' || q.normalizedStatus == 'sent',
            )
            .toList()
          ..sort(byDate);
    final doneQuotes =
        quotes
            .where(
              (q) =>
                  q.normalizedStatus == 'accepted' ||
                  q.normalizedStatus == 'rejected',
            )
            .toList()
          ..sort(byDate);
    // Die Bestellungen: offen ist ein Merkzettel, solange keine Rechnung auf
    // ihn zeigt und niemand ihn von Hand abgehakt hat. Beides ist
    // abgeleitet, nicht gespeichert – siehe [OrderService.isSettled].
    final merkzettel = await _dbService.getAllOrders();
    final bestellZeilen = await _dbService.getAllOrderItems();
    final zeilenJeZettel = <String, List<OrderItemModel>>{};
    for (final z in bestellZeilen) {
      zeilenJeZettel.putIfAbsent(z.orderId, () => []).add(z);
    }
    final openOrders = [
      for (final o in OrderService.open(merkzettel, all))
        _OrderNote(
          order: o,
          customer: customerMap[o.customerId] ?? 'Unbekannter Kunde',
          summary: OrderService.summaryOf(
            zeilenJeZettel[o.id] ?? const <OrderItemModel>[],
          ),
          due: OrderService.dueOf(o, jetzt),
          // `open` hat die abgerechneten und abgehakten schon
          // herausgenommen – ausgeliefert heißt hier also „Rechnung fehlt".
          invoiceWaitDays: OrderService.invoiceWaitDays(o, jetzt),
        ),
    ];

    final stats = _DashboardStats(
      sent: sent,
      overdue: DunningService.overdue(
        invoices: all,
        reminders: await _dbService.getAllReminders(),
        now: jetzt,
      ).length,
      openInvoices: openInvoices,
      openQuotes: openQuotes,
      doneQuotes: doneQuotes,
      openOrders: openOrders,
      customerMap: customerMap,
      seasonOpen: saison,
      todo: zuTun,
      honeyRows: HoneyOverview.rows(buckets: eimer, stock: bestaende),
      hiveKinds: artZeilen,
      hivesActive: voelker.length,
      honeyOpen: HoneyService.needingAttention(eimer),
      warmerLine: HoneyService.warmerLine(uhren),
      stockLow: StockService.belowMinimum(bestaende),
      refill: StockService.placesBelowMinimum(bestaende),
      // Alle vier Listen liegen schon hier – keine zusätzliche Abfrage.
      oversold: JarAvailability.oversold(
        JarAvailability.pools(
          orders: merkzettel,
          items: bestellZeilen,
          invoices: all,
          stock: bestaende,
        ),
      ),
    );
    return stats;
  }

  // Angebot oder Bestellung → Rechnung (direkt vom Start-Bildschirm).
  // Farbe und Beschriftung der Stände kommen aus [StatusStyle] und
  // `InvoiceModel.statusLabel` – sie standen hier ein zweites Mal und waren
  // auseinandergelaufen.
  Future<void> _convertToInvoice(InvoiceModel quote) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('In Rechnung umwandeln'),
        content: Text(
          '${quote.documentLabel} ${quote.invoiceNumber} '
          'als neue Rechnung übernehmen?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Umwandeln'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final rechnung = await DocumentService(
        _dbService,
      ).convertToInvoice(quote);
      if (mounted) {
        _reload();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Rechnung ${rechnung.invoiceNumber} erstellt'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// Die Rechnungsliste mit genau dem Stand öffnen, den die Zeile gezählt
  /// hat – sonst stünden dort andere Belege als die gezählten.
  void _openSentInvoices() => widget.onNavigate?.call(
    ScreenRegistry.invoices,
    invoiceStatusFilter: 'sent',
  );

  /// Die Völker öffnen (Index nach der Navigationsleiste).
  void _openHives() => widget.onNavigate?.call(ScreenRegistry.hives);

  /// Die Bestellungen öffnen – dieselbe Liste, die die Kachel zählt.
  Future<void> _openOrders() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const OrdersScreen()));
    _reload();
  }

  // Dokument öffnen/bearbeiten
  Future<void> _openInvoice(InvoiceModel doc) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => InvoiceEditScreen(invoiceId: doc.id)),
    );
    _reload();
  }

  // Status zyklisch ändern – je Dokumenttyp
  Future<void> _cycleStatus(InvoiceModel doc) async {
    final order = doc.statusOrder;
    final idx = order.indexOf(doc.normalizedStatus);
    final next = order[(idx + 1) % order.length];
    await _dbService.updateInvoiceStatus(doc.id, next);
    _reload();
  }

  // Saison-Aufgabe öffnen, ohne den Tab zu wechseln.
  Future<void> _openSeasonTask(SeasonTaskStatus status) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SeasonTaskDetailScreen(status: status)),
    );
    if (changed == true) _reload();
  }

  /// So viele Posten stehen am Start-Bildschirm; der Rest steht als Zahl
  /// darunter. Bei fünfzig Völkern wäre die Liste sonst der halbe
  /// Bildschirm, und das Wichtigste stünde unter dem Rand.
  static const int _todoMax = 8;

  /// Ein Posten aus „Was ist zu tun" – tippen führt zum Volk.
  Widget _todoRow(TodoItem p) {
    final farbe = switch (p.kind) {
      TodoKind.overdue => const Color(0xFFff6b7a),
      TodoKind.nucleusWithoutQueen => const Color(0xFFfda085),
      TodoKind.noInspection => const Color(0xFF8a8a94),
    };
    final zeichen = switch (p.kind) {
      TodoKind.overdue => Icons.schedule,
      TodoKind.nucleusWithoutQueen => Icons.egg_outlined,
      TodoKind.noInspection => Icons.search_outlined,
    };

    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => HiveEditScreen(hiveId: p.hive.id)),
        );
        _reload();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x14ffffff)),
        ),
        child: Row(
          children: [
            Icon(zeichen, size: 16, color: farbe),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${p.hive.effectiveName} · ${p.title}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    p.detail,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8a8a94),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _seasonRow(SeasonTaskStatus s) {
    return InkWell(
      onTap: () => _openSeasonTask(s),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x14ffffff)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.event_note_outlined,
              size: 16,
              color: Color(0xFFfda085),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.task.title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${s.doneCount} von ${s.total} Völkern erledigt',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8a8a94),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFfda085).withAlpha(38),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFfda085), width: 1),
              ),
              child: Text(
                '${s.openCount} offen',
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFFfda085),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openScan() async {
    await Navigator.of(context).push(
      // Gleich in den Sucher: „Scannen" soll scannen. Wer von dort
      // zurückgeht, landet auf dem Scan-Blatt — dort stehen Foto und
      // NFC.
      MaterialPageRoute(
        builder: (_) => const ScanScreen(startInViewfinder: true),
      ),
    );
    // Ein Scan kann unterwegs etwas geändert haben – abgefüllt, umgestellt,
    // zugeordnet. Der Start-Bildschirm zeigt danach den neuen Stand.
    _reload();
  }

  Future<void> _openHoneyStock() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const HoneyStockScreen()));
    _reload();
  }

  Future<void> _openStock() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StockScreen()));
    _reload();
  }

  Future<void> _openBucket(String id) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => HoneyBucketScreen(bucketId: id)));
    _reload();
  }

  Future<void> _openStockItem(String id) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => StockItemScreen(itemId: id)));
    _reload();
  }

  /// Ein Eimer, an dem etwas zu tun ist. Der nächste Schritt steht dran –
  /// der erreichte Zustand allein sagt nicht, was zu tun ist.
  Widget _honeyRow(HoneyBucketStatus s) {
    final markierung = s.bucket.crystallization;
    final farbe = markierung == null
        ? Color(HoneyStates.colorOf(s.bucket.state))
        : Color(HoneyCrystallization.colorOf(markierung));
    final naechster = HoneyStates.next(s.bucket.state);
    // Ist der Honig grob oder kandiert, führt der Weg nicht weiter in der
    // Kette, sondern durch das Melitherm.
    final griff = markierung != null
        ? 'Melitherm'
        : (naechster == null ? 'ansehen' : HoneyStates.labelOf(naechster));
    return InkWell(
      onTap: () => _openBucket(s.bucket.id),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x14ffffff)),
        ),
        // Der Griff rechts ist der Zustandsname und wird nicht gekürzt.
        // Bei großer Schrift passt er nicht mehr neben Code und Sorte —
        // dann steht er darunter.
        child: ZeileMitAnhang(
          engerAls: 300,
          inhalt: Row(
            children: <Widget>[
              Icon(Icons.inventory_2_outlined, size: 16, color: farbe),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.bucket.code} · ${s.bucket.varietyLabel}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        s.bucket.stateLabel,
                        if (markierung != null)
                          HoneyCrystallization.labelOf(markierung),
                        s.currentLabel,
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF8a8a94),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          anhang: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: farbe.withAlpha(38),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: farbe, width: 1),
            ),
            child: Text(
              griff,
              style: TextStyle(
                fontSize: 10,
                color: farbe,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Ein Posten unter Mindestbestand. Die Fehlmenge steht dran, denn sie
  /// ist das, was auf den Einkaufszettel kommt.
  Widget _stockRow(StockBalance b) {
    const rot = Color(0xFFff6b7a);
    return InkWell(
      onTap: () => _openStockItem(b.item.id),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: rot.withAlpha(90)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, size: 16, color: rot),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    b.item.displayName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${b.quantityLabel} da · '
                    'min. ${AppUtils.formatQuantity(b.item.minQuantity!, b.unit)}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8a8a94),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: rot.withAlpha(38),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: rot, width: 1),
              ),
              child: Text(
                '${AppUtils.formatQuantity(b.shortfall, b.unit)} fehlen',
                style: const TextStyle(
                  fontSize: 10,
                  color: rot,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ein Ort, an dem nachgelegt werden muss.
  ///
  /// Pfirsich und nicht rot: Es fehlt nichts im Haus, es liegt nur an der
  /// falschen Stelle. Dieselbe Form wie [_stockRow], damit man sie nicht
  /// zweimal lesen lernen muss – nur die Farbe sagt, welcher Weg gemeint
  /// ist: der in den Keller oder der zum Händler.
  Widget _refillRow(({StockBalance item, PlaceStock place}) eintrag) {
    const pfirsich = Color(0xFFfda085);
    final ort = eintrag.place;
    return InkWell(
      onTap: () => _openStockItem(eintrag.item.item.id),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: pfirsich.withAlpha(90)),
        ),
        child: Row(
          children: [
            const Icon(Icons.moving, size: 16, color: pfirsich),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eintrag.item.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${ort.label}: ${ort.quantityLabel} · '
                    'min. ${AppUtils.formatQuantity(ort.row.minQuantity!, ort.unit)}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8a8a94),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: pfirsich.withAlpha(38),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: pfirsich, width: 1),
              ),
              child: Text(
                '${AppUtils.formatQuantity(ort.shortfall, ort.unit)} '
                'nachlegen',
                style: const TextStyle(
                  fontSize: 10,
                  color: pfirsich,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Eine Sorte, bei der mehr versprochen ist als da ist.
  ///
  /// Dieselbe Form wie [_stockRow] darunter, mit Absicht: Beide sagen „die
  /// Menge stimmt nicht". Zwei Gestalten für dieselbe Art Meldung hieße,
  /// die zweite erst lesen zu müssen.
  Widget _oversoldRow(JarPool topf) {
    const rot = Color(0xFFff6b7a);
    return InkWell(
      onTap: _openOrders,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: rot.withAlpha(90)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, size: 16, color: rot),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topf.label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${topf.promisedLabel} versprochen · '
                    '${topf.stockLabel}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8a8a94),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: rot.withAlpha(38),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: rot, width: 1),
              ),
              child: Text(
                topf.freeLabel,
                style: const TextStyle(
                  fontSize: 10,
                  color: rot,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Der Streifen „beim Lesen schiefgegangen" — nur, wenn etwas vermerkt
  /// ist.
  ///
  /// Hängt an [DbReadIssues.count] und nicht am Ladevorgang: Ein Lesefehler
  /// kann auch auftreten, während dieser Bildschirm längst steht, und soll
  /// dann sofort dastehen und nicht erst beim nächsten Neuladen.
  Widget _leseFehlerStreifen() => ValueListenableBuilder<int>(
    valueListenable: DbReadIssues.count,
    builder: (context, anzahl, _) {
      if (anzahl == 0) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          // Danach wird **nicht** neu geladen: Die kaputte Zeile ist
          // noch dieselbe, also würde das Lesen den Vermerk sofort
          // wieder anlegen und der Streifen stünde gleich wieder da.
          // Abgehakt heißt „gesehen"; beim nächsten Laden — Ziehen,
          // Bildschirmwechsel — meldet er sich von selbst wieder.
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const DbIssuesScreen())),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x22ff6b7a),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: Color(0xFFff6b7a),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    anzahl == 1
                        ? 'Beim Lesen aus der Datenbank ist etwas '
                              'schiefgegangen. Eine Liste ist darum '
                              'vielleicht nicht vollständig.'
                        : 'Beim Lesen aus der Datenbank ist $anzahl Mal '
                              'etwas schiefgegangen. Listen sind darum '
                              'vielleicht nicht vollständig.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFff6b7a),
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 14,
                  color: Color(0xFFff6b7a),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _sectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        '$title ($count)',
        style: Theme.of(
          context,
        ).textTheme.titleSmall?.copyWith(color: const Color(0xFF8a8a94)),
      ),
    );
  }

  Widget _emptyHint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(
      child: Text(
        text,
        style: const TextStyle(color: Color(0xFF8a8a94), fontSize: 12),
      ),
    ),
  );

  /// Eine offene Bestellung. Kein Betrag und kein Stand: auf dem Merkzettel
  /// steht kein Preis, und mehr als „offen" kennt er nicht.
  ///
  /// Eine Ausnahme: Ist die Ware raus und die Rechnung fehlt, steht das
  /// unter der Zusammenfassung – mit demselben Satz wie in der
  /// Bestellliste ([OrderService.invoiceWaitLabel]).
  Widget _orderRow(_OrderNote zettel) {
    const warn = Color(0xFFff6b6b);
    const amber = Color(0xFFf59e0b);
    final farbe = switch (zettel.due) {
      OrderDue.overdue => warn,
      OrderDue.today => amber,
      _ => const Color(0xFF8a8a94),
    };
    final wartet = zettel.invoiceWaitDays;
    final draengt = wartet != null && OrderService.invoiceOverdue(wartet);
    // Ist geliefert, steht hier der Liefertag: der Wunschtermin hat sich
    // damit erledigt, und `due` sagt „ausgeliefert".
    final termin = zettel.order.deliveredAt ?? zettel.order.dueDate;
    return InkWell(
      onTap: _openOrders,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x14ffffff)),
        ),
        // Der Termin rechts wird nicht gekürzt: ein halbes Datum ist
        // keins. Bei großer Schrift steht er unter dem Kunden.
        child: ZeileMitAnhang(
          engerAls: 300,
          inhalt: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                zettel.customer,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                zettel.summary.isEmpty ? 'keine Zeilen' : zettel.summary,
                style: const TextStyle(fontSize: 10, color: Color(0xFF8a8a94)),
                overflow: TextOverflow.ellipsis,
              ),
              if (wartet != null)
                Text(
                  OrderService.invoiceWaitLabel(wartet),
                  style: TextStyle(
                    fontSize: 10,
                    color: draengt ? warn : amber,
                    fontWeight: draengt ? FontWeight.w700 : FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
          anhang: Text(
            termin == null
                ? zettel.due.label
                : '${AppUtils.formatDate(termin)} · ${zettel.due.label}',
            style: TextStyle(
              fontSize: 10,
              color: farbe,
              fontWeight: zettel.due.isUrgent ? FontWeight.w700 : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _docRow(
    InvoiceModel doc,
    Map<String, String> customerMap, {
    bool showConvert = false,
  }) {
    final color = StatusStyle.color(doc.normalizedStatus);
    final label = InvoiceModel.statusLabel(
      doc.normalizedStatus,
      doc.documentType,
    );
    final custName = customerMap[doc.customerId] ?? '–';
    // An der Bestellung zählt, wann die Ware beim Kunden sein soll – nicht,
    // wann sie aufgenommen wurde. Die Rechnung daraus trägt denselben
    // Termin, zeigt aber ihr eigenes Datum.
    final dateStr = doc.isOrder && doc.deliveryDate != null
        ? 'Liefertermin: ${AppUtils.formatDate(doc.deliveryDate!)}'
        : AppUtils.formatDate(doc.date);
    return InkWell(
      onTap: () => _openInvoice(doc),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x14ffffff)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Der Name zuerst und allein auf der Zeile: Bei einer
                  // offenen Rechnung ist die Frage „wer schuldet noch?",
                  // nicht „welche Nummer hat sie". Standen beide auf einer
                  // Zeile, war der Name der Teil, den die Kürzung
                  // wegschnitt.
                  Text(
                    custName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${doc.invoiceNumber}  ·  $dateStr',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF8a8a94),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Der Betrag wird kleiner statt abgeschnitten: „1.234,5…" ist
            // schlimmer als eine kleine Zahl. Ohne das Flexible nahm er sich
            // bei großer Schrift den Platz, den die Rechnungsnummer braucht.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  AppUtils.formatCurrency(doc.total),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFfda085),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (showConvert) ...[
              const SizedBox(width: 2),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                tooltip: 'In Rechnung umwandeln',
                icon: const Icon(
                  Icons.receipt_long_outlined,
                  size: 18,
                  color: Color(0xFFfda085),
                ),
                onPressed: () => _convertToInvoice(doc),
              ),
            ],
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => _cycleStatus(doc),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withAlpha(38),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 10,
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.swap_horiz, size: 11, color: color),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Der Block oben ───────────────────────────────────────────
  //
  // Zwei Spalten nebeneinander: links, was zu tun ist und was an Honig da
  // ist, rechts die Völker. Kleiner gesetzt als die alten Kacheln – sonst
  // passen zwei Spalten auf dem Handy nicht nebeneinander.

  static const _flaeche = Color(0xFF18181c);
  static const _rand = Color(0x20ffffff);
  static const _grau = Color(0xFF8a8a94);
  static const _blau = Color(0xFF60a5fa);
  static const _orange = Color(0xFFf59e0b);
  static const _rot = Color(0xFFff6b7a);
  static const _gelb = Color(0xFFffd27d);

  Widget _board(_DashboardStats stats, {required bool wide}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: wide ? 4 : 2, child: _arbeitUndHonig(stats)),
          const SizedBox(width: 8),
          Expanded(child: _voelker(stats)),
        ],
      ),
    );
  }

  Widget _karte({required List<Widget> kinder}) => Container(
    decoration: BoxDecoration(
      color: _flaeche,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: _rand),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: kinder,
    ),
  );

  Widget _arbeitUndHonig(_DashboardStats stats) {
    final honig = stats.honeyRows;
    return _karte(
      kinder: [
        _zaehlZeile('Bestellungen offen', stats.orders, _blau, _openOrders),
        _zaehlZeile(
          'Rechnungen gestellt',
          stats.sent,
          _orange,
          _openSentInvoices,
        ),
        // Nur wenn es etwas zu sehen gibt: Eine Null in Rot sagt nichts und
        // sieht nach einem Mangel aus.
        if (stats.overdue > 0)
          _zaehlZeile(
            'Rechnungen überfällig',
            stats.overdue,
            _rot,
            _openSentInvoices,
          ),
        // Ohne Honig im Haus steht hier keine leere Tabelle.
        if (honig.isNotEmpty) ...[
          const Divider(height: 14, color: _rand),
          Row(
            children: const [
              Expanded(
                child: Text(
                  'Honig',
                  style: TextStyle(
                    fontSize: 10,
                    color: _grau,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(
                width: 58,
                child: Text(
                  'Eimer',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 10, color: _grau),
                ),
              ),
              SizedBox(
                width: 46,
                child: Text(
                  'Gläser',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 10, color: _grau),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          ...honig.map(_honigZeile),
        ],
      ],
    );
  }

  /// Eine Zeile mit einer Zahl, die irgendwohin führt.
  Widget _zaehlZeile(
    String titel,
    int wert,
    Color farbe,
    VoidCallback oeffnen,
  ) {
    return InkWell(
      onTap: oeffnen,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                titel,
                style: const TextStyle(fontSize: 11, color: _grau),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '$wert',
              style: TextStyle(
                fontSize: 13,
                color: farbe,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Icon(Icons.chevron_right, size: 14, color: _grau),
          ],
        ),
      ),
    );
  }

  /// Eine Sorte: Name, kg im Eimer, Gläser im Lager.
  ///
  /// Der Name wird abgeschnitten statt umgebrochen – sonst wackeln die
  /// Zeilenhöhen, und die Tabelle liest sich nicht mehr als Tabelle.
  Widget _honigZeile(HoneyVarietyRow zeile) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              zeile.label,
              style: const TextStyle(fontSize: 11),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 58,
            child: Text(
              zeile.kg > 0 ? '${AppUtils.formatNumber(zeile.kg)} kg' : '–',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11,
                color: zeile.kg > 0 ? _gelb : _grau,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            width: 46,
            child: Text(
              zeile.jars != 0 ? AppUtils.formatNumber(zeile.jars) : '–',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11,
                color: zeile.jars != 0 ? Colors.white : _grau,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Die Völker je Art. Die Kurzform steht da, wo es eng ist – abgekürzt
  /// wird aber nur, was die App kennt.
  Widget _voelker(_DashboardStats stats) {
    return InkWell(
      onTap: _openHives,
      borderRadius: BorderRadius.circular(10),
      child: _karte(
        kinder: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Völker',
                  style: TextStyle(
                    fontSize: 10,
                    color: _grau,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${stats.hivesActive}',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (stats.hiveKinds.isEmpty)
            const Text(
              'noch keine',
              style: TextStyle(fontSize: 11, color: _grau),
            )
          else
            for (final art in stats.hiveKinds)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        HiveKinds.shortOf(art.key),
                        style: const TextStyle(fontSize: 11, color: _grau),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${art.value}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Scannen gehört an die erste Stelle, nicht in die Einstellungen: Der
      // Imker hat den Eimer in der einen und das Handy in der anderen Hand.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openScan,
        backgroundColor: const Color(0xFFfda085),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scannen'),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<_DashboardStats>(
          future: _statsFuture,
          builder: (context, snapshot) {
            // Fertige Daten merken, damit ein Refresh nicht auf „–" zurückfällt.
            if (snapshot.hasData) _lastStats = snapshot.data;
            final stats = snapshot.data ?? _lastStats;

            if (stats == null) {
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 40,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 12),
                      Text('${snapshot.error}'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _reload,
                        child: const Text('Neu laden'),
                      ),
                    ],
                  ),
                );
              }
              return const Center(child: CircularProgressIndicator());
            }

            // Kacheln und Listen stammen aus demselben Ladevorgang – sie
            // können deshalb nicht mehr unterschiedliche Zahlen zeigen.
            final openInvoices = stats.openInvoices;
            final openQuotes = stats.openQuotes;
            final openOrders = stats.openOrders;
            final doneQuotes = stats.doneQuotes;
            final customerMap = stats.customerMap;

            return LayoutBuilder(
              builder: (ctx, box) {
                // Auf dem Handy bekommen die Völker ein Drittel, auf einem
                // breiten Bild reicht ein Viertel.
                final wide = box.maxWidth >= 600;

                return SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
                  // „Scannen" wird mit ihr größer und legte sich sonst auf die
                  // unterste Kachel.
                  padding: EdgeInsets.fromLTRB(12, 12, 12, fabPadding(context)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // In der Test-App steht das hier, damit niemand im
                      // falschen Haus aufräumt: Zwei gleiche Symbole auf dem
                      // Startbildschirm sind schnell verwechselt.
                      if (kIstTestApp) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: const Color(0x22ff6b7a),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Test-App · eigene Daten, zum Ausprobieren',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFFff6b7a),
                            ),
                          ),
                        ),
                      ],

                      // Beim Lesen aus der Datenbank etwas schiefgegangen?
                      // Dann stand hier bisher nur eine leere Liste, und das
                      // sah aus wie „es ist nichts da". Der Streifen sagt den
                      // Unterschied und führt zu den Einzelheiten.
                      _leseFehlerStreifen(),

                      _board(stats, wide: wide),

                      if (stats.seasonOpen.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionHeader(
                          'Jetzt im Bienenjahr',
                          stats.seasonOpen.length,
                        ),
                        ...stats.seasonOpen.map(_seasonRow),
                      ],

                      // Was ist zu tun: die einzelnen Völker, an denen etwas
                      // ansteht. Steht unter dem Bienenjahr, weil es
                      // feinkörniger ist – dort die Arbeit, hier das Volk.
                      if (stats.todo.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionHeader('Was ist zu tun', stats.todo.length),
                        ...stats.todo.take(_todoMax).map(_todoRow),
                        if (stats.todo.length > _todoMax)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'und ${stats.todo.length - _todoMax} weitere – '
                              'in der Völkerliste nachsehen',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF8a8a94),
                              ),
                            ),
                          ),
                      ],

                      // Was im Wärmeschrank steht. Die Uhren meldeten sich
                      // bisher nur als Benachrichtigung – wer die wegwischte,
                      // hatte keine Stelle mehr, an der es stand.
                      if (stats.warmerLine.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: _openHoneyStock,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.thermostat_outlined,
                                  size: 16,
                                  color: _gelb,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Wärmeschrank: ${stats.warmerLine}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  size: 14,
                                  color: _grau,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],

                      // ── Lager: nur zeigen, wenn es etwas zu melden gibt ──
                      if (stats.honeyOpen.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionHeader(
                          'Eimer warten auf dich',
                          stats.honeyOpen.length,
                        ),
                        ...stats.honeyOpen.map(_honeyRow),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _openHoneyStock,
                            child: const Text(
                              'Honiglager öffnen',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ],

                      if (stats.oversold.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionHeader(
                          'Mehr versprochen als da',
                          stats.oversold.length,
                        ),
                        ...stats.oversold.map(_oversoldRow),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _openOrders,
                            child: const Text(
                              'Bestellungen öffnen',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ],

                      if (stats.stockLow.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionHeader(
                          'Unter Mindestbestand',
                          stats.stockLow.length,
                        ),
                        ...stats.stockLow.map(_stockRow),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _openStock,
                            child: const Text(
                              'Lager öffnen',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                        ),
                      ],

                      if (stats.refill.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionHeader('Nachlegen', stats.refill.length),
                        ...stats.refill.map(_refillRow),
                      ],

                      const SizedBox(height: 16),

                      // ── Offene Rechnungen ──
                      _sectionHeader('Offene Rechnungen', openInvoices.length),
                      if (openInvoices.isEmpty)
                        _emptyHint('Keine offenen Rechnungen')
                      else
                        ...openInvoices.map((d) => _docRow(d, customerMap)),

                      const SizedBox(height: 16),

                      // ── Offene Bestellungen ──
                      _sectionHeader('Offene Bestellungen', openOrders.length),
                      if (openOrders.isEmpty)
                        _emptyHint('Keine offenen Bestellungen')
                      else
                        ...openOrders.map(_orderRow),

                      const SizedBox(height: 16),

                      // ── Offene Angebote ──
                      _sectionHeader('Offene Angebote', openQuotes.length),
                      if (openQuotes.isEmpty)
                        _emptyHint('Keine offenen Angebote')
                      else
                        ...openQuotes.map(
                          (d) => _docRow(d, customerMap, showConvert: true),
                        ),

                      const SizedBox(height: 16),

                      // ── Abgearbeitete Angebote ──
                      _sectionHeader(
                        'Angebote abgearbeitet',
                        doneQuotes.length,
                      ),
                      if (doneQuotes.isEmpty)
                        _emptyHint('Keine abgearbeiteten Angebote')
                      else
                        ...doneQuotes.map(
                          (d) => _docRow(d, customerMap, showConvert: true),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
