import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/customer_picker.dart';

/// Ein Lagerposten: Stammdaten, Bestand und seine Bewegungen.
///
/// Der Bestand ist kein Feld, das man hier setzt – er ist die Summe der
/// Bewegungen darunter. Wer ihn ändern will, bucht einen Zugang, einen
/// Abgang oder macht Inventur. So hat jede Zahl im Lager eine Herkunft.
class StockItemScreen extends StatefulWidget {
  /// Null = neuer Posten.
  final String? itemId;

  /// Vorbelegung beim Anlegen – etwa aus einem Buchungsvorschlag heraus.
  final String? initialCategory;

  /// Vorbelegte Sorte und Füllgewicht. Kommt aus dem Abfüll-Dialog: dort
  /// steht schon, *welches* Etikett fehlt, und das soll man nicht noch
  /// einmal eintippen müssen.
  final String? initialVariety;
  final int? initialJarSizeG;

  const StockItemScreen({
    Key? key,
    this.itemId,
    this.initialCategory,
    this.initialVariety,
    this.initialJarSizeG,
  }) : super(key: key);

  @override
  State<StockItemScreen> createState() => _StockItemScreenState();
}

class _StockItemScreenState extends State<StockItemScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  final _db = DatabaseService();
  final _stock = StockService();

  final _name = TextEditingController();
  final _unit = TextEditingController();
  final _min = TextEditingController();
  final _price = TextEditingController();
  final _note = TextEditingController();

  String _category = StockCategories.other;

  /// Nur bei Gläsern: Sorte und Füllgewicht machen aus dem Posten ein
  /// bestimmtes Glas – „500-g-Glas Sommerblüte".
  String? _variety;
  int? _jarSizeG;

  StockItemModel? _current;
  double _balance = 0;
  List<StockMovementModel> _movements = [];

  /// Kennung → Name, für die Kunden an den Abgängen. Nur geladen, wenn
  /// überhaupt ein Abgang einen Kunden trägt.
  Map<String, String> _customerNames = const {};

  bool _loading = true;
  bool _isSaving = false;

  /// Die Füllgewichte, die die Chips anbieten – die üblichen und alles, was
  /// schon benutzt wird. Siehe [JarSizes].
  List<int> _groessen = JarSizes.standard;

  /// Warengruppen, bei denen eine Größe bzw. eine Sorte etwas bedeutet.
  ///
  /// Abgeleitet aus den Buchungsregeln, nicht festgelegt: Wer eine Regel
  /// „Warengruppe Sonstiges, Größe aus dem Vorgang" schreibt, braucht an
  /// diesen Posten auch ein Füllgewicht – sonst könnte seine eigene Regel
  /// nie zutreffen.
  Set<String> _groessenGruppen = _groessenGruppenVorgabe;
  Set<String> _sortenGruppen = _sortenGruppenVorgabe;

  /// Wo ein Füllgewicht ohne jede Regel Sinn hat: abgefüllter Honig (Ware),
  /// Leergut, Etiketten und Gewährverschlüsse.
  static const Set<String> _groessenGruppenVorgabe = {
    StockCategories.honey,
    StockCategories.jars,
    StockCategories.labels,
    StockCategories.seals,
  };

  /// Die Sorte gehört zum abgefüllten Honig und zum Etikett. Leere Gläser
  /// und Gewährverschlüsse sind untereinander gleich, egal welcher Honig
  /// später hineinkommt.
  static const Set<String> _sortenGruppenVorgabe = {
    StockCategories.honey,
    StockCategories.labels,
  };

  /// Hat sich etwas geändert, das die Liste dahinter neu laden muss?
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Lagerposten');
    _init();
  }

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    _min.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      await _umfeldLaden();
      if (widget.itemId != null) {
        _current = await _db.getStockItem(widget.itemId!);
        if (_current != null) {
          _populate(_current!);
          await _loadMovements();
        }
      } else {
        _category = widget.initialCategory ?? StockCategories.other;
        _variety = widget.initialVariety;
        _jarSizeG = widget.initialJarSizeG;
        _unit.text = StockCategories.defaultUnitOf(_category,
            hasJarSize: _jarSizeG != null);
        // Kein vorgeschriebener Name mehr: Warengruppe, Größe und Sorte
        // kommen aus der Lücke, und daraus rechnet sich der Name selbst.
        // Stünde er als Text im Feld, wäre er ab dem ersten Nachjustieren
        // der Größe falsch.
      }
    } catch (e) {
      _snack('Fehler beim Laden: $e', err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _populate(StockItemModel i) {
    _name.text = i.name;
    _category = i.category;
    _unit.text = i.unit;
    _min.text = i.minQuantity == null
        ? ''
        : AppUtils.formatNumber(i.minQuantity!);
    _price.text =
        i.pricePerUnit == null ? '' : AppUtils.formatNumber(i.pricePerUnit!);
    _note.text = i.note ?? '';
    _variety = i.variety;
    _jarSizeG = i.jarSizeG;
  }

  Future<void> _loadMovements() async {
    final id = _current?.id;
    if (id == null) return;
    final bewegungen = await _db.getStockMovements(id, limit: 50);
    final bestaende = await _db.getStockBalances();
    // Die Namen stehen in `customers`; an der Buchung steht nur die
    // Kennung. Umbenannt wird damit an einer Stelle, und die Buchung
    // zieht mit.
    final kunden = bewegungen.any((b) => b.customerId != null)
        ? {
            for (final k in await _db.getAllCustomers()) k.id: k.name,
          }
        : const <String, String>{};
    if (!mounted) return;
    setState(() {
      _movements = bewegungen;
      _balance = bestaende[id] ?? 0;
      _customerNames = kunden;
    });
  }

  String? _nullable(String s) => s.trim().isEmpty ? null : s.trim();

  /// Ein Name, der schon dasteht, wenn aus dem Abfüll-Dialog heraus
  /// angelegt wird: „Etikett Sommerblüte 500 g". Ändern kann man ihn
  /// trotzdem – vorgeschlagen ist nicht gesetzt.
  /// Die Größen und die Warengruppen laden, bei denen Größe und Sorte
  /// etwas bedeuten.
  Future<void> _umfeldLaden() async {
    final posten = await _db.getAllStockItems();
    final regeln = await _db.getAllBookingRules();
    if (!mounted) return;
    _groessen = JarSizes.offered([
      widget.initialJarSizeG,
      for (final p in posten) p.jarSizeG,
      for (final r in regeln) r.scopeSizeG,
    ]);
    _groessenGruppen = {
      ..._groessenGruppenVorgabe,
      for (final r in regeln)
        if (r.matchSize && r.category != null) r.category!,
    };
    _sortenGruppen = {
      ..._sortenGruppenVorgabe,
      for (final r in regeln)
        if (r.matchVariety && r.category != null) r.category!,
    };
  }

  /// Eine Größe eintippen, die es noch nicht gibt – der Weg zum 80-g-Glas.
  ///
  /// Unbrauchbares wird abgewiesen und nicht zurechtgebogen: [JarSizes.parse]
  /// gibt `null`, und dann bleibt alles, wie es war.
  Future<void> _eigeneGroesse() async {
    final ctrl = TextEditingController();
    final gewaehlt = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final wert = JarSizes.parse(ctrl.text);
          return AlertDialog(
            title: const Text('Welches Füllgewicht?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  keyboardType: TextInputType.text,
                  decoration: const InputDecoration(
                    labelText: 'Füllgewicht',
                    hintText: 'z.B. 80 g',
                    isDense: true,
                  ),
                  onChanged: (_) => setLocal(() {}),
                ),
                const SizedBox(height: 6),
                Text(
                  'Von ${JarSizes.min} g bis ${JarSizes.max} g. Die Einheit '
                  'darfst du mitschreiben.',
                  style: const TextStyle(
                      fontSize: 10, color: _muted, height: 1.4),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed:
                    wert == null ? null : () => Navigator.of(ctx).pop(wert),
                child: const Text('Übernehmen'),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
    if (gewaehlt == null || !mounted) return;
    setState(() {
      _groessen = JarSizes.offered([..._groessen, gewaehlt]);
      _jarSizeG = gewaehlt;
      _einheitNachziehen();
    });
  }

  /// Hat ein Füllgewicht bei dieser Warengruppe eine Bedeutung?
  bool get _hasJarFields => _groessenGruppen.contains(_category);

  /// Und eine Sorte?
  bool get _hasVarietyField => _sortenGruppen.contains(_category);

  /// Die Einheit der Vorgabe anpassen – aber nur, wenn noch eine Vorgabe
  /// drinsteht.
  ///
  /// Nötig an zwei Stellen: bei der Warengruppe und bei der Glasgröße. Honig
  /// im Eimer wiegt man in kg, Honig im Glas zählt man in Stück; wer eine
  /// Glasgröße setzt, meint das zweite. Selbstgeschriebenes bleibt stehen –
  /// wer „Eimer" eingetragen hat, soll es wiederfinden.
  void _einheitNachziehen() {
    final vorschlag = StockCategories.defaultUnitOf(_category,
        hasJarSize: _hasJarFields && _jarSizeG != null);
    if (_unit.text.isEmpty ||
        StockCategories.defaultUnits.contains(_unit.text)) {
      _unit.text = vorschlag;
    }
  }

  /// Wie der Posten heißen wird, wenn das Namensfeld leer bleibt.
  ///
  /// Aus denselben Teilen wie am gespeicherten Posten
  /// ([StockItemModel.describe]) – die Vorschau kann also nicht etwas
  /// anderes versprechen, als danach dasteht.
  String get _gerechneterName => StockItemModel.describe(
        _category,
        varietyLabel: _hasVarietyField && _variety != null
            ? HoneyVarieties.labelOf(_variety!)
            : null,
        sizeG: _hasJarFields ? _jarSizeG : null,
      );

  StockItemModel _buildModel() => StockItemModel(
        id: _current?.id ?? const Uuid().v4(),
        name: _name.text.trim(),
        category: _category,
        unit: _nullable(_unit.text) ??
            StockCategories.defaultUnitOf(_category,
                hasJarSize: _hasJarFields && _jarSizeG != null),
        minQuantity: AppUtils.parseNumber(_min.text),
        pricePerUnit: AppUtils.parseNumber(_price.text),
        // Nach einem Wechsel der Warengruppe dürfen Sorte und Füllgewicht
        // nicht am Posten hängen bleiben: Futter hat keine Glasgröße.
        variety: _hasVarietyField ? _variety : null,
        jarSizeG: _hasJarFields ? _jarSizeG : null,
        note: _nullable(_note.text),
        createdAt: _current?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      );

  /// Heißt schon ein anderer Posten so? Dann fragen – nicht verbieten.
  ///
  /// Zwei Posten dürfen gleich heißen: Es kann zwei Lieferanten für
  /// dasselbe geben. Unbemerkt soll es nur nicht passieren, denn in der
  /// Liste und in den Buchungsregeln stehen sie dann nicht mehr
  /// auseinanderzuhalten da.
  Future<bool> _doppelterNameOk(StockItemModel neu) async {
    final alle = await _db.getAllStockItems();
    final schluessel = neu.matchKey;
    final andere = alle.where(
      (p) => p.id != neu.id && p.matchKey == schluessel,
    );
    if (andere.isEmpty || !mounted) return true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name schon vergeben'),
        content: Text(
          '„${neu.displayName}" heißt schon ein anderer Posten '
          '(${andere.first.categoryLabel}). Das ist erlaubt – in der Liste '
          'und beim Buchen sind die beiden dann aber nicht mehr '
          'auseinanderzuhalten.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Zurück')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Trotzdem speichern'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _save() async {
    final entwurf = _buildModel();
    // Erst fragen, dann den Knopf verriegeln: Steht die Rückfrage offen,
    // soll der Schwebeknopf sichtbar bleiben – sonst findet der Imker
    // nach „Zurück" nichts mehr zum Speichern.
    if (!await _doppelterNameOk(entwurf)) return;
    setState(() => _isSaving = true);
    try {
      final item = entwurf;
      if (_current == null) {
        await _db.insertStockItem(item);
      } else {
        await _db.updateStockItem(item);
      }
      FeedbackService.logUserAction('Lagerposten gespeichert',
          context: {'warengruppe': _category});
      if (mounted) {
        _snack('✓ Posten gespeichert');
        Navigator.of(context).pop(true);
      }
      // Hier wird der Riegel **nicht** gelöst: Der Bildschirm blendet
      // zurück, und ein Schwebeknopf, der mitten im Übergang wieder
      // auftaucht, flackert auf dem Gerät – und bringt Flutters
      // Hero-Übergang durcheinander.
      return;
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'StockItem._save');
      _snack('Fehler: $e', err: true);
    }
    // Nur nach einem Fehler: Der Imker bleibt hier und braucht den Knopf
    // wieder.
    if (mounted) setState(() => _isSaving = false);
  }

  Future<void> _delete() async {
    final item = _current;
    if (item == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Posten löschen'),
        content: Text(_movements.isEmpty
            ? '„${item.displayName}" wirklich löschen?'
            : '„${item.displayName}" wirklich löschen? '
                'Die ${_movements.length} Buchungen dazu verschwinden mit.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _db.deleteStockItem(item.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  // ── Buchen ─────────────────────────────────────────────────────

  /// Zugang oder Abgang buchen. [inbound] entscheidet über das Vorzeichen.
  Future<void> _book({required bool inbound}) async {
    final item = _current;
    if (item == null) return;

    final mengeCtrl = TextEditingController();
    final notizCtrl = TextEditingController();
    var grund = inbound ? StockReasons.purchase : StockReasons.consumption;
    var datum = DateTime.now();
    CustomerModel? kunde;

    final gebucht = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(inbound ? 'Zugang buchen' : 'Abgang buchen'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: mengeCtrl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true, signed: false),
                  decoration: _deco('Menge', hint: item.unit),
                ),
                const SizedBox(height: 12),
                const Text('Grund',
                    style: TextStyle(fontSize: 11, color: _muted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final g in inbound
                        ? StockReasons.inbound
                        : StockReasons.outbound)
                      ChoiceChip(
                        label: Text(StockReasons.labelOf(g),
                            style: const TextStyle(fontSize: 11)),
                        selected: grund == g,
                        onSelected: (_) => setLocal(() => grund = g),
                        selectedColor: _peach.withAlpha(51),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: datum,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now()
                          .add(const Duration(days: 365)),
                    );
                    if (picked != null) setLocal(() => datum = picked);
                  },
                  icon: const Icon(Icons.calendar_today_outlined,
                      size: 15, color: _peach),
                  label: Text(AppUtils.formatDate(datum),
                      style: const TextStyle(color: _peach, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _peach),
                      minimumSize: const Size.fromHeight(40)),
                ),
                // Nur beim Abgang: Ein Zugang kommt von einem Lieferanten,
                // und der steht am Einkauf, nicht hier.
                if (!inbound) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final gewaehlt = await showDialog<CustomerModel>(
                        context: ctx,
                        builder: (_) => const CustomerPicker(),
                      );
                      if (gewaehlt != null) setLocal(() => kunde = gewaehlt);
                    },
                    icon: const Icon(Icons.person_outline,
                        size: 15, color: _peach),
                    label: Text(kunde?.name ?? 'Kunde (optional)',
                        style: const TextStyle(color: _peach, fontSize: 12),
                        overflow: TextOverflow.ellipsis),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _peach),
                        minimumSize: const Size.fromHeight(40)),
                  ),
                  if (kunde != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => setLocal(() => kunde = null),
                        child: const Text('Kunde entfernen',
                            style: TextStyle(fontSize: 11, color: _muted)),
                      ),
                    ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: notizCtrl,
                  decoration: _deco('Notiz', hint: 'optional'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            ElevatedButton(
              onPressed: () {
                final menge = AppUtils.parseNumber(mengeCtrl.text);
                if (menge == null || menge <= 0) {
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(
                      content: Text('Bitte eine Menge größer 0 eingeben')));
                  return;
                }
                Navigator.pop(ctx, true);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: inbound ? _green : _peach,
                  foregroundColor: Colors.white),
              child: Text(inbound ? 'Zugang' : 'Abgang'),
            ),
          ],
        ),
      ),
    );

    if (gebucht != true) return;
    final menge = AppUtils.parseNumber(mengeCtrl.text);
    if (menge == null || menge <= 0) return;

    try {
      await _stock.book(
        itemId: item.id,
        // Das Vorzeichen trägt die Richtung, der Grund die Bedeutung.
        quantity: inbound ? menge : -menge,
        reason: grund,
        date: datum,
        note: _nullable(notizCtrl.text),
        // Beim Zugang bleibt das leer, weil es dort keine Kundenwahl gibt;
        // eine zweite Abfrage auf `inbound` wäre dieselbe Regel zum
        // zweiten Mal.
        customerId: kunde?.id,
      );
      _dirty = true;
      await _loadMovements();
      if (mounted) _snack('✓ Gebucht');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Inventur: gezählten Bestand eintragen, die App bucht die Differenz.
  Future<void> _inventory() async {
    final item = _current;
    if (item == null) return;

    final ctrl = TextEditingController(text: AppUtils.formatNumber(_balance));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Inventur'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Wie viel ist tatsächlich da? Gebucht wird die Differenz zu '
              '${StockBalance.formatQuantity(_balance, item.unit)} – '
              'der alte Bestand bleibt damit nachvollziehbar.',
              style: const TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: _deco('Gezählt', hint: item.unit),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Übernehmen'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final gezaehlt = AppUtils.parseNumber(ctrl.text);
    if (gezaehlt == null) return;
    try {
      final bewegung = await _stock.takeInventory(
          itemId: item.id, countedQuantity: gezaehlt);
      _dirty = true;
      await _loadMovements();
      if (!mounted) return;
      _snack(bewegung == null
          ? 'Bestand stimmte – nichts zu buchen'
          : '✓ Inventur gebucht');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  Future<void> _deleteMovement(StockMovementModel m) async {
    if (m.isLinked) {
      // Buchungen aus Maßnahmen und Rechnungen gehören zu ihrem Ursprung.
      // Sie dort zu ändern hält Lager und Stockkarte beieinander.
      _snack('Diese Buchung stammt aus einer Maßnahme oder Rechnung – '
          'dort ändern');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buchung löschen'),
        content: Text('${m.reasonLabel} '
            '${StockBalance.formatQuantity(m.quantity, _current!.unit)} '
            'vom ${AppUtils.formatDate(m.date)} wirklich löschen?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _db.deleteStockMovement(m.id);
      _dirty = true;
      await _loadMovements();
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  void _snack(String msg, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: err ? Colors.red : null),
    );
  }

  InputDecoration _deco(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      );

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t,
            style: const TextStyle(
                color: _peach, fontSize: 14, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Posten')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final neu = _current == null;

    return Scaffold(
      appBar: AppBar(
        title: Text(neu ? 'Neuer Posten' : 'Posten'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          // Gebuchte Bewegungen sind bereits gespeichert – die Liste
          // dahinter muss davon erfahren, auch wenn nicht gespeichert wird.
          onPressed: () => Navigator.of(context).pop(_dirty),
        ),
        actions: [
          if (!neu)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: _red),
              tooltip: 'Löschen',
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
        // „Speichern" wird mit ihr größer, und bei fester Höhe deckte er
        // die unterste Buchung zu.
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.textScalerOf(context).scale(96)),
        children: [
          if (!neu) _balanceCard(),
          if (!neu) const SizedBox(height: 18),

          _section('Posten'),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            // Die Vorschau steht als blasser Hinweis im Feld und nicht als
            // Text darin: So sieht der Imker, wie der Posten heißen wird,
            // ohne dass daraus ein getippter Name wird, den er später von
            // Hand nachziehen müsste.
            decoration: _deco('Name', hint: _gerechneterName),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Text(
            'Lässt du das Feld leer, heißt der Posten „$_gerechneterName" – '
            'aus Warengruppe, Größe und Sorte gerechnet. Ändert sich die '
            'Größe, ändert sich der Name mit. Einen eigenen Namen tippst du '
            'einfach darüber.',
            style: const TextStyle(fontSize: 11, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 14),

          _section('Warengruppe'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in StockCategories.all)
                ChoiceChip(
                  label: Text(StockCategories.labelOf(c)),
                  selected: _category == c,
                  onSelected: (_) => setState(() {
                    _category = c;
                    _einheitNachziehen();
                  }),
                  selectedColor: _peach,
                  labelStyle: TextStyle(
                    color: _category == c ? Colors.white : null,
                    fontWeight: _category == c ? FontWeight.w600 : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          // ── Alles, was zu einer Glasgröße gehört: Füllgewicht, bei Honig
          //    und Etikett dazu die Sorte ──
          if (_hasJarFields) ...[
            _section(switch (_category) {
              StockCategories.honey => 'Welcher Honig?',
              StockCategories.labels => 'Welches Etikett?',
              StockCategories.seals => 'Welcher Verschluss?',
              _ => 'Welches Glas?',
            }),
            Text(
              switch (_category) {
                StockCategories.honey =>
                  'Füllgewicht und Sorte machen aus dem Posten ein bestimmtes '
                      'Glas Honig. Nur so kann die App beim Abfüllen eines '
                      'Eimers die richtigen Gläser hochbuchen.',
                StockCategories.labels =>
                  'Das Füllgewicht sagt, auf welche Größe dieses Etikett '
                      'passt. Eine Sorte ist freiwillig: ohne sie gilt es '
                      'für jeden Honig dieser Größe – so sucht die '
                      'Abfüll-Vorgabe von Haus aus.',
                StockCategories.seals =>
                  'Das Füllgewicht sagt, auf welche Größe dieser '
                      'Gewährverschluss passt. Eine Sorte braucht er nicht: '
                      'ein 500-g-Verschluss passt auf jeden Honig.',
                _ => 'Mit dem Füllgewicht erkennt die App dieses Leergut beim '
                    'Abfüllen und bucht es ab. Ohne Angabe bleibt der Posten '
                    'davon unberührt.',
              },
              style: const TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in _groessen)
                  ChoiceChip(
                    label: Text(JarSizes.labelOf(g)),
                    selected: _jarSizeG == g,
                    onSelected: (v) => setState(() {
                      _jarSizeG = v ? g : null;
                      // Mit einer Glasgröße wird aus Honig im Eimer Honig im
                      // Glas – und der zählt in Stück, nicht in Kilo.
                      _einheitNachziehen();
                    }),
                    selectedColor: _peach.withAlpha(51),
                  ),
                // Hier entsteht eine neue Größe – und steht danach überall,
                // weil [JarSizes.offered] sie am Posten wiederfindet.
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: const Text('andere Größe…'),
                  onPressed: _eigeneGroesse,
                ),
                ChoiceChip(
                  label: Text(_category == StockCategories.honey
                      ? 'kein Glas (Eimer, Hobbock)'
                      : 'ohne Füllgewicht'),
                  selected: _jarSizeG == null,
                  onSelected: (_) => setState(() {
                    _jarSizeG = null;
                    _einheitNachziehen();
                  }),
                  selectedColor: _peach.withAlpha(51),
                ),
              ],
            ),
            if (_hasVarietyField && _jarSizeG != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final sorte in HoneyVarieties.all)
                    ChoiceChip(
                      label: Text(HoneyVarieties.labelOf(sorte),
                          style: const TextStyle(fontSize: 11)),
                      selected: _variety == sorte,
                      onSelected: (v) =>
                          setState(() => _variety = v ? sorte : null),
                      selectedColor: _peach.withAlpha(51),
                    ),
                  // Die Sorte ist freiwillig, und das muss dastehen. Vorher
                  // ging sie nur weg, indem man den markierten Chip noch
                  // einmal antippte – das verrät kein Bildschirm.
                  ChoiceChip(
                    label: const Text('ohne Sorte',
                        style: TextStyle(fontSize: 11)),
                    selected: _variety == null,
                    onSelected: (_) => setState(() => _variety = null),
                    selectedColor: _peach.withAlpha(51),
                  ),
                ],
              ),
              if (_variety == null) ...[
                const SizedBox(height: 6),
                Text(
                  _category == StockCategories.labels
                      ? 'Ohne Sorte gilt dieses Etikett für jeden Honig '
                          'dieser Größe – so bleibt es beim nächsten Honig '
                          'gültig.'
                      : 'Ohne Sorte zählt nur die Größe.',
                  style: const TextStyle(
                      fontSize: 10, color: _muted, height: 1.4),
                ),
              ],
            ],
            const SizedBox(height: 14),
          ],

          _section('Mengen'),
          // Die gebräuchlichen Einheiten zum Antippen. Das Feld bleibt
          // frei beschreibbar – „Eimer", „Rolle", „Karton" soll man weiter
          // schreiben können –, aber was man zählt, wiegt oder misst, steht
          // hier und muss nicht getippt werden. Ohne das rutscht an ein Glas
          // auch mal ein „l".
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in const ['Stk', 'kg', 'g', 'l', 'ml'])
                  ChoiceChip(
                    label: Text(e),
                    selected: _unit.text == e,
                    onSelected: (_) => setState(() => _unit.text = e),
                    selectedColor: _peach.withAlpha(51),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _unit,
                  onChanged: (_) => setState(() {}),
                  decoration: _deco('Einheit', hint: 'Stk, kg, ml'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _min,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _deco('Mindestbestand', hint: 'optional'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Mit einem Mindestbestand meldet sich die App im Dashboard, '
            'sobald es knapp wird.',
            style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 14),

          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _deco('Preis je Einheit', hint: 'optional, in €'),
          ),
          const SizedBox(height: 14),

          TextField(
            controller: _note,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: _deco('Notiz', hint: 'Lieferant, Lagerplatz, …'),
          ),
          const SizedBox(height: 20),

          if (!neu) ...[
            _section('Buchungen'),
            if (_movements.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Noch nichts gebucht. Der Bestand ist die Summe der '
                  'Buchungen – fang mit einem Zugang an.',
                  style:
                      TextStyle(fontSize: 12, color: _muted, height: 1.4),
                ),
              )
            else
              ..._movements.map(_movementRow),
          ],
        ],
      ),
      floatingActionButton: _isSaving
          ? null
          : FloatingActionButton.extended(
              // Eigene Kennung: Ohne sie teilt dieser Knopf die
              // Standard-Hero-Kennung mit dem Schwebeknopf des Lagers, und
              // beim Hin- und Herblenden zwischen den beiden stolpert
              // Flutters Hero-Übergang darüber.
              heroTag: 'posten-speichern',
              onPressed: _save,
              backgroundColor: _peach,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.check),
              label: const Text('Speichern'),
            ),
    );
  }

  // ── Bestand und Buchungsknöpfe ─────────────────────────────────

  /// Ab dieser Breite stehen Bestand und Hinweis — und die drei Knöpfe —
  /// nebeneinander.
  static const double _balanceSideBySide = 260;

  Widget _balanceCard() {
    final item = _current!;
    final stand = StockBalance(item: item, quantity: _balance);
    final farbe = stand.isBelowMinimum
        ? _red
        : (stand.isEmpty ? _muted : _green);
    final skala = MediaQuery.textScalerOf(context);

    final zahl = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Bestand',
            style: TextStyle(
                fontSize: 10, color: _muted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(stand.quantityLabel,
            style: TextStyle(
                fontSize: 26, color: farbe, fontWeight: FontWeight.w700)),
      ],
    );

    // Der Hinweis rechts: entweder was fehlt oder was der Bestand wert
    // ist. Beides ist eine Zahl, die man ganz lesen können muss.
    final Widget? hinweis = stand.isBelowMinimum
        ? Text(
            'es fehlen '
            '${StockBalance.formatQuantity(stand.shortfall, item.unit)}',
            style: const TextStyle(
                fontSize: 11, color: _red, fontWeight: FontWeight.w600),
          )
        : (stand.value != null
            ? Text(AppUtils.formatCurrency(stand.value!),
                style: const TextStyle(fontSize: 12, color: _muted))
            : null);

    final zugangKnopf = OutlinedButton.icon(
      onPressed: () => _book(inbound: true),
      icon: const Icon(Icons.add, size: 16, color: _green),
      label: const Text('Zugang',
          style: TextStyle(color: _green, fontSize: 12)),
      style: OutlinedButton.styleFrom(side: const BorderSide(color: _green)),
    );

    final abgangKnopf = OutlinedButton.icon(
      onPressed: () => _book(inbound: false),
      icon: const Icon(Icons.remove, size: 16, color: _peach),
      label: const Text('Abgang',
          style: TextStyle(color: _peach, fontSize: 12)),
      style: OutlinedButton.styleFrom(side: const BorderSide(color: _peach)),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: LayoutBuilder(
          builder: (context, raum) {
            final nebeneinander =
                raum.maxWidth >= skala.scale(_balanceSideBySide);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (nebeneinander)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: zahl),
                      if (hinweis != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: hinweis,
                        ),
                    ],
                  )
                else ...[
                  zahl,
                  if (hinweis != null) ...[
                    const SizedBox(height: 4),
                    hinweis,
                  ],
                ],
                const SizedBox(height: 12),
                if (nebeneinander)
                  Row(
                    children: [
                      Expanded(child: zugangKnopf),
                      const SizedBox(width: 8),
                      Expanded(child: abgangKnopf),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _inventory,
                        icon: const Icon(Icons.fact_check_outlined,
                            size: 20, color: _muted),
                        tooltip: 'Inventur',
                      ),
                    ],
                  )
                else ...[
                  // Untereinander ist Platz für die volle Breite — und
                  // die Inventur bekommt ihre Beschriftung dazu. Ein
                  // Symbol allein sagt nicht, was passiert, wenn man es
                  // drückt.
                  SizedBox(width: double.infinity, child: zugangKnopf),
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: abgangKnopf),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _inventory,
                      icon: const Icon(Icons.fact_check_outlined,
                          size: 16, color: _muted),
                      label: const Text('Inventur',
                          style: TextStyle(color: _muted, fontSize: 12)),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  // ── Eine Buchung ───────────────────────────────────────────────

  /// Ab dieser Breite stehen Grund, Herkunft, Menge und Knopf
  /// nebeneinander. Gemessen wird gegen die Schriftskala: Was bei
  /// gewöhnlicher Schrift reicht, reicht bei doppelter nicht.
  static const double _movementSideBySide = 250;

  Widget _movementRow(StockMovementModel m) {
    final zugang = m.isInbound;
    final farbe = zugang ? _green : _peach;
    final einheit = _current?.unit ?? '';
    final skala = MediaQuery.textScalerOf(context);

    // Die Bausteine stehen einmal da und werden nur anders angeordnet.
    // Zweimal hingeschrieben liefen die beiden Fassungen auseinander,
    // sobald eine von ihnen etwas dazubekommt.
    final pfeil = Icon(zugang ? Icons.north_east : Icons.south_west,
        size: 15, color: farbe);

    final grund = Text(m.reasonLabel,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600));

    // `zeilen` ist null, wo der Text umbrechen darf: gestapelt ist Platz
    // nach unten, nebeneinander nicht. Hier steht, woher die Buchung
    // kommt — „aus Maßnahme · Direktverkauf" halb abgeschnitten sagt
    // nicht, welcher Verkauf es war.
    // Ein Kunde, den es nicht mehr gibt, wird nicht erfunden: dann steht
    // dort nichts, statt einer Kennung, die niemandem etwas sagt.
    final kundenName =
        m.customerId == null ? null : _customerNames[m.customerId];

    Widget herkunft(int? zeilen) => Text(
          [
            AppUtils.formatDate(m.date),
            if (m.isLinked) 'aus Maßnahme',
            if (kundenName != null) 'an $kundenName',
            if (m.note != null) m.note!,
          ].join(' · '),
          style: const TextStyle(fontSize: 10, color: _muted),
          maxLines: zeilen,
          overflow: zeilen == null ? null : TextOverflow.ellipsis,
        );

    final menge = Text(
      '${zugang ? '+' : ''}'
      '${StockBalance.formatQuantity(m.quantity, einheit)}',
      style: TextStyle(
          fontSize: 13, color: farbe, fontWeight: FontWeight.w700),
    );

    final knopf = IconButton(
      onPressed: () => _deleteMovement(m),
      icon: Icon(
        m.isLinked ? Icons.link : Icons.close,
        size: 15,
        color: _muted,
      ),
      visualDensity: VisualDensity.compact,
      tooltip: m.isLinked ? 'Stammt aus einer Maßnahme' : 'Löschen',
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x14ffffff)),
      ),
      // Der Baumeister steht innerhalb des Rahmens: gemessen wird der
      // Platz, den die Zeile wirklich hat, nicht der vor dem Polster.
      child: LayoutBuilder(
        builder: (context, raum) {
          if (raum.maxWidth >= skala.scale(_movementSideBySide)) {
            return Row(
              children: [
                pfeil,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      grund,
                      const SizedBox(height: 1),
                      herkunft(1),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                menge,
                knopf,
              ],
            );
          }

          // Zu eng für eine Zeile: gestapelt steht alles vollständig da.
          // Lieber eine höhere Karte als eine halbe Herkunft.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  pfeil,
                  const SizedBox(width: 10),
                  Expanded(child: grund),
                ],
              ),
              const SizedBox(height: 2),
              herkunft(null),
              Row(
                children: [
                  menge,
                  const Spacer(),
                  knopf,
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
