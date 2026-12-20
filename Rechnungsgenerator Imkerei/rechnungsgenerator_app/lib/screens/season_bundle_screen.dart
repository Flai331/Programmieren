import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/pdf_pack_list_service.dart';
import '../services/print_service.dart';
import '../services/season_alarms.dart';
import '../services/season_service.dart';
import '../services/stock_service.dart';
import '../services/warmer_alarms.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import 'season_task_detail_screen.dart';
import 'stock_item_screen.dart';

/// Eine Gruppe von Saison-Aufgaben in einem Gang: **eine** Packliste für
/// alles, was noch offen ist, darunter die Arbeiten und die Völker.
///
/// Erledigtes fällt von der Liste: Ist der Wabentausch durch, kommen die
/// Mittelwände nicht mehr mit.
class SeasonBundleScreen extends StatefulWidget {
  final SeasonBundleStatus status;

  const SeasonBundleScreen({Key? key, required this.status}) : super(key: key);

  @override
  State<SeasonBundleScreen> createState() => _SeasonBundleScreenState();
}

class _SeasonBundleScreenState extends State<SeasonBundleScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  final _db = DatabaseService();
  final _service = SeasonService();

  late SeasonBundleStatus _status;

  /// Die Posten, die für diesen Durchgang schon im Auto liegen – als
  /// Schlüssel aus [PackListEntry.key].
  ///
  /// Gespeichert und nicht nur im Kopf gehalten: Was eingepackt ist, lässt
  /// sich aus nichts ableiten, und ein Haken, der beim Verlassen des
  /// Bildschirms weg ist, nützt beim Packen am nächsten Abend nichts.
  Set<String> _packed = {};

  /// Lagerbestände, um die Liste dagegen zu halten. Leer, solange nicht
  /// geladen – dann steht die Liste ohne Bestandsangabe da, was besser ist
  /// als ein Platzhalter, der nach Fehlmenge aussieht.
  List<StockBalance> _balances = [];

  bool _changed = false;

  /// Darf die App melden? Steht hier, damit die Stichtagszeile nichts
  /// verspricht, was Android abgeschaltet hat. Anfangs wahr: Ein Hinweis,
  /// der aufblitzt und wieder verschwindet, verunsichert mehr, als er hilft.
  bool _canNotify = true;

  /// Läuft gerade ein Druck? Zwei Dialoge übereinander helfen niemandem.
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    _status = widget.status;
    FeedbackService.logScreenLoad('Saison-Gruppe',
        additionalInfo: _status.bundle.id);
    _loadBalances();
    _loadNotifyState();
    _loadPacked();
  }

  Future<void> _loadPacked() async {
    final haken = await _service.packedKeys(
      scopeId: _status.bundle.id,
      seasonYear: _status.seasonYear(),
    );
    if (!mounted) return;
    setState(() => _packed = haken);
  }

  Future<void> _loadNotifyState() async {
    final darf = await WarmerAlarms().canNotify();
    if (!mounted || darf == _canNotify) return;
    setState(() => _canNotify = darf);
  }

  Future<void> _loadBalances() async {
    final bestaende = await StockService().loadBalances();
    if (!mounted) return;
    setState(() => _balances = bestaende);
  }

  Future<void> _refresh() async {
    // Über den Dienst und nicht selbst zusammengebaut: Sonst fehlten hier
    // die eigenen Schritte, und ein Haken wäre nach dem Neuladen weg.
    final gruppen = await _service.loadBundles();
    if (!mounted) return;
    final vorlauf = _status.previewMonth;
    setState(() {
      for (final g in gruppen) {
        if (g.bundle.id == _status.bundle.id) {
          // Ein Vorlauf bleibt ein Vorlauf: Sonst stünde nach dem ersten
          // Antippen der Stand des vergangenen Durchgangs da.
          _status = vorlauf == null
              ? g
              : SeasonService.asFreshRun(g, vorlauf);
          break;
        }
      }
    });
    await _loadBalances();
    await _loadPacked();
  }

  Future<void> _openTask(SeasonTaskStatus s) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SeasonTaskDetailScreen(status: s)),
    );
    if (changed == true) {
      _changed = true;
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final packliste = _status.packList;
    final abgleich = StockService.coverage(packliste, _balances);
    final fehlt = abgleich.where((c) => c.isShort).toList(growable: false);
    final offeneVoelker = _status.openHives;
    final schritte = _status.chores();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_status.bundle.title),
          actions: [
            IconButton(
              icon: _printing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.print_outlined),
              tooltip: 'Packliste drucken',
              onPressed: _printing ? null : _print,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(_status.bundle.description,
                style: const TextStyle(fontSize: 13, height: 1.4)),
            const SizedBox(height: 12),
            _dayRow(),
            const SizedBox(height: 12),
            if (_status.isPreview) _previewCard() else _progressCard(),
            const SizedBox(height: 20),

            // ── Die eigenen Schritte ──
            // Alles, was zu diesem Gang gehört, aber an keinem Volk hängt.
            _section('Eigene Schritte (${schritte.length})'),
            if (schritte.isEmpty)
              _hint('Noch keine. Trag ein, was du bei diesem Gang sonst noch '
                  'machst – Beuten reinigen, Futter bestellen, Wasserstelle '
                  'einrichten.')
            else
              Card(
                child: Column(
                  children: [for (final c in schritte) _choreRow(c)],
                ),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _editChore(null),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Schritt hinzufügen'),
                style: TextButton.styleFrom(foregroundColor: _peach),
              ),
            ),
            const SizedBox(height: 20),

            // ── Die gemeinsame Packliste ──
            _section('Packliste'),
            if (packliste.isEmpty)
              _hint(_status.isComplete
                  ? 'Nichts mehr offen – es muss nichts mit.'
                  : 'Für die offenen Arbeiten ist kein Material hinterlegt.')
            else ...[
              Text(
                _status.isPreview
                    ? 'Für alle ${_status.tasks.length} Arbeiten an '
                        '${_status.hiveCount} '
                        '${_status.hiveCount == 1 ? "Volk" : "Völkern"}'
                    : 'Für ${_status.openCount} offene '
                        '${_status.openCount == 1 ? "Arbeit" : "Arbeiten"} · '
                        'Erledigtes ist nicht dabei',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [for (final c in abgleich) _packRow(c)],
                ),
              ),
              if (fehlt.isNotEmpty) ...[
                const SizedBox(height: 8),
                _shortfallHint(fehlt),
              ],
            ],
            const SizedBox(height: 20),

            // ── Die Arbeiten der Gruppe ──
            _section('Arbeiten (${_status.tasks.length})'),
            for (final s in _status.tasks) _taskRow(s),
            const SizedBox(height: 20),

            // ── Wo noch etwas fehlt ──
            // Im Vorlauf nicht: „noch offen" wäre dort bei jedem Volk alles,
            // und das steht schon oben.
            if (!_status.isPreview) ...[
              _section('Noch offen je Volk (${offeneVoelker.length})'),
              if (offeneVoelker.isEmpty)
                _hint('Bei allen Völkern ist alles erledigt')
              else
                for (final h in offeneVoelker) _hiveRow(h),
            ],

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _progressCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_status.doneCount} von ${_status.total} Handgriffen',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_status.isComplete) ...[
                    const SizedBox(width: 8),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, size: 16, color: _green),
                        SizedBox(width: 4),
                        Text('abgeschlossen',
                            style: TextStyle(
                                fontSize: 11,
                                color: _green,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${_status.tasks.length} Arbeiten × '
                '${_status.hiveCount} ${_status.hiveCount == 1 ? "Volk" : "Völker"}',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: _status.progress,
                  minHeight: 6,
                  backgroundColor: const Color(0xFF26262c),
                  valueColor: AlwaysStoppedAnimation(
                      _status.isComplete ? _green : _peach),
                ),
              ),
            ],
          ),
        ),
      );

  /// Statt des Fortschritts im Vorlauf: woran man ist und was gilt.
  Widget _previewCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.shopping_basket_outlined,
                      size: 16, color: _peach),
                  const SizedBox(width: 8),
                  Text(
                    'Ab ${AppUtils.monthName(_status.previewMonth!)}',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Das steht noch nicht an – die Liste ist zum Besorgen. '
                'Gerechnet wird mit allen ${_status.hiveCount} '
                '${_status.hiveCount == 1 ? "Volk" : "Völkern"}, weil der '
                'neue Durchgang bei null anfängt; was im letzten Jahr '
                'gemacht wurde, zählt hier nicht.',
                style: const TextStyle(
                    fontSize: 11, color: _muted, height: 1.4),
              ),
            ],
          ),
        ),
      );

  /// Der Stichtag: was dasteht, wie weit es noch ist und wann die Meldung
  /// kommt.
  ///
  /// Ohne gesetzten Tag ein Angebot, keine leere Zeile. Mit Tag die
  /// Uhrzeit der Meldung – und wenn Android die Meldungen abgeschaltet hat,
  /// steht das dort statt eines Versprechens.
  Widget _dayRow() {
    final tag = SeasonService.dayOf(_status.bundle.id);
    final unten = SeasonService.dayDistanceLabel(tag);

    return InkWell(
      onTap: _editDay,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(tag == null ? Icons.event_outlined : Icons.event,
                size: 18, color: tag == null ? _muted : _peach),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tag == null ? 'Stichtag setzen' : tag.label,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tag == null ? _muted : null)),
                  const SizedBox(height: 2),
                  Text(unten,
                      style: const TextStyle(fontSize: 10, color: _muted)),
                  if (tag != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      _canNotify
                          ? 'Meldung am Stichtag um '
                              '${SeasonAlarms.hour} Uhr morgens'
                          : 'Keine Meldung: Die Meldungen der App sind in '
                              'den Android-Einstellungen aus.',
                      style: TextStyle(
                          fontSize: 10,
                          color: _canNotify ? _green : _red),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: _muted),
          ],
        ),
      ),
    );
  }

  /// Den Stichtag setzen oder wegnehmen.
  ///
  /// Steht schon einer, kommt zuerst die Frage, was damit werden soll:
  /// Sonst gäbe es keinen Weg, einen Tag wieder loszuwerden, und die Meldung
  /// bliebe für immer stehen.
  Future<void> _editDay() async {
    final vorhanden = SeasonService.dayOf(_status.bundle.id);
    if (vorhanden != null) {
      final weg = await showDialog<bool>(
        context: context,
        builder: (dialogKontext) => AlertDialog(
          title: Text('Stichtag ${vorhanden.label}'),
          content: const Text('Einen anderen Tag wählen – oder den Stichtag '
              'wegnehmen? Ohne Tag gilt wieder der Zeitraum der Arbeiten, '
              'und es kommt keine Meldung.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogKontext, true),
              child: const Text('Wegnehmen'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogKontext, false),
              child: const Text('Anderen Tag'),
            ),
          ],
        ),
      );
      if (weg == null || !mounted) return;
      if (weg) {
        await _removeDay();
        return;
      }
    }
    await _pickDay(vorhanden);
  }

  /// Den Tag wegnehmen – und mit ihm die Weckzeit.
  Future<void> _removeDay() async {
    await _service.setDay(_status.bundle.id, null);
    await SeasonAlarms().applyDay(_status.bundle);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Der Stichtag ist weg. Es gilt wieder der Zeitraum '
            'der Arbeiten.'),
      ),
    );
  }

  /// Den Tag wählen.
  ///
  /// Über den Datumswähler, aber nur Tag und Monat zählen: Der Gang kommt
  /// jedes Jahr wieder. Das Jahr im Wähler ist darum nur Beiwerk.
  Future<void> _pickDay(YearDay? vorhanden) async {
    final jetzt = DateTime.now();
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: (vorhanden ?? YearDay(month: jetzt.month, day: jetzt.day))
          .inYear(jetzt.year),
      firstDate: DateTime(jetzt.year, 1, 1),
      lastDate: DateTime(jetzt.year, 12, 31),
      helpText: 'Tag und Monat – das Jahr zählt nicht',
    );
    if (gewaehlt == null) return;

    await _service.setDay(
      _status.bundle.id,
      YearDay(month: gewaehlt.month, day: gewaehlt.day),
    );

    // Erst jetzt nach der Erlaubnis fragen und nicht beim Öffnen: Hier ist
    // der Grund sichtbar – genau wie beim Starten einer Wärmeschrank-Uhr.
    var darf = await WarmerAlarms().canNotify();
    if (!darf) darf = await WarmerAlarms().requestPermission();
    await SeasonAlarms().applyDay(_status.bundle);

    if (!mounted) return;
    setState(() => _canNotify = darf);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(darf
            ? 'Steht jetzt im Gang. Am Stichtag kommt um '
                '${SeasonAlarms.hour} Uhr morgens eine Meldung.'
            : 'Steht jetzt im Gang. Eine Meldung kommt nicht: Die '
                'Meldungen der App sind in den Android-Einstellungen aus.'),
      ),
    );
  }

  /// Eine Zeile der eigenen Schritte: Haken, Text, Ändern.
  Widget _choreRow(BundleChoreStatus c) {
    final fertig = c.isDone;

    return CheckboxListTile(
      value: fertig,
      // Auch im Vorlauf abhakbar: „Mittelwände bestellen" macht man
      // gerade dort, und der Haken zählt dann für den kommenden Durchgang.
      onChanged: (_) => _toggleChore(c),
      controlAffinity: ListTileControlAffinity.leading,
      dense: true,
      activeColor: _peach,
      title: Text(
        c.chore.title,
        style: TextStyle(
          fontSize: 13,
          decoration: fertig ? TextDecoration.lineThrough : null,
          color: fertig ? _muted : null,
        ),
      ),
      subtitle: _choreSubtitle(c.chore),
      secondary: IconButton(
        icon: const Icon(Icons.edit_outlined, size: 18, color: _muted),
        tooltip: 'Ändern',
        onPressed: () => _editChore(c.chore),
      ),
    );
  }

  /// Hinweis und Material unter dem Schritt – null, wenn beides fehlt.
  ///
  /// Das Material steht hier und nicht nur in der Packliste: Sonst sähe man
  /// einem Schritt nicht an, dass an ihm etwas hängt, und nähme beim Ändern
  /// aus Versehen eine Zeile weg.
  Widget? _choreSubtitle(BundleChore c) {
    final hinweis = c.hint.trim();
    final material = [
      for (final p in c.items)
        p.quantity == null
            ? p.name
            : '${p.name} ${AppUtils.formatQuantity(p.quantity!, p.unit)}',
    ].join(' · ');

    if (hinweis.isEmpty && material.isEmpty) return null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hinweis.isNotEmpty)
          Text(hinweis, style: const TextStyle(fontSize: 10, color: _muted)),
        if (material.isNotEmpty)
          Text('Mit: $material',
              style: const TextStyle(fontSize: 10, color: _peach)),
      ],
    );
  }

  /// Hakt einen eigenen Schritt ab – für **diesen** Durchgang.
  Future<void> _toggleChore(BundleChoreStatus c) async {
    await _service.toggleChore(
      status: c,
      seasonYear: _status.seasonYear(),
    );
    _changed = true;
    await _refresh();
  }

  /// Einen Schritt anlegen oder ändern; [vorhanden] null heißt: neu.
  Future<void> _editChore(BundleChore? vorhanden) async {
    final titel = TextEditingController(text: vorhanden?.title ?? '');
    final hinweis = TextEditingController(text: vorhanden?.hint ?? '');

    // Je Materialzeile drei Felder. Als eigene Liste und nicht als
    // ChoreItem-Liste: Solange getippt wird, steht in „Menge" eventuell
    // noch kein Wert, aus dem eine Zahl wird.
    final posten = <_ItemFields>[
      for (final p in vorhanden?.items ?? const <ChoreItem>[])
        _ItemFields.from(p),
    ];

    final tat = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title:
              Text(vorhanden == null ? 'Schritt hinzufügen' : 'Schritt ändern'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titel,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Was ist zu tun',
                    hintText: 'z.B. Beuten reinigen',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hinweis,
                  decoration: const InputDecoration(
                    labelText: 'Hinweis (darf leer bleiben)',
                    hintText: 'z.B. mit Soda, nicht mit Essig',
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Material',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _peach)),
                const SizedBox(height: 2),
                const Text(
                  'Kommt mit auf die Packliste, solange der Schritt offen '
                  'ist. Ohne Menge gilt es als Werkzeug und kommt einmal '
                  'mit. Mit der Völkerzahl wird hier nicht gerechnet.',
                  style: TextStyle(fontSize: 10, color: _muted, height: 1.3),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < posten.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          flex: 4,
                          child: TextField(
                            controller: posten[i].name,
                            decoration: const InputDecoration(
                                isDense: true, labelText: 'Posten'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: posten[i].quantity,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                                isDense: true, labelText: 'Menge'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: posten[i].unit,
                            decoration: const InputDecoration(
                                isDense: true, labelText: 'Einheit'),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          color: _muted,
                          tooltip: 'Zeile weg',
                          onPressed: () => setDialogState(() {
                            posten.removeAt(i).dispose();
                          }),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setDialogState(() => posten.add(_ItemFields.leer())),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Material hinzufügen'),
                    style: TextButton.styleFrom(foregroundColor: _peach),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (vorhanden != null)
              TextButton(
                onPressed: () => Navigator.pop(ctx, 'loeschen'),
                child: const Text('Löschen',
                    style: TextStyle(color: Color(0xFFff6b7a))),
              ),
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Abbruch')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, 'speichern'),
                child: const Text('Speichern')),
          ],
        ),
      ),
    );

    final name = titel.text.trim();
    final hinweisText = hinweis.text.trim();
    // Zeilen ohne Namen fallen weg: Eine leere Zeile ist kein Posten.
    final material = [
      for (final f in posten)
        if (f.name.text.trim().isNotEmpty) f,
    ].map((f) => f.werte()).toList(growable: false);
    titel.dispose();
    hinweis.dispose();
    for (final f in posten) {
      f.dispose();
    }

    if (tat == null) return;

    if (tat == 'loeschen' && vorhanden != null) {
      // Die Haken gehen mit – Fremdschlüssel sind aus, siehe
      // DatabaseService.deleteBundleChore.
      await _db.deleteBundleChore(vorhanden.id);
      _changed = true;
      await _refresh();
      return;
    }

    if (name.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ohne Text kein Schritt')),
      );
      return;
    }

    final String kennung;
    if (vorhanden == null) {
      // Ans Ende: die Reihenfolge ist die, in der er sie eingetragen hat.
      final vorhandene = _status.chores();
      final letzte =
          vorhandene.isEmpty ? -1 : vorhandene.last.chore.position;
      kennung = const Uuid().v4();
      await _db.insertBundleChore(BundleChore(
        id: kennung,
        bundleId: _status.bundle.id,
        title: name,
        hint: hinweisText,
        position: letzte + 1,
        createdAt: DateTime.now(),
      ));
    } else {
      kennung = vorhanden.id;
      await _db.updateBundleChore(vorhanden.copyWith(
        title: name,
        hint: hinweisText,
      ));
    }

    // Immer schreiben, auch wenn die Liste leer ist: Sonst bliebe Material
    // stehen, das er gerade weggenommen hat.
    await _service.setChoreItems(kennung, [
      for (final w in material)
        ChoreItem(
          id: const Uuid().v4(),
          choreId: kennung,
          name: w.$1,
          quantity: w.$2,
          unit: w.$3,
        ),
    ]);

    _changed = true;
    await _refresh();
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t,
            style: const TextStyle(
                color: _peach, fontSize: 14, fontWeight: FontWeight.bold)),
      );

  Widget _hint(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Text(text, style: const TextStyle(fontSize: 12, color: _muted)),
      );

  /// Hakt einen Posten der Packliste ab – für **diesen** Durchgang.
  ///
  /// Kein `_changed`: Was im Auto liegt, ändert am Stand der Arbeiten nichts,
  /// und der Bildschirm darunter müsste deswegen nicht neu rechnen.
  Future<void> _togglePack(PackListEntry e, bool abgehakt) async {
    final jetztAbgehakt = await _service.togglePack(
      scopeId: _status.bundle.id,
      itemKey: e.key,
      seasonYear: _status.seasonYear(),
      isPacked: abgehakt,
    );
    if (!mounted) return;
    setState(() {
      if (jetztAbgehakt) {
        _packed.add(e.key);
      } else {
        _packed.remove(e.key);
      }
    });
  }

  /// Die Packliste auf Papier – mit den eigenen Schritten und den
  /// Fehlmengen.
  Future<void> _print() async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      final firmen = await _db.getAllCompanies();
      final doc = await PdfPackListService().build(
        title: _status.bundle.title,
        subtitle: _printSubtitle(),
        coverage: StockService.coverage(_status.packList, _balances),
        chores: _status.chores(),
        packed: _packed,
        company: firmen.isEmpty ? null : firmen.first,
      );
      await PrintService().printDocument(doc,
          name: 'Packliste_${_status.bundle.id}_${_status.seasonYear()}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF-Fehler: $e')),
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  /// Wofür gerechnet wurde – derselbe Satz wie über der Liste im
  /// Bildschirm, damit Papier und Anzeige nicht auseinanderlaufen.
  String _printSubtitle() {
    if (_status.isPreview) {
      return 'Vorlauf ab ${AppUtils.monthName(_status.previewMonth!)} · '
          'für alle ${_status.tasks.length} Arbeiten an '
          '${_status.hiveCount} '
          '${_status.hiveCount == 1 ? "Volk" : "Völkern"}';
    }
    return 'Durchgang ${_status.seasonYear()} · für ${_status.openCount} '
        'offene ${_status.openCount == 1 ? "Arbeit" : "Arbeiten"} · '
        'Erledigtes ist nicht dabei';
  }

  Widget _packRow(StockCoverage c) {
    final e = c.entry;
    final abgehakt = _packed.contains(e.key);

    // Ein Posten, den das Lager nicht führt, bekommt keine Unterzeile:
    // „unbekannt" ist keine Fehlmenge.
    final String? unterzeile;
    if (c.isShort) {
      unterzeile = '${c.stockLabel} · '
          '${AppUtils.formatQuantity(c.missing, c.balance!.unit)} fehlen';
    } else if (!c.isUnknown) {
      unterzeile = c.stockLabel;
    } else {
      unterzeile = null;
    }

    return CheckboxListTile(
      value: abgehakt,
      onChanged: (_) => _togglePack(e, abgehakt),
      controlAffinity: ListTileControlAffinity.leading,
      dense: true,
      activeColor: _peach,
      title: Text(
        e.label,
        style: TextStyle(
          fontSize: 13,
          decoration: abgehakt ? TextDecoration.lineThrough : null,
          color: abgehakt ? _muted : null,
        ),
      ),
      subtitle: unterzeile == null
          ? null
          : Text(unterzeile,
              style:
                  TextStyle(fontSize: 10, color: c.isShort ? _red : _muted)),
      secondary: e.quantityLabel.isEmpty
          ? null
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(e.quantityLabel,
                    style: TextStyle(
                        fontSize: 12,
                        color: c.isShort ? _red : _peach,
                        fontWeight: FontWeight.w600)),
                if (c.isShort)
                  const Icon(Icons.warning_amber_rounded,
                      size: 13, color: _red),
              ],
            ),
    );
  }

  /// Die Fehlmengen zusammen – der Einkaufszettel zu diesem Gang.
  Widget _shortfallHint(List<StockCoverage> fehlt) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _red.withAlpha(20),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _red.withAlpha(110)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Das reicht nicht:',
                style: TextStyle(
                    fontSize: 12, color: _red, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final c in fehlt)
              InkWell(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          StockItemScreen(itemId: c.balance!.item.id),
                    ),
                  );
                  await _loadBalances();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '${c.label}: '
                    '${AppUtils.formatQuantity(c.missing, c.balance!.unit)}',
                    style: const TextStyle(fontSize: 11, height: 1.4),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _taskRow(SeasonTaskStatus s) {
    final fertig = s.isComplete;

    // Im Vorlauf steht hier kein Stand und kein Pfeil: Die Stände sind auf
    // „noch offen" gesetzt, damit die Packliste vollständig ist – sie
    // weiterzugeben wäre eine falsche Zahl, und ein Pfeil, hinter dem sie
    // steht, eine falsche Zusage.
    if (_status.isPreview) {
      return Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.radio_button_unchecked,
              size: 20, color: _muted),
          title: Text(s.task.title, style: const TextStyle(fontSize: 13)),
          subtitle: Text(
            '${AppUtils.monthName(s.task.startMonth)} – '
            '${AppUtils.monthName(s.task.endMonth)}',
            style: const TextStyle(fontSize: 10, color: _muted),
          ),
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        leading: Icon(
          fertig ? Icons.check_circle_outline : Icons.radio_button_unchecked,
          size: 20,
          color: fertig ? _green : _peach,
        ),
        title: Text(s.task.title, style: const TextStyle(fontSize: 13)),
        subtitle: Text(
          fertig
              ? 'Alle ${s.total} Völker erledigt'
              : '${s.openCount} von ${s.total} offen',
          style: TextStyle(fontSize: 10, color: fertig ? _green : _muted),
        ),
        trailing: const Icon(Icons.chevron_right, size: 18, color: _muted),
        onTap: () => _openTask(s),
      ),
    );
  }

  Widget _hiveRow(BundleHiveStatus h) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.hive_outlined, size: 16, color: _muted),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(h.hive.displayLabel,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(h.label,
                      style: const TextStyle(
                          fontSize: 11, color: _muted, height: 1.3)),
                ],
              ),
            ),
            Text('${h.openTasks.length}',
                style: const TextStyle(
                    fontSize: 12, color: _peach, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

/// Die drei Felder einer Materialzeile im Schritt-Dialog.
///
/// Eigene Klasse und kein [ChoreItem]: Beim Tippen steht in „Menge" auch
/// einmal nichts oder ein halbes Komma, und daraus wird erst beim Speichern
/// eine Zahl.
class _ItemFields {
  final TextEditingController name;
  final TextEditingController quantity;
  final TextEditingController unit;

  _ItemFields(this.name, this.quantity, this.unit);

  factory _ItemFields.leer() => _ItemFields(
        TextEditingController(),
        TextEditingController(),
        TextEditingController(),
      );

  factory _ItemFields.from(ChoreItem p) => _ItemFields(
        TextEditingController(text: p.name),
        TextEditingController(
            text: p.quantity == null ? '' : AppUtils.formatNumber(p.quantity!)),
        TextEditingController(text: p.unit),
      );

  /// Name, Menge und Einheit, wie sie gespeichert werden.
  ///
  /// Eine Menge, aus der keine Zahl wird, gilt als keine Menge: Lieber
  /// Werkzeug als eine erfundene Zahl auf der Packliste.
  (String, double?, String) werte() => (
        name.text.trim(),
        AppUtils.parseQuantity(quantity.text.trim()),
        unit.text.trim(),
      );

  void dispose() {
    name.dispose();
    quantity.dispose();
    unit.dispose();
  }
}
