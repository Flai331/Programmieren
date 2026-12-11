import 'package:flutter/material.dart';
import '../services/database_service.dart';
import '../services/season_service.dart';
import '../services/stock_service.dart';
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

  late SeasonBundleStatus _status;

  /// Abgehakte Posten – nur für den laufenden Gang, deshalb nicht
  /// gespeichert. Beim nächsten Öffnen richtet sich die Liste ohnehin neu
  /// nach dem, was dann noch offen ist.
  final Set<String> _packed = {};

  /// Lagerbestände, um die Liste dagegen zu halten. Leer, solange nicht
  /// geladen – dann steht die Liste ohne Bestandsangabe da, was besser ist
  /// als ein Platzhalter, der nach Fehlmenge aussieht.
  List<StockBalance> _balances = [];

  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _status = widget.status;
    FeedbackService.logScreenLoad('Saison-Gruppe',
        additionalInfo: _status.bundle.id);
    _loadBalances();
  }

  Future<void> _loadBalances() async {
    final bestaende = await StockService().loadBalances();
    if (!mounted) return;
    setState(() => _balances = bestaende);
  }

  Future<void> _refresh() async {
    final hives = await _db.getAllHives();
    final actions = await _db.getAllHiveActions();
    final alle = SeasonService.buildStatuses(
      hives: hives,
      actions: actions,
      reference: DateTime.now(),
    );
    final gruppen = SeasonService.buildBundles(alle);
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_status.bundle.title)),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(_status.bundle.description,
                style: const TextStyle(fontSize: 13, height: 1.4)),
            const SizedBox(height: 16),
            if (_status.isPreview) _previewCard() else _progressCard(),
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

  Widget _packRow(StockCoverage c) {
    final e = c.entry;
    final abgehakt = _packed.contains(e.item.name);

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
      onChanged: (v) => setState(() {
        if (v == true) {
          _packed.add(e.item.name);
        } else {
          _packed.remove(e.item.name);
        }
      }),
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
