import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../services/services.dart';
import '../services/pdf_service.dart';
import '../models/models.dart';
import '../utils/utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/dunning_prompt.dart';
import 'invoice_edit_screen.dart';

/// Die Belege: Rechnungen und Angebote.
///
/// **Bestellungen stehen hier nicht.** Sie haben ihre eigene Liste
/// (`OrdersScreen`), und die alten Bestell-Belege – die vor der Trennung als
/// Dokument angelegt wurden – stehen dort mit. Zwei Orte für eine Sache
/// hieße: man sucht am einen und findet am anderen.
class InvoiceListScreen extends StatefulWidget {
  /// Status-Filter beim Öffnen ('all' | 'draft' | 'sent' | 'paid' | …).
  /// Wird vom Dashboard gesetzt, damit die Liste genau die Datensätze zeigt,
  /// die die angetippte Kachel gezählt hat.
  final String initialFilter;

  /// 'invoice' | 'quote' – mehr zeigt diese Liste nicht.
  final String initialDocType;

  const InvoiceListScreen({
    Key? key,
    this.initialFilter = 'all',
    this.initialDocType = 'invoice',
  }) : super(key: key);

  @override
  State<InvoiceListScreen> createState() => _InvoiceListScreenState();
}

class _InvoiceListScreenState extends State<InvoiceListScreen> {
  late DatabaseService _dbService;
  late String _filter;
  late String _docType; // 'invoice' | 'quote'

  /// Ein Dokumenttyp, den diese Liste wirklich zeigen kann.
  ///
  /// Seit die Bestellungen ihre eigene Liste haben, sind es zwei. Kommt
  /// etwas anderes an – ein altes `'order'` aus einem gespeicherten Weg –,
  /// wird daraus die Rechnungsliste: Ein Umschalter ohne gewähltes Feld
  /// wäre ein Bildschirm, aus dem kein Weg herausführt.
  static String _bekannterTyp(String wert) =>
      wert == 'quote' ? 'quote' : 'invoice';

  /// Gecachte Abfrage. Ohne den Cache würde jeder Rebuild (z.B. beim Tippen
  /// eines Filter-Chips) eine neue Datenbankabfrage starten und die Liste
  /// dabei kurz auf den Ladezustand zurückfallen.
  late Future<List<InvoiceModel>> _invoicesFuture;

  /// Die verschickten Mahnstufen, nach Rechnung geschlagen.
  ///
  /// Einmal für die ganze Liste und nicht je Karte: eine Abfrage statt einer
  /// pro Zeile. Solange sie noch nicht da sind, steht an den Karten nur der
  /// Stand – überfällig ist eine Rechnung dann schon, gemahnt noch nicht.
  List<PaymentReminderModel> _reminders = [];

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _filter = widget.initialFilter;
    _docType = _bekannterTyp(widget.initialDocType);
    _invoicesFuture =
        FeedbackService.measure('Rechnungen laden', _dbService.getAllInvoices);
    _loadReminders();
  }

  Future<void> _loadReminders() async {
    final stufen = await _dbService.getAllReminders();
    if (!mounted) return;
    setState(() => _reminders = stufen);
  }

  @override
  void didUpdateWidget(covariant InvoiceListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dashboard-Kachel getippt, während die Liste schon aufgebaut ist
    if (widget.initialFilter != oldWidget.initialFilter ||
        widget.initialDocType != oldWidget.initialDocType) {
      setState(() {
        _filter = widget.initialFilter;
        _docType = _bekannterTyp(widget.initialDocType);
        _invoicesFuture = _dbService.getAllInvoices();
      });
      _loadReminders();
    }
  }

  /// Liste aus der Datenbank neu laden.
  void _reload() {
    if (!mounted) return;
    setState(() {
      _invoicesFuture = _dbService.getAllInvoices();
    });
    _loadReminders();
  }

  /// Beschriftung eines Stands im gerade gezeigten Dokumenttyp.
  /// Die Wörter selbst stehen im Modell, die Farben in [StatusStyle] – sonst
  /// hieße derselbe Stand hier anders als auf dem Start-Bildschirm.
  String _statusLabel(String status) =>
      InvoiceModel.statusLabel(status, _docType);

  // Status-Reihenfolge je Dokumenttyp
  List<String> get _statusOrder => InvoiceModel.statusesFor(_docType);

  Future<void> _shareInvoice(InvoiceModel invoice) async {
    try {
      final customer = await _dbService.getCustomer(invoice.customerId);
      if (customer == null) {
        throw StateError('Zu diesem Beleg steht kein Kunde.');
      }
      final file = await _invoicePdfFile(invoice);
      // Steht beim Kunden eine Adresse, geht der Beleg als Mail – mit der
      // Adresse schon im Empfängerfeld. Sonst über das Teilen-Blatt.
      final weg = await MailService.sendDocument(
        datei: file,
        betreff: DocumentService.mailSubject(invoice),
        text: DocumentService.mailBody(invoice),
        email: customer.email,
      );
      // Eine bar bezahlte Rechnung bleibt bezahlt: Sie fällt nicht auf
      // „gestellt" zurück, weil man den Beleg noch einmal schickt.
      final neuerStand = invoice.cashPaid
          ? invoice.normalizedStatus
          : DocumentService.statusAfterSending(
              invoice.documentType, invoice.normalizedStatus);
      if (neuerStand != invoice.normalizedStatus) {
        await _dbService.updateInvoiceStatus(invoice.id, neuerStand);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(MailService.routeMessage(weg, customer.email))));
      }
      _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// Mahnen: Stufe wählen lassen, verschicken, vermerken.
  ///
  /// Die Stufe wird **nicht** gewählt, sondern abgeleitet: Welche als
  /// nächste kommt, sagt [DunningCase.nextStage]. Eine Auswahl wäre eine
  /// Einladung, die erste Mahnung zu überspringen.
  Future<void> _mahnen(DunningCase fall) async {
    final stufe = fall.nextStage;
    if (stufe == null) return;

    final kunde = await _dbService.getCustomer(fall.invoice.customerId);
    if (!mounted) return;
    if (kunde == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Zu dieser Rechnung steht kein Kunde – ohne '
              'Empfänger lässt sich nicht mahnen.')));
      return;
    }

    final wahl = await showDunningPrompt(
      context,
      fall: fall,
      stage: stufe,
      customer: kunde.name,
      email: kunde.email,
    );
    if (wahl == null || !mounted) return;

    try {
      var weg = DunningRoute.byHand;
      if (wahl.send) {
        // Die Rechnung selbst geht mit: Ohne sie müsste der Kunde die Mail
        // mit einem Beleg von vor drei Wochen zusammenlegen.
        final datei = await _invoicePdfFile(fall.invoice);
        final gegangen = await MailService.sendDocument(
          datei: datei,
          betreff: DunningTemplates.subjectFor(
              stufe, fall.invoice.invoiceNumber),
          text: wahl.text,
          email: kunde.email,
        );
        // Vermerkt wird, was wirklich passiert ist – nicht, was gewollt war.
        weg = gegangen == SendRoute.mail
            ? DunningRoute.mail
            : DunningRoute.shared;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  MailService.routeMessage(gegangen, kunde.email))));
        }
      }

      final jetzt = DateTime.now();
      await _dbService.insertReminder(PaymentReminderModel(
        id: const Uuid().v4(),
        invoiceId: fall.invoice.id,
        stage: stufe,
        sentAt: jetzt,
        route: weg,
        note: wahl.note,
        createdAt: jetzt,
      ));
      // Der nächste Termin hängt an dieser Stufe – also neu setzen.
      await DunningAlarms().reregister(db: _dbService);
      _reload();
      if (mounted && !wahl.send) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${stufe.label} vermerkt')),
        );
      }
      FeedbackService.logUserAction('Gemahnt', context: {
        'stufe': stufe.name,
        'weg': weg.code,
        'rechnung': fall.invoice.invoiceNumber,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  /// Den Mahnverlauf zeigen – und eine Stufe zurücknehmen, wenn der Imker
  /// sie dort zurücknimmt.
  ///
  /// Zurückgefragt wird vorher: Eine zurückgenommene Stufe verschiebt den
  /// nächsten Termin, und das soll nicht aus Versehen passieren.
  Future<void> _mahnverlauf(DunningCase fall) async {
    final weg = await showDunningHistory(context, fall: fall);
    if (weg == null || !mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${weg.stage.label} zurücknehmen'),
        content: Text(
            'Die Stufe vom ${AppUtils.formatDate(weg.sentAt)} wird aus dem '
            'Verlauf genommen. Die Mail, die hinausgegangen ist, holt das '
            'nicht zurück – danach steht die Rechnung wieder bei '
            '${weg.stage.label}.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Zurücknehmen',
                style: TextStyle(color: Color(0xFFff6b7a))),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await _dbService.deleteReminder(weg.id);
      await DunningAlarms().reregister(db: _dbService);
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${weg.stage.label} zurückgenommen')),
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

  /// Die Rechnung als PDF-Datei – dieselbe, die auch beim Senden entsteht.
  Future<File> _invoicePdfFile(InvoiceModel invoice) async {
    final companies = await _dbService.getAllCompanies();
    if (companies.isEmpty) {
      throw StateError('Ohne Betriebsdaten lässt sich kein Beleg drucken.');
    }
    final company = companies.first;
    final customer = await _dbService.getCustomer(invoice.customerId);
    if (customer == null) {
      throw StateError('Zu dieser Rechnung steht kein Kunde.');
    }
    final items = await _dbService.getInvoiceItems(invoice.id);
    final design = await _dbService.getDesignSettings(company.id) ??
        DesignSettingsModel(
          id: 'default',
          companyId: company.id,
          createdAt: DateTime.now(),
        );
    final pdf = await PdfService().generateInvoicePdf(
      invoice: invoice,
      company:
          (await DocumentService().printedCompany(invoice.senderId, company))!,
      customer: customer,
      items: items,
      designSettings: design,
    );
    final bytes = await pdf.save();
    final tempDir = await getTemporaryDirectory();
    final file = File(
        '${tempDir.path}/${invoice.documentLabel}_${invoice.invoiceNumber}.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<void> _cycleStatus(InvoiceModel invoice) async {
    // Zyklus je Dokumenttyp
    final order = invoice.statusOrder;
    final idx = order.indexOf(invoice.normalizedStatus);
    final next = order[(idx + 1) % order.length];
    await _dbService.updateInvoiceStatus(invoice.id, next);
    // Bezahlt heißt: keine Meldung mehr. Und zurück auf „gestellt" heißt:
    // wieder eine.
    await DunningAlarms().reregister(db: _dbService);
    _reload();
  }

  /// Angebot oder Bestellung → Rechnung.
  ///
  /// [alle] sind die geladenen Dokumente: daran ist zu sehen, ob aus diesem
  /// schon eine Rechnung entstanden ist. Ohne diese Warnung machten zwei
  /// Tipper zwei Rechnungen über dieselbe Ware.
  Future<void> _convertToInvoice(
      InvoiceModel quelle, List<InvoiceModel> alle) async {
    final schon = DocumentService.invoiceFrom(quelle, alle);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('In Rechnung umwandeln'),
        content: Text(schon == null
            ? '${quelle.documentLabel} ${quelle.invoiceNumber} als neue '
                'Rechnung übernehmen?'
            : 'Aus ${quelle.documentLabel} ${quelle.invoiceNumber} gibt es '
                'schon die Rechnung ${schon.invoiceNumber}. '
                'Noch eine erstellen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(schon == null ? 'Umwandeln' : 'Trotzdem'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      final rechnung =
          await DocumentService(_dbService).convertToInvoice(quelle);

      if (mounted) {
        setState(() {
          _docType = 'invoice';
          _filter = 'all';
          _invoicesFuture = _dbService.getAllInvoices();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('✓ Rechnung ${rechnung.invoiceNumber} erstellt')),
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<InvoiceModel>>(
      future: _invoicesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                const Text('Fehler beim Laden der Rechnungen'),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Neu laden'),
                ),
              ],
            ),
          );
        }

        final allInvoices = snapshot.data ?? [];
        final typeInvoices = allInvoices
            .where((i) => i.documentType == _docType)
            .toList();
        final docPlural = _docType == 'quote' ? 'Angebote' : 'Rechnungen';

        final filtered = _filter == 'all'
            ? typeInvoices
            : typeInvoices
                .where((i) => i.normalizedStatus == _filter)
                .toList();

        // Überfällig ist nichts Gespeichertes, sondern gerechnet: Zahlungsziel
        // der Rechnung plus die verschickten Stufen. Einmal für die ganze
        // Liste, damit die Regel nicht in jeder Karte steht.
        final faelle = {
          for (final fall in DunningService.overdue(
            invoices: typeInvoices,
            reminders: _reminders,
          ))
            fall.invoice.id: fall,
        };

        return Column(
          children: [
            // ── Umschalter Rechnungen / Angebote ──
            //
            // Ein drittes Feld „Bestellungen" stand hier einmal und zeigte
            // die alten Bestell-Belege. Es ist weg: Bestellungen stehen auf
            // einem Haufen in ihrer eigenen Liste, die alten Belege mit.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'invoice',
                    label: Text('Rechnungen'),
                    icon: Icon(Icons.receipt_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: 'quote',
                    label: Text('Angebote'),
                    icon: Icon(Icons.description_outlined, size: 18),
                  ),
                ],
                selected: {_docType},
                onSelectionChanged: (s) => setState(() {
                  _docType = s.first;
                  _filter = 'all';
                }),
              ),
            ),

            // ── Filter-Tabs (Status) ──
            // Umbruch statt Seitwärtsscrollen: Bei großer Schrift würden die
            // hinteren Statusfilter sonst am rechten Rand verschwinden.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in ['all', ..._statusOrder])
                    ChoiceChip(
                      label: Text(f == 'all'
                          ? 'Alle (${typeInvoices.length})'
                          : '${_statusLabel(f)} (${typeInvoices.where((i) => i.normalizedStatus == f).length})'),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                      selectedColor: f == 'all'
                          ? const Color(0xFFfda085)
                          : StatusStyle.color(f).withOpacity(0.8),
                      labelStyle: TextStyle(
                        color: _filter == f ? Colors.white : null,
                        fontWeight: _filter == f ? FontWeight.w600 : null,
                      ),
                    ),
                ],
              ),
            ),

            // ── Liste ──
            Expanded(
              child: typeInvoices.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                              _docType == 'quote'
                                  ? Icons.description_outlined
                                  : Icons.receipt,
                              size: 64,
                              color: const Color(0xFF8a8a94)),
                          const SizedBox(height: 16),
                          Text('Keine $docPlural vorhanden'),
                          const SizedBox(height: 24),
                          ElevatedButton.icon(
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => InvoiceEditScreen(
                                      documentType: _docType),
                                ),
                              );
                              _reload();
                            },
                            icon: const Icon(Icons.add),
                            // „Erstes Angebot", aber „Erste Rechnung" und
                            // „Erste Bestellung".
                            label: Text(
                                '${InvoiceModel.isNeuter(_docType) ? 'Erstes' : 'Erste'} '
                                '${InvoiceModel.labelFor(_docType)} '
                                'erstellen'),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async {
                        _reload();
                      },
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                'Keine ${_statusLabel(_filter)}-$docPlural',
                                style: const TextStyle(
                                    color: Color(0xFF8a8a94)),
                              ),
                            )
                          : ListView.builder(
                              // Unten lag die letzte Rechnung unter dem
                              // „Neu"-Knopf der Navigationsleiste — schon bei
                              // normaler Schrift. Das Polster wächst mit ihr.
                              padding: EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  fabPadding(context)),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final invoice = filtered[index];
                                return InvoiceListCard(
                                  invoice: invoice,
                                  statusColor: StatusStyle.color(
                                      invoice.normalizedStatus),
                                  statusLabel:
                                      _statusLabel(invoice.normalizedStatus),
                                  // „Abgerechnet" ist nicht gespeichert,
                                  // sondern abgelesen: gibt es eine Rechnung,
                                  // die auf dieses Dokument zeigt?
                                  invoicedAs: DocumentService.invoiceFrom(
                                          invoice, allInvoices)
                                      ?.invoiceNumber,
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => InvoiceEditScreen(
                                            invoiceId: invoice.id),
                                      ),
                                    );
                                    _reload();
                                  },
                                  onDelete: () =>
                                      _showDeleteConfirmation(context, invoice),
                                  onShare: () => _shareInvoice(invoice),
                                  onStatusTap: () => _cycleStatus(invoice),
                                  onConvert: invoice.isInvoice
                                      ? null
                                      : () => _convertToInvoice(
                                          invoice, allInvoices),
                                  dunning: faelle[invoice.id],
                                  onDun: faelle[invoice.id]?.nextStage == null
                                      ? null
                                      : () => _mahnen(faelle[invoice.id]!),
                                  onDunHistory: faelle[invoice.id] == null
                                      ? null
                                      : () => _mahnverlauf(
                                          faelle[invoice.id]!),
                                );
                              },
                            ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showDeleteConfirmation(
      BuildContext context, InvoiceModel invoice) async {
    final label = invoice.documentLabel;
    // Erst den Dialog schließen, dann löschen: der Dialog-Context ist nach
    // dem Pop ungültig und darf für Snackbar/setState nicht mehr dienen.
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$label löschen'),
        content: Text('$label ${invoice.invoiceNumber} wirklich löschen?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen',
                style: TextStyle(color: Color(0xFFff6b7a))),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      // Vor dem Löschen: Die Weckzeit hängt an der Kennung, und die ist
      // hinterher nicht mehr zu holen.
      await DunningAlarms().cancelFor(invoice.id);
      await _dbService.deleteInvoice(invoice.id);
      _reload();
      if (mounted) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(content: Text('$label gelöscht')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(this.context).showSnackBar(
          SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

class InvoiceListCard extends StatelessWidget {
  final InvoiceModel invoice;
  final Color statusColor;
  final String statusLabel;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final VoidCallback onStatusTap;
  final VoidCallback? onConvert; // nur für Angebote und Bestellungen

  /// Der Mahnstand dieser Rechnung – `null`, solange sie nicht überfällig
  /// ist. Nichts davon ist gespeichert, siehe [DunningCase].
  final DunningCase? dunning;

  /// Mahnen – `null`, wenn nichts mehr ansteht: nach der 2. Mahnung ist in
  /// der App Schluss. Ein Knopf, der dann nichts täte, wäre schlimmer als
  /// keiner.
  final VoidCallback? onDun;

  /// Den Mahnverlauf ansehen – hinter der roten Zeile.
  final VoidCallback? onDunHistory;

  /// Die Nummer der Rechnung, die aus diesem Dokument entstanden ist –
  /// `null`, solange keine da ist. Daran hängt der Vermerk „Abgerechnet".
  final String? invoicedAs;

  const InvoiceListCard({
    Key? key,
    required this.invoice,
    required this.statusColor,
    required this.statusLabel,
    required this.onTap,
    required this.onDelete,
    required this.onShare,
    required this.onStatusTap,
    this.onConvert,
    this.invoicedAs,
    this.dunning,
    this.onDun,
    this.onDunHistory,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          invoice.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Datum: ${AppUtils.formatDate(invoice.date)}',
                          style: const TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
                        ),
                        if (invoice.deliveryDate != null)
                          Text(
                            'Liefertermin: '
                            '${AppUtils.formatDate(invoice.deliveryDate!)}',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF8a8a94)),
                          ),
                        if (dunning != null) ...[
                          const SizedBox(height: 4),
                          // Antippbar: dahinter stehen die verschickten
                          // Stufen mit Datum, Weg und Notiz – sonst wäre
                          // die Notiz nirgends wieder zu lesen.
                          InkWell(
                            onTap: onDunHistory,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.schedule,
                                    size: 12, color: Color(0xFFff6b7a)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    '${dunning!.overdueLabel} · '
                                    '${dunning!.stageLabel}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFff6b7a),
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(Icons.chevron_right,
                                    size: 14, color: Color(0xFFff6b7a)),
                              ],
                            ),
                          ),
                        ],
                        if (invoicedAs != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle_outline,
                                  size: 12, color: Color(0xFF22c55e)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Abgerechnet · $invoicedAs',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF22c55e),
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppUtils.formatCurrency(invoice.total),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFfda085),
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Status-Chip (tappable)
                      GestureDetector(
                        onTap: onStatusTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: statusColor, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: statusColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(Icons.swap_horiz, size: 11, color: statusColor),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: onTap,
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Bearbeiten'),
                  ),
                  TextButton.icon(
                    onPressed: onShare,
                    icon: const Icon(Icons.mail_outline, size: 16),
                    label: const Text('Senden'),
                  ),
                  if (onConvert != null)
                    TextButton.icon(
                      onPressed: onConvert,
                      icon: const Icon(Icons.swap_horiz, size: 16),
                      label: const Text('→ Rechnung'),
                    ),
                  if (onDun != null)
                    TextButton.icon(
                      onPressed: onDun,
                      icon: const Icon(Icons.gavel, size: 16),
                      label: Text(dunning!.nextStage!.label),
                    ),
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete, size: 16),
                    label: const Text('Löschen'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
