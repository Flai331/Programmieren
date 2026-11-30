import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart'
    show SharePlus, ShareParams, XFile;
import 'package:path_provider/path_provider.dart';
import '../services/services.dart';
import '../services/pdf_service.dart';
import '../models/models.dart';
import '../utils/utils.dart';
import '../utils/feedback_service.dart';
import 'invoice_edit_screen.dart';
import 'orders_screen.dart';

class InvoiceListScreen extends StatefulWidget {
  /// Status-Filter beim Öffnen ('all' | 'draft' | 'sent' | 'paid' | …).
  /// Wird vom Dashboard gesetzt, damit die Liste genau die Datensätze zeigt,
  /// die die angetippte Kachel gezählt hat.
  final String initialFilter;

  /// 'invoice' | 'quote' | 'order'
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
  late SyncService _syncService;
  late String _filter;
  late String _docType; // 'invoice' | 'quote' | 'order'

  /// Gecachte Abfrage. Ohne den Cache würde jeder Rebuild (z.B. beim Tippen
  /// eines Filter-Chips) eine neue Datenbankabfrage starten und die Liste
  /// dabei kurz auf den Ladezustand zurückfallen.
  late Future<List<InvoiceModel>> _invoicesFuture;

  @override
  void initState() {
    super.initState();
    _dbService = DatabaseService();
    _syncService = SyncService();
    _filter = widget.initialFilter;
    _docType = widget.initialDocType;
    _invoicesFuture =
        FeedbackService.measure('Rechnungen laden', _dbService.getAllInvoices);
  }

  @override
  void didUpdateWidget(covariant InvoiceListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Dashboard-Kachel getippt, während die Liste schon aufgebaut ist
    if (widget.initialFilter != oldWidget.initialFilter ||
        widget.initialDocType != oldWidget.initialDocType) {
      setState(() {
        _filter = widget.initialFilter;
        _docType = widget.initialDocType;
        _invoicesFuture = _dbService.getAllInvoices();
      });
    }
  }

  /// Liste aus der Datenbank neu laden.
  void _reload() {
    if (!mounted) return;
    setState(() {
      _invoicesFuture = _dbService.getAllInvoices();
    });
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
      final companies = await _dbService.getAllCompanies();
      if (companies.isEmpty) return;
      final company = companies.first;
      final customer = await _dbService.getCustomer(invoice.customerId);
      if (customer == null) return;
      final items = await _dbService.getInvoiceItems(invoice.id);
      final design = await _dbService.getDesignSettings(company.id) ??
          DesignSettingsModel(
            id: 'default',
            companyId: company.id,
            createdAt: DateTime.now(),
          );

      final pdf = await PdfService().generateInvoicePdf(
        invoice: invoice,
        company: company,
        customer: customer,
        items: items,
        designSettings: design,
      );
      final bytes = await pdf.save();
      final label = invoice.documentLabel;
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/${label}_${invoice.invoiceNumber}.pdf');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        subject: DocumentService.mailSubject(invoice),
        text: DocumentService.mailBody(invoice),
      ));
      final neuerStand = DocumentService.statusAfterSending(
          invoice.documentType, invoice.normalizedStatus);
      if (neuerStand != invoice.normalizedStatus) {
        await _dbService.updateInvoiceStatus(invoice.id, neuerStand);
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

  Future<void> _cycleStatus(InvoiceModel invoice) async {
    // Zyklus je Dokumenttyp
    final order = invoice.statusOrder;
    final idx = order.indexOf(invoice.normalizedStatus);
    final next = order[(idx + 1) % order.length];
    await _dbService.updateInvoiceStatus(invoice.id, next);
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
        final docPlural = switch (_docType) {
          'quote' => 'Angebote',
          'order' => 'Bestellungen',
          _ => 'Rechnungen',
        };

        final filtered = _filter == 'all'
            ? typeInvoices
            : typeInvoices
                .where((i) => i.normalizedStatus == _filter)
                .toList();

        return Column(
          children: [
            // ── Umschalter Rechnungen / Angebote / Bestellungen ──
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
                  ButtonSegment(
                    value: 'order',
                    label: Text('Bestellungen'),
                    icon: Icon(Icons.shopping_basket_outlined, size: 18),
                  ),
                ],
                selected: {_docType},
                onSelectionChanged: (s) => setState(() {
                  _docType = s.first;
                  _filter = 'all';
                }),
              ),
            ),

            // Zwei Dinge heißen „Bestellung", und dieses hier ist das alte.
            if (_docType == 'order') _merkzettelHinweis(context),

            // ── Filter-Tabs (Status) ──
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  for (final f in ['all', ..._statusOrder])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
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
                              switch (_docType) {
                                'quote' => Icons.description_outlined,
                                'order' => Icons.shopping_basket_outlined,
                                _ => Icons.receipt,
                              },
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
                        await _syncService.syncInvoicesManual();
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
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16),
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

  /// Der Hinweis über den alten Bestell-Belegen.
  ///
  /// Hier stehen die Bestellungen, die vor der Trennung als Dokument
  /// angelegt wurden – mit Nummer, Preisen und PDF. Neue Bestellungen sind
  /// Merkzettel und haben ihre eigene Liste. Ohne diesen Hinweis sucht man
  /// eine gerade gespeicherte Bestellung genau hier, wo sie nie auftaucht.
  Widget _merkzettelHinweis(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFfda085).withOpacity(0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.history, size: 18, color: Color(0xFF8a8a94)),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Das sind die früheren Bestell-Belege. Neue Bestellungen '
                'stehen als Merkzettel in ihrer eigenen Liste.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
              ),
            ),
            TextButton(
              onPressed: () {
                FeedbackService.logUserAction('Bestellungen (aus Belegliste)');
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const OrdersScreen(),
                ));
              },
              child: const Text('Öffnen'),
            ),
          ],
        ),
      ),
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
