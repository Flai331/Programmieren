import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/document_service.dart';
import '../services/quick_invoice_service.dart';
import '../utils/app_utils.dart';
import '../utils/fab_padding.dart';
import '../utils/feedback_service.dart';
import '../utils/invoice_number_generator.dart';
import '../widgets/customer_picker.dart';
import '../widgets/stock_sale_prompt.dart';
import 'articles_screen.dart';

/// Die Schnellrechnung: Kunde wählen, die üblichen Posten antippen, fertig.
///
/// Für den Verkauf am Hoftor. Der Rechnungs-Editor kann alles – vier Reiter,
/// Vorschau, Absender, Layout –, und genau das ist zu viel, wenn jemand mit
/// dem Geld in der Hand davorsteht.
///
/// Welche Posten die üblichen sind, steht nirgends gespeichert: es wird aus
/// den vergangenen Rechnungen und der Artikelliste abgelesen. Siehe
/// [QuickInvoiceService].
///
/// Gibt die angelegte Rechnung zurück, oder `null`, wenn keine entstand.
class QuickInvoiceScreen extends StatefulWidget {
  /// Vom Widget auf dem Startbildschirm: Kunde und Posten stehen schon.
  ///
  /// Nur vorbelegt, nicht angelegt — der Imker sieht die Rechnung noch
  /// einmal und tippt an, was fehlt.
  final String? startCustomerId;
  final String? startItemKey;
  final double? startQuantity;

  const QuickInvoiceScreen({
    super.key,
    this.startCustomerId,
    this.startItemKey,
    this.startQuantity,
  });

  @override
  State<QuickInvoiceScreen> createState() => _QuickInvoiceScreenState();
}

class _QuickInvoiceScreenState extends State<QuickInvoiceScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);

  final _db = DatabaseService();

  CompanyModel? _company;
  List<InvoiceModel> _invoices = const [];
  List<InvoiceItemModel> _allItems = const [];
  List<InvoiceItemModel> _articles = const [];

  CustomerModel? _customer;
  List<QuickItem> _suggestions = const [];

  /// Die gewählten Mengen, je [QuickItem.key].
  ///
  /// Nicht gespeichert: eine halb getippte Rechnung ist keine Rechnung. Wer
  /// den Bildschirm verlässt, ohne anzulegen, hat nichts verkauft.
  final Map<String, double> _quantities = {};

  bool _cashPaid = false;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Schnellrechnung');
    _load();
  }

  Future<void> _load() async {
    try {
      final firmen = await _db.getAllCompanies();
      final belege = await _db.getAllInvoices();
      final posten = await _db.getAllInvoiceItems();
      final artikel = await _db.getAllArticles();
      final kunden = widget.startCustomerId == null
          ? const <CustomerModel>[]
          : await _db.getAllCustomers();
      if (!mounted) return;
      setState(() {
        _company = firmen.isEmpty ? null : firmen.first;
        _invoices = belege;
        _allItems = posten;
        _articles = artikel;
        _customer = _startKunde(kunden);
        _loading = false;
      });
      _rebuild();
      _startPosten();
      FeedbackService.logScreenReady('Schnellrechnung');
      // Der erste Schritt ist der Kunde – gleich fragen, statt einen leeren
      // Bildschirm hinzustellen, auf dem man erst suchen muss, wo es
      // losgeht. Kam der Start vom Widget, steht der Kunde schon.
      if (_customer == null) await _pickCustomer();
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'QuickInvoice._load');
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  void _rebuild() {
    setState(() {
      _suggestions = QuickInvoiceService.suggest(
        invoices: _invoices,
        items: _allItems,
        articles: _articles,
        customerId: _customer?.id,
      );
    });
  }

  /// Der Kunde, mit dem das Widget gestartet hat – oder `null`.
  ///
  /// Ist er gelöscht, bleibt es bei der Frage nach dem Kunden: besser
  /// nachfragen als eine Rechnung auf einen Namen schreiben, den es nicht
  /// mehr gibt.
  CustomerModel? _startKunde(List<CustomerModel> kunden) {
    final kennung = widget.startCustomerId;
    if (kennung == null) return null;
    for (final k in kunden) {
      if (k.id == kennung) return k;
    }
    return null;
  }

  /// Die Menge aus dem Widget auf den passenden Knopf legen.
  ///
  /// Welche das ist, entscheidet [QuickInvoiceService.prefill] – dort steht
  /// die Regel, hier wird sie nur angezeigt.
  void _startPosten() {
    final vorbelegt = QuickInvoiceService.prefill(
      suggestions: _suggestions,
      itemKey: widget.startItemKey,
      quantity: widget.startQuantity,
    );
    if (vorbelegt.isEmpty) return;
    setState(() => _quantities.addAll(vorbelegt));
  }

  Future<void> _pickCustomer() async {
    final kunde = await showDialog<CustomerModel>(
      context: context,
      builder: (_) => const CustomerPicker(),
    );
    if (kunde == null || !mounted) return;
    setState(() => _customer = kunde);
    // Die Reihenfolge der Knöpfe richtet sich nach dem Kunden: was er schon
    // gekauft hat, steht vorn.
    _rebuild();
  }

  // ── Mengen ──────────────────────────────────────────────────

  double _quantityOf(QuickItem item) => _quantities[item.key] ?? 0;

  void _add(QuickItem item) {
    setState(() {
      _quantities[item.key] = _quantityOf(item) + item.step;
    });
  }

  void _subtract(QuickItem item) {
    setState(() {
      final neu = _quantityOf(item) - item.step;
      if (neu <= 0) {
        _quantities.remove(item.key);
      } else {
        _quantities[item.key] = neu;
      }
    });
  }

  List<QuickLine> get _lines => [
        for (final item in _suggestions)
          if (_quantityOf(item) > 0)
            QuickLine(item: item, quantity: _quantityOf(item)),
      ];

  /// Die Summe, aus denselben Posten gerechnet, die auf die Rechnung kommen.
  double get _total {
    final posten = QuickInvoiceService.toItems(_lines, invoiceId: 'vorschau');
    return DocumentService.totals(posten,
        isGrossPrice: QuickInvoiceService.isGrossPrice)['total']!;
  }

  // ── Anlegen ─────────────────────────────────────────────────

  Future<void> _create() async {
    final kunde = _customer;
    if (kunde == null) {
      await _pickCustomer();
      return;
    }
    final zeilen = _lines;
    if (zeilen.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Noch kein Posten gewählt.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final kennung = const Uuid().v4();
      // Die Nummer mit Kundenname und Kundennummer: in der Schnellrechnung
      // steht der Kunde vorher fest, also kann ein Format mit {KUNDE} oder
      // {KUNDENNR} auch richtig aufgelöst werden.
      final nummer = InvoiceNumberGenerator.generate(
        pattern: DocumentService.numberPatternFor('invoice'),
        fallback: DocumentService.numberFallbackFor('invoice'),
        existingNumbers: await _db.getAllInvoiceNumbers(),
        customerName: kunde.name,
        customerNumber: kunde.customerNumber,
      );
      final posten =
          QuickInvoiceService.toItems(zeilen, invoiceId: kennung);
      final beleg = QuickInvoiceService.buildInvoice(
        id: kennung,
        invoiceNumber: nummer,
        companyId: _company?.id ?? 'default',
        customerId: kunde.id,
        items: posten,
        cashPaid: _cashPaid,
      );

      await _db.insertInvoice(beleg);
      for (final p in posten) {
        await _db.insertInvoiceItem(p);
      }
      FeedbackService.logUserAction('Schnellrechnung angelegt',
          context: {'nr': beleg.invoiceNumber, 'posten': '${posten.length}'});

      if (!mounted) return;
      // Dasselbe Angebot wie im Editor: verkaufte Gläser aus dem Lager
      // abbuchen.
      await offerStockSale(context: context, invoice: beleg, items: posten);
      if (mounted) Navigator.of(context).pop(beleg);
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'QuickInvoice._create');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  // ── Oberfläche ──────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schnellrechnung')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, fabPadding(context)),
              children: [
                _customerCard(),
                const SizedBox(height: 16),
                if (_suggestions.isEmpty)
                  _emptyHint()
                else ...[
                  _sectionTitle(_customer == null
                      ? 'Die üblichen Posten'
                      : 'Die üblichen Posten – ${_customer!.name} zuerst'),
                  const SizedBox(height: 4),
                  const Text(
                    'Antippen legt dazu. Was hier steht, kommt aus den '
                    'vergangenen Rechnungen und aus der Artikelliste.',
                    style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  for (final item in _suggestions) _itemRow(item),
                  const SizedBox(height: 16),
                  CheckboxListTile(
                    value: _cashPaid,
                    onChanged: (v) => setState(() => _cashPaid = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Bar bezahlt'),
                    subtitle: const Text(
                      'Dann steht die Rechnung gleich auf „bezahlt" und '
                      'trägt keine Zahlungsfrist.',
                      style: TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                ],
              ],
            ),
      bottomNavigationBar: _loading || _suggestions.isEmpty
          ? null
          : _bottomBar(context),
    );
  }

  Widget _sectionTitle(String text) => Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      );

  Widget _customerCard() {
    final kunde = _customer;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.person_outline, color: _peach),
        title: Text(kunde?.name ?? 'Kunde wählen'),
        subtitle: Text(
          kunde == null
              ? 'Ohne Kunden keine Rechnung.'
              : '${kunde.zipcode} ${kunde.city}'.trim(),
          style: const TextStyle(fontSize: 11, color: _muted),
        ),
        trailing: TextButton(
          onPressed: _pickCustomer,
          child: Text(kunde == null ? 'Wählen' : 'Ändern'),
        ),
        onTap: _pickCustomer,
      ),
    );
  }

  /// Wenn es nichts zum Antippen gibt: sagen, warum, und wohin.
  Widget _emptyHint() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Noch keine üblichen Posten'),
          const SizedBox(height: 8),
          const Text(
            'Die Knöpfe entstehen aus den Posten vergangener Rechnungen und '
            'aus der Artikelliste. Beides ist noch leer – lege die Artikel '
            'an, die du regelmäßig abgibst, dann stehen sie hier.',
            style: TextStyle(fontSize: 12, color: _muted, height: 1.5),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ArticlesScreen()),
              );
              if (!mounted) return;
              final artikel = await _db.getAllArticles();
              if (!mounted) return;
              setState(() => _articles = artikel);
              _rebuild();
            },
            icon: const Icon(Icons.list_alt),
            label: const Text('Zur Artikelliste'),
          ),
        ],
      );

  Widget _itemRow(QuickItem item) {
    final menge = _quantityOf(item);
    final gewaehlt = menge > 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: gewaehlt ? _green.withAlpha(20) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _add(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.description,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _priceLabel(item),
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                    if (item.lastPrice != null)
                      Text(
                        'zuletzt verkauft zu '
                        '${AppUtils.formatCurrency(item.lastPrice!)}',
                        style: const TextStyle(fontSize: 10, color: _peach),
                      ),
                  ],
                ),
              ),
              if (gewaehlt) ...[
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  color: _muted,
                  onPressed: () => _subtract(item),
                  tooltip: 'Weniger',
                ),
                Text(
                  AppUtils.formatQuantity(menge, item.unit),
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ],
              IconButton(
                icon: const Icon(Icons.add_circle),
                color: _peach,
                onPressed: () => _add(item),
                tooltip: 'Dazu',
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Preis je Einheit – und die Schrittweite, wenn ein Tipp mehr als eines
  /// dazulegt.
  String _priceLabel(QuickItem item) {
    final preis = '${AppUtils.formatCurrency(item.price)} je '
        '${item.unit.isEmpty ? 'Stück' : item.unit}';
    if (item.step == 1) return preis;
    return '$preis · ein Tipp: '
        '${AppUtils.formatQuantity(item.step, item.unit)}';
  }

  Widget _bottomBar(BuildContext context) {
    final zeilen = _lines;
    final summe = _total;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppUtils.formatCurrency(summe),
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    zeilen.isEmpty
                        ? 'noch kein Posten'
                        : '${zeilen.length} Posten · Preise brutto',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              onPressed: _saving || zeilen.isEmpty ? null : _create,
              icon: const Icon(Icons.receipt_long),
              label: Text(_saving ? 'Legt an …' : 'Rechnung anlegen'),
            ),
          ],
        ),
      ),
    );
  }
}
