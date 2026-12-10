import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/purchase_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'purchase_edit_screen.dart';

/// Die Einkäufe: was im Jahr geliefert wurde und was es gekostet hat.
///
/// Der Gegenpart zur Rechnungsliste – nur kommen diese Belege von außen.
/// Gerechnet wird in [PurchaseService]; hier steht, wie es aussieht.
class PurchaseListScreen extends StatefulWidget {
  const PurchaseListScreen({super.key});

  @override
  State<PurchaseListScreen> createState() => _PurchaseListScreenState();
}

const _peach = Color(0xFFfda085);
const _muted = Color(0xFF8a8a94);
const _warn = Color(0xFFff6b6b);
const _ok = Color(0xFF4ade80);

class _PurchaseListScreenState extends State<PurchaseListScreen> {
  final _db = DatabaseService();

  List<PurchaseModel> _alle = const [];
  List<int> _jahre = const [];
  late int _jahr = DateTime.now().year;

  /// Nur die noch nicht bezahlten zeigen.
  bool _nurOffen = false;

  bool _laedt = true;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Einkäufe');
    _laden();
  }

  Future<void> _laden() async {
    final alle = await _db.getAllPurchases();
    if (!mounted) return;
    setState(() {
      _alle = alle;
      // Das laufende Jahr steht immer dabei: sonst hätte eine leere App
      // keine Jahreszahl, unter der die erste Lieferung landen kann.
      _jahre = {DateTime.now().year, ...PurchaseService.years(alle)}.toList()
        ..sort((a, b) => b.compareTo(a));
      if (!_jahre.contains(_jahr)) _jahr = _jahre.first;
      _laedt = false;
    });
  }

  Future<void> _oeffnen({String? id}) async {
    final geaendert = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PurchaseEditScreen(purchaseId: id)),
    );
    if (geaendert == true && mounted) await _laden();
  }

  List<PurchaseModel> get _sichtbar {
    final jahr = PurchaseService.ofYear(_alle, _jahr);
    return _nurOffen ? jahr.where((e) => !e.paid).toList() : jahr;
  }

  @override
  Widget build(BuildContext context) {
    final sichtbar = _sichtbar;
    return Scaffold(
      appBar: AppBar(title: const Text('Einkäufe')),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _laden,
              child: ListView(
                // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
                // „Lieferung" wird mit ihr größer und deckte sonst die letzte Zeile zu.
                padding: EdgeInsets.fromLTRB(16, 12, 16, fabPadding(context)),
                children: [
                  _jahrZeile(),
                  const SizedBox(height: 12),
                  _summen(),
                  const SizedBox(height: 12),
                  _filter(),
                  const SizedBox(height: 8),
                  if (sichtbar.isEmpty)
                    _leer()
                  else
                    ...sichtbar.map(_zeile),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _oeffnen(),
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Lieferung'),
      ),
    );
  }

  // Umbruch statt Seitwärtsscrollen: Die Jahre sollen bei großer Schrift alle
  // im Bild stehen, damit man auch ältere Lieferungen wiederfindet.
  Widget _jahrZeile() => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final jahr in _jahre)
            ChoiceChip(
              label: Text('$jahr', style: const TextStyle(fontSize: 12)),
              selected: jahr == _jahr,
              onSelected: (_) => setState(() => _jahr = jahr),
              selectedColor: _peach.withAlpha(51),
            ),
        ],
      );

  Widget _summen() {
    final summe = PurchaseService.yearTotal(_alle, _jahr);
    final vorsteuer = PurchaseService.vatTotal(_alle, _jahr);
    final offen = PurchaseService.openTotal(_alle, _jahr);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
                child: _zahl('Eingekauft', AppUtils.formatCurrency(summe),
                    _muted)),
            Expanded(
                child: _zahl(
                    'Vorsteuer', AppUtils.formatCurrency(vorsteuer), _ok)),
            Expanded(
                child: _zahl(
                    'Offen', AppUtils.formatCurrency(offen), _warn)),
          ],
        ),
      ),
    );
  }

  Widget _zahl(String titel, String wert, Color farbe) => Column(
        children: [
          Text(wert,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: farbe)),
          const SizedBox(height: 2),
          Text(titel, style: const TextStyle(fontSize: 10.5, color: _muted)),
        ],
      );

  // Umbruch statt Nebeneinander: Bei großer Schrift passen beide Chips sonst nicht mehr in eine Zeile.
  Widget _filter() => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          ChoiceChip(
            label: const Text('Alle', style: TextStyle(fontSize: 11)),
            selected: !_nurOffen,
            onSelected: (_) => setState(() => _nurOffen = false),
            selectedColor: _peach.withAlpha(51),
          ),
          ChoiceChip(
            label: const Text('Offen', style: TextStyle(fontSize: 11)),
            selected: _nurOffen,
            onSelected: (_) => setState(() => _nurOffen = true),
            selectedColor: _peach.withAlpha(51),
          ),
        ],
      );

  Widget _zeile(PurchaseModel e) {
    final name = (e.supplier ?? '').trim();
    final zweite = [
      AppUtils.formatDate(e.date),
      if ((e.invoiceNumber ?? '').trim().isNotEmpty) e.invoiceNumber!.trim(),
      if (e.hasVat) '${AppUtils.formatNumber(e.vatRate!)} %',
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _oeffnen(id: e.id),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: e.paid ? _ok : _warn,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name.isEmpty ? 'ohne Lieferant' : name,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: name.isEmpty ? _muted : null),
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(zweite,
                        style: const TextStyle(fontSize: 11, color: _muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(AppUtils.formatCurrency(e.totalGross),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  if (!e.paid)
                    const Text('offen',
                        style: TextStyle(fontSize: 10.5, color: _warn)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _leer() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          children: [
            const Icon(Icons.local_shipping_outlined, size: 40, color: _muted),
            const SizedBox(height: 10),
            Text(
              _nurOffen
                  ? 'In $_jahr ist alles bezahlt.'
                  : 'In $_jahr steht noch keine Lieferung.',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 10),
            if (!_nurOffen)
              OutlinedButton.icon(
                onPressed: () => _oeffnen(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Erste Lieferung eintragen'),
              ),
          ],
        ),
      );
}
