import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/jar_availability_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'booking_rules_screen.dart';
import 'purchase_edit_screen.dart';
import 'run_action_screen.dart';
import 'stock_item_screen.dart';
import 'supply_screen.dart';

/// Lager: alle Posten mit ihrem Bestand.
class StockScreen extends StatefulWidget {
  const StockScreen({Key? key}) : super(key: key);

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  final _stock = StockService();
  final _db = DatabaseService();
  final _searchCtrl = TextEditingController();

  List<StockBalance> _all = [];

  /// Was von den gefüllten Gläsern schon versprochen ist.
  ///
  /// Der Bestand allein beantwortet nicht die Frage, die am Lagerposten
  /// gestellt wird: „Kann ich das noch verkaufen?" Dafür müssen die
  /// offenen Bestellungen dagegengehalten werden – und zwar **alle
  /// zusammen**, nicht eine nach der anderen.
  List<JarPool> _toepfe = const [];

  /// Die Schäden mit Termin – für den Satz über die verstrichenen.
  ///
  /// Hier und nicht am Posten gerechnet: Wer ins Lager geht, soll auf einen
  /// Blick sehen, dass ein Termin verstrichen ist, ohne jeden Posten
  /// aufzumachen.
  List<RepairModel> _repairs = const [];

  bool _loading = true;

  /// Warengruppen-Filter, null = alle.
  String? _category;

  /// Nur Posten unter Mindestbestand zeigen.
  bool _onlyLow = false;

  /// Nur Posten zeigen, an denen irgendein Ort unter seinem Mindestbestand
  /// ist. Das ist eine andere Frage als [_onlyLow]: nachlegen, nicht
  /// nachkaufen.
  bool _onlyRefill = false;

  /// Nur Posten mit offenen Schäden. Wieder eine andere Frage: reparieren,
  /// nicht kaufen und nicht nachlegen.
  bool _onlyRepair = false;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Lager');
    _searchCtrl.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await _stock.loadBalances();
    // Drei Abfragen mehr, einmal beim Öffnen – dafür steht an jedem Glas,
    // wieviel davon noch frei ist.
    final bestellungen = await _db.getAllOrders();
    final zeilen = await _db.getAllOrderItems();
    final rechnungen = await _db.getAllInvoices();
    final schaeden = await _db.getRepairs();
    if (!mounted) return;
    setState(() {
      _all = list;
      _toepfe = JarAvailability.pools(
        orders: bestellungen,
        items: zeilen,
        invoices: rechnungen,
        stock: list,
      );
      _repairs = schaeden;
      _loading = false;
    });
  }

  /// Der Topf zu einem Lagerposten – `null`, wenn der Posten keine
  /// gefüllten Gläser führt oder nichts davon versprochen ist.
  ///
  /// Ohne Versprechen steht nichts da: „0 versprochen · 60 frei" neben
  /// einem Bestand von 60 wäre dieselbe Zahl zweimal.
  JarPool? _topfZu(StockBalance b) {
    final item = b.item;
    if (!item.isFilledJar) return null;
    final sorte = item.variety;
    if (sorte == null) return null;
    final topf = JarAvailability.poolFor(_toepfe, sorte, item.jarSizeG!);
    return topf == null || topf.promised == 0 ? null : topf;
  }

  /// Sichtbare Posten nach Suche und Filtern.
  List<StockBalance> get _visible {
    final suche = StockItemModel.normalizeName(_searchCtrl.text);
    return _all.where((b) {
      if (_category != null && b.item.category != _category) return false;
      if (_onlyLow && !b.isBelowMinimum) return false;
      if (_onlyRefill && b.placesBelowMinimum.isEmpty) return false;
      if (_onlyRepair && !b.hasRepairs) return false;
      if (suche.isEmpty) return true;
      return b.item.matchKey.contains(suche) ||
          StockItemModel.normalizeName(b.item.categoryLabel).contains(suche);
    }).toList(growable: false);
  }

  Future<void> _openItem({StockItemModel? item}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => StockItemScreen(itemId: item?.id)),
    );
    // Immer neu laden, ohne auf eine Rückmeldung zu warten: Im Posten kann
    // gebucht worden sein, und über die Systemgeste verlassen meldet er
    // nichts zurück.
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final sichtbar = _visible;
    final knapp = StockService.belowMinimum(_all);
    final nachlegen = StockService.placesBelowMinimum(_all);
    final reparatur = _all.where((b) => b.hasRepairs).toList();
    final wert = StockService.totalValue(_all);
    final kaputtWert = StockService.repairValue(_all);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lager'),
        actions: [
          IconButton(
            icon: const Icon(Icons.local_shipping_outlined),
            tooltip: 'Lieferung eintragen',
            onPressed: () async {
              // Der Weg, auf dem Ware wirklich ins Regal kommt: mit Beleg
              // und Preis, nicht als Zugang von Hand.
              await Navigator.of(context).push<bool>(MaterialPageRoute(
                builder: (_) => const PurchaseEditScreen(),
              ));
              if (mounted) await _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.calculate_outlined),
            tooltip: 'Futter und Einkauf',
            onPressed: () async {
              await Navigator.of(context).push<bool>(MaterialPageRoute(
                builder: (_) => const SupplyScreen(),
              ));
              // Dort kann ein Posten geöffnet und gebucht worden sein.
              if (mounted) await _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.play_circle_outline),
            tooltip: 'Handlung ausführen',
            onPressed: () async {
              await Navigator.of(context).push<bool>(MaterialPageRoute(
                builder: (_) => const RunActionScreen(),
              ));
              // Dort wird gebucht – die Bestände hier sind danach alt.
              if (mounted) await _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.rule),
            tooltip: 'Buchungsregeln',
            onPressed: () async {
              await Navigator.of(context).push<bool>(MaterialPageRoute(
                builder: (_) => const BookingRulesScreen(),
              ));
              // Die Regeln selbst stehen nicht in dieser Liste, aber im
              // Regel-Bildschirm kann ein Posten angelegt worden sein.
              if (mounted) await _load();
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
                // „Posten" wird mit ihr größer und deckte sonst die letzte
                // Zeile zu.
                padding: EdgeInsets.fromLTRB(16, 12, 16, fabPadding(context)),
                children: [
                  if (_all.isNotEmpty) _summary(knapp.length, wert, kaputtWert),
                  if (_all.isNotEmpty) const SizedBox(height: 12),
                  if (_all.isNotEmpty) ...[
                    TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Posten suchen…',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchCtrl.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () => _searchCtrl.clear(),
                              ),
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _filterChips(knapp.length, nachlegen.length,
                        reparatur.length),
                    const SizedBox(height: 12),
                  ],
                  if (_all.isEmpty)
                    _emptyState()
                  else if (sichtbar.isEmpty)
                    _noMatches()
                  else
                    ...sichtbar.map(_row),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openItem(),
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Posten'),
      ),
    );
  }

  // ── Kopfzeile mit Kennzahlen ───────────────────────────────────

  /// „2 Reparaturtermine verstrichen – der älteste seit 4 Tagen" – null,
  /// wenn keiner verstrichen ist.
  ///
  /// Der älteste steht dabei: „2 verstrichen" allein sagt nicht, ob es
  /// gestern war oder im Februar.
  String? _overdueLine() {
    final verstrichen = RepairTally.overdue(_repairs, DateTime.now());
    if (verstrichen.isEmpty) return null;
    final tage = verstrichen.first.overdueDays(DateTime.now())!;
    final seit = tage == 0
        ? 'seit heute'
        : 'seit $tage ${tage == 1 ? 'Tag' : 'Tagen'}';
    if (verstrichen.length == 1) {
      return '1 Reparaturtermin verstrichen – $seit';
    }
    return '${verstrichen.length} Reparaturtermine verstrichen – der älteste '
        '$seit';
  }

  /// [wert] ist der Wert des **Einsatzbereiten**; [kaputtWert] das, was
  /// daneben kaputt liegt. Die zweite Zahl steht dabei, damit die erste
  /// nachvollziehbar bleibt: Sonst sähe er nur, dass der Lagerwert kleiner
  /// wurde, und wüsste nicht, wo die Differenz steckt.
  Widget _summary(int knappeAnzahl, double wert, double kaputtWert) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: _metric('Posten', '${_all.length}', _muted),
                ),
                Expanded(
                  child: _metric(
                    'unter Mindestbestand',
                    '$knappeAnzahl',
                    knappeAnzahl > 0 ? _red : _green,
                  ),
                ),
                if (wert > 0)
                  Expanded(
                    child: _metric(
                        'Lagerwert', AppUtils.formatCurrency(wert), _peach),
                  ),
              ],
            ),
            if (kaputtWert > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Der Lagerwert zählt nur, was einsatzbereit ist. Dazu liegen '
                '${AppUtils.formatCurrency(kaputtWert)} kaputt – zum vollen '
                'Preis, denn was das Flicken wieder wert macht, weiß niemand.',
                style: const TextStyle(
                    fontSize: 10, color: _muted, height: 1.3),
              ),
            ],
            if (_overdueLine() case final satz?) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.event_busy_outlined, size: 14, color: _red),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(satz,
                        style: const TextStyle(
                            fontSize: 12,
                            color: _red,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10, color: _muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 16, color: color, fontWeight: FontWeight.w700)),
        ],
      );

  // ── Filterleiste ───────────────────────────────────────────────
  Widget _filterChips(
      int knappeAnzahl, int nachlegenAnzahl, int reparaturAnzahl) {
    // Nur Warengruppen zeigen, in denen tatsächlich etwas liegt – eine
    // leere Gruppe anzutippen hilft niemandem.
    final vorhanden = StockCategories.all
        .where((c) => _all.any((b) => b.item.category == c))
        .toList(growable: false);

    // Umbruch statt Seitwärtsscrollen: Eine Warengruppe, die rechts aus dem
    // Bild läuft, findet der Imker nicht – bei großer Schrift bricht die
    // Leiste hier in die nächste Zeile um.
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        // Vorher stand hinter „Knapp" ein senkrechter Trennstrich. In einer
        // Leiste, die umbricht, kann er am Anfang der zweiten Zeile landen
        // und trennt dann nichts mehr. „Knapp" ist durch sein Rot ohnehin
        // abgesetzt.
        if (knappeAnzahl > 0)
          FilterChip(
            label: Text('Knapp ($knappeAnzahl)'),
            selected: _onlyLow,
            onSelected: (v) => setState(() => _onlyLow = v),
            selectedColor: _red.withAlpha(51),
            checkmarkColor: _red,
          ),
        // „Nachlegen" ist die andere Frage: Es ist genug im Haus, nur nicht
        // dort, wo es gebraucht wird. Darum pfirsich und nicht rot.
        if (nachlegenAnzahl > 0)
          FilterChip(
            label: Text('Nachlegen ($nachlegenAnzahl)'),
            selected: _onlyRefill,
            onSelected: (v) => setState(() => _onlyRefill = v),
            selectedColor: _peach.withAlpha(51),
            checkmarkColor: _peach,
          ),
        // Und die dritte Frage: reparieren. Rot wie „Knapp", denn ein
        // kaputtes Teil fehlt genauso – nur dass es Arbeit braucht und
        // keinen Einkauf.
        if (reparaturAnzahl > 0)
          FilterChip(
            label: Text('Reparatur ($reparaturAnzahl)'),
            selected: _onlyRepair,
            onSelected: (v) => setState(() => _onlyRepair = v),
            selectedColor: _red.withAlpha(51),
            checkmarkColor: _red,
          ),
        ChoiceChip(
          label: const Text('Alle'),
          selected: _category == null,
          onSelected: (_) => setState(() => _category = null),
          selectedColor: _peach.withAlpha(51),
        ),
        for (final c in vorhanden)
          ChoiceChip(
            label: Text(StockCategories.labelOf(c)),
            selected: _category == c,
            onSelected: (_) => setState(() => _category = c),
            selectedColor: _peach.withAlpha(51),
          ),
      ],
    );
  }

  // ── Eine Zeile ─────────────────────────────────────────────────
  Widget _row(StockBalance b) {
    final knapp = b.isBelowMinimum;
    final topf = _topfZu(b);
    // Zwei Gründe für denselben Rahmen: zu wenig im Lager, oder zu viel
    // versprochen. Beides heißt „hier stimmt die Menge nicht".
    final auffaellig = knapp || (topf?.isOversold ?? false);
    final farbe = knapp ? _red : (b.isEmpty ? _muted : _green);

    return InkWell(
      onTap: () => _openItem(item: b.item),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: auffaellig
                  ? _red.withAlpha(120)
                  : const Color(0x14ffffff)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.item.displayName,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      // Die Warengruppe nur, solange die Liste mehrere
                      // zeigt: Steht der Filter auf „Honiggläser", stünde
                      // sie in jeder Zeile und schöbe die Sorte heraus.
                      // Die Fehlmenge steht rechts an der Zahl, zu der sie
                      // gehört – hier wurde sie abgeschnitten.
                      Text(
                        b.item.subtitleLabel(
                            withCategory: _category == null),
                        style: const TextStyle(
                            fontSize: 10, color: _muted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(b.quantityLabel,
                        style: TextStyle(
                            fontSize: 14,
                            color: farbe,
                            fontWeight: FontWeight.w700)),
                    // Knapp heißt: die Fehlmenge ist die Zahl, die auf
                    // den Einkaufszettel kommt. Der Mindestbestand ist
                    // dann bekannt und steht erst wieder da, wenn er
                    // erreicht ist.
                    if (knapp)
                      Text(
                          'es fehlen '
                          '${AppUtils.formatQuantity(b.shortfall, b.unit)}',
                          style: const TextStyle(
                              fontSize: 9,
                              color: _red,
                              fontWeight: FontWeight.w600))
                    else if (b.item.hasMinimum)
                      Text(
                          'min. '
                          '${AppUtils.formatQuantity(b.item.minQuantity!, b.unit)}',
                          style: const TextStyle(fontSize: 9, color: _muted)),
                  ],
                ),
                if (knapp) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.warning_amber_rounded,
                      size: 16, color: _red),
                ],
              ],
            ),
            if (b.hasRepairs) ...[
              const SizedBox(height: 4),
              Text(
                  '${AppUtils.formatQuantity(b.inRepair, b.unit)} in '
                  'Reparatur · ${AppUtils.formatQuantity(b.usable, b.unit)} '
                  'nutzbar',
                  style: const TextStyle(
                      fontSize: 10, color: _red, fontWeight: FontWeight.w600)),
            ],
            if (b.places.isNotEmpty) ...[
              const SizedBox(height: 4),
              _orteZeile(b),
            ],
            if (topf != null) ...[
              const SizedBox(height: 6),
              _versprochenZeile(topf),
            ],
          ],
        ),
      ),
    );
  }

  /// Wo der Posten liegt, in einer Zeile: „Keller Regal · 1 200 · Scheune
  /// 100 · ohne Ort 20".
  ///
  /// Ohne Einheit je Ort: Die steht an der Gesamtmenge darüber, und
  /// dreimal „Stk" in einer Zeile schiebt die Orte heraus. Ein Ort unter
  /// seinem Mindestbestand steht in Pfirsich — so sieht man, wo nachzulegen
  /// ist, ohne den Posten zu öffnen.
  Widget _orteZeile(StockBalance b) {
    final teile = <InlineSpan>[];
    void dazu(String text, {bool knapp = false, bool blass = false}) {
      if (teile.isNotEmpty) teile.add(const TextSpan(text: ' · '));
      teile.add(TextSpan(
        text: text,
        style: TextStyle(
          color: knapp ? _peach : _muted,
          fontWeight: knapp ? FontWeight.w700 : FontWeight.w400,
          fontStyle: blass ? FontStyle.italic : FontStyle.normal,
        ),
      ));
    }

    for (final ort in b.places) {
      dazu('${ort.label} ${AppUtils.formatNumber(ort.quantity)}',
          knapp: ort.isBelowMinimum);
    }
    if (b.hasUnplaced) {
      dazu('ohne Ort ${AppUtils.formatNumber(b.unplaced)}', blass: true);
    }

    return Text.rich(
      TextSpan(children: teile),
      style: const TextStyle(fontSize: 10, color: _muted),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  /// Was von diesem Glas versprochen ist und was frei bleibt.
  ///
  /// Steht **unter** dem Bestand und nicht daneben: Der Bestand ist eine
  /// gezählte Zahl, das Freie eine gerechnete. Sie nebeneinander in einer
  /// Spalte zu setzen hieße, sie für gleichwertig auszugeben.
  /// Ohne Symbol und ohne Kartonzahl am Versprochenen: Beide Zahlen
  /// müssen nebeneinander ganz dastehen, und abgeschnitten nützt keine.
  /// Das zweite Warndreieck fiel mit weg – der rote Rahmen und „24 zu
  /// viel" sagen dasselbe.
  Widget _versprochenZeile(JarPool topf) {
    final farbe = topf.isOversold ? _red : _green;
    return Row(
      children: [
        Expanded(
          child: Text(topf.promisedShort,
              style: const TextStyle(fontSize: 10, color: _muted),
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 6),
        Text(topf.freeLabel,
            style: TextStyle(
                fontSize: 11, color: farbe, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _noMatches() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            _onlyLow
                ? 'Kein Posten unter Mindestbestand'
                : (_onlyRefill
                    ? 'Kein Ort, an dem nachgelegt werden muss'
                    : 'Keine Treffer'),
            style: const TextStyle(color: _muted, fontSize: 13),
          ),
        ),
      );

  Widget _emptyState() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const Icon(Icons.inventory_2_outlined, size: 56, color: _muted),
            const SizedBox(height: 16),
            const Text('Das Lager ist noch leer',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Lege an, was du vorrätig hast: Honig, Gläser, Futter, '
                'Mittelwände, Behandlungsmittel. Mit einem Mindestbestand '
                'meldet sich die App, sobald es knapp wird.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _openItem(),
              icon: const Icon(Icons.add),
              label: const Text('Ersten Posten anlegen'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
            ),
          ],
        ),
      );
}
