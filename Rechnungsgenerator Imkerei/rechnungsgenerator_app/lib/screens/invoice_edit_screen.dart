import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../services/services.dart';
import '../models/models.dart';
import '../utils/utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/invoice_item_widget.dart';
import '../widgets/invoice_layout_canvas.dart';
import '../widgets/gradient_button.dart';
import '../widgets/feedback_actions.dart';
import '../widgets/cached_picture.dart';
import '../widgets/customer_picker.dart';
import 'company_screen.dart';
import 'pdf_preview_screen.dart';
import 'design_customizer_screen.dart';
import 'senders_screen.dart';

// ═══════════════════════════════════════════════════════════════
//  INVOICE EDIT SCREEN — 4-Tab-Wizard + Live-Vorschau
//  Breite Screens (≥720px): Formular links | PDF-Vorschau rechts
//  Schmale Screens: Nur Tabs (Vorschau per Button)
// ═══════════════════════════════════════════════════════════════

class InvoiceEditScreen extends StatefulWidget {
  final String? invoiceId;

  /// 'invoice' = Rechnung | 'quote' = Angebot | 'order' = Bestellung
  /// (nur für neue Dokumente relevant)
  final String documentType;

  const InvoiceEditScreen({
    Key? key,
    this.invoiceId,
    this.documentType = 'invoice',
  }) : super(key: key);

  @override
  State<InvoiceEditScreen> createState() => _InvoiceEditScreenState();
}

class _InvoiceEditScreenState extends State<InvoiceEditScreen>
    with SingleTickerProviderStateMixin {
  late DatabaseService _dbService;
  late TabController _tabController;

  // ── Live-Vorschau ────────────────────────────────────────────
  Timer? _previewDebounce;
  int _previewVersion = 0;

  // ── Dokumenttyp (Rechnung / Angebot / Bestellung) ────────────
  String get _docType => _currentInvoice?.documentType ?? widget.documentType;
  bool get _isQuote => _docType == 'quote';
  bool get _isOrder => _docType == 'order';

  /// Weder Angebot noch Bestellung. Danach wird gefragt, wo es um Geld geht:
  /// Bankverbindung auf dem Beleg und Abgang aus dem Lager.
  bool get _isInvoice => _docType == 'invoice';
  String get _docLabel => InvoiceModel.labelFor(_docType);

  /// Der gewählte abweichende Absender, oder null für die Betriebsanschrift.
  ///
  /// Ohne `firstOrNull`: `package:collection` ist in diesem Projekt keine
  /// Abhängigkeit.
  SenderModel? get _sender {
    for (final a in _senders) {
      if (a.id == _senderId) return a;
    }
    return null;
  }

  /// Die Firma, wie sie auf diesen Beleg gedruckt wird – für Vorschau und
  /// Druck dieselbe Regel, aus [DocumentService].
  CompanyModel? get _printedCompany => _company == null
      ? null
      : DocumentService.companyWithSender(_company!, _sender);

  /// Nummern-Pattern je Dokumenttyp.
  ///
  /// Die Rechnung nimmt das eingestellte Format, wie es ist. Angebot und
  /// Bestellung tauschen dessen Kürzel gegen ihr eigenes: gleiche
  /// KUNDENNR-Logik, aber eine eigene laufende Zählung, denn das Kürzel
  /// trennt die {NR}-Folge von der der Rechnungen.
  String _numberPattern() {
    // Seit v8 aus den App-Einstellungen statt von der Firma: so gilt das
    // eingestellte Format auch, bevor Firmendaten angelegt sind.
    final base = PersonalizationService().text(
      AppTexts.invoiceNumberPattern,
      InvoiceNumberGenerator.defaultPattern,
    );
    if (_isInvoice) return base;
    return InvoiceNumberGenerator.withCode(
      base,
      InvoiceNumberGenerator.codeFor(_docType),
    );
  }

  /// Worauf ausgewichen wird, wenn das eingestellte Format nicht taugt:
  /// je Typ auf dessen Vorgabe, sonst bliebe das Kürzel weg.
  String _patternFallback() {
    if (_isQuote) return InvoiceNumberGenerator.quoteDefaultPattern;
    if (_isOrder) return InvoiceNumberGenerator.orderDefaultPattern;
    return InvoiceNumberGenerator.defaultPattern;
  }

  // ── Tab 2: Absender ─────────────────────────────────────────
  // Hier stehen keine Firmenfelder mehr. Bis Build 69 lag die ganze Firma
  // noch einmal in dreizehn Eingabefeldern an jeder Rechnung – und wirkte
  // nur in der Vorschau: Gespeichert wurde nichts davon, und das geteilte
  // PDF nahm immer die Firmendaten aus den Einstellungen. Wer dort die IBAN
  // berichtigte, berichtigte nichts.
  //
  // Jetzt steht der Absender da, wo er hingehört: die Betriebsanschrift in
  // den Einstellungen, abweichende Anschriften in ihrer eigenen Liste, und
  // an der Rechnung nur die Wahl zwischen beiden.

  /// Die abweichenden Absender aus der Liste.
  List<SenderModel> _senders = const [];

  /// Welcher gewählt ist – `null` heißt: die Betriebsanschrift.
  String? _senderId;

  /// Bar bezahlt. Nur an der Rechnung; Angebot und Bestellung fordern kein
  /// Geld.
  bool _cashPaid = false;

  // ── Tab 3: Empfänger ─────────────────────────────────────────
  late TextEditingController _customerNumberCtrl;
  late TextEditingController _customerEmailCtrl;

  /// Der Empfänger, wie er im Adressbuch steht – damit [_buildCustomer]
  /// nur überschreibt, was hier wirklich eingetippt wurde.
  CustomerModel? _customer;
  late TextEditingController _customerNameCtrl;
  late TextEditingController _customerStreetCtrl;
  late TextEditingController _customerZipcodeCtrl;
  late TextEditingController _customerCityCtrl;

  // ── Tab 4: Rechnung ──────────────────────────────────────────
  late TextEditingController _invoiceNumberCtrl;
  late TextEditingController _invoiceDateCtrl;
  late TextEditingController _paymentTermsCtrl;

  /// Der Liefertermin einer Bestellung. Bei Rechnung und Angebot leer.
  late TextEditingController _deliveryDateCtrl;
  late TextEditingController _taxRateCtrl;
  late TextEditingController _additionalInfoCtrl;

  /// Lagerbestände – nur zum Ansehen. An der Bestellung steht unter den
  /// Posten, was davon im Lager liegt; gebucht wird hier nichts, das tut
  /// die Rechnung.
  List<StockBalance> _balances = const [];

  bool _isGrossPrice = true;
  List<InvoiceItemModel> _items = [];
  String? _selectedCustomerId;

  InvoiceModel? _currentInvoice;
  CompanyModel? _company;
  DesignSettingsModel? _designSettings;
  bool _isLoading = false;

  static const Color _peach = Color(0xFFfda085);

  // Alle Controller, die Preview-Updates auslösen
  List<TextEditingController> get _previewControllers => [
    _customerNumberCtrl,
    _customerEmailCtrl,
    _customerNameCtrl,
    _customerStreetCtrl,
    _customerZipcodeCtrl,
    _customerCityCtrl,
    _invoiceNumberCtrl,
    _invoiceDateCtrl,
    _paymentTermsCtrl,
    _taxRateCtrl,
    _additionalInfoCtrl,
    _deliveryDateCtrl,
  ];

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _tabController = TabController(length: 4, vsync: this);

    _customerNumberCtrl = TextEditingController();
    _customerEmailCtrl = TextEditingController();
    _customerNameCtrl = TextEditingController();
    _customerStreetCtrl = TextEditingController();
    _customerZipcodeCtrl = TextEditingController();
    _customerCityCtrl = TextEditingController();
    _invoiceNumberCtrl = TextEditingController();
    _invoiceDateCtrl = TextEditingController();
    _paymentTermsCtrl = TextEditingController(text: '14');
    _deliveryDateCtrl = TextEditingController();
    _taxRateCtrl = TextEditingController(text: '19');
    _additionalInfoCtrl = TextEditingController();

    // Preview-Listener registrieren
    for (final ctrl in _previewControllers) {
      ctrl.addListener(_schedulePreviewRefresh);
    }

    FeedbackService.logScreenLoad(
      'InvoiceEdit',
      additionalInfo: widget.invoiceId == null ? 'neu' : 'bearbeiten',
    );
    _initialize();
  }

  // ── Live-Vorschau: debounced refresh ─────────────────────────
  void _schedulePreviewRefresh() {
    _previewDebounce?.cancel();
    _previewDebounce = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _previewVersion++);
    });
  }

  Future<void> _initialize() async {
    setState(() => _isLoading = true);
    try {
      final companies = await FeedbackService.measure(
        'Rechnung: Firma laden',
        _dbService.getAllCompanies,
      );
      if (companies.isNotEmpty) {
        _company = companies.first;
      }
      _senders = await _dbService.getAllSenders();
      if (_company != null) {
        _designSettings = await FeedbackService.measure(
          'Rechnung: Design laden',
          () => _dbService.getDesignSettings(_company!.id),
        );
      }
      if (widget.invoiceId != null) {
        await FeedbackService.measure('Rechnung: Beleg laden', () async {
          _currentInvoice = await _dbService.getInvoice(widget.invoiceId!);
          _items = await _dbService.getInvoiceItems(widget.invoiceId!);
        });
        _selectedCustomerId = _currentInvoice?.customerId;
        _populateForm();
      } else {
        // Nummer aus konfiguriertem Pattern generieren (Angebot = AN-Prefix)
        //
        // Gemessen, weil hier *alle* bisherigen Rechnungsnummern aus der
        // Datenbank kommen und die Suche nach der höchsten Laufnummer über
        // die ganze Liste geht: dieser Schritt wächst mit dem Bestand mit.
        final pattern = _numberPattern();
        _invoiceNumberCtrl.text = await FeedbackService.measure(
          'Rechnungsnummer erzeugen',
          () async => InvoiceNumberGenerator.generate(
            pattern: pattern,
            fallback: _patternFallback(),
            existingNumbers: await _dbService.getAllInvoiceNumbers(),
          ),
        );
        _invoiceDateCtrl.text = AppUtils.formatDate(DateTime.now());
      }
      if (_isOrder) {
        // Eine Abfrage mehr, und nur für die Bestellung: allein sie zeigt
        // den Lagerstand unter den Posten.
        _balances = await StockService().loadBalances();
      }
    } catch (e) {
      FeedbackService.logError(
        e.toString(),
        context: 'InvoiceEdit._initialize',
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Fehler: $e')));
      }
    } finally {
      // Hält die Uhr an, die initState mit logScreenLoad gestartet hat —
      // ausdrücklich außerhalb der mounted-Prüfung, sonst bliebe die Uhr
      // stehen, wenn der Bildschirm vor dem Ende des Ladens verlassen wird.
      FeedbackService.logScreenReady('InvoiceEdit');
      if (mounted) {
        setState(() => _isLoading = false);
        _schedulePreviewRefresh(); // Initiale Vorschau
      }
    }
  }

  void _populateForm() {
    if (_currentInvoice == null) return;
    _invoiceNumberCtrl.text = _currentInvoice!.invoiceNumber;
    _invoiceDateCtrl.text = AppUtils.formatDate(_currentInvoice!.date);
    _paymentTermsCtrl.text = _currentInvoice!.paymentTerms.toString();
    final termin = _currentInvoice!.deliveryDate;
    _deliveryDateCtrl.text = termin == null ? '' : AppUtils.formatDate(termin);
    _taxRateCtrl.text = _currentInvoice!.taxRate.toString();
    _additionalInfoCtrl.text = _currentInvoice!.additionalInfo ?? '';
    _isGrossPrice = _currentInvoice!.isGrossPrice;
    _senderId = _currentInvoice!.senderId;
    _cashPaid = _currentInvoice!.cashPaid;
    _loadCustomerData(_currentInvoice!.customerId);
  }

  Future<void> _loadCustomerData(String customerId) async {
    final customer = await _dbService.getCustomer(customerId);
    if (customer != null && mounted) {
      setState(() {
        _customer = customer;
        _customerNumberCtrl.text = customer.customerNumber?.toString() ?? '';
        _customerEmailCtrl.text = customer.email ?? '';
        _customerNameCtrl.text = customer.name;
        _customerStreetCtrl.text = customer.street;
        _customerZipcodeCtrl.text = customer.zipcode;
        _customerCityCtrl.text = customer.city;
      });
    }
  }

  // ── Speichern ────────────────────────────────────────────────
  Future<void> _saveInvoice() async {
    if (!_validateForm()) return;
    setState(() => _isLoading = true);
    try {
      final customerId =
          _selectedCustomerId ??
          _currentInvoice?.customerId ??
          const Uuid().v4();
      final customer = _buildCustomer(customerId);
      await _dbService.insertCustomer(customer);

      final totals = _calculateTotals();
      final invoice = InvoiceModel(
        id: _currentInvoice?.id ?? const Uuid().v4(),
        invoiceNumber: _invoiceNumberCtrl.text,
        companyId: _company?.id ?? 'default',
        customerId: customerId,
        date: AppUtils.parseDate(_invoiceDateCtrl.text) ?? DateTime.now(),
        paymentTerms: int.tryParse(_paymentTermsCtrl.text) ?? 14,
        additionalInfo: _additionalInfoCtrl.text.isEmpty
            ? null
            : _additionalInfoCtrl.text,
        taxRate: _parseTaxRate(),
        subtotal: totals['subtotal']!,
        vat: totals['vat']!,
        total: totals['total']!,
        createdAt: _currentInvoice?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
        headerText: null,
        headerTextSize: 24,
        isGrossPrice: _isGrossPrice,
        // Bestehenden Status beibehalten: Ohne das wurde eine bezahlte
        // Rechnung beim Bearbeiten stillschweigend wieder zum Entwurf.
        status:
            _currentInvoice?.status ?? InvoiceModel.initialStatusFor(_docType),
        documentType: _docType,
        deliveryDate: AppUtils.parseDate(_deliveryDateCtrl.text),
        // Die Herkunft nicht verlieren: gespeichert wird hier ein neu
        // gebautes Modell, und ohne diese Zeile wüsste eine aus einer
        // Bestellung entstandene Rechnung nach dem ersten Bearbeiten nicht
        // mehr, woher sie kommt – die Bestellung stünde wieder als
        // „nicht abgerechnet" da.
        sourceId: _currentInvoice?.sourceId,
      );

      await _dbService.insertInvoice(invoice);
      for (var item in _items) {
        final itemWithInvoiceId = item.invoiceId.isEmpty
            ? item.copyWith(invoiceId: invoice.id)
            : item;
        await _dbService.insertInvoiceItem(itemWithInvoiceId);
      }

      FeedbackService.logUserAction(
        'Rechnung gespeichert',
        context: {'nr': invoice.invoiceNumber},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('✓ Rechnung gespeichert')));
      await _offerStockSale(invoice);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'saveInvoice');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Fehler: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Speichern & Senden ───────────────────────────────────────
  Future<void> _saveAndSend() async {
    if (!_validateForm()) return;
    setState(() => _isLoading = true);
    try {
      final customerId =
          _selectedCustomerId ??
          _currentInvoice?.customerId ??
          const Uuid().v4();
      final customer = _buildCustomer(customerId);
      await _dbService.insertCustomer(customer);

      /// Auf welchem Weg der Beleg rausging – null, solange nichts
      /// verschickt wurde (keine Firmendaten).
      SendRoute? weg;

      final totals = _calculateTotals();
      // Derselbe Beleg wie beim bloßen Speichern – bis Build 69 stand er
      // hier ein zweites Mal von Hand, Feld für Feld, und ein neues Feld
      // fehlte dann in der einen Fassung.
      final basis = _buildInvoiceFromFields(
        id: _currentInvoice?.id ?? const Uuid().v4(),
        customerId: customerId,
        totals: totals,
      );
      // Verschickt heißt: aus dem Entwurf wird „gestellt". Eine bar bezahlte
      // Rechnung bleibt bezahlt – sie fällt nicht auf „gestellt" zurück,
      // weil man den Beleg noch einmal schickt.
      final invoice = basis.cashPaid
          ? basis
          : basis.copyWith(
              status: DocumentService.statusAfterSending(
                _docType,
                _currentInvoice?.status,
              ),
            );
      await _dbService.insertInvoice(invoice);
      for (var item in _items) {
        final itemWithInvoiceId = item.invoiceId.isEmpty
            ? item.copyWith(invoiceId: invoice.id)
            : item;
        await _dbService.insertInvoiceItem(itemWithInvoiceId);
      }

      if (_company != null) {
        final design =
            await _dbService.getDesignSettings(_company!.id) ??
            DesignSettingsModel(
              id: 'default',
              companyId: _company!.id,
              createdAt: DateTime.now(),
            );
        final pdf = await PdfService().generateInvoicePdf(
          invoice: invoice,
          company: (await DocumentService().printedCompany(
            invoice.senderId,
            _company!,
          ))!,
          customer: customer,
          items: _items,
          designSettings: design,
        );
        final bytes = await pdf.save();
        final tempDir = await getTemporaryDirectory();
        final docLabel = _docLabel;
        final file = File(
          '${tempDir.path}/${docLabel}_${invoice.invoiceNumber}.pdf',
        );
        await file.writeAsBytes(bytes);
        // Steht beim Kunden eine Adresse, geht der Beleg als Mail – mit der
        // Adresse schon im Empfängerfeld. Sonst über das Teilen-Blatt.
        weg = await MailService.sendDocument(
          datei: file,
          betreff: DocumentService.mailSubject(invoice),
          text: DocumentService.mailBody(invoice),
          email: customer.email,
        );
      }

      if (!mounted) return;
      final satz = weg == null
          ? '✓ $_docLabel gespeichert'
          : '✓ $_docLabel gespeichert · '
                '${MailService.routeMessage(weg, customer.email)}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(satz)));
      await _offerStockSale(invoice);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'saveAndSend');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Fehler: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Anschluss ans Lager ─────────────────────────────────────

  /// Nach dem Speichern anbieten, die verkauften Gläser abzubuchen.
  ///
  /// Ein Angebot, nie automatisch: Rechnungsposten sind Freitext, und die
  /// Zuordnung über den Namen ist ein Vorschlag. Stillschweigend Bestand
  /// abzubuchen würde überraschen – und wäre bei einem Fehltreffer falsch.
  ///
  /// Angebote bleiben außen vor: Ein Angebot ist kein Verkauf.
  Future<void> _offerStockSale(InvoiceModel invoice) async {
    if (!_isInvoice) return;

    final vorschlag = await StockService().suggestSale(
      invoiceId: invoice.id,
      items: _items,
    );
    if (vorschlag == null || !mounted) return;

    // Vorauswahl: alle gefundenen Zeilen. Abwählen ist möglich, denn ein
    // Namenstreffer muss nicht bedeuten, dass es derselbe Posten ist.
    final gewaehlt = {for (final z in vorschlag.lines) z.line.id: true};

    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            vorschlag.alreadyBooked
                ? 'Lagerbuchung nachziehen?'
                : 'Aus dem Lager abbuchen?',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vorschlag.alreadyBooked
                      ? 'Diese Rechnung ist schon gebucht, aber mit anderen '
                            'Mengen. Soll die Buchung der Rechnung folgen?'
                      : 'Diese Posten der Rechnung passen zu Lagerposten. '
                            'Abbuchen?',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 12),
                for (final z in vorschlag.lines)
                  CheckboxListTile(
                    value: gewaehlt[z.line.id] ?? false,
                    onChanged: (v) =>
                        setLocal(() => gewaehlt[z.line.id] = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      z.balance.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${StockBalance.formatQuantity(z.quantity, z.balance.unit)} '
                      'von ${z.balance.quantityLabel}'
                      '${z.exceedsStock ? ' · mehr als vorhanden' : ''}',
                      style: TextStyle(
                        fontSize: 10,
                        color: z.exceedsStock
                            ? const Color(0xFFff6b7a)
                            : const Color(0xFF8a8a94),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'Die Zuordnung geht über den Namen des Postens. Passt sie '
                  'nicht, Haken weg.',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF8a8a94),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Nicht buchen'),
            ),
            ElevatedButton(
              onPressed: gewaehlt.values.any((v) => v)
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: Text(vorschlag.alreadyBooked ? 'Nachziehen' : 'Buchen'),
            ),
          ],
        ),
      ),
    );
    if (ja != true) return;

    final zeilen = vorschlag.lines
        .where((z) => gewaehlt[z.line.id] == true)
        .toList(growable: false);
    if (zeilen.isEmpty) return;

    try {
      await StockService().bookSale(
        invoiceId: invoice.id,
        lines: zeilen,
        date: invoice.date,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ ${zeilen.length} '
            '${zeilen.length == 1 ? "Posten" : "Posten"} abgebucht',
          ),
        ),
      );
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'offerStockSale');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lagerbuchung fehlgeschlagen: $e')),
      );
    }
  }

  // ── PDF-Vorschau (separater Screen) ─────────────────────────
  Future<void> _previewPdf() async {
    if (!_validateForm()) return;
    try {
      final customerId =
          _selectedCustomerId ??
          _currentInvoice?.customerId ??
          const Uuid().v4();
      final customer = _buildCustomer(customerId);
      final totals = _calculateTotals();
      final invoice = _buildInvoiceFromFields(
        id: _currentInvoice?.id ?? const Uuid().v4(),
        customerId: customerId,
        totals: totals,
      );
      // Die Firmendaten, unverändert: Den Absender setzt der
      // Vorschau-Bildschirm selbst ein, aus derselben Regel wie der Druck.
      // `_validateForm` hat eben geprüft, dass es sie gibt.
      final companyForPdf = _company!;
      final ds = _designSettings ?? _defaultDesignSettings();

      FeedbackService.logUserAction('PDF-Vorschau geöffnet');
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PdfPreviewScreen(
              invoice: invoice,
              company: companyForPdf,
              customer: customer,
              items: _items,
              designSettings: ds,
            ),
          ),
        );
      }
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'previewPdf');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// Der Empfänger, wie er nach dem Speichern dasteht.
  ///
  /// Geht vom Kunden aus, der im Adressbuch steht, und überschreibt nur,
  /// was im Editor eingetippt ist. Bis Build 69 wurde er hier dreimal neu
  /// gebaut – und verlor dabei die Telefonnummer, die es nur im Adressbuch
  /// gibt: `insertCustomer` ersetzt die Zeile ganz.
  CustomerModel _buildCustomer(String customerId) {
    final mail = _customerEmailCtrl.text.trim();
    final alt = _customer;
    if (alt != null && alt.id == customerId) {
      return alt.copyWith(
        customerNumber: int.tryParse(_customerNumberCtrl.text),
        name: _customerNameCtrl.text,
        street: _customerStreetCtrl.text,
        zipcode: _customerZipcodeCtrl.text,
        city: _customerCityCtrl.text,
        email: mail.isEmpty ? null : mail,
        updatedAt: DateTime.now(),
      );
    }
    return CustomerModel(
      id: customerId,
      customerNumber: int.tryParse(_customerNumberCtrl.text),
      name: _customerNameCtrl.text,
      street: _customerStreetCtrl.text,
      zipcode: _customerZipcodeCtrl.text,
      city: _customerCityCtrl.text,
      email: mail.isEmpty ? null : mail,
      createdAt: DateTime.now(),
    );
  }

  InvoiceModel _buildInvoiceFromFields({
    required String id,
    required String customerId,
    required Map<String, double> totals,
  }) {
    // Der Barhaken geht durch [DocumentService.withCashPaid]: er setzt den
    // Stand mit auf „Bezahlt". Hier von Hand hingeschrieben wäre dieselbe
    // Regel ein zweites Mal.
    return DocumentService.withCashPaid(
      InvoiceModel(
        id: id,
        invoiceNumber: _invoiceNumberCtrl.text.isEmpty
            ? 'RE-2024-001'
            : _invoiceNumberCtrl.text,
        companyId: _company?.id ?? 'default',
        customerId: customerId,
        date: AppUtils.parseDate(_invoiceDateCtrl.text) ?? DateTime.now(),
        paymentTerms: int.tryParse(_paymentTermsCtrl.text) ?? 14,
        additionalInfo: _additionalInfoCtrl.text.isEmpty
            ? null
            : _additionalInfoCtrl.text,
        taxRate: _parseTaxRate(),
        subtotal: totals['subtotal']!,
        vat: totals['vat']!,
        total: totals['total']!,
        createdAt: _currentInvoice?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
        headerText: null,
        headerTextSize: 24,
        isGrossPrice: _isGrossPrice,
        status:
            _currentInvoice?.status ?? InvoiceModel.initialStatusFor(_docType),
        documentType: _docType,
        deliveryDate: AppUtils.parseDate(_deliveryDateCtrl.text),
        sourceId: _currentInvoice?.sourceId,
        senderId: _senderId,
      ),
      // Dass nur die Rechnung den Haken kennt, prüft [withCashPaid] selbst.
      _cashPaid,
    );
  }

  DesignSettingsModel _defaultDesignSettings() {
    return DesignSettingsModel(
      id: const Uuid().v4(),
      companyId: _company?.id ?? 'default',
      headerTextColor: '#fda085',
      headerTextSize: 18,
      createdAt: DateTime.now(),
    );
  }

  List<InvoiceItemModel> _demoItems() {
    return [
      InvoiceItemModel(
        id: 'demo',
        invoiceId: 'preview',
        description: 'Blütenhonig 500g',
        quantity: 2,
        unit: 'Gläser',
        price: 8.50,
        taxRate: _parseTaxRate(),
        createdAt: DateTime.now(),
      ),
    ];
  }

  /// Die Summen. Gerechnet wird in [DocumentService.totals] – dieselbe
  /// Rechnung braucht die Rechnung aus einer Bestellung, und zweimal
  /// abgeschrieben würde sie auseinanderlaufen.
  Map<String, double> _calculateTotals({List<InvoiceItemModel>? items}) =>
      DocumentService.totals(items ?? _items, isGrossPrice: _isGrossPrice);

  /// Gibt Map<taxRate, {netto, vat}> zurück — für gruppierte Zusammenfassung.
  Map<double, Map<String, double>> _calculateTotalsByRate({
    List<InvoiceItemModel>? items,
  }) {
    final list = items ?? _items;
    final result = <double, Map<String, double>>{};
    for (var item in list) {
      final itemNet = _isGrossPrice
          ? item.total / (1 + item.taxRate / 100)
          : item.total;
      final itemVat = itemNet * (item.taxRate / 100);
      result[item.taxRate] ??= {'netto': 0, 'vat': 0};
      result[item.taxRate]!['netto'] =
          result[item.taxRate]!['netto']! + itemNet;
      result[item.taxRate]!['vat'] = result[item.taxRate]!['vat']! + itemVat;
    }
    return result;
  }

  bool _validateForm() {
    if (_company == null) {
      // Kein Platzhalter: Eine Rechnung ohne Absender ist keine Rechnung,
      // und „Meine Imkerei" auf dem Beleg wäre schlimmer als die Absage.
      _showError('Firmendaten fehlen – erst in den Einstellungen anlegen');
      _tabController.animateTo(1);
      return false;
    }
    if (_customerNameCtrl.text.isEmpty) {
      _showError('Empfänger-Name erforderlich');
      _tabController.animateTo(2);
      return false;
    }
    if (_items.isEmpty) {
      _showError('Mindestens eine Position erforderlich');
      _tabController.animateTo(3);
      return false;
    }
    return true;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  void _addItem({InvoiceItemModel? fromArticle}) {
    final newItem = fromArticle != null
        ? fromArticle.copyWith(
            id: const Uuid().v4(),
            invoiceId: _currentInvoice?.id ?? '',
            // taxRate NICHT überschreiben — Artikel behält eigenen MwSt-Satz
            createdAt: DateTime.now(),
          )
        : InvoiceItemModel(
            id: const Uuid().v4(),
            invoiceId: _currentInvoice?.id ?? '',
            description: '',
            quantity: 1,
            unit: 'Stk.',
            price: 0,
            taxRate: _parseTaxRate(),
            createdAt: DateTime.now(),
          );
    setState(() => _items.add(newItem));
    _schedulePreviewRefresh();
    FeedbackService.logUserAction('Position hinzugefügt');
  }

  Future<void> _showAddItemSheet() async {
    // Artikel laden
    final articles = await _dbService.getAllArticles();

    // Keine Artikel → direkt leere Position
    if (articles.isEmpty) {
      _addItem();
      return;
    }

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1c1c22),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _ArticlePickerSheet(
        articles: articles,
        onArticleSelected: (article) {
          _addItem(fromArticle: article);
        },
        onEmptyItem: () {
          _addItem();
        },
      ),
    );
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
    _schedulePreviewRefresh();
  }

  void _updateItem(int index, InvoiceItemModel item) {
    setState(() => _items[index] = item);
    _schedulePreviewRefresh();
  }

  // ── BUILD ────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(_docLabel)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final tabContent = TabBarView(
      controller: _tabController,
      children: [
        _buildDesignTab(),
        _buildSenderTab(),
        _buildRecipientTab(),
        _buildInvoiceTab(),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        // „Neue Rechnung", nicht „Neues Rechnung": der Artikel kommt aus
        // dem Modell, denn er hängt am Wort.
        title: Text(
          _currentInvoice == null
              ? InvoiceModel.newLabelFor(_docType)
              : '$_docLabel bearbeiten',
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFfda085),
          labelColor: const Color(0xFFfda085),
          unselectedLabelColor: const Color(0xFF8a8a94),
          tabs: [
            const Tab(icon: Icon(Icons.palette_outlined), text: 'Design'),
            const Tab(icon: Icon(Icons.business_outlined), text: 'Absender'),
            const Tab(icon: Icon(Icons.person_outline), text: 'Empfänger'),
            Tab(icon: const Icon(Icons.receipt_outlined), text: _docLabel),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.preview_outlined),
            tooltip: 'Vorschau (Vollbild)',
            onPressed: _previewPdf,
          ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: 'Speichern',
            onPressed: _saveInvoice,
          ),
          IconButton(
            icon: const Icon(Icons.mail_outline),
            tooltip: 'Speichern & Senden',
            onPressed: _isLoading ? null : _saveAndSend,
          ),
          const FeedbackActions(),
        ],
      ),
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          // Ab 720px: Split-Layout (Formular links | Vorschau rechts)
          if (constraints.maxWidth >= 720) {
            return Row(
              children: [
                Expanded(flex: 5, child: tabContent),
                Container(width: 1, color: const Color(0x14ffffff)),
                Expanded(flex: 5, child: _buildLivePreviewPanel()),
              ],
            );
          }
          // Schmale Screens: nur Tabs
          return tabContent;
        },
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  LIVE-VORSCHAU PANEL (rechte Seite)
  // ══════════════════════════════════════════════════════════════
  Widget _buildLivePreviewPanel() {
    return Column(
      children: [
        // Header-Leiste
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF18181c),
            border: const Border(bottom: BorderSide(color: Color(0x14ffffff))),
          ),
          child: Row(
            children: [
              const Icon(Icons.description_outlined, size: 16, color: _peach),
              const SizedBox(width: 8),
              const Text(
                'Live-Vorschau',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _peach,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => setState(() => _previewVersion++),
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.refresh,
                        size: 14,
                        color: Color(0xFF8a8a94),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Aktualisieren',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF8a8a94),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Canvas-Vorschau (identisch mit Design-Customizer)
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: AbsorbPointer(child: _buildInvoicePreviewCanvas()),
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  INVOICE PREVIEW CANVAS
  // ══════════════════════════════════════════════════════════════
  Color _previewParseColor(String hex) {
    try {
      return Color(int.parse(hex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return const Color(0xFFfda085);
    }
  }

  Widget _previewText(
    String text, {
    Color color = Colors.black,
    bool bold = false,
    bool italic = false,
    double size = 10,
  }) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          height: 1.3,
        ),
      ),
    );
  }

  Widget _previewTableItems() {
    final ds = _designSettings;
    final tableColor = ds != null
        ? _previewParseColor(ds.tableHeaderColor)
        : const Color(0xFFfda085);
    final items = _items.isEmpty ? _demoItems() : _items;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            color: tableColor,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: const Row(
              children: [
                Expanded(
                  flex: 1,
                  child: Text(
                    'Pos.',
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'Beschreibung',
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    'Menge',
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Preis',
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Gesamt',
                    style: TextStyle(
                      fontSize: 8,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 8,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      items[i].description,
                      style: const TextStyle(
                        fontSize: 8,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Text(
                      AppUtils.formatNumber(items[i].quantity),
                      style: const TextStyle(
                        fontSize: 8,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${items[i].price.toStringAsFixed(2)} €',
                      style: const TextStyle(
                        fontSize: 8,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${items[i].total.toStringAsFixed(2)} €',
                      style: const TextStyle(
                        fontSize: 8,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInvoicePreviewCanvas() {
    final ds = _designSettings;
    if (ds == null) {
      // Hier drehte sich ein Rädchen für immer, wenn es keine
      // Design-Einstellungen gab — und die gab es nie, solange
      // `insertDesignSettings` an sechs fehlenden Spalten scheiterte.
      // `null` hieß an dieser Stelle zweierlei; jetzt entscheidet
      // `_isLoading`, ob wirklich noch etwas unterwegs ist.
      if (_isLoading) {
        return const SizedBox(
          height: 200,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return const SizedBox(
        height: 200,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Keine Design-Einstellungen — erst Firmendaten anlegen.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
          ),
        ),
      );
    }

    final layout = InvoiceLayoutCanvas.decodeLayout(ds.layoutJson);
    final textOverrides = InvoiceLayoutCanvas.decodeTexts(ds.layoutJson);
    final headerColor = _previewParseColor(ds.headerTextColor);
    final headerSize = ds.headerTextSize.toDouble();

    String t(String id, String fallback) => textOverrides[id] ?? fallback;

    // Die Vorschau zeigt, was gedruckt wird: die Betriebsanschrift, und mit
    // gewähltem Absender dessen Anschrift darin. Dieselbe Ersetzung wie im
    // PDF, aus derselben Regel.
    final gedruckt = _printedCompany;
    final cName = gedruckt?.name ?? 'Firmendaten fehlen';
    final cStreet = gedruckt?.street ?? '';
    final cZip = gedruckt?.zipcode ?? '';
    final cCity = gedruckt?.city ?? '';
    final cIban = gedruckt?.iban ?? '';
    final cBic = gedruckt?.bic ?? '';
    final cHolder = gedruckt?.accountHolder ?? '';

    // DIN 5008: Absender nur briefwichtige Daten (Name + Adresse). Kein Tel/Mail.
    final companyAddrDefault =
        '$cName'
        '${cStreet.isNotEmpty ? '\n$cStreet · $cZip $cCity' : ''}';

    // Nur die Rechnung trägt Bankdaten: Angebot und Bestellung fordern
    // kein Geld.
    // Bar bezahlt: kein Konto auf dem Beleg, sondern der Dank – dieselbe
    // Regel wie im PDF, aus [DocumentService], damit die Vorschau nicht ein
    // Konto zeigt, das auf dem Beleg nicht steht.
    final bankDefault =
        DocumentService.showsBankInfo(
          istRechnung: _isInvoice,
          barBezahlt: _cashPaid,
        )
        ? (cIban.isNotEmpty
              ? 'Bankverbindung: ${cHolder.isNotEmpty ? cHolder : cName} · $cIban${cBic.isNotEmpty ? ' · $cBic' : ''}'
              : 'Bankverbindung: –')
        : DocumentService.showsCashNote(
            istRechnung: _isInvoice,
            barBezahlt: _cashPaid,
          )
        ? 'Bar bezahlt. Vielen Dank.'
        : '';

    final custName = _customerNameCtrl.text.isEmpty
        ? 'Musterkunde GmbH'
        : _customerNameCtrl.text;
    final custStreet = _customerStreetCtrl.text.isEmpty
        ? 'Musterstraße 1'
        : _customerStreetCtrl.text;
    final custZip = _customerZipcodeCtrl.text.isEmpty
        ? '12345'
        : _customerZipcodeCtrl.text;
    final custCity = _customerCityCtrl.text.isEmpty
        ? 'Musterstadt'
        : _customerCityCtrl.text;
    final custAddr = '$custName\n$custStreet\n$custZip $custCity';

    final invoiceNr = _invoiceNumberCtrl.text.isEmpty
        ? 'RE-2024-001'
        : _invoiceNumberCtrl.text;
    final invoiceDate = _invoiceDateCtrl.text.isEmpty
        ? AppUtils.formatDate(DateTime.now())
        : _invoiceDateCtrl.text;
    final payDays = int.tryParse(_paymentTermsCtrl.text) ?? 14;
    final parsedDate = AppUtils.parseDate(invoiceDate) ?? DateTime.now();
    final dueDate = AppUtils.formatDate(
      parsedDate.add(Duration(days: payDays)),
    );
    // Dieselben Zeilen wie auf dem fertigen Beleg – darum hier dieselben
    // Wörter wie im `PdfService`, und bei einer Bestellung ohne Termin
    // ebenso keine dritte Zeile.
    final invoiceMeta = [
      '${InvoiceModel.numberLabelFor(_docType)}:  $invoiceNr',
      '${InvoiceModel.dateLabelFor(_docType)}:   $invoiceDate',
      if (_isOrder && _deliveryDateCtrl.text.isNotEmpty)
        'Liefertermin:     ${_deliveryDateCtrl.text}'
      else if (_isQuote)
        'Gültig bis:       $dueDate'
      else if (_isInvoice)
        'Zahlbar bis:      $dueDate',
    ].join('\n');

    final totals = _calculateTotals();
    final summaryText =
        'Netto:        ${AppUtils.formatCurrency(totals['subtotal'] ?? 0)}\n'
        'MwSt. (${_taxRateCtrl.text}%):  ${AppUtils.formatCurrency(totals['vat'] ?? 0)}\n'
        '_______________________\n'
        'Gesamt:       ${AppUtils.formatCurrency(totals['total'] ?? 0)}';

    final elements = <LayoutElement>[
      if (ds.topHeaderUrl != null && ds.topHeaderUrl!.isNotEmpty)
        LayoutElement(
          id: 'header_image',
          label: 'Header-Bild',
          isImage: true,
          builder: (_) => CachedPicture(
            ds.topHeaderUrl!,
            fit: BoxFit.fill,
            width: double.infinity,
            height: double.infinity,
            error: Container(color: Colors.red.shade100),
          ),
        ),
      if (ds.logoUrl != null && ds.logoUrl!.isNotEmpty)
        LayoutElement(
          id: 'logo',
          label: 'Logo',
          isImage: true,
          builder: (_) => CachedPicture(
            ds.logoUrl!,
            fit: BoxFit.fill,
            width: double.infinity,
            height: double.infinity,
            error: Container(color: Colors.red.shade100),
          ),
        ),
      LayoutElement(
        id: 'company_header',
        label: 'Firmenname',
        builder: (_) => _previewText(
          t('company_header', cName),
          color: headerColor,
          bold: true,
          size: headerSize,
        ),
      ),
      LayoutElement(
        id: 'company_address',
        label: 'Absender',
        builder: (_) =>
            _previewText(t('company_address', companyAddrDefault), size: 7),
      ),
      LayoutElement(
        id: 'customer_address',
        label: 'Empfänger',
        builder: (_) => _previewText(custAddr, size: 10),
      ),
      LayoutElement(
        id: 'invoice_meta',
        label: 'Rechnungs-Info',
        builder: (_) => _previewText(t('invoice_meta', invoiceMeta), size: 10),
      ),
      LayoutElement(
        id: 'items_table',
        label: 'Positionen',
        builder: (_) => _previewTableItems(),
      ),
      LayoutElement(
        id: 'additional_info',
        label: 'Zusatzinfo',
        builder: (_) => _previewText(
          _additionalInfoCtrl.text,
          size: 8,
          italic: true,
          color: Colors.grey.shade600,
        ),
      ),
      LayoutElement(
        id: 'summary',
        label: 'Summe',
        builder: (_) =>
            _previewText(t('summary', summaryText), size: 10, bold: true),
      ),
      LayoutElement(
        id: 'bank_info',
        label: 'Bankdaten',
        builder: (_) => _previewText(t('bank_info', bankDefault), size: 9),
      ),
      LayoutElement(
        id: 'footer',
        label: 'Fußzeile',
        builder: (_) => _previewText(
          t('footer', 'Vielen Dank für Ihren Auftrag!'),
          size: 9,
          italic: true,
        ),
      ),
    ];

    return InvoiceLayoutCanvas(
      elements: elements,
      initialLayout: layout,
      onLayoutChanged: (_) {},
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  TAB 1: DESIGN
  // ══════════════════════════════════════════════════════════════
  Widget _buildDesignTab() {
    final hasLogo =
        _designSettings?.logoUrl != null &&
        _designSettings!.logoUrl!.isNotEmpty;
    final hasHeader =
        _designSettings?.topHeaderUrl != null &&
        _designSettings!.topHeaderUrl!.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Logo & Header'),
          const SizedBox(height: 16),
          _assetStatusCard(
            icon: Icons.image_outlined,
            label: 'Logo',
            active: hasLogo,
            activeText: 'Logo hochgeladen ✓',
            inactiveText: 'Kein Logo – optional',
          ),
          const SizedBox(height: 12),
          _assetStatusCard(
            icon: Icons.panorama_outlined,
            label: 'Header-Bild',
            active: hasHeader,
            activeText: 'Header-Bild hochgeladen ✓',
            inactiveText: 'Kein Header-Bild – optional',
          ),
          const SizedBox(height: 24),
          GradientButton(
            label: 'Design bearbeiten',
            icon: Icons.edit_outlined,
            onPressed: _company != null
                ? () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            DesignCustomizerScreen(companyId: _company!.id),
                      ),
                    );
                    final ds = await _dbService.getDesignSettings(_company!.id);
                    if (mounted) {
                      setState(() => _designSettings = ds);
                      _schedulePreviewRefresh();
                    }
                    FeedbackService.logUserAction('Design bearbeitet');
                  }
                : null,
          ),
          const SizedBox(height: 32),
          NextTabButton(
            label: 'Weiter zu Absenderdaten',
            onPressed: () => _tabController.animateTo(1),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  TAB 2: ABSENDER
  // ══════════════════════════════════════════════════════════════
  Widget _buildSenderTab() {
    final firma = _company;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Absender'),
          const SizedBox(height: 8),
          const Text(
            'Die Firmendaten stehen in den Einstellungen und gelten für alle '
            'Belege – Name, Anschrift, Konto, Steuernummer. Hier wird nur '
            'gewählt, von welcher Anschrift dieser Beleg kommt.',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF8a8a94),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          if (firma == null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFff6b7a).withAlpha(30),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFFff6b7a).withAlpha(120),
                ),
              ),
              child: const Text(
                'Firmendaten sind noch nicht angelegt. Ohne sie hat der Beleg '
                'keinen Absender und lässt sich nicht speichern – erst in den '
                'Einstellungen unter „Firmendaten" eintragen.',
                style: TextStyle(fontSize: 12, height: 1.4),
              ),
            )
          else
            _absenderKarte(firma),
          const SizedBox(height: 20),
          _sectionTitle('Abweichende Anschrift'),
          const SizedBox(height: 8),
          const Text(
            'Kommt dieser Beleg von einem anderen Standort, wird die '
            'Anschrift hier gewählt. Konto und Steuernummer bleiben die des '
            'Betriebs – das Geld geht auf dasselbe Konto.',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF8a8a94),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            initialValue: _senderId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Von welcher Anschrift',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text(
                  'Betriebsanschrift (Einstellungen)',
                  style: TextStyle(fontSize: 13),
                ),
              ),
              for (final a in _senders)
                DropdownMenuItem<String?>(
                  value: a.id,
                  child: Text(
                    a.name,
                    style: const TextStyle(fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (wert) {
              setState(() => _senderId = wert);
              _schedulePreviewRefresh();
            },
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SendersScreen()),
                );
                // Nach der Rückkehr neu lesen: sonst fehlt die gerade
                // angelegte Anschrift in der Auswahl, und eine gelöschte
                // stünde noch darin.
                final liste = await _dbService.getAllSenders();
                if (!mounted) return;
                setState(() {
                  _senders = liste;
                  if (!liste.any((a) => a.id == _senderId)) _senderId = null;
                });
                _schedulePreviewRefresh();
              },
              icon: const Icon(Icons.markunread_mailbox_outlined),
              label: const Text('Anschriften pflegen'),
            ),
          ),
          if (_isInvoice) ...[
            const SizedBox(height: 24),
            _sectionTitle('Zahlung'),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _cashPaid,
              activeThumbColor: _peach,
              title: const Text('Bar bezahlt', style: TextStyle(fontSize: 14)),
              subtitle: const Text(
                'Setzt die Rechnung auf „Bezahlt". Auf dem Beleg steht dann '
                'keine Zahlungsfrist und keine Bankverbindung – wer bar '
                'bezahlt hat, soll nicht noch überweisen.',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF8a8a94),
                  height: 1.35,
                ),
              ),
              onChanged: (wert) {
                setState(() => _cashPaid = wert);
                _schedulePreviewRefresh();
              },
            ),
          ],
          const SizedBox(height: 24),
          const Text(
            'Konto, Steuernummer und Netzadresse stehen in den Einstellungen '
            'unter „Firmendaten". Sie standen bis Build 69 auch hier – und '
            'wirkten nur in der Vorschau: Das geteilte PDF nahm immer die '
            'Daten aus den Einstellungen. Jetzt steht jede Zahl an einer '
            'Stelle.',
            style: TextStyle(
              fontSize: 11,
              color: Color(0xFF8a8a94),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 32),
          NextTabButton(
            label: 'Weiter zu Empfänger',
            onPressed: () => _tabController.animateTo(2),
          ),
        ],
      ),
    );
  }

  /// Was tatsächlich oben auf dem Beleg steht – die Firma, und mit gewähltem
  /// Absender dessen Anschrift darin. Nur zum Ansehen: geändert wird sie in
  /// den Einstellungen beziehungsweise in der Absenderliste.
  Widget _absenderKarte(CompanyModel firma) {
    final gedruckt = DocumentService.companyWithSender(firma, _sender);
    final abweichend = _sender != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x14ffffff)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.description_outlined, size: 15, color: _peach),
              const SizedBox(width: 8),
              Text(
                abweichend
                    ? 'So steht es auf dem Beleg (abweichend)'
                    : 'So steht es auf dem Beleg',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _peach,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            gedruckt.name,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            '${gedruckt.street}\n${gedruckt.zipcode} ${gedruckt.city}',
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 10),
          Text(
            [
              if ((firma.taxId ?? '').isNotEmpty) 'St-Nr: ${firma.taxId}',
              if ((firma.website ?? '').isNotEmpty) firma.website!,
              if ((firma.iban ?? '').isNotEmpty) 'IBAN: ${firma.iban}',
              if ((firma.paypal ?? '').isNotEmpty) 'PayPal: ${firma.paypal}',
            ].join(' · '),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF8a8a94),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CompanyScreen()),
                );
                final firmen = await _dbService.getAllCompanies();
                if (!mounted) return;
                setState(() {
                  if (firmen.isNotEmpty) _company = firmen.first;
                });
                _schedulePreviewRefresh();
              },
              icon: const Icon(Icons.edit_outlined, size: 15),
              label: const Text(
                'Firmendaten ändern',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  TAB 3: EMPFÄNGER
  // ══════════════════════════════════════════════════════════════
  Widget _buildRecipientTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Kundendaten'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final selected = await showDialog<CustomerModel>(
                context: context,
                builder: (_) => const CustomerPicker(),
              );
              if (selected != null && mounted) {
                setState(() {
                  _selectedCustomerId = selected.id;
                  _customer = selected;
                  _customerNumberCtrl.text =
                      selected.customerNumber?.toString() ?? '';
                  _customerEmailCtrl.text = selected.email ?? '';
                  _customerNameCtrl.text = selected.name;
                  _customerStreetCtrl.text = selected.street;
                  _customerZipcodeCtrl.text = selected.zipcode;
                  _customerCityCtrl.text = selected.city;
                });
                // Neues Dokument → Nummer mit Kundendaten neu generieren
                // (Angebot behält AN-Prefix via _numberPattern)
                if (widget.invoiceId == null) {
                  final pattern = _numberPattern();
                  if (pattern.contains('{KUNDE')) {
                    final existingNumbers = await _dbService
                        .getAllInvoiceNumbers();
                    if (mounted) {
                      _invoiceNumberCtrl.text = InvoiceNumberGenerator.generate(
                        pattern: pattern,
                        fallback: _patternFallback(),
                        existingNumbers: existingNumbers,
                        customerName: selected.name,
                        customerNumber: selected.customerNumber,
                      );
                    }
                  }
                }
                _schedulePreviewRefresh();
                FeedbackService.logSelection('Kunde', selected.name);
              }
            },
            icon: const Icon(Icons.contacts_outlined, color: _peach),
            label: const Text(
              'Aus Adressbuch auswählen',
              style: TextStyle(color: _peach),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _peach),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _customerNumberCtrl,
            keyboardType: TextInputType.number,
            decoration: _inputDeco(
              'Kundennummer',
              hint: 'wird automatisch vergeben',
            ),
            onChanged: (_) async {
              _schedulePreviewRefresh();
              if (widget.invoiceId != null) return;
              final pattern = _numberPattern();
              if (!pattern.contains('{KUNDENNR')) return;
              final existingNumbers = await _dbService.getAllInvoiceNumbers();
              if (!mounted) return;
              setState(() {
                _invoiceNumberCtrl.text = InvoiceNumberGenerator.generate(
                  pattern: pattern,
                  fallback: _patternFallback(),
                  existingNumbers: existingNumbers,
                  customerName: _customerNameCtrl.text,
                  customerNumber: int.tryParse(_customerNumberCtrl.text),
                );
              });
            },
          ),
          const SizedBox(height: 12),
          _field(_customerNameCtrl, 'Firma / Name *', required: true),
          const SizedBox(height: 12),
          _field(_customerStreetCtrl, 'Straße & Hausnummer'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _field(_customerZipcodeCtrl, 'PLZ')),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: _field(_customerCityCtrl, 'Ort')),
            ],
          ),
          const SizedBox(height: 12),
          _field(
            _customerEmailCtrl,
            'E-Mail',
            hint: 'steht beim Verschicken im Empfängerfeld',
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 4),
          const Text(
            'Mit Adresse geht der Beleg als Mail raus, mit ihr schon im '
            'Empfängerfeld. Ohne Adresse über das Teilen-Blatt wie bisher.',
            style: TextStyle(
              fontSize: 11,
              color: Color(0xFF8a8a94),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              if (_customerNameCtrl.text.isEmpty) {
                _showError('Name erforderlich');
                return;
              }
              try {
                final customer = _buildCustomer(const Uuid().v4());
                await _dbService.insertCustomer(customer);
                // Kundennummer aus DB zurücklesen wenn auto-vergeben
                if (_customerNumberCtrl.text.isEmpty && mounted) {
                  final saved = await _dbService.getCustomer(customer.id);
                  if (saved?.customerNumber != null && mounted) {
                    setState(() {
                      _customerNumberCtrl.text = saved!.customerNumber
                          .toString();
                    });
                  }
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✓ Kunde im Adressbuch gespeichert'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) _showError('Speichern fehlgeschlagen: $e');
              }
            },
            icon: const Icon(Icons.save_outlined, color: _peach),
            label: const Text(
              'Im Adressbuch speichern',
              style: TextStyle(color: _peach),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _peach),
            ),
          ),
          const SizedBox(height: 32),
          NextTabButton(
            label: 'Weiter zur Rechnung',
            onPressed: () => _tabController.animateTo(3),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════
  //  TAB 4: RECHNUNG
  // ══════════════════════════════════════════════════════════════
  Widget _buildInvoiceTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('${InvoiceModel.compoundStem(_docType)}daten'),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _field(
                  _invoiceNumberCtrl,
                  InvoiceModel.numberLabelFor(_docType),
                  hint: 'z.B. ${_patternFallback().split('-').first}-2026-001',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _invoiceDateCtrl,
                  readOnly: true,
                  decoration: _inputDeco('Datum *'),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (date != null) {
                      _invoiceDateCtrl.text = AppUtils.formatDate(date);
                      _schedulePreviewRefresh();
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Eine Bestellung hat keinen Zahlungstermin, sondern einen
          // Liefertermin; das Zahlungsziel bekommt sie erst als Rechnung.
          if (_isOrder)
            TextField(
              controller: _deliveryDateCtrl,
              readOnly: true,
              decoration: _inputDeco('Liefertermin'),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate:
                      AppUtils.parseDate(_deliveryDateCtrl.text) ??
                      DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2030),
                );
                if (date != null) {
                  _deliveryDateCtrl.text = AppUtils.formatDate(date);
                  _schedulePreviewRefresh();
                }
              },
            )
          else
            _field(
              _paymentTermsCtrl,
              'Zahlungsziel (Tage)',
              keyboardType: TextInputType.number,
              hint: '14',
            ),
          const SizedBox(height: 24),

          _sectionTitle('Zusatzinformationen'),
          const SizedBox(height: 4),
          Text(
            'z.B. Lieferhinweise, Bestellnummer (max. 4 Zeilen)',
            style: const TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _additionalInfoCtrl,
            maxLines: 4,
            maxLength: 300,
            onChanged: (_) => setState(() {}),
            decoration: _inputDeco(
              'Zusatzinformationen',
              hint: 'z.B. Lieferung erfolgt innerhalb von 3 Werktagen',
            ),
          ),
          const SizedBox(height: 24),

          _sectionTitle('Preismodus & Standard-MwSt.'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _taxRateCtrl,
                  keyboardType: TextInputType.number,
                  decoration: _inputDeco('Standard-MwSt. (%)', hint: '19'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Preiseingabe',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF8a8a94),
                      ),
                    ),
                    const SizedBox(height: 4),
                    _priceToggle(),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          _sectionTitle('Rechnungspositionen'),
          const SizedBox(height: 12),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _items.length,
            itemBuilder: (ctx, i) => InvoiceItemWidget(
              key: ValueKey(_items[i].id),
              item: _items[i],
              index: i,
              onUpdate: _updateItem,
              onRemove: _removeItem,
            ),
          ),
          const SizedBox(height: 12),
          GradientButton.success(
            label: '+ Position hinzufügen',
            icon: Icons.add,
            onPressed: _showAddItemSheet,
          ),
          if (_isOrder) ...[const SizedBox(height: 16), _buildStockCoverage()],
          const SizedBox(height: 24),

          _buildSummary(),
          const SizedBox(height: 24),

          GradientButton.success(
            label: '📄 PDF generieren',
            onPressed: _previewPdf,
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: 'Speichern',
            icon: Icons.save_outlined,
            onPressed: _saveInvoice,
          ),
          const SizedBox(height: 12),
          GradientButton(
            label: 'Speichern & Senden',
            icon: Icons.mail_outline,
            onPressed: _isLoading ? null : _saveAndSend,
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  // ── Lager, nur zum Ansehen ───────────────────────────────────

  /// Was von den Posten dieser Bestellung im Lager liegt.
  ///
  /// Nur gelesen – abgebucht wird einmal, von der Rechnung. Posten, die das
  /// Lager nicht führt, kommen nicht vor: über sie weiß es nichts, und
  /// „fehlt" wäre dann eine falsche Auskunft.
  ///
  /// Dass an einer Rechnung nichts davon steht, hängt an zwei Dingen: der
  /// Abschnitt wird nur bei einer Bestellung eingehängt, und nur dort ist
  /// [_balances] überhaupt geladen. Wer eines davon ändert, muss das andere
  /// ansehen – sonst stünde die Zeile neben der Abbuchen-Rückfrage.
  Widget _buildStockCoverage() {
    final zeilen = StockService.matchInvoiceLines(_items, _balances);
    if (zeilen.isEmpty) return const SizedBox.shrink();
    final fehlende = zeilen
        .where((z) => z.missingForSale > 0)
        .toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x14ffffff)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 16,
                color: Color(0xFF8a8a94),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Aus dem Lager deckbar: '
                  '${zeilen.length - fehlende.length} von ${zeilen.length} '
                  'Posten',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          for (final z in fehlende) ...[
            const SizedBox(height: 4),
            Text(
              '${z.label}: ${AppUtils.formatNumber(z.missingForSale)} '
              '${z.line.unit} '
              '${z.missingForSale == 1 ? 'fehlt' : 'fehlen'}',
              style: const TextStyle(fontSize: 11, color: Color(0xFFf59e0b)),
            ),
          ],
          const SizedBox(height: 6),
          const Text(
            'Abgebucht wird erst mit der Rechnung.',
            style: TextStyle(fontSize: 10, color: Color(0xFF8a8a94)),
          ),
        ],
      ),
    );
  }

  // ── Zusammenfassung ──────────────────────────────────────────
  Widget _buildSummary() {
    final totals = _calculateTotals();
    final byRate = _calculateTotalsByRate();
    final subtotal = totals['subtotal']!;
    final total = totals['total']!;
    final sortedRates = byRate.keys.toList()..sort();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x14ffffff)),
      ),
      child: Column(
        children: [
          _summaryRow(
            'Netto (${_isGrossPrice ? 'berechnet' : 'eingegeben'}):',
            AppUtils.formatCurrency(subtotal),
          ),
          const SizedBox(height: 6),
          // Eine MwSt-Zeile pro Steuersatz
          for (final rate in sortedRates) ...[
            _summaryRow(
              'MwSt. (${rate == rate.truncateToDouble() ? rate.toInt() : rate.toString().replaceAll('.', ',')} %):',
              AppUtils.formatCurrency(byRate[rate]!['vat']!),
            ),
            const SizedBox(height: 4),
          ],
          const Divider(height: 16),
          _summaryRow(
            'Gesamtbetrag:',
            AppUtils.formatCurrency(total),
            bold: true,
            valueColor: _peach,
            fontSize: 16,
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
    double fontSize = 13,
  }) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      fontSize: fontSize,
    );
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        const SizedBox(width: 8),
        Text(
          value,
          style: style.copyWith(
            color: valueColor,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  // ── Brutto/Netto Toggle ──────────────────────────────────────
  Widget _priceToggle() {
    return ToggleButtons(
      isSelected: [_isGrossPrice, !_isGrossPrice],
      onPressed: (i) {
        setState(() => _isGrossPrice = i == 0);
        _schedulePreviewRefresh();
      },
      borderRadius: BorderRadius.circular(8),
      selectedColor: Colors.white,
      fillColor: _peach,
      color: const Color(0xFF8a8a94),
      constraints: const BoxConstraints(minHeight: 32, minWidth: 56),
      textStyle: const TextStyle(fontSize: 13),
      children: const [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('Brutto'),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('Netto'),
        ),
      ],
    );
  }

  // ── Helper-Widgets ───────────────────────────────────────────
  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: _peach,
      ),
    );
  }

  double _parseTaxRate() =>
      double.tryParse(_taxRateCtrl.text.replaceAll(',', '.')) ?? 19;

  Widget _field(
    TextEditingController ctrl,
    String label, {
    bool required = false,
    String? hint,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      decoration: _inputDeco(label, hint: hint, required: required),
    );
  }

  InputDecoration _inputDeco(
    String label, {
    String? hint,
    bool required = false,
  }) {
    return InputDecoration(
      labelText: required ? '$label *' : label,
      hintText: hint,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _peach, width: 2),
      ),
      labelStyle: const TextStyle(color: Color(0xFF8a8a94)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }

  Widget _assetStatusCard({
    required IconData icon,
    required String label,
    required bool active,
    required String activeText,
    required String inactiveText,
  }) {
    final color = active ? AppConstants.successColor : const Color(0xFF5a5a64);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: active
            ? AppConstants.successColor.withAlpha(20)
            : const Color(0xFF202024),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Row(
        children: [
          Icon(active ? Icons.check_circle : icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              active ? activeText : inactiveText,
              style: TextStyle(color: color, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    for (final ctrl in _previewControllers) {
      ctrl.removeListener(_schedulePreviewRefresh);
    }
    _tabController.dispose();
    _customerNumberCtrl.dispose();
    _customerEmailCtrl.dispose();
    _customerNameCtrl.dispose();
    _customerStreetCtrl.dispose();
    _customerZipcodeCtrl.dispose();
    _customerCityCtrl.dispose();
    _invoiceNumberCtrl.dispose();
    _invoiceDateCtrl.dispose();
    _paymentTermsCtrl.dispose();
    _deliveryDateCtrl.dispose();
    _taxRateCtrl.dispose();
    _additionalInfoCtrl.dispose();
    super.dispose();
  }
}

// ── Artikel-Picker Bottom Sheet ───────────────────────────────────────────────

class _ArticlePickerSheet extends StatefulWidget {
  final List<InvoiceItemModel> articles;
  final void Function(InvoiceItemModel) onArticleSelected;
  final VoidCallback onEmptyItem;

  const _ArticlePickerSheet({
    required this.articles,
    required this.onArticleSelected,
    required this.onEmptyItem,
  });

  @override
  State<_ArticlePickerSheet> createState() => _ArticlePickerSheetState();
}

class _ArticlePickerSheetState extends State<_ArticlePickerSheet> {
  final _searchCtrl = TextEditingController();
  late List<InvoiceItemModel> _filtered;
  final Map<String, int> _addedCount = {};

  static const _peach = Color(0xFFfda085);

  @override
  void initState() {
    super.initState();
    _filtered = List.from(widget.articles);
    _searchCtrl.addListener(_filter);
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = q.isEmpty
          ? List.from(widget.articles)
          : widget.articles
                .where((a) => a.description.toLowerCase().contains(q))
                .toList();
    });
  }

  void _pick(InvoiceItemModel article) {
    setState(() {
      _addedCount[article.id] = (_addedCount[article.id] ?? 0) + 1;
    });
    widget.onArticleSelected(article);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF8a8a94),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          // Titel
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                // Der Titel darf bei großer Schrift umbrechen, statt rechts
                // aus dem Bild zu laufen.
                Expanded(
                  child: Text(
                    'Artikel wählen',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Suche
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              autofocus: false,
              decoration: InputDecoration(
                hintText: 'Suchen...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Artikel-Liste
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.45,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _filtered.length,
              itemBuilder: (_, i) {
                final a = _filtered[i];
                final count = _addedCount[a.id] ?? 0;
                return ListTile(
                  dense: true,
                  title: Text(
                    a.description,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${a.price.toStringAsFixed(2).replaceAll('.', ',')} € · ${a.unit}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF8a8a94),
                    ),
                  ),
                  trailing: GestureDetector(
                    onTap: () => _pick(a),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: count > 0 ? _peach : _peach.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _peach),
                      ),
                      child: Center(
                        child: count > 0
                            // Der Zähler schrumpft in den festen Kreis,
                            // statt ihn bei großer Schrift zu sprengen.
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '+$count',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : const Icon(Icons.add, color: _peach, size: 20),
                      ),
                    ),
                  ),
                  onTap: () => _pick(a),
                );
              },
            ),
          ),
          const Divider(height: 1),
          // Leere Position
          ListTile(
            leading: const Icon(
              Icons.add_box_outlined,
              color: Color(0xFF8a8a94),
            ),
            title: const Text(
              'Leere Position',
              style: TextStyle(color: Color(0xFF8a8a94)),
            ),
            onTap: () {
              widget.onEmptyItem();
              Navigator.pop(context);
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
