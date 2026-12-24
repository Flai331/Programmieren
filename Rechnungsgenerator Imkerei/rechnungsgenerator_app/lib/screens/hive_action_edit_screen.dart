import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/database_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../utils/photo_storage.dart';
import '../widgets/dictate_button.dart';
import '../widgets/name_picker.dart';
import '../widgets/photo_viewer.dart';
import 'honey_bucket_new_screen.dart';
import 'stock_item_screen.dart';

/// Maßnahme an einem Volk erfassen oder bearbeiten.
class HiveActionEditScreen extends StatefulWidget {
  final String hiveId;
  final String hiveLabel;

  /// Null = neue Maßnahme.
  final String? actionId;

  /// Vorauswahl des Typs beim Anlegen (Schnellzugriff aus der Timeline).
  final String? initialType;

  /// Id der Saison-Aufgabe, die mit dieser Maßnahme erledigt wird.
  /// Gesetzt, wenn die Erfassung aus der Saison-Ansicht heraus startet.
  final String? seasonTask;

  const HiveActionEditScreen({
    super.key,
    required this.hiveId,
    required this.hiveLabel,
    this.actionId,
    this.initialType,
    this.seasonTask,
  });

  @override
  State<HiveActionEditScreen> createState() => _HiveActionEditScreenState();
}

class _HiveActionEditScreenState extends State<HiveActionEditScreen> {
  final _db = DatabaseService();
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);

  final _note = TextEditingController();
  final _broodFrames = TextEditingController();
  final _beeFrames = TextEditingController();
  final _amount = TextEditingController();
  final _unit = TextEditingController();
  final _treatment = TextEditingController();
  final _framesTaken = TextEditingController();

  String _type = HiveActionTypes.inspection;
  DateTime _date = DateTime.now();
  int? _temper;
  bool _queenSeen = false;
  bool _swarmCells = false;

  /// Welcher Schritt an der Königin – `null`, solange nichts gewählt ist.
  String? _queenStep;

  /// Die Ablegerart – nur bei „Ableger gebildet". Null heißt „nicht gesagt",
  /// und das bleibt es auch: Eine Art zu raten wäre schlimmer als keine.
  String? _nucleusKind;

  /// Jahrgang und Herkunft der neuen Königin, wenn eine zugesetzt wurde.
  ///
  /// Stehen hier und nicht nur am Volk, weil der Imker sie beim Zusetzen
  /// zur Hand hat. Beim Speichern ziehen sie ans Volk nach – dort führt die
  /// App die Königin, die jetzt drinsitzt.
  final _newQueenYear = TextEditingController();
  final _newQueenOrigin = TextEditingController();

  /// Dateinamen in der App-Ablage
  List<String> _photos = [];

  /// Beim Bearbeiten entfernte Fotos – erst beim Speichern wirklich löschen.
  final List<String> _removedPhotos = [];

  /// Zugeordnete Saison-Aufgabe (beim Bearbeiten aus dem Datensatz).
  String? _seasonTask;

  HiveActionModel? _current;
  bool _loading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Maßnahme');
    _init();
  }

  Future<void> _init() async {
    try {
      if (widget.actionId != null) {
        _current = await _db.getHiveAction(widget.actionId!);
        if (_current != null) _populate(_current!);
      } else {
        _seasonTask = widget.seasonTask;
        final aufgabe = _seasonTask == null
            ? null
            : SeasonCatalog.byId(_seasonTask!);
        _type = widget.initialType ??
            aufgabe?.actionType ??
            HiveActionTypes.inspection;
        _unit.text = HiveActionTypes.defaultUnitOf(_type);
      }
    } catch (e) {
      _snack('Fehler beim Laden: $e', err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _populate(HiveActionModel a) {
    _type = a.type;
    _date = a.date;
    _note.text = a.note ?? '';
    _broodFrames.text = a.broodFrames?.toString() ?? '';
    _beeFrames.text = a.beeFrames?.toString() ?? '';
    _amount.text = a.amount == null
        ? ''
        : AppUtils.formatNumber(a.amount!);
    _unit.text = a.unit ?? HiveActionTypes.defaultUnitOf(a.type);
    _treatment.text = a.treatment ?? '';
    _queenStep = a.queenStep;
    _framesTaken.text = a.framesTaken?.toString() ?? '';
    _nucleusKind = a.nucleusKind;
    _temper = a.temper;
    _queenSeen = a.queenSeen ?? false;
    _swarmCells = a.swarmCells ?? false;
    _photos = List.of(a.photoPaths);
    _seasonTask = a.seasonTask;
  }

  String? _nullable(String s) => s.trim().isEmpty ? null : s.trim();

  HiveActionModel _buildModel() {
    final metrics = HiveActionTypes.hasColonyMetrics(_type);
    final withAmount = HiveActionTypes.hasAmount(_type);
    final withTreatment = HiveActionTypes.hasTreatment(_type);
    final withQueenStep = HiveActionTypes.hasQueenStep(_type);
    final withFrames = HiveActionTypes.hasFramesTaken(_type);
    return HiveActionModel(
      id: _current?.id ?? const Uuid().v4(),
      hiveId: widget.hiveId,
      date: _date,
      type: _type,
      note: _nullable(_note.text),
      // Nur Felder speichern, die zum gewählten Typ gehören – sonst bleiben
      // beim Typwechsel Werte des vorherigen Typs am Datensatz hängen.
      broodFrames: metrics ? int.tryParse(_broodFrames.text) : null,
      beeFrames: metrics ? int.tryParse(_beeFrames.text) : null,
      temper: metrics ? _temper : null,
      queenSeen: metrics ? _queenSeen : null,
      swarmCells: metrics ? _swarmCells : null,
      amount: withAmount ? AppUtils.parseNumber(_amount.text) : null,
      unit: withAmount ? _nullable(_unit.text) : null,
      treatment: withTreatment ? _nullable(_treatment.text) : null,
      queenStep: withQueenStep ? _queenStep : null,
      framesTaken: withFrames ? int.tryParse(_framesTaken.text) : null,
      nucleusKind: withFrames ? _nucleusKind : null,
      // Der Verweis auf den Ableger wird hier nicht gewählt, sondern
      // weitergetragen: Er ist beim Bilden entstanden. Nur wer die Maßnahme
      // auf eine andere Art umstellt, verliert ihn – dann ist es keine
      // Ablegerbildung mehr.
      targetHiveId: withFrames ? _current?.targetHiveId : null,
      photoPaths: _photos,
      seasonTask: _seasonTask,
      createdAt: _current?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final action = _buildModel();
      if (_current == null) {
        await _db.insertHiveAction(action);
      } else {
        await _db.updateHiveAction(action);
      }
      // Erst nach erfolgreichem Speichern die entfernten Fotos löschen.
      for (final name in _removedPhotos) {
        await PhotoStorage.delete(name);
      }
      FeedbackService.logUserAction('Maßnahme gespeichert',
          context: {'typ': _type});
      if (!mounted) return;
      _snack('✓ Maßnahme gespeichert');

      // Sitzt jetzt eine andere Königin im Volk, zieht das Volk nach.
      await _offerQueenUpdate(action);
      if (!mounted) return;

      // Erst speichern, dann das Lager anbieten. Nie automatisch buchen:
      // Was ins Lager geht, entscheidet der Imker.
      if (action.type == HiveActionTypes.harvest) {
        await _offerBucket(action);
      } else {
        await _offerStockBooking(action);
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'HiveActionEdit._save');
      _snack('Fehler: $e', err: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Anschluss ans Volk ─────────────────────────────────────────

  /// Nach einem Zusetzen oder Umweiseln anbieten, Jahrgang und Herkunft
  /// ans Volk zu schreiben.
  ///
  /// **Mit Rückfrage und nicht von allein:** Am Volk steht die Königin, mit
  /// der man rechnet – wer die ändert, soll es gesehen haben. Angeboten
  /// wird nur, was sich wirklich ändert; sonst käme eine Frage ohne Anlass.
  ///
  /// Nur beim Anlegen, wie beim Eimer nach der Ernte: Wer eine alte
  /// Maßnahme korrigiert, will nicht die heutige Königin überschreiben.
  Future<void> _offerQueenUpdate(HiveActionModel action) async {
    if (_current != null) return;
    if (!QueenSteps.bringsNewQueen(action.queenStep)) return;

    final jahr = int.tryParse(_newQueenYear.text.trim());
    final herkunft = _nullable(_newQueenOrigin.text);
    if (jahr == null && herkunft == null) return;

    final volk = await _db.getHive(widget.hiveId);
    if (volk == null || !mounted) return;

    // Steht es schon so da, gibt es nichts nachzuziehen.
    final neuesJahr = jahr ?? volk.queenYear;
    final neueHerkunft = herkunft ?? volk.queenOrigin;
    if (neuesJahr == volk.queenYear && neueHerkunft == volk.queenOrigin) {
      return;
    }

    final teile = <String>[
      if (jahr != null) 'Jahrgang $jahr',
      ?herkunft,
    ];

    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Königin am Volk nachziehen?'),
        content: Text(
          'Am Volk steht ${_queenHeute(volk)}. Soll dort künftig '
          '${teile.join(' · ')} stehen?',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Nein, so lassen'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _peach,
              foregroundColor: Colors.white,
            ),
            child: const Text('Nachziehen'),
          ),
        ],
      ),
    );

    if (ja != true) return;
    await _db.updateHive(volk.copyWith(
      queenYear: neuesJahr,
      queenOrigin: neueHerkunft,
      updatedAt: DateTime.now(),
    ));
    if (mounted) _snack('✓ Königin am Volk nachgezogen');
  }

  /// Wie die Königin am Volk heute dasteht – für die Rückfrage.
  String _queenHeute(HiveModel volk) {
    final teile = <String>[
      if (volk.queenYear != null) 'Jahrgang ${volk.queenYear}',
      if ((volk.queenOrigin ?? '').isNotEmpty) volk.queenOrigin!,
    ];
    return teile.isEmpty ? 'keine Königin' : teile.join(' · ');
  }

  // ── Anschluss ans Lager ────────────────────────────────────────

  /// Nach einer Ernte anbieten, den Honig als Eimer anzulegen.
  ///
  /// Nur beim Anlegen, nicht beim Bearbeiten: Wer eine alte Ernte
  /// nachträglich korrigiert, will nicht jedes Mal nach einem Eimer
  /// gefragt werden.
  Future<void> _offerBucket(HiveActionModel action) async {
    if (_current != null) return;
    final kg = action.amount;
    if (kg == null || kg <= 0) return;

    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eimer anlegen?'),
        content: Text(
          '${AppUtils.formatNumber(kg)} kg geerntet. Soll daraus ein Eimer '
          'im Honiglager werden? Die App vergibt dann einen Code zum '
          'Aufschreiben und führt Zustand und Lagerplatz mit.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Nein')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Eimer anlegen'),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;

    await Navigator.of(context).push<HoneyBucketModel>(
      MaterialPageRoute(
        builder: (_) => HoneyBucketNewScreen(
          // Menge und Datum stehen in der Maßnahme; die Sorte wählt der
          // Imker, denn die Maßnahme führt sie nicht.
          initialKg: kg,
          initialDate: action.date,
        ),
      ),
    );
  }

  /// Nach einer Fütterung oder Behandlung anbieten, das Material
  /// abzubuchen – oder eine geänderte Menge nachzuziehen.
  Future<void> _offerStockBooking(HiveActionModel action) async {
    final vorschlag = await StockService().suggestBooking(action);
    if (!mounted) return;
    if (vorschlag == null) {
      // Kein Vorschlag. Liegt es daran, dass die Warengruppe im Lager noch
      // gar nicht geführt wird, soll das gesagt werden – sonst sieht es
      // aus, als könne die App es nicht.
      await _hintMissingStockItem(action);
      return;
    }

    var ziel = vorschlag.preselected ?? vorschlag.candidates.first;
    final menge = vorschlag.quantity;

    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(vorschlag.isUpdate
              ? 'Buchung nachziehen?'
              : 'Ins Lager buchen?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vorschlag.isUpdate
                      ? 'Diese Maßnahme ist schon gebucht, aber mit einer '
                          'anderen Menge. Soll die Buchung auf '
                          '${AppUtils.formatQuantity(menge.abs(), ziel.unit)} '
                          'geändert werden?'
                      : '${action.typeLabel}: '
                          '${AppUtils.formatQuantity(menge.abs(), ziel.unit)} '
                          '${menge < 0 ? 'abbuchen' : 'zubuchen'}?',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 14),
                if (vorschlag.candidates.length > 1) ...[
                  const Text('Von welchem Posten?',
                      style: TextStyle(fontSize: 11, color: _muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final k in vorschlag.candidates)
                        ChoiceChip(
                          label: Text('${k.name} · ${k.quantityLabel}',
                              style: const TextStyle(fontSize: 11)),
                          selected: ziel.item.id == k.item.id,
                          onSelected: (_) => setLocal(() => ziel = k),
                          selectedColor: _peach.withAlpha(51),
                        ),
                    ],
                  ),
                ] else
                  Text('${ziel.name} · ${ziel.quantityLabel} im Lager',
                      style: const TextStyle(fontSize: 11, color: _muted)),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Nicht buchen')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
              child: Text(vorschlag.isUpdate ? 'Ändern' : 'Buchen'),
            ),
          ],
        ),
      ),
    );
    if (ja != true) return;

    try {
      await StockService().bookFromAction(
          action: action, itemId: ziel.item.id, quantity: menge);
      if (!mounted) return;
      _snack('✓ ${ziel.name}: '
          '${AppUtils.formatQuantity(menge, ziel.unit)}');
    } catch (e) {
      _snack('Lagerbuchung fehlgeschlagen: $e', err: true);
    }
  }

  /// Hinweis, wenn zu dieser Maßnahme kein Lagerposten passt.
  ///
  /// Nur beim Anlegen und nur, wenn eine Menge erfasst wurde: Sonst ist das
  /// Ausbleiben eines Vorschlags richtig und braucht keine Erklärung.
  Future<void> _hintMissingStockItem(HiveActionModel action) async {
    if (_current != null) return;
    final menge = action.amount;
    if (menge == null || menge <= 0) return;
    final kategorie = StockCategories.forActionType(action.type);
    if (kategorie == null) return;

    final alle = await StockService().loadBalances();
    if (!mounted) return;
    final gibtEs = alle.any((b) => b.item.category == kategorie);
    // Es gibt Posten – dann war das Ausbleiben ein anderer Grund
    // (schon gebucht, Menge unverändert) und braucht kein Wort.
    if (gibtEs) return;

    final anlegen = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Noch kein Posten im Lager'),
        content: Text(
          'Für ${action.typeLabel} führt das Lager noch keinen Posten in '
          'der Warengruppe „${StockCategories.labelOf(kategorie)}“. '
          'Mit einem Posten bucht die App den Verbrauch künftig gleich '
          'beim Speichern mit.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Später')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Posten anlegen'),
          ),
        ],
      ),
    );
    if (anlegen != true || !mounted) return;

    final erstellt = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StockItemScreen(initialCategory: kategorie),
      ),
    );
    if (erstellt != true || !mounted) return;
    // Jetzt gibt es einen Posten – also doch noch fragen, ob gebucht wird.
    await _offerStockBooking(action);
  }

  Future<void> _delete() async {
    if (_current == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Maßnahme löschen'),
        content: Text(
            '„${_current!.typeLabel}“ vom ${AppUtils.formatDate(_current!.date)} wirklich löschen?'),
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
      await _db.deleteHiveAction(_current!.id);
      for (final name in _current!.photoPaths) {
        await PhotoStorage.delete(name);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Datum der Maßnahme',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (picked == null) return;
      final name = await PhotoStorage.save(picked.path);
      if (mounted) setState(() => _photos = [..._photos, name]);
    } catch (e) {
      _snack('Foto konnte nicht übernommen werden: $e', err: true);
    }
  }

  void _showPhotoSourceChooser() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: _peach),
              title: const Text('Foto aufnehmen'),
              onTap: () {
                Navigator.pop(ctx);
                _addPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _peach),
              title: const Text('Aus Galerie wählen'),
              onTap: () {
                Navigator.pop(ctx);
                _addPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _removePhoto(String name) {
    setState(() {
      _photos = _photos.where((p) => p != name).toList();
      _removedPhotos.add(name);
    });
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
        appBar: AppBar(title: const Text('Maßnahme')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final metrics = HiveActionTypes.hasColonyMetrics(_type);
    final withAmount = HiveActionTypes.hasAmount(_type);
    final withTreatment = HiveActionTypes.hasTreatment(_type);
    final withQueenStep = HiveActionTypes.hasQueenStep(_type);
    final withFrames = HiveActionTypes.hasFramesTaken(_type);

    return Scaffold(
      appBar: AppBar(
        title: Text(_current == null ? 'Neue Maßnahme' : 'Maßnahme'),
        actions: [
          if (_current != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFff6b7a)),
              tooltip: 'Löschen',
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.hiveLabel,
              style: const TextStyle(fontSize: 12, color: _muted)),
          if (SeasonCatalog.byId(_seasonTask ?? '') case final aufgabe?) ...[
            const SizedBox(height: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: _peach.withAlpha(30),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _peach),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_available_outlined,
                      size: 15, color: _peach),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Saison: ${aufgabe.title}',
                        style: const TextStyle(
                            fontSize: 11,
                            color: _peach,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),

          _section('Art der Maßnahme'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in HiveActionTypes.all)
                ChoiceChip(
                  label: Text(HiveActionTypes.labelOf(t)),
                  selected: _type == t,
                  onSelected: (_) => setState(() {
                    _type = t;
                    // Einheit passend zum neuen Typ vorbelegen, sofern der
                    // Nutzer noch keine eigene eingetragen hat.
                    final vorschlag = HiveActionTypes.defaultUnitOf(t);
                    if (_unit.text.isEmpty ||
                        HiveActionTypes.all.any((andere) =>
                            HiveActionTypes.defaultUnitOf(andere) ==
                            _unit.text)) {
                      _unit.text = vorschlag;
                    }
                  }),
                  selectedColor: _peach,
                  labelStyle: TextStyle(
                    color: _type == t ? Colors.white : null,
                    fontWeight: _type == t ? FontWeight.w600 : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          _section('Datum'),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_outlined,
                size: 16, color: _peach),
            label: Text(AppUtils.formatDate(_date),
                style: const TextStyle(color: _peach)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _peach),
              minimumSize: const Size.fromHeight(44),
            ),
          ),
          const SizedBox(height: 16),

          // ── Kennzahlen (Durchsicht / Schwarmkontrolle) ──
          if (metrics) ...[
            _section('Zustand'),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _broodFrames,
                  keyboardType: TextInputType.number,
                  decoration: _deco('Brutwaben'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _beeFrames,
                  keyboardType: TextInputType.number,
                  decoration: _deco('Waben besetzt'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            const Text('Sanftmut',
                style: TextStyle(fontSize: 12, color: _muted)),
            const SizedBox(height: 4),
            // Die fünf Stufen brechen um, und die Erklärung steht darunter
            // statt daneben: In einer Zeile verdrängten sich Chips und
            // Satz gegenseitig, sobald die Systemschrift größer wurde.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 1; i <= 5; i++)
                  ChoiceChip(
                    label: Text('$i'),
                    selected: _temper == i,
                    onSelected: (sel) =>
                        setState(() => _temper = sel ? i : null),
                    selectedColor: _peach,
                    labelStyle: TextStyle(
                      color: _temper == i ? Colors.white : null,
                      fontWeight: _temper == i ? FontWeight.w600 : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Align(
              alignment: Alignment.centerRight,
              child: Text('1 = stechlustig · 5 = sanft',
                  style: TextStyle(fontSize: 10, color: _muted)),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              value: _queenSeen,
              onChanged: (v) => setState(() => _queenSeen = v ?? false),
              title: const Text('Königin gesehen'),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              activeColor: _peach,
            ),
            CheckboxListTile(
              value: _swarmCells,
              onChanged: (v) => setState(() => _swarmCells = v ?? false),
              title: const Text('Schwarmzellen gefunden'),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              activeColor: _peach,
            ),
            const SizedBox(height: 16),
          ],

          // ── Mittel (Varroabehandlung) ──
          if (withTreatment) ...[
            _section('Mittel'),
            NamePickerField(
              feld: NameFields.treatment,
              wert: _treatment.text,
              decoration: _deco('Präparat', hint: 'z.B. Ameisensäure 60%'),
              onChanged: (wert) =>
                  setState(() => _treatment.text = wert ?? ''),
            ),
            const SizedBox(height: 16),
          ],

          // ── Königin ──
          if (withQueenStep) ...[
            _section('Was ist passiert'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final schritt in QueenSteps.all)
                  ChoiceChip(
                    label: Text(QueenSteps.labelOf(schritt)),
                    selected: _queenStep == schritt,
                    // Nochmal antippen nimmt die Wahl zurück: Ohne das
                    // ließe sich ein versehentlich gesetzter Schritt nur
                    // noch gegen einen anderen tauschen.
                    onSelected: (sel) => setState(
                        () => _queenStep = sel ? schritt : null),
                    selectedColor: _peach,
                    labelStyle: TextStyle(
                      color: _queenStep == schritt ? Colors.white : null,
                      fontWeight:
                          _queenStep == schritt ? FontWeight.w600 : null,
                    ),
                  ),
              ],
            ),

            // Jahrgang und Herkunft nur dann, wenn eine neue Königin
            // dazukommt. Bei „begattet" oder „gezeichnet" sitzt dieselbe
            // Königin schon im Volk – da wären die Felder eine Frage ohne
            // Anlass.
            if (QueenSteps.bringsNewQueen(_queenStep)) ...[
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _newQueenYear,
                    keyboardType: TextInputType.number,
                    decoration: _deco('Jahrgang'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: NamePickerField(
                    feld: NameFields.queenOrigin,
                    wert: _newQueenOrigin.text,
                    decoration:
                        _deco('Herkunft', hint: 'z.B. Eigenzucht'),
                    onChanged: (wert) =>
                        setState(() => _newQueenOrigin.text = wert ?? ''),
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              const Text(
                'Beim Speichern fragt die App, ob das ans Volk soll. Dort '
                'steht die Königin, mit der du rechnest.',
                style: TextStyle(fontSize: 11, color: _muted),
              ),
            ],
            const SizedBox(height: 16),
          ],

          // ── Waben und Art (Ableger gebildet) ──
          if (withFrames) ...[
            _section('Ableger'),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final art in NucleusKinds.all)
                  ChoiceChip(
                    label: Text(NucleusKinds.labelOf(art),
                        style: TextStyle(
                          fontSize: 12,
                          color: _nucleusKind == art ? Colors.white : null,
                          fontWeight:
                              _nucleusKind == art ? FontWeight.w600 : null,
                        )),
                    selected: _nucleusKind == art,
                    onSelected: (sel) =>
                        setState(() => _nucleusKind = sel ? art : null),
                    selectedColor: _peach,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _framesTaken,
              keyboardType: TextInputType.number,
              decoration: _deco('Waben aus dem Muttervolk',
                  hint: 'wenn du es weißt'),
            ),
            const SizedBox(height: 4),
            const Text(
              'Wie weit du dieses Volk geschwächt hast. Das Volk, das '
              'daraus entstand, steht am Volk unter „Abstammung“.',
              style: TextStyle(fontSize: 11, color: _muted),
            ),
            const SizedBox(height: 16),
          ],

          // ── Menge (Fütterung / Ernte / Behandlung) ──
          if (withAmount) ...[
            _section('Menge'),
            Row(children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: _deco('Menge', hint: 'z.B. 12,5'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _unit,
                  decoration: _deco('Einheit'),
                ),
              ),
            ]),
            const SizedBox(height: 16),
          ],

          _section('Notiz'),
          TextField(
            controller: _note,
            decoration: _deco('Beobachtungen', hint: 'Frei eintragen'),
            maxLines: 4,
            minLines: 2,
          ),
          DictateButton(
            controller: _note,
            prompt: 'Beobachtungen zur Maßnahme',
            accent: _peach,
          ),
          const SizedBox(height: 16),

          _section('Fotos'),
          _buildPhotoStrip(),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Speichern'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _peach,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildPhotoStrip() {
    return FutureBuilder<List<String>>(
      future: PhotoStorage.resolveAll(_photos),
      builder: (ctx, snap) {
        final paths = snap.data ?? const <String>[];
        return SizedBox(
          height: 88,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var i = 0; i < paths.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Stack(
                    children: [
                      // Antippen macht das Bild groß auf – auf 88
                      // Punkten sieht man, *dass* etwas da ist, nicht
                      // *was*. Das Kreuz liegt darüber und greift
                      // zuerst, so bleibt das Wegnehmen erreichbar.
                      InkWell(
                        onTap: () => showPhotos(context, paths,
                            startIndex: i),
                        borderRadius: BorderRadius.circular(8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(paths[i]),
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 88,
                              height: 88,
                              color: const Color(0xFF18181c),
                              child: const Icon(Icons.broken_image_outlined,
                                  color: _muted),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: GestureDetector(
                          onTap: () => _removePhoto(_photos[i]),
                          child: Container(
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            padding: const EdgeInsets.all(2),
                            child: const Icon(Icons.close,
                                size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              GestureDetector(
                onTap: _showPhotoSourceChooser,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _peach),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: _peach),
                      SizedBox(height: 4),
                      Text('Foto',
                          style: TextStyle(fontSize: 10, color: _peach)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _note.dispose();
    _broodFrames.dispose();
    _beeFrames.dispose();
    _amount.dispose();
    _unit.dispose();
    _treatment.dispose();
    _framesTaken.dispose();
    _newQueenYear.dispose();
    _newQueenOrigin.dispose();
    super.dispose();
  }
}
