import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/booking_service.dart';
import '../services/database_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';

/// Buchungsregeln: was bei einer Handlung aus dem Lager geht und hineinkommt.
///
/// Eine Handlung oben, darunter ihre Abschnitte: einer für „gilt für jede
/// Größe" und je einer für eine einzelne Glasgröße. Die Größe hängt am
/// Abschnitt und nicht am einzelnen Posten – ein 500-g-Verschluss passt auf
/// jede Sorte, und so braucht eine neue Honigsorte keine neue Regel.
///
/// Gespeichert wird sofort – jede Zeile ist eine abgeschlossene Änderung.
/// Ein „Speichern"-Knopf, den man vergessen kann, wäre hier die schlechtere
/// Wahl: Regeln werden selten und einzeln geändert.
class BookingRulesScreen extends StatefulWidget {
  /// Welche Handlung beim Öffnen dasteht. Null heißt: die erste.
  final String? action;

  /// Welche Größe beim Öffnen hervorgehoben wird – aus dem Abfüll-Dialog
  /// heraus die, die gerade abgefüllt werden soll.
  final int? highlightSizeG;

  const BookingRulesScreen({super.key, this.action, this.highlightSizeG});

  @override
  State<BookingRulesScreen> createState() => _BookingRulesScreenState();
}

class _BookingRulesScreenState extends State<BookingRulesScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _red = Color(0xFFff6b7a);
  static const _green = Color(0xFF5ec07c);

  /// Beispielzahl für die Vorschau unter jeder Karte.
  static const int _beispielStueck = 120;

  final _db = DatabaseService();

  late String _handlung;

  List<StockItemModel> _posten = [];
  List<BookingRuleModel> _zeilen = [];
  bool _loading = true;

  /// Größen, die der Imker gerade dazugenommen hat und für die noch keine
  /// Zeile steht – sonst wäre die leere Karte sofort wieder verschwunden.
  final Set<int> _zusatzGroessen = {};

  /// Hat sich etwas geändert? Der Abfüll-Dialog lädt dann neu.
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _handlung = widget.action ?? _ersteHandlung();
    FeedbackService.logScreenLoad('Buchungsregeln');
    _load();
  }

  static String _ersteHandlung() {
    final alle = BookingActions.all;
    return alle.isEmpty ? BookingActions.bottling : alle.first;
  }

  Future<void> _load() async {
    final posten = await _db.getAllStockItems();
    final zeilen = await _db.getAllBookingRules();
    if (!mounted) return;
    setState(() {
      _posten = posten;
      _zeilen = zeilen;
      _loading = false;
    });
  }

  /// Die Handlungen, die zur Auswahl stehen: die eingestellten, dazu jede,
  /// zu der schon Zeilen gespeichert sind.
  ///
  /// Das Zweite ist der Gürtel: Eine ausgeblendete oder von einem anderen
  /// Gerät stammende Handlung soll ihre Regeln nicht unerreichbar machen.
  List<String> get _handlungen {
    final alle = [...BookingActions.all];
    for (final z in _zeilen) {
      if (!alle.contains(z.action)) alle.add(z.action);
    }
    return alle;
  }

  List<BookingRuleModel> get _zeilenDerHandlung =>
      _zeilen.where((z) => z.action == _handlung).toList(growable: false);

  /// Die Größen-Abschnitte dieser Handlung.
  ///
  /// Rechnet die Handlung überhaupt mit Größen – sagt also eine ihrer Zeilen
  /// „Größe aus dem Vorgang" oder gilt nur für eine Größe –, stehen die
  /// üblichen und alle im Lager benutzten da, auch ohne Zeile. Sonst nur,
  /// wofür wirklich eine Zeile existiert: Drei leere Glas-Karten an „Kerzen
  /// ziehen" wären nur Lärm.
  List<int> get _groessen {
    final zeilen = _zeilenDerHandlung;
    final genutzt = <int?>[
      for (final z in zeilen) z.scopeSizeG,
      ..._zusatzGroessen,
    ];
    if (BookingService.needsSize(zeilen)) {
      return JarSizes.offered([
        ...genutzt,
        for (final p in _posten) p.jarSizeG,
      ]);
    }
    return (<int>{...genutzt.whereType<int>()}.toList())..sort();
  }

  List<BookingRuleModel> _fuer(int? groesse) =>
      _zeilenDerHandlung.where((z) => z.scopeSizeG == groesse).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  StockItemModel? _postenMit(String? id) {
    if (id == null) return null;
    for (final p in _posten) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Wie die Zeile heißt – der Name des festen Postens oder die
  /// Warengruppe samt dem, was der Vorgang beisteuert.
  String _zeilenName(BookingRuleModel z) {
    if (z.isItem) {
      return _postenMit(z.itemId)?.displayName ?? 'gelöschter Posten';
    }
    final teile = [StockCategories.labelOf(z.category ?? '')];
    if (z.matchSize) teile.add('der Größe');
    if (z.matchVariety) teile.add('der Sorte');
    return teile.length == 1
        ? teile.first
        : '${teile.first} (${teile.skip(1).join(' und ')})';
  }

  bool _istKaputt(BookingRuleModel z) => !z.isComplete;

  /// Die Vorschau: „bei 120 Stück: 120 Etiketten, 10 Kartons".
  String _beispiel(List<BookingRuleModel> zeilen) {
    final teile = [
      for (final z in zeilen)
        '${z.isInbound ? '+' : '−'}'
            '${AppUtils.formatNumber(z.quantityFor(_beispielStueck))} '
            '${_kurz(z)}',
    ];
    return 'bei $_beispielStueck Stück: ${teile.join(', ')}';
  }

  String _kurz(BookingRuleModel z) => z.isItem
      ? (_postenMit(z.itemId)?.displayName ?? 'gelöschter Posten')
      : StockCategories.labelOf(z.category ?? '');

  Future<void> _speichern(int? groesse, List<BookingRuleModel> zeilen) async {
    await _db.replaceBookingRules(_handlung, groesse, zeilen);
    _dirty = true;
    await _load();
  }

  Future<void> _vorschlagUebernehmen(int groesse) async {
    await _speichern(groesse, BookingDefaults.forSize(groesse));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Vorschlag übernommen – ändern kannst du ihn jederzeit'),
      ));
    }
  }

  Future<void> _loeschen(int? groesse, BookingRuleModel zeile) async {
    final rest = _fuer(groesse).where((z) => z.id != zeile.id).toList();
    await _speichern(groesse, rest);
  }

  Future<void> _bearbeiten(int? groesse, {BookingRuleModel? zeile}) async {
    final neu = await showDialog<BookingRuleModel>(
      context: context,
      builder: (_) => _ZeilenDialog(
        handlung: _handlung,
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

  /// Einen Größen-Abschnitt dazunehmen – auch einen, den es noch nirgends
  /// gibt. Das ist der Weg zum 80-g-Glas, ohne dass eine Liste im Code
  /// darüber entscheidet.
  Future<void> _groesseDazu() async {
    final gewaehlt = await showDialog<int>(
      context: context,
      builder: (_) => _GroessenDialog(
        vorhanden: _groessen,
        angeboten: JarSizes.offered([for (final p in _posten) p.jarSizeG]),
      ),
    );
    if (gewaehlt == null) return;
    setState(() => _zusatzGroessen.add(gewaehlt));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buchungsregeln'),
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
                  'Bei einer Handlung geht etwas aus dem Lager und etwas '
                  'kommt hinein: beim Abfüllen das leere Glas, das Etikett, '
                  'der Gewährverschluss – und das gefüllte Glas entsteht. '
                  'Hier steht, was die App je Stück buchen soll. Alles '
                  'davon lässt sich ändern, auch das Voreingestellte.',
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.5),
                ),
                const SizedBox(height: 14),
                _handlungsWahl(),
                const SizedBox(height: 14),
                _karte(null, _fuer(null)),
                for (final groesse in _groessen)
                  _karte(groesse, _fuer(groesse)),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  onPressed: _groesseDazu,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Für eine Größe getrennt festlegen'),
                ),
              ],
            ),
    );
  }

  Widget _handlungsWahl() {
    final handlungen = _handlungen;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Welche Handlung?',
            style: TextStyle(fontSize: 11, color: _muted)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final h in handlungen)
              ChoiceChip(
                label: Text(BookingActions.labelOf(h),
                    style: const TextStyle(fontSize: 11)),
                selected: _handlung == h,
                selectedColor: _peach.withAlpha(51),
                onSelected: (_) => setState(() {
                  _handlung = h;
                  _zusatzGroessen.clear();
                }),
              ),
          ],
        ),
        if (handlungen.length == 1) ...[
          const SizedBox(height: 6),
          const Text(
            'Eigene Handlungen – Wachs einschmelzen, Kerzen ziehen – legst '
            'du unter Einstellungen · Verzeichnisse · „Handlungen am Lager" '
            'an. Ausführen kannst sie im Lager.',
            style: TextStyle(fontSize: 10, color: _muted, height: 1.4),
          ),
        ],
      ],
    );
  }

  Widget _karte(int? groesse, List<BookingRuleModel> zeilen) {
    final hervor = groesse != null && widget.highlightSizeG == groesse;
    // Nur für das Abfüllen gibt es eine Werkseinstellung, die vorgeschlagen
    // werden kann. Was bei einer selbst angelegten Handlung draufgeht, weiß
    // die App nicht – und rät es nicht.
    final mitVorschlag =
        groesse != null && _handlung == BookingActions.bottling;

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
                Expanded(
                  child: Text(
                    groesse == null
                        ? 'Gilt für jede Größe'
                        : '${JarSizes.labelOf(groesse)}-Gläser',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add, size: 20),
                  tooltip: 'Zeile hinzufügen',
                  onPressed: () => _bearbeiten(groesse),
                ),
              ],
            ),
            if (groesse == null)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  'Was bei jedem Mal gebucht wird, unabhängig von der '
                  'Glasgröße.',
                  style: TextStyle(fontSize: 10, color: _muted, height: 1.4),
                ),
              ),
            if (zeilen.isEmpty) ...[
              Text(
                groesse == null
                    ? 'Keine Zeile ohne Größe.'
                    : 'Noch keine Zeile für diese Größe.',
                style: const TextStyle(
                    fontSize: 11, color: _muted, height: 1.4),
              ),
              if (mitVorschlag) ...[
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
              ],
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

  Widget _zeile(int? groesse, BookingRuleModel z) {
    final kaputt = _istKaputt(z);
    final grund = z.reason;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Icon(
            kaputt
                ? Icons.warning_amber_rounded
                : (z.isInbound ? Icons.add : Icons.remove),
            size: 14,
            color: kaputt ? _red : (z.isInbound ? _green : _muted),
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
                    'Diese Zeile taugt so nicht – ändern oder entfernen',
                    style: TextStyle(fontSize: 10, color: _red),
                  )
                else if (z.isTarget || grund != null)
                  Text(
                    [
                      if (z.isTarget) 'entsteht hier',
                      if (grund != null) StockReasons.labelOf(grund),
                    ].join(' · '),
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
              ],
            ),
          ),
          Text(
            '× ${AppUtils.formatNumber(z.quantity)}',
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

/// Eine Größe für einen eigenen Abschnitt wählen – oder eintippen.
class _GroessenDialog extends StatefulWidget {
  /// Größen, die schon eine Karte haben.
  final List<int> vorhanden;

  /// Größen, die angeboten werden: die üblichen und die benutzten.
  final List<int> angeboten;

  const _GroessenDialog({required this.vorhanden, required this.angeboten});

  @override
  State<_GroessenDialog> createState() => _GroessenDialogState();
}

class _GroessenDialogState extends State<_GroessenDialog> {
  static const _muted = Color(0xFF8a8a94);

  final _eigene = TextEditingController();

  @override
  void dispose() {
    _eigene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offen = widget.angeboten
        .where((g) => !widget.vorhanden.contains(g))
        .toList(growable: false);
    final getippt = JarSizes.parse(_eigene.text);

    return AlertDialog(
      title: const Text('Welche Größe?'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (offen.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in offen)
                    ActionChip(
                      label: Text(JarSizes.labelOf(g),
                          style: const TextStyle(fontSize: 11)),
                      onPressed: () => Navigator.of(context).pop(g),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _eigene,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'andere Größe…',
                hintText: 'z.B. 80 g',
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            Text(
              'Von ${JarSizes.min} g bis ${JarSizes.max} g. Die Einheit '
              'darfst du mitschreiben.',
              style: const TextStyle(fontSize: 10, color: _muted, height: 1.4),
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
          onPressed:
              getippt == null ? null : () => Navigator.of(context).pop(getippt),
          child: const Text('Übernehmen'),
        ),
      ],
    );
  }
}

/// Eine Zeile der Buchungsregeln anlegen oder ändern.
class _ZeilenDialog extends StatefulWidget {
  final String handlung;

  /// Der Abschnitt, in dem die Zeile steht – null heißt „jede Größe".
  final int? groesse;

  final BookingRuleModel? zeile;
  final List<StockItemModel> posten;

  const _ZeilenDialog({
    required this.handlung,
    required this.groesse,
    required this.zeile,
    required this.posten,
  });

  @override
  State<_ZeilenDialog> createState() => _ZeilenDialogState();
}

class _ZeilenDialogState extends State<_ZeilenDialog> {
  static const _muted = Color(0xFF8a8a94);

  /// Der Eintrag im Grund-Auswahlfeld, der „der Grund der Handlung" meint.
  static const String _grundDerHandlung = '';

  late String _art;
  String? _gruppe;
  String? _postenId;
  late bool _mitGroesse;
  late bool _mitSorte;
  late bool _zugang;
  late bool _entsteht;
  late String _grund;
  final _menge = TextEditingController();

  @override
  void initState() {
    super.initState();
    final z = widget.zeile;
    _art = z?.targetKind ?? BookingTargets.category;
    _gruppe = z?.category;
    _postenId = z?.itemId;
    // Eine neue Zeile in einem Größen-Abschnitt meint fast immer „das
    // Leergut dieser Größe" – der Haken steht darum von Anfang an.
    _mitGroesse = z?.matchSize ?? (widget.groesse != null);
    _mitSorte = z?.matchVariety ?? false;
    _zugang = z?.isInbound ?? false;
    _entsteht = z?.isTarget ?? false;
    _grund = z?.reason ?? _grundDerHandlung;
    _menge.text = AppUtils.formatNumber(z?.quantity ?? 1);
  }

  @override
  void dispose() {
    _menge.dispose();
    super.dispose();
  }

  /// Posten, die als feste Zeile taugen – nach Name sortiert.
  List<StockItemModel> get _auswahl =>
      [...widget.posten]
        ..sort((a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));

  bool get _istPosten => _art == BookingTargets.item;

  double? get _wert => AppUtils.parseQuantity(_menge.text);

  bool get _gueltig {
    final menge = _wert;
    if (menge == null || menge <= 0) return false;
    if (_istPosten) return _postenId != null;
    return _gruppe != null;
  }

  void _fertig() {
    final alt = widget.zeile;
    Navigator.of(context).pop(BookingRuleModel(
      id: alt?.id ?? const Uuid().v4(),
      action: widget.handlung,
      scopeSizeG: widget.groesse,
      targetKind: _art,
      itemId: _istPosten ? _postenId : null,
      category: _istPosten ? null : _gruppe,
      matchSize: _istPosten ? false : _mitGroesse,
      matchVariety: _istPosten ? false : _mitSorte,
      quantity: _wert ?? 1,
      isInbound: _zugang,
      isTarget: _zugang && _entsteht,
      reason: _grund == _grundDerHandlung ? null : _grund,
      sortOrder: alt?.sortOrder ?? 0,
      createdAt: alt?.createdAt ?? DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final abschnitt = widget.groesse == null
        ? 'bei jeder Größe'
        : 'in ${JarSizes.labelOf(widget.groesse!)}';
    final handlung = BookingActions.labelOf(widget.handlung);

    return AlertDialog(
      title: Text(widget.zeile == null ? 'Zeile hinzufügen' : 'Zeile ändern'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Was wird bei „$handlung" $abschnitt gebucht?',
                style: const TextStyle(fontSize: 12, color: _muted)),
            const SizedBox(height: 12),

            // Richtung zuerst: Sie entscheidet, ob der Haken „entsteht
            // hier" überhaupt etwas bedeuten kann.
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final zugang in const [false, true])
                  ChoiceChip(
                    label: Text(zugang ? 'Zugang' : 'Abgang',
                        style: const TextStyle(fontSize: 11)),
                    selected: _zugang == zugang,
                    onSelected: (_) => setState(() {
                      _zugang = zugang;
                      if (!zugang) _entsteht = false;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final art in BookingTargets.all)
                  ChoiceChip(
                    label: Text(BookingTargets.labelOf(art),
                        style: const TextStyle(fontSize: 11)),
                    selected: _art == art,
                    onSelected: (_) => setState(() => _art = art),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            if (_istPosten)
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
                        child: Text('${p.displayName} · ${p.categoryLabel}',
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _postenId = v),
                )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: StockCategories.all.contains(_gruppe)
                    ? _gruppe
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Warengruppe',
                  isDense: true,
                ),
                items: [
                  for (final g in StockCategories.all)
                    DropdownMenuItem(
                      value: g,
                      child: Text(StockCategories.labelOf(g),
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _gruppe = v),
              ),
              const SizedBox(height: 4),
              CheckboxListTile(
                value: _mitGroesse,
                onChanged: (v) => setState(() => _mitGroesse = v ?? false),
                title: const Text('Größe aus dem Vorgang übernehmen',
                    style: TextStyle(fontSize: 12)),
                subtitle: const Text(
                  'Beim Abfüllen in 500-g-Gläser also der 500-g-Posten.',
                  style: TextStyle(fontSize: 10, color: _muted),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
              CheckboxListTile(
                value: _mitSorte,
                onChanged: (v) => setState(() => _mitSorte = v ?? false),
                title: const Text('Sorte aus dem Vorgang übernehmen',
                    style: TextStyle(fontSize: 12)),
                subtitle: const Text(
                  'Ohne Haken gilt die Zeile für jede Sorte – so hängt ein '
                  'Etikett nur an der Größe.',
                  style: TextStyle(fontSize: 10, color: _muted),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ],

            if (_zugang)
              CheckboxListTile(
                value: _entsteht,
                onChanged: (v) => setState(() => _entsteht = v ?? false),
                title: const Text('Das entsteht bei dieser Handlung',
                    style: TextStyle(fontSize: 12)),
                subtitle: const Text(
                  'Beim Abfüllen das gefüllte Glas. Der Eimer merkt sich '
                  'diesen Posten, damit später dasteht, wohin sein Honig '
                  'gegangen ist.',
                  style: TextStyle(fontSize: 10, color: _muted),
                ),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),

            const SizedBox(height: 10),
            TextField(
              controller: _menge,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'Menge je Stück',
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

            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _grund,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Buchungsgrund',
                isDense: true,
              ),
              items: [
                DropdownMenuItem(
                  value: _grundDerHandlung,
                  child: Text(
                    'Grund der Handlung · '
                    '${StockReasons.labelOf(BookingActions.defaultReason(
                      widget.handlung,
                      isInbound: _zugang,
                    ))}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                for (final g in StockReasons.all)
                  DropdownMenuItem(
                    value: g,
                    child: Text(StockReasons.labelOf(g),
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) =>
                  setState(() => _grund = v ?? _grundDerHandlung),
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
