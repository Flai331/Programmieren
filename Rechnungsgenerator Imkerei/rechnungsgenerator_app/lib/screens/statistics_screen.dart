import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/cash_service.dart';
import '../services/database_service.dart';
import '../services/harvest_year_service.dart';
import '../services/hive_weight_year_service.dart';
import '../services/honey_service.dart';
import '../services/honey_year_service.dart';
import '../services/invoice_forecast_service.dart';
import '../services/purchase_service.dart';
import '../services/revenue_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/name_picker.dart';
import 'harvest_screen.dart';
import 'purchase_list_screen.dart';

/// Was in einem Jahr hereingekommen ist – Rechnungen **und** Kasse.
///
/// Diese Seite war die älteste der App und sagte drei Dinge, die nicht
/// stimmten: „Top Kunden" waren drei fest eingebaute Zeilen („Kunde 1 –
/// €1.234,56"), die grüne Zahl über „Bezahlt" war in Wahrheit die Summe der
/// **überfälligen** Rechnungen (`'paidAmount': overdueAmount`), und der
/// Monatsumsatz wurde gerechnet und nie angezeigt. Eine richtige Zahl neben
/// zwei falschen ist keine Auswertung – darum steht hier alles neu.
///
/// Gerechnet wird in [RevenueService], ohne Datenbank und ohne Bildschirm.
/// Hier steht nur, wie es aussieht.
class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

const _peach = Color(0xFFfda085);
const _gold = Color(0xFFf6d365);
const _muted = Color(0xFF8a8a94);
const _ok = Color(0xFF4ade80);
const _warn = Color(0xFFff6b6b);

class _StatisticsScreenState extends State<StatisticsScreen> {
  final _db = DatabaseService();
  final _cash = CashService();
  final _honey = HoneyService();

  bool _laedt = true;
  String? _fehler;

  List<InvoiceModel> _belege = const [];
  List<CashEntryModel> _einnahmen = const [];
  List<HoneyBucketStatus> _eimer = const [];
  List<PurchaseModel> _einkaeufe = const [];
  List<HiveModel> _voelker = const [];
  List<HiveActionModel> _massnahmen = const [];
  Map<String, String> _kunden = const {};
  List<int> _jahre = const [];
  late int _jahr = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Auswertung');
    _laden();
  }

  /// Nicht `setState(() => _future = …)`: die Seite hält die Listen, weil
  /// das Jahr und ein neuer Eintrag sie ohne zweite Abfrage neu rechnen.
  Future<void> _laden() async {
    if (mounted) setState(() => _laedt = true);
    try {
      final belege = await FeedbackService.measure(
          'Auswertung laden', () => _db.getAllInvoices());
      final einnahmen = await _cash.loadAll();
      final kunden = await _db.getAllCustomers();
      final eimer = await _honey.loadBuckets();
      final einkaeufe = await _db.getAllPurchases();
      final voelker = await _db.getAllHives();
      final massnahmen = await _db.getAllHiveActions();
      if (!mounted) return;
      setState(() {
        _belege = belege;
        _einnahmen = einnahmen;
        _eimer = eimer;
        _einkaeufe = einkaeufe;
        _voelker = voelker;
        _massnahmen = massnahmen;
        _kunden = {for (final k in kunden) k.id: k.name};
        // Die Jahre aus Belegen, Kasse, Eimern, Einkäufen, Wiegungen
        // **und** Ernten am Volk: Ein Jahr, in dem nur geschleudert, nur
        // eingekauft, nur gewogen oder nur am Volk geerntet wurde, fehlte
        // sonst in der Leiste.
        _jahre = {
          ...RevenueService.years(invoices: belege, entries: einnahmen),
          ...HoneyYearService.years([for (final e in eimer) e.bucket]),
          ...PurchaseService.years(einkaeufe),
          ...HiveWeightYearService.years(massnahmen),
          ...HarvestYearService.years(massnahmen),
        }.toList()
          ..sort((a, b) => b.compareTo(a));
        // Ein Jahr, das es nicht mehr gibt, wäre eine leere Seite ohne
        // Erklärung: dann das jüngste.
        if (!_jahre.contains(_jahr)) _jahr = _jahre.first;
        _fehler = null;
        _laedt = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fehler = e.toString();
        _laedt = false;
      });
    }
  }

  HoneyYear get _honigJahr =>
      HoneyYearService.of(buckets: _eimer, year: _jahr);

  HiveWeightYear get _gewichtsJahr => HiveWeightYearService.of(
        hives: _voelker,
        actions: _massnahmen,
        year: _jahr,
      );

  YearRevenue get _jahresZahlen => RevenueService.of(
        year: _jahr,
        invoices: _belege,
        entries: _einnahmen,
        customers: _kunden,
      );

  // ── Einnahmen eintragen und ändern ──────────────────────────────

  Future<void> _einnahmeBlatt([CashEntryModel? vorhanden]) async {
    final eingabe = await showModalBottomSheet<_CashInput>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _CashSheet(entry: vorhanden, year: _jahr),
      ),
    );
    if (eingabe == null || !mounted) return;

    try {
      if (eingabe.delete) {
        await _cash.delete(vorhanden!);
        _sage('Einnahme gelöscht.');
      } else if (vorhanden == null) {
        await _cash.add(
          date: eingabe.date,
          amount: eingabe.amount,
          source: eingabe.source,
          note: eingabe.note,
        );
        _sage('${AppUtils.formatCurrency(eingabe.amount ?? 0)} eingetragen.');
      } else {
        await _cash.update(
          vorhanden,
          date: eingabe.date,
          amount: eingabe.amount,
          source: eingabe.source,
          note: eingabe.note,
        );
        _sage('Einnahme geändert.');
      }
    } on CashInputException catch (e) {
      _sage(e.message);
      return;
    }
    // Das Jahr mitnehmen, in das der Eintrag gehört – sonst trägt er ein
    // Datum vom Markt im Oktober ein und die Liste bleibt leer.
    _jahr = eingabe.delete ? _jahr : eingabe.date.year;
    await _laden();
  }

  void _sage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  // ── Die Seite ───────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_laedt) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_fehler != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 40, color: _warn),
                const SizedBox(height: 12),
                Text(_fehler!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                TextButton(
                    onPressed: _laden, child: const Text('Nochmal laden')),
              ],
            ),
          ),
        ),
      );
    }

    final j = _jahresZahlen;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _laden,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _jahrZeile(),
            const SizedBox(height: 12),
            _summen(j),
            const SizedBox(height: 16),
            _monate(j),
            const SizedBox(height: 16),
            _rechnungen(j),
            const SizedBox(height: 16),
            _prognose(),
            const SizedBox(height: 16),
            _topKunden(j),
            const SizedBox(height: 16),
            _honig(_honigJahr),
            const SizedBox(height: 16),
            _stockgewicht(_gewichtsJahr),
            const SizedBox(height: 16),
            _ausgaben(),
            const SizedBox(height: 16),
            _einnahmenListe(j),
          ],
        ),
      ),
    );
  }

  // Umbruch statt Seitwärtsscrollen: Bei großer Schrift blieben sonst die
  // hinteren Jahre außerhalb des Bildes und ließen sich nicht antippen.
  Widget _jahrZeile() => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final jahr in _jahre)
            ChoiceChip(
              label: Text('$jahr', style: const TextStyle(fontSize: 11)),
              selected: jahr == _jahr,
              selectedColor: _peach,
              onSelected: (_) => setState(() => _jahr = jahr),
              labelStyle: TextStyle(
                color: jahr == _jahr ? Colors.white : null,
                fontWeight: jahr == _jahr ? FontWeight.w600 : null,
              ),
            ),
        ],
      );

  /// Drei Zahlen: Rechnungen, Kasse & PayPal, und beides zusammen.
  ///
  /// „Zusammen" steht oben und groß, weil es die Zahl ist, die „Umsatz"
  /// heißt – dieselbe, die auf der Kachel am Start-Bildschirm steht.
  Widget _summen(YearRevenue j) => Column(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Zusammen',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  Text(j.totalLabel,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: _peach)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Ohne `IntrinsicHeight` wären die beiden Karten zwei verschieden
          // hohe Kästen; `CrossAxisAlignment.stretch` geht hier nicht, weil
          // die Zeile in einer Liste ohne feste Höhe steht.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                    child:
                        _summenKarte('Rechnungen', j.invoicedLabel, _peach)),
                const SizedBox(width: 8),
                Expanded(
                    child:
                        _summenKarte('Kasse & PayPal', j.cashLabel, _gold)),
              ],
            ),
          ),
        ],
      );

  Widget _summenKarte(String titel, String wert, Color farbe) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _punkt(farbe),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(titel,
                        style: const TextStyle(fontSize: 11, color: _muted),
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(wert,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Widget _punkt(Color farbe) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: farbe, shape: BoxShape.circle),
      );

  /// Je Monat ein Balken, zweigeteilt.
  ///
  /// Die Zahl, die bis Build 40 gerechnet und weggeworfen wurde. Getrennt
  /// und nicht addiert: Ein Markttag sieht anders aus als eine Rechnung an
  /// den Hofladen.
  Widget _monate(YearRevenue j) {
    final hoch = j.peak;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Je Monat',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (j.isEmpty)
              const Text('In diesem Jahr ist noch nichts hereingekommen.',
                  style: TextStyle(fontSize: 11.5, color: _muted))
            else
              for (final m in j.months) _balken(m, hoch),
          ],
        ),
      ),
    );
  }

  Widget _balken(MonthRevenue m, double hoch) {
    final anteil = hoch <= 0 ? 0.0 : (m.total / hoch).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(m.label,
                style: const TextStyle(fontSize: 10.5, color: _muted)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Container(
                height: 12,
                color: _muted.withAlpha(30),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: anteil,
                  child: Row(
                    children: [
                      if (m.invoiced > 0)
                        Expanded(
                            flex: _flex(m.invoiced),
                            child: const ColoredBox(color: _peach)),
                      if (m.cash > 0)
                        Expanded(
                            flex: _flex(m.cash),
                            child: const ColoredBox(color: _gold)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 86,
            child: Text(
              m.isEmpty ? '–' : AppUtils.formatCurrency(m.total),
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontSize: 10.5,
                  color: m.isEmpty ? _muted : null,
                  fontWeight: m.isEmpty ? null : FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  /// Ein Gewicht für den Balkenteil, nie null: `Expanded` mit `flex: 0`
  /// bricht ab, und ein Cent ist ein sichtbarer Teil.
  static int _flex(double betrag) {
    final gewicht = (betrag * 100).round();
    return gewicht < 1 ? 1 : gewicht;
  }

  /// Bezahlt, offen – und wie viel von dem Offenen überfällig ist.
  Widget _rechnungen(YearRevenue j) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Rechnungen',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (j.invoiced <= 0)
                const Text('In diesem Jahr steht keine Rechnung.',
                    style: TextStyle(fontSize: 11.5, color: _muted))
              else ...[
                _zahlZeile('bezahlt', AppUtils.formatCurrency(j.paid), _ok),
                const SizedBox(height: 6),
                _zahlZeile('offen', AppUtils.formatCurrency(j.open), _gold),
                // Überfällig steckt **in** offen und steht darum darunter,
                // nicht daneben: zwei Zahlen, von denen eine in der anderen
                // liegt, ergeben nebeneinander mehr als das Ganze.
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4),
                  child: Text(
                    j.overdue <= 0
                        ? 'davon überfällig: nichts'
                        : 'davon überfällig: '
                            '${AppUtils.formatCurrency(j.overdue)}',
                    style: TextStyle(
                        fontSize: 11,
                        color: j.overdue <= 0 ? _muted : _warn,
                        fontWeight:
                            j.overdue <= 0 ? null : FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  /// Wie oft eine Rechnung geschrieben wird – und was daraus für die
  /// nächsten zwölf Monate folgt.
  ///
  /// Nicht am Jahr der Leiste oben: Die Häufigkeit kommt aus den letzten
  /// zwölf Monaten und die Fortschreibung aus allen Vorjahren. Beides hat
  /// mit dem angesehenen Jahr nichts zu tun, und es an die Jahreswahl zu
  /// hängen hieße, im Jahr 2024 eine Prognose für 2025 zu zeigen.
  ///
  /// Gerechnet wird in [InvoiceForecastService]; hier steht nur, wie es
  /// aussieht.
  Widget _prognose() {
    final p = InvoiceForecastService.of(_belege);
    final naechste = [for (final m in p.months.take(3)) m];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Wie oft eine Rechnung kommt',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Aus den letzten zwölf Monaten – nicht aus dem Jahr '
                'oben in der Leiste.',
                style: TextStyle(fontSize: 10.5, color: _muted, height: 1.3)),
            const SizedBox(height: 10),
            if (!p.hasRate)
              Text(
                p.recentCount == 0
                    ? 'In den letzten zwölf Monaten steht keine Rechnung.'
                    : 'Noch zu wenig, um etwas vorherzusagen: '
                        '${p.recentCount == 1 ? 'eine Rechnung' : '${p.recentCount} Rechnungen'} '
                        'über ${p.spanDays} Tage. Dafür braucht es drei '
                        'Rechnungen über mindestens einen Monat.',
                style: const TextStyle(
                    fontSize: 11.5, color: _muted, height: 1.35),
              )
            else ...[
              _zahlZeile('Rechnungen', '${p.recentCount}', _peach),
              const SizedBox(height: 6),
              _zahlZeile('etwa alle', '${p.everyDays!.round()} Tage eine',
                  _gold),
              const SizedBox(height: 6),
              _zahlZeile('je Rechnung',
                  AppUtils.formatCurrency(p.averageAmount!), _ok),
            ],
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            const Text('Die nächsten zwölf Monate',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'Je Monat aus denselben Monaten der Vorjahre – nicht aus dem '
              'Jahresmittel: Im Dezember kommt kaum eine Rechnung, im '
              'August viele.',
              style: TextStyle(fontSize: 10.5, color: _muted, height: 1.3),
            ),
            const SizedBox(height: 10),
            if (p.expectedCount == null)
              const Text(
                'Dafür fehlt ein Vorjahr. Nach einem vollen Jahr steht hier, '
                'was in jedem Monat zu erwarten ist.',
                style: TextStyle(
                    fontSize: 11.5, color: _muted, height: 1.35),
              )
            else ...[
              _zahlZeile('zu erwarten',
                  '${p.expectedCount!.round()} Rechnungen', _peach),
              const SizedBox(height: 6),
              _zahlZeile('zusammen',
                  AppUtils.formatCurrency(p.expectedTotal!), _ok),
              if (p.monthsWithoutBasis > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4),
                  child: Text(
                    'für ${12 - p.monthsWithoutBasis} von 12 Monaten – '
                    'den anderen fehlt ein Vorjahr',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ),
              const SizedBox(height: 10),
              for (final m in naechste)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 54,
                        child: Text('${m.label} ${m.year}',
                            style: const TextStyle(
                                fontSize: 11, color: _muted)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          !m.hasBasis
                              ? 'kein Vorjahr'
                              : '${m.count!.toStringAsFixed(1)} Rechnungen · '
                                  '${AppUtils.formatCurrency(m.total!)}',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: m.hasBasis ? null : _muted),
                        ),
                      ),
                      if (m.hasBasis)
                        Text(
                          m.years == 1
                              ? 'aus 1 Jahr'
                              : 'aus ${m.years} Jahren',
                          style:
                              const TextStyle(fontSize: 10, color: _muted),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _zahlZeile(String titel, String wert, Color farbe) => Row(
        children: [
          _punkt(farbe),
          const SizedBox(width: 8),
          Expanded(
              child: Text(titel, style: const TextStyle(fontSize: 12))),
          Text(wert,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      );

  /// Was im Jahr an Honig hereinkam – aus den Eimern, nicht aus Belegen.
  ///
  /// Gerechnet wird in [HoneyYearService]; hier steht nur, wie es aussieht.
  /// Das Jahr steht am Eimer: beim eigenen Honig das Schleuderdatum, beim
  /// gekauften das Kaufdatum.
  Widget _honig(HoneyYear h) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Honig',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (h.isEmpty)
                const Text('In diesem Jahr steht kein Eimer.',
                    style: TextStyle(fontSize: 11.5, color: _muted))
              else ...[
                _zahlZeile(
                    'zusammen', '${AppUtils.formatNumber(h.kg)} kg', _gold),
                const SizedBox(height: 6),
                for (final herkunft in h.origins) ...[
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 2),
                    child: Text(
                      '${herkunft.label}: '
                      '${AppUtils.formatNumber(herkunft.kg)} kg',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                _zahlZeile('abgefüllt',
                    '${AppUtils.formatNumber(h.bottledKg)} kg', _ok),
                const SizedBox(height: 6),
                _zahlZeile('noch im Eimer',
                    '${AppUtils.formatNumber(h.currentKg)} kg', _peach),
                // Was neben den Gläsern wegging – Met, Fassware, Futter,
                // Reste –, steht in keiner der beiden Zahlen. Ohne diese
                // Zeile sähe die Rechnung nach einem Fehler aus.
                if (h.kg - h.bottledKg - h.currentKg > 0.01)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 4),
                    child: Text(
                      'neben den Gläsern weg: '
                      '${AppUtils.formatNumber(h.kg - h.bottledKg - h.currentKg)} kg',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                const SizedBox(height: 12),
                const Text('Je Sorte',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                for (final sorte in h.varieties)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(sorte.label,
                              style: const TextStyle(fontSize: 12)),
                        ),
                        Text(
                          '${AppUtils.formatNumber(sorte.kg)} kg · '
                          'abgefüllt ${AppUtils.formatNumber(sorte.bottledKg)} · '
                          'im Eimer ${AppUtils.formatNumber(sorte.currentKg)}',
                          style: const TextStyle(fontSize: 11, color: _muted),
                        ),
                      ],
                    ),
                  ),
                if (h.purchasedKg > 0) ...[
                  const SizedBox(height: 12),
                  const Text('Zukauf',
                      style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  _zahlZeile(
                    '${AppUtils.formatNumber(h.purchasedKg)} kg gekauft',
                    AppUtils.formatCurrency(h.purchasedTotal),
                    _warn,
                  ),
                  if (h.purchasedPerKg != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 4),
                      child: Text(
                        'im Schnitt '
                        '${AppUtils.formatCurrency(h.purchasedPerKg!)} je kg',
                        style: const TextStyle(fontSize: 11, color: _muted),
                      ),
                    ),
                  for (final imker in h.purchases)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              imker.beekeeper.isEmpty
                                  ? 'ohne Namen'
                                  : imker.beekeeper,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Text(
                            '${AppUtils.formatNumber(imker.kg)} kg · '
                            '${AppUtils.formatCurrency(imker.total)}',
                            style:
                                const TextStyle(fontSize: 11, color: _muted),
                          ),
                        ],
                      ),
                    ),
                  // Ein fehlender Preis wird nicht geschätzt – er steht da.
                  if (h.withoutPrice > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        h.withoutPrice == 1
                            ? 'Bei 1 gekauften Eimer fehlt der Preis.'
                            : 'Bei ${h.withoutPrice} gekauften Eimern fehlt '
                                'der Preis.',
                        style: const TextStyle(fontSize: 11, color: _gold),
                      ),
                    ),
                ],
              ],
              _amVolkGeerntet(),
            ],
          ),
        ),
      );

  /// Was am Volk notiert wurde – die Brücke zur Erntebilanz.
  ///
  /// Steht **im** Honig-Abschnitt und nicht daneben, weil es dieselbe Ernte
  /// von der anderen Seite ist: Oben steht, was in den Eimern landete, hier,
  /// was am Volk abgenommen wurde. Die beiden Zahlen weichen voneinander ab,
  /// und genau das ist die Auskunft – gerechnet wird beides woanders, hier
  /// steht nur die Summe und der Weg zur ganzen Bilanz.
  Widget _amVolkGeerntet() {
    final e = HarvestYearService.of(
      hives: _voelker,
      actions: _massnahmen,
      year: _jahr,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        const Divider(height: 1),
        const SizedBox(height: 10),
        if (e.isEmpty)
          // „in Kilo", nicht bloß „keine": Eine Ernte in Eimern steht da,
          // zählt hier aber nicht mit.
          const Text('Am Volk steht in diesem Jahr keine Ernte in Kilo.',
              style: TextStyle(fontSize: 11, color: _muted))
        else ...[
          _zahlZeile('am Volk geerntet',
              '${AppUtils.formatNumber(e.kg)} kg', _peach),
          Padding(
            padding: const EdgeInsets.only(left: 12, top: 4),
            child: Text(
              'aus ${e.harvestedCount} '
              '${e.harvestedCount == 1 ? 'Volk' : 'Völkern'}'
              '${e.previousKg == null ? '' : ' · Vorjahr '
                  '${AppUtils.formatNumber(e.previousKg!)} kg'}',
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HarvestScreen()),
            ),
            icon: const Icon(Icons.scale_outlined, size: 16),
            label: const Text('Erntebilanz je Volk und Stand',
                style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
    );
  }

  /// Was die Völker im Jahr auf der Waage hatten.
  ///
  /// Gerechnet wird in [HiveWeightYearService]; hier steht nur, wie es
  /// aussieht. Je Volk zählt die **jüngste Wiegung des Jahres** – in der
  /// Auswertung interessiert der Stand am Ende der Saison.
  Widget _stockgewicht(HiveWeightYear g) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Stockgewicht',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              if (g.isEmpty)
                const Text('In diesem Jahr ist kein Volk gewogen.',
                    style: TextStyle(fontSize: 11.5, color: _muted))
              else ...[
                _zahlZeile(
                  g.weighedCount == 1
                      ? '1 Volk gewogen'
                      : '${g.weighedCount} Völker gewogen',
                  '${AppUtils.formatNumber(g.averageKg!)} kg im Schnitt',
                  _gold,
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    'von ${AppUtils.formatNumber(g.lightestKg!)} kg bis '
                    '${AppUtils.formatNumber(g.heaviestKg!)} kg',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ),
                const SizedBox(height: 10),
                _zahlZeile('am Ziel', '${g.reachedCount}', _ok),
                const SizedBox(height: 6),
                _zahlZeile('unter dem Ziel', '${g.belowCount}', _warn),
                // Ohne Ziel ist kein verfehltes Ziel: Ohne diese Zeile
                // sähe die Rechnung „am Ziel + darunter" nach einem Fehler
                // aus, sobald für eine Art kein Ziel dasteht.
                if (g.withoutTargetCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 4),
                    child: Text(
                      g.withoutTargetCount == 1
                          ? 'Für 1 gewogenes Volk steht kein Ziel.'
                          : 'Für ${g.withoutTargetCount} gewogene Völker '
                              'steht kein Ziel.',
                      style: const TextStyle(fontSize: 11, color: _gold),
                    ),
                  ),
                if (g.notWeighedCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 4),
                    child: Text(
                      g.notWeighedCount == 1
                          ? '1 Volk kam in diesem Jahr nicht auf die Waage.'
                          : '${g.notWeighedCount} Völker kamen in diesem '
                              'Jahr nicht auf die Waage.',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                const SizedBox(height: 12),
                const Text('Je Volk',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                for (final zeile in g.rows)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(zeile.hive.displayLabel,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _gewichtsWert(zeile),
                          style: TextStyle(
                            fontSize: 11,
                            // Rot nur, wo wirklich etwas fehlt: ein
                            // fehlendes Ziel ist kein verfehltes.
                            color:
                                zeile.reached == false ? _warn : _muted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      );

  /// Was rechts neben dem Volk steht: „19 kg · Ziel 20 kg · 1 kg fehlen".
  ///
  /// Gerechnet wird mit [HiveWeighing.missing] – dieselbe Regel wie am
  /// Volk selbst, nicht eine zweite hier.
  String _gewichtsWert(HiveWeightRow zeile) {
    if (zeile.kg == null) return 'nicht gewogen';
    final teile = <String>['${AppUtils.formatNumber(zeile.kg!)} kg'];
    if (zeile.targetKg != null) {
      teile.add('Ziel ${AppUtils.formatNumber(zeile.targetKg!)} kg');
      final fehlt = HiveWeighing.missing(zeile.kg, zeile.targetKg);
      teile.add(fehlt! <= 0
          ? 'erreicht'
          : '${AppUtils.formatNumber(fehlt)} kg fehlen');
    }
    return teile.join(' · ');
  }

  /// Was das Jahr gekostet hat – aus den Einkäufen, nichts neu gerechnet.
  ///
  /// Der Honigzukauf steht hier **nicht** in der Summe, sondern als Zeile
  /// daneben – und zwar in zwei Fassungen, damit nichts doppelt zählt:
  ///
  /// * Honig, der über eine Lieferung eingetragen wurde, steckt im
  ///   Rechnungsbetrag dieser Lieferung und damit schon in „eingekauft" –
  ///   er steht als „darin".
  /// * Honig an einem von Hand angelegten Eimer hat keinen Beleg in der
  ///   App und fehlt in den Ausgaben – er steht als „dazu".
  Widget _ausgaben() {
    final summe = PurchaseService.yearTotal(_einkaeufe, _jahr);
    final vorsteuer = PurchaseService.vatTotal(_einkaeufe, _jahr);
    final offen = PurchaseService.openTotal(_einkaeufe, _jahr);
    final lieferanten = PurchaseService.bySupplier(_einkaeufe, _jahr);
    final belegt = _honigJahr.purchasedLinkedTotal;
    final lose = _honigJahr.purchasedLooseTotal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Ausgaben',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                TextButton(
                  onPressed: () async {
                    await Navigator.of(context).push<bool>(MaterialPageRoute(
                      builder: (_) => const PurchaseListScreen(),
                    ));
                    // Dort kann eingetragen worden sein.
                    if (mounted) await _laden();
                  },
                  child: const Text('Einkäufe', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (lieferanten.isEmpty)
              const Text('In diesem Jahr ist kein Einkauf eingetragen.',
                  style: TextStyle(fontSize: 11.5, color: _muted))
            else ...[
              _zahlZeile(
                  'eingekauft', AppUtils.formatCurrency(summe), _peach),
              const SizedBox(height: 6),
              _zahlZeile(
                  'darin Vorsteuer', AppUtils.formatCurrency(vorsteuer), _ok),
              if (offen > 0) ...[
                const SizedBox(height: 6),
                _zahlZeile(
                    'noch offen', AppUtils.formatCurrency(offen), _warn),
              ],
              const SizedBox(height: 12),
              const Text('Je Lieferant',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              for (final zeile in lieferanten)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          zeile.supplier.isEmpty
                              ? 'ohne Namen'
                              : zeile.supplier,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Text(
                        '${AppUtils.formatCurrency(zeile.total)} · '
                        '${zeile.count == 1 ? '1 Rechnung' : '${zeile.count} Rechnungen'}',
                        style: const TextStyle(fontSize: 11, color: _muted),
                      ),
                    ],
                  ),
                ),
            ],
            if (belegt > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'darin Honigzukauf: ${AppUtils.formatCurrency(belegt)} – '
                  'über eine Lieferung eingetragen, siehe Honig',
                  style: const TextStyle(fontSize: 11, color: _gold),
                ),
              ),
            if (lose > 0)
              Padding(
                padding: EdgeInsets.only(top: belegt > 0 ? 4 : 10),
                child: Text(
                  'dazu Honigzukauf: ${AppUtils.formatCurrency(lose)} – '
                  'an Eimern ohne Lieferung, siehe Honig',
                  style: const TextStyle(fontSize: 11, color: _gold),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Die fünf größten Kunden des Jahres – aus den Rechnungen, nicht erfunden.
  Widget _topKunden(YearRevenue j) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Top Kunden',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'Direktverkäufe stehen hier nicht: zu einer Einnahme aus '
                'der Kasse gehört kein Kunde.',
                style: TextStyle(fontSize: 10.5, color: _muted, height: 1.3),
              ),
              const SizedBox(height: 10),
              if (j.top.isEmpty)
                const Text('In diesem Jahr steht keine Rechnung.',
                    style: TextStyle(fontSize: 11.5, color: _muted))
              else
                for (final k in j.top)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(k.name,
                                  style: const TextStyle(fontSize: 12),
                                  overflow: TextOverflow.ellipsis),
                              Text(k.invoicesLabel,
                                  style: const TextStyle(
                                      fontSize: 10, color: _muted)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(AppUtils.formatCurrency(k.total),
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      );

  /// Die Einnahmen des Jahres, der jüngste oben. Tippen ändert.
  Widget _einnahmenListe(YearRevenue j) {
    final desJahres = [
      for (final e in _einnahmen)
        if (e.date.year == j.year) e,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Kasse & PayPal',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                Text(AppUtils.formatCurrency(j.cash),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Was ohne Rechnung hereingekommen ist – als Summe, nicht als '
              'einzelner Verkauf.',
              style: TextStyle(fontSize: 10.5, color: _muted, height: 1.3),
            ),
            const SizedBox(height: 8),
            if (desJahres.isEmpty)
              const Text('Noch nichts eingetragen.',
                  style: TextStyle(fontSize: 11.5, color: _muted))
            else
              for (final e in desJahres) _einnahmeZeile(e),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _einnahmeBlatt(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Einnahme eintragen'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _einnahmeZeile(CashEntryModel e) => InkWell(
        onTap: () => _einnahmeBlatt(e),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                child: Text(AppUtils.formatDate(e.date),
                    style: const TextStyle(fontSize: 11, color: _muted)),
              ),
              Expanded(
                child: Text(e.label,
                    style: const TextStyle(fontSize: 12),
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(width: 8),
              Text(AppUtils.formatCurrency(e.amount),
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}

/// Was im Blatt eingetragen wurde.
class _CashInput {
  final DateTime date;
  final double? amount;
  final String source;
  final String? note;

  /// Der Eintrag soll weg – die Berichtigung einer Rückzahlung.
  final bool delete;

  const _CashInput({
    required this.date,
    required this.amount,
    required this.source,
    this.note,
    this.delete = false,
  });
}

/// Das Blatt „Einnahme eintragen" – und dasselbe zum Ändern.
///
/// Ein Blatt für beides, weil es dieselben vier Felder sind. Geprüft wird
/// mit [CashService.warumKeinBetrag] – derselben Regel, die auch der Dienst
/// anwendet, nicht einer zweiten, die auseinanderlaufen kann.
class _CashSheet extends StatefulWidget {
  final CashEntryModel? entry;

  /// Das gewählte Jahr: ein neuer Eintrag landet darin, nicht im heutigen.
  /// Wer im Januar den Dezember nachträgt, soll ihn danach sehen.
  final int year;

  const _CashSheet({this.entry, required this.year});

  @override
  State<_CashSheet> createState() => _CashSheetState();
}

class _CashSheetState extends State<_CashSheet> {
  late final TextEditingController _betrag;
  late final TextEditingController _notiz;
  late DateTime _datum;
  late String _quelle;
  String? _betragFehler;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _betrag = TextEditingController(
        text: e == null ? '' : AppUtils.formatNumber(e.amount));
    _notiz = TextEditingController(text: e?.note ?? '');
    _quelle = e?.source ?? CashSources.cash;
    final heute = DateTime.now();
    _datum = e?.date ??
        (heute.year == widget.year
            ? heute
            // Ein anderes Jahr: der 31.12., damit nicht der 1. Januar
            // dasteht, an dem nichts war.
            : DateTime(widget.year, 12, 31));
  }

  @override
  void dispose() {
    _betrag.dispose();
    _notiz.dispose();
    super.dispose();
  }

  Future<void> _datumWaehlen() async {
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: _datum,
      firstDate: DateTime(2015),
      lastDate: DateTime(DateTime.now().year + 1, 12, 31),
    );
    if (gewaehlt != null && mounted) setState(() => _datum = gewaehlt);
  }

  void _speichern() {
    final betrag = AppUtils.parseNumber(_betrag.text);
    final grund = CashService.warumKeinBetrag(betrag);
    if (grund != null) {
      // Das Blatt bleibt offen: Wer eine Zahl ändern soll, braucht sie noch.
      setState(() => _betragFehler = grund);
      return;
    }
    Navigator.pop(
      context,
      _CashInput(
        date: _datum,
        amount: betrag,
        source: _quelle,
        note: _notiz.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final aendern = widget.entry != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(aendern ? 'Einnahme ändern' : 'Einnahme eintragen',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'Die Summe, die hereingekommen ist – brutto, wie sie in der '
                'Kasse liegt. Kein Kunde, keine Zeilen.',
                style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _datumWaehlen,
                icon: const Icon(Icons.event, size: 18),
                label: Text(AppUtils.formatDate(_datum)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _betrag,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Betrag (€)',
                  errorText: _betragFehler,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_betragFehler != null) {
                    setState(() => _betragFehler = null);
                  }
                },
              ),
              const SizedBox(height: 12),
              const Text('Woher',
                  style: TextStyle(fontSize: 11, color: _muted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final quelle in CashSources.all)
                    ChoiceChip(
                      label: Text(CashSources.labelOf(quelle),
                          style: const TextStyle(fontSize: 11)),
                      selected: quelle == _quelle,
                      selectedColor: _peach,
                      onSelected: (_) => setState(() => _quelle = quelle),
                      labelStyle: TextStyle(
                        color: quelle == _quelle ? Colors.white : null,
                        fontWeight:
                            quelle == _quelle ? FontWeight.w600 : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              NamePickerField(
                feld: NameFields.cashNote,
                wert: _notiz.text,
                decoration: const InputDecoration(
                  labelText: 'Notiz',
                  hintText: 'Markt Samstag, Hoftor Oktober …',
                  border: OutlineInputBorder(),
                ),
                onChanged: (wert) =>
                    setState(() => _notiz.text = wert ?? ''),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _speichern,
                style: ElevatedButton.styleFrom(
                    backgroundColor: _peach, foregroundColor: Colors.white),
                child: Text(aendern ? 'Übernehmen' : 'Eintragen'),
              ),
              if (aendern)
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    _CashInput(
                      date: _datum,
                      amount: widget.entry!.amount,
                      source: _quelle,
                      delete: true,
                    ),
                  ),
                  child: const Text('Löschen',
                      style: TextStyle(color: _warn)),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Abbrechen',
                    style: TextStyle(color: _muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
