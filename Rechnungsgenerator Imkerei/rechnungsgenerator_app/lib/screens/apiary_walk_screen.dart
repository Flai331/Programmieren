import 'package:flutter/material.dart';

import '../models/hive_action_model.dart';
import '../models/hive_model.dart';
import '../services/database_service.dart';
import 'hive_action_edit_screen.dart';
import 'hive_edit_screen.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Am Stand durchgehen: ein Volk nach dem anderen, in der Reihenfolge der
/// Plätze.
///
/// **Die App hakt nichts ab.** Sie blättert nur weiter und zeigt, was an
/// diesem Volk zuletzt eingetragen wurde. Ob etwas einzutragen ist,
/// entscheidet der Imker — ein Haken „durchgegangen" wäre eine Behauptung
/// über Arbeit, die niemand nachgesehen hat.
///
/// Die Reihenfolge kommt von außen, damit Liste, Stand und Durchgang
/// dieselbe zeigen (siehe `HiveOrder`).
class ApiaryWalkScreen extends StatefulWidget {
  final String title;
  final List<HiveModel> hives;

  const ApiaryWalkScreen({
    super.key,
    required this.title,
    required this.hives,
  });

  @override
  State<ApiaryWalkScreen> createState() => _ApiaryWalkScreenState();
}

class _ApiaryWalkScreenState extends State<ApiaryWalkScreen> {
  final _db = DatabaseService();
  final _seiten = PageController();

  /// Die Völker in der Reihenfolge des Durchgangs – mit dem Stand, den sie
  /// beim Öffnen hatten. Wird nach jeder Eingabe neu geladen, damit die
  /// Zeile „zuletzt" stimmt.
  late List<HiveModel> _voelker = widget.hives;

  /// Die jüngsten Maßnahmen je Volk.
  Map<String, List<HiveActionModel>> _eintraege = const {};

  int _index = 0;
  bool _laedt = true;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _seiten.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    final alle = await _db.getAllHives();
    final nachId = {for (final h in alle) h.id: h};

    // Völker, die es nicht mehr gibt, fallen heraus statt mit altem Stand
    // stehenzubleiben.
    final aktuell = <HiveModel>[];
    for (final volk in _voelker) {
      final frisch = nachId[volk.id];
      if (frisch != null) aktuell.add(frisch);
    }

    final proVolk = <String, List<HiveActionModel>>{};
    for (final volk in aktuell) {
      proVolk[volk.id] = await _db.getHiveActions(volk.id);
    }

    if (!mounted) return;
    setState(() {
      _voelker = aktuell;
      _eintraege = proVolk;
      if (_index >= aktuell.length) _index = aktuell.length - 1;
      if (_index < 0) _index = 0;
      _laedt = false;
    });
  }

  void _springen(int ziel) {
    if (ziel < 0 || ziel >= _voelker.length) return;
    _seiten.animateToPage(
      ziel,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _eintragen(HiveModel volk, {String? art}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HiveActionEditScreen(
          hiveId: volk.id,
          hiveLabel: volk.effectiveName,
          initialType: art,
        ),
      ),
    );
    await _laden();
  }

  Future<void> _oeffnen(HiveModel volk) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HiveEditScreen(hiveId: volk.id)),
    );
    await _laden();
  }

  /// „heute", „gestern", „vor 5 Tagen".
  String _wannher(DateTime datum) {
    final heute = DateUtils.dateOnly(DateTime.now());
    final tage = heute.difference(DateUtils.dateOnly(datum)).inDays;
    if (tage <= 0) return 'heute';
    if (tage == 1) return 'gestern';
    if (tage < 7) return 'vor $tage Tagen';
    if (tage < 70) return 'vor ${(tage / 7).round()} Wochen';
    return 'vor ${(tage / 30).round()} Monaten';
  }

  @override
  Widget build(BuildContext context) {
    if (_laedt) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_voelker.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Hier steht kein Volk mehr, das durchzugehen wäre.',
              style: TextStyle(fontSize: 13, color: _muted),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final letzter = _index >= _voelker.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(30),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Text('${_index + 1} von ${_voelker.length}',
                    style: const TextStyle(fontSize: 12, color: _muted)),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (_index + 1) / _voelker.length,
                      minHeight: 4,
                      backgroundColor: _line,
                      valueColor:
                          const AlwaysStoppedAnimation<Color>(_peach),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: PageView.builder(
        controller: _seiten,
        itemCount: _voelker.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => _seite(_voelker[i]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _index == 0 ? null : () => _springen(_index - 1),
                  icon: const Icon(Icons.chevron_left, size: 18),
                  label: const Text('Zurück'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _peach),
                  onPressed: letzter
                      ? () => Navigator.pop(context)
                      : () => _springen(_index + 1),
                  icon: Icon(letzter ? Icons.check : Icons.chevron_right,
                      size: 18),
                  label: Text(letzter ? 'Fertig' : 'Weiter'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _seite(HiveModel volk) {
    final liste = _eintraege[volk.id] ?? const <HiveActionModel>[];
    final letzten = liste.take(3).toList(growable: false);
    final platz = (volk.position ?? '').trim();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: _peach.withAlpha(38),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _peach),
                    ),
                    alignment: Alignment.center,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        volk.number?.toString() ?? '–',
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: _peach),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(volk.effectiveName,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        if (platz.isNotEmpty)
                          Text(platz,
                              style: const TextStyle(
                                  fontSize: 12, color: _muted)),
                        if (volk.kind case final art?)
                          Text(HiveKinds.labelOf(art),
                              style: const TextStyle(
                                  fontSize: 12, color: _muted)),
                        if (volk.queenYear != null)
                          Text(
                            'Königin ${volk.queenYear}'
                            '${(volk.queenOrigin ?? "").isNotEmpty ? " · ${volk.queenOrigin}" : ""}',
                            style: const TextStyle(
                                fontSize: 12, color: _muted),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              if ((volk.notes ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(volk.notes!.trim(),
                    style: const TextStyle(fontSize: 12, height: 1.4)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('Zuletzt eingetragen',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        if (letzten.isEmpty)
          const Text('Noch nichts.',
              style: TextStyle(fontSize: 12, color: _muted))
        else
          for (final a in letzten)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(a.typeLabel,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  Text(_wannher(a.date),
                      style:
                          const TextStyle(fontSize: 12, color: _muted)),
                ],
              ),
            ),
        const SizedBox(height: 16),
        const Text('Eintragen',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final art in const [
              HiveActionTypes.inspection,
              HiveActionTypes.swarm,
              HiveActionTypes.feeding,
              HiveActionTypes.varroa,
            ])
              ActionChip(
                avatar: const Icon(Icons.add, size: 16),
                label: Text(HiveActionTypes.labelOf(art)),
                onPressed: () => _eintragen(volk, art: art),
              ),
            ActionChip(
              avatar: const Icon(Icons.more_horiz, size: 16),
              label: const Text('Andere'),
              onPressed: () => _eintragen(volk),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _oeffnen(volk),
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Volk öffnen'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Nichts wird abgehakt: Weiter heißt nur „nächstes Volk“.',
          style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
        ),
      ],
    );
  }
}
