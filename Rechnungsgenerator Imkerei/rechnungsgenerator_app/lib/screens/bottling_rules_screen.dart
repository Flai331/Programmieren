import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/honey_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';

/// Abfüll-Vorgaben: was je Glas aus dem Lager geht.
///
/// Eine Karte je Glasgröße. Die Vorgabe hängt an der Größe und nicht am
/// einzelnen Glas-Posten: ein 500-g-Verschluss passt auf jede Sorte, und so
/// braucht eine neue Honigsorte keine neue Vorgabe.
///
/// Gespeichert wird sofort – jede Zeile ist eine abgeschlossene Änderung.
/// Ein „Speichern"-Knopf, den man vergessen kann, wäre hier die schlechtere
/// Wahl: die Vorgabe wird selten und einzeln geändert.
class BottlingRulesScreen extends StatefulWidget {
  /// Welche Größe beim Öffnen hervorgehoben wird – aus dem Abfüll-Dialog
  /// heraus die, die gerade abgefüllt werden soll.
  final int? highlightSizeG;

  const BottlingRulesScreen({super.key, this.highlightSizeG});

  @override
  State<BottlingRulesScreen> createState() => _BottlingRulesScreenState();
}

class _BottlingRulesScreenState extends State<BottlingRulesScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _red = Color(0xFFff6b7a);

  /// Die Größen, die der Lagerposten-Editor anbietet.
  static const List<int> _groessen = [250, 500, 1000];

  /// Beispielzahl für die Vorschau unter jeder Karte.
  static const int _beispielGlaeser = 120;

  final _db = DatabaseService();

  List<StockItemModel> _posten = [];
  List<BottlingRuleModel> _zeilen = [];
  bool _loading = true;

  /// Hat sich etwas geändert? Der Abfüll-Dialog lädt dann neu.
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Abfüll-Vorgaben');
    _load();
  }

  Future<void> _load() async {
    final posten = await _db.getAllStockItems();
    final zeilen = await _db.getAllBottlingRules();
    if (!mounted) return;
    setState(() {
      _posten = posten;
      _zeilen = zeilen;
      _loading = false;
    });
  }

  /// Alle Größen, zu denen es etwas zu zeigen gibt: die drei bekannten und
  /// jede weitere, zu der schon eine Zeile gespeichert ist – damit nichts
  /// unsichtbar wird, was auf dem Gerät steht.
  List<int> get _sichtbareGroessen {
    final alle = {..._groessen, ..._zeilen.map((z) => z.jarSizeG)}.toList()
      ..sort();
    return alle;
  }

  List<BottlingRuleModel> _fuer(int groesse) =>
      _zeilen.where((z) => z.jarSizeG == groesse).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  StockItemModel? _postenMit(String? id) {
    if (id == null) return null;
    for (final p in _posten) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Wie die Zeile heißt – die Rolle oder der Name des festen Postens.
  String _zeilenName(BottlingRuleModel z) {
    if (!z.isItem) return BottlingSlots.labelOf(z.slot);
    final posten = _postenMit(z.itemId);
    return posten?.name ?? 'gelöschter Posten';
  }

  bool _istKaputt(BottlingRuleModel z) =>
      z.isItem && _postenMit(z.itemId) == null;

  /// Die Vorschau: „bei 120 Gläsern: 120 Etiketten, 10 Kartons".
  String _beispiel(List<BottlingRuleModel> zeilen) {
    final teile = [
      for (final z in zeilen)
        '${AppUtils.formatNumber(z.quantityFor(_beispielGlaeser))} '
            '${_kurz(z)}',
    ];
    return 'bei $_beispielGlaeser Gläsern: ${teile.join(', ')}';
  }

  String _kurz(BottlingRuleModel z) => switch (z.slot) {
        BottlingSlots.emptyJar => 'Leergläser',
        BottlingSlots.label => 'Etiketten',
        BottlingSlots.seal => 'Verschlüsse',
        _ => _zeilenName(z),
      };

  Future<void> _speichern(int groesse, List<BottlingRuleModel> zeilen) async {
    await _db.replaceBottlingRules(groesse, zeilen);
    _dirty = true;
    await _load();
  }

  Future<void> _vorschlagUebernehmen(int groesse) async {
    await _speichern(groesse, HoneyService.suggestedRules(groesse));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Vorgabe übernommen – ändern kannst du sie jederzeit'),
      ));
    }
  }

  Future<void> _loeschen(int groesse, BottlingRuleModel zeile) async {
    final rest = _fuer(groesse).where((z) => z.id != zeile.id).toList();
    await _speichern(groesse, rest);
  }

  Future<void> _bearbeiten(int groesse, {BottlingRuleModel? zeile}) async {
    final neu = await showDialog<BottlingRuleModel>(
      context: context,
      builder: (_) => _ZeilenDialog(
        groesse: groesse,
        zeile: zeile,
        posten: _posten,
      ),
    );
    if (neu == null) return;

    final liste = _fuer(groesse);
    final stelle = liste.indexWhere((z) => z.id == neu.id);
    if (stelle < 0) {
      liste.add(neu);
    } else {
      liste[stelle] = neu;
    }
    await _speichern(groesse, liste);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Abfüll-Vorgaben'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(_dirty),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                const Text(
                  'Beim Abfüllen geht mehr weg als Honig: das leere Glas, '
                  'das Etikett, der Gewährverschluss, vielleicht ein Karton '
                  'je zwölf Gläser. Hier steht, was die App je Glas abbuchen '
                  'soll – das gefüllte Glas kommt immer dazu.',
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.5),
                ),
                const SizedBox(height: 16),
                for (final groesse in _sichtbareGroessen)
                  _karte(groesse, _fuer(groesse)),
              ],
            ),
    );
  }

  Widget _karte(int groesse, List<BottlingRuleModel> zeilen) {
    final hervor = widget.highlightSizeG == groesse;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: hervor
            ? const BorderSide(color: _peach, width: 1.5)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  groesse >= 1000 ? '1-kg-Gläser' : '$groesse-g-Gläser',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.add, size: 20),
                  tooltip: 'Zeile hinzufügen',
                  onPressed: () => _bearbeiten(groesse),
                ),
              ],
            ),
            if (zeilen.isEmpty) ...[
              const Text(
                'Noch keine Vorgabe: beim Abfüllen wird nur der gefüllte '
                'Honig gebucht.',
                style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _vorschlagUebernehmen(groesse),
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: const Text('Vorschlag übernehmen'),
              ),
              const SizedBox(height: 4),
              const Text(
                'Leergut, Etikett und Gewährverschluss, je eines pro Glas.',
                style: TextStyle(fontSize: 10, color: _muted),
              ),
            ] else ...[
              for (final z in zeilen) _zeile(groesse, z),
              const SizedBox(height: 6),
              Text(
                _beispiel(zeilen),
                style: const TextStyle(
                    fontSize: 10, color: _peach, fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _zeile(int groesse, BottlingRuleModel z) {
    final kaputt = _istKaputt(z);

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Icon(
            kaputt ? Icons.warning_amber_rounded : Icons.remove,
            size: 14,
            color: kaputt ? _red : _muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _zeilenName(z),
                  style: TextStyle(
                      fontSize: 13,
                      color: kaputt ? _red : null,
                      fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
                if (kaputt)
                  const Text(
                    'Der Posten ist gelöscht – Zeile ändern oder entfernen',
                    style: TextStyle(fontSize: 10, color: _red),
                  ),
              ],
            ),
          ),
          Text(
            '× ${AppUtils.formatNumber(z.quantityPerJar)} je Glas',
            style: const TextStyle(fontSize: 11, color: _muted),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 18),
            onSelected: (wahl) {
              if (wahl == 'aendern') _bearbeiten(groesse, zeile: z);
              if (wahl == 'loeschen') _loeschen(groesse, z);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'aendern', child: Text('Ändern')),
              PopupMenuItem(value: 'loeschen', child: Text('Entfernen')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Eine Zeile der Vorgabe anlegen oder ändern.
class _ZeilenDialog extends StatefulWidget {
  final int groesse;
  final BottlingRuleModel? zeile;
  final List<StockItemModel> posten;

  const _ZeilenDialog({
    required this.groesse,
    required this.zeile,
    required this.posten,
  });

  @override
  State<_ZeilenDialog> createState() => _ZeilenDialogState();
}

class _ZeilenDialogState extends State<_ZeilenDialog> {
  static const _muted = Color(0xFF8a8a94);

  late String _slot;
  String? _postenId;
  final _menge = TextEditingController();

  @override
  void initState() {
    super.initState();
    _slot = widget.zeile?.slot ?? BottlingSlots.emptyJar;
    _postenId = widget.zeile?.itemId;
    _menge.text = AppUtils.formatNumber(widget.zeile?.quantityPerJar ?? 1);
  }

  @override
  void dispose() {
    _menge.dispose();
    super.dispose();
  }

  /// Posten, die als feste Zeile taugen – nach Name sortiert. Honig bleibt
  /// außen vor: das gefüllte Glas ist das Ziel des Abfüllens und keine
  /// Abgangszeile.
  List<StockItemModel> get _auswahl {
    final liste = widget.posten
        .where((p) => p.category != StockCategories.honey)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return liste;
  }

  double? get _wert => AppUtils.parseQuantity(_menge.text);

  bool get _gueltig {
    final menge = _wert;
    if (menge == null || menge <= 0) return false;
    if (_slot == BottlingSlots.item && _postenId == null) return false;
    return true;
  }

  void _fertig() {
    final alt = widget.zeile;
    Navigator.of(context).pop(BottlingRuleModel(
      id: alt?.id ?? const Uuid().v4(),
      jarSizeG: widget.groesse,
      slot: _slot,
      itemId: _slot == BottlingSlots.item ? _postenId : null,
      quantityPerJar: _wert ?? 1,
      sortOrder: alt?.sortOrder ?? 0,
      createdAt: alt?.createdAt ?? DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final groesse = widget.groesse >= 1000 ? '1 kg' : '${widget.groesse} g';

    return AlertDialog(
      title: Text(widget.zeile == null ? 'Zeile hinzufügen' : 'Zeile ändern'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Was geht beim Abfüllen in $groesse ab?',
                style: const TextStyle(fontSize: 12, color: _muted)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final slot in BottlingSlots.all)
                  ChoiceChip(
                    label: Text(BottlingSlots.labelOf(slot),
                        style: const TextStyle(fontSize: 11)),
                    selected: _slot == slot,
                    onSelected: (_) => setState(() => _slot = slot),
                  ),
              ],
            ),
            if (_slot == BottlingSlots.item) ...[
              const SizedBox(height: 12),
              if (_auswahl.isEmpty)
                const Text(
                  'Es gibt noch keinen Posten, den man hier wählen könnte. '
                  'Lege ihn zuerst im Lager an.',
                  style: TextStyle(fontSize: 11, color: _muted),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue:
                      _auswahl.any((p) => p.id == _postenId) ? _postenId : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Lagerposten',
                    isDense: true,
                  ),
                  items: [
                    for (final p in _auswahl)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text('${p.name} · ${p.categoryLabel}',
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _postenId = v),
                ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: _menge,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'Menge je Glas',
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            const Text(
              'In der Regel 1. Zwei bei Vorder- und Rückenschild. Ein Karton '
              'für zwölf Gläser lässt sich als 1/12 hinschreiben.',
              style: TextStyle(fontSize: 10, color: _muted, height: 1.4),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _gueltig ? _fertig : null,
          child: const Text('Übernehmen'),
        ),
      ],
    );
  }
}
