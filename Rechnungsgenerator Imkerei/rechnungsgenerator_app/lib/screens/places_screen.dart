import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/place_model.dart';
import '../services/name_list_service.dart';
import '../utils/app_utils.dart';
import '../services/place_service.dart';
import '../widgets/dictate_button.dart';
import '../widgets/place_target_picker.dart' show iconForFlow;

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _red = Color(0xFFff6b7a);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Die Orte: wo etwas liegt und wo gearbeitet wird.
///
/// Bis Build 62 war der Lagerort ein Freitext an jedem Eimer — derselbe
/// Keller stand als „Keller", „keller" und „Keller " in der Liste. Hier
/// ist der Ort eine Zeile, und alles, was über ihn gilt, steht an dieser
/// Zeile: die beiden Haken, der Ablauf, die Notiz.
///
/// Die **Platznummer** steht nicht hier, sondern am Eimer: „Keller Regal"
/// ist der Ort, die 1 ist das Fach darin. Sie beginnt in jedem Ort wieder
/// bei 1 und wird immer selbst getippt.
class PlacesScreen extends StatefulWidget {
  const PlacesScreen({super.key});

  @override
  State<PlacesScreen> createState() => _PlacesScreenState();
}

class _PlacesScreenState extends State<PlacesScreen> {
  final PlaceService _dienst = PlaceService();

  List<PlaceModel>? _orte;

  /// Je Ort, wo sein Name noch steht — für die Zeile und das Löschen.
  Map<String, NameUsage> _benutzung = const {};

  /// Was die Umstellung auf Orte gemacht hat, oder null.
  String? _nachlese;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final orte = await _dienst.all();
    final stand = <String, NameUsage>{};
    for (final ort in orte) {
      stand[ort.id] = await _dienst.usage(ort);
    }
    final bericht = await _dienst.migrationReport();
    if (!mounted) return;
    setState(() {
      _orte = orte;
      _benutzung = stand;
      _nachlese = bericht;
    });
  }

  Future<void> _nachleseAbhaken() async {
    await _dienst.clearMigrationReport();
    if (!mounted) return;
    setState(() => _nachlese = null);
  }

  Future<void> _neu() async {
    final fertig = await showDialog<bool>(
      context: context,
      builder: (_) => _OrtDialog(dienst: _dienst),
    );
    if (fertig == true) await _laden();
  }

  Future<void> _aendern(PlaceModel ort) async {
    final fertig = await showDialog<bool>(
      context: context,
      builder: (_) => _OrtDialog(dienst: _dienst, ort: ort),
    );
    if (fertig == true) await _laden();
  }

  Future<void> _reorder(int von, int nach) async {
    final liste = AppUtils.moveItem([...?_orte], von, nach);
    setState(() => _orte = liste);
    await _dienst.reorder(liste);
  }

  @override
  Widget build(BuildContext context) {
    final orte = _orte;
    return Scaffold(
      appBar: AppBar(title: const Text('Orte')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _neu,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Ort'),
      ),
      body: orte == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
              // „Ort" wird mit ihr größer und deckte sonst den letzten Ort zu.
              padding: EdgeInsets.fromLTRB(16, 16, 16, fabPadding(context)),
              children: [
                const Text(
                  'Ein Ort ist, wo etwas liegt („Keller Regal“) oder wo '
                  'gearbeitet wird (Wärmeschrank, Melitherm, Abfüllplatz). '
                  'Beides zusammen geht auch: Was im Wärmeschrank steht, '
                  'liegt dort.',
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Die Nummer des Fachs gehört nicht in den Namen – die '
                  'wird am Eimer getippt und fängt in jedem Ort wieder '
                  'bei 1 an.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                ),
                if (_nachlese != null) ...[
                  const SizedBox(height: 14),
                  _nachleseKarte(_nachlese!),
                ],
                const SizedBox(height: 14),
                if (orte.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Text(
                      'Noch kein Ort. Leg einen an – dann steht er beim '
                      'Einlagern zur Wahl.',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: orte.length,
                    onReorderItem: _reorder,
                    itemBuilder: (ctx, i) => _zeile(i, orte[i]),
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Bienenstände stehen nicht hier: die haben ihre eigene '
                  'Liste unter „Mehr → Bienenstände“.',
                  style: TextStyle(fontSize: 10, color: _muted, height: 1.35),
                ),
              ],
            ),
    );
  }

  Widget _nachleseKarte(String bericht) => Container(
        key: const ValueKey('nachlese'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _peach.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.fact_check_outlined, size: 16, color: _peach),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Aus den alten Lagerorten gemacht',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(bericht,
                style: const TextStyle(
                    fontSize: 11, color: _muted, height: 1.45)),
            const SizedBox(height: 4),
            const Text(
              'Sieh nach, ob die Orte und Fächer stimmen. Was nicht passt, '
              'lässt sich hier umbenennen; die Nummer steht am Eimer.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _nachleseAbhaken,
                child: const Text('Abgehakt'),
              ),
            ),
          ],
        ),
      );

  Widget _zeile(int index, PlaceModel ort) {
    final stand = _benutzung[ort.id] ?? NameUsage.none;

    final hinweise = <String>[
      if (ort.stores) 'hier liegt was',
      if (ort.works) PlaceFlows.label(ort.flow),
      stand.total == 0 ? 'unbenutzt' : stand.phrase,
    ];

    return Container(
      key: ValueKey(ort.id),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(10, 14, 4, 14),
              child: Icon(Icons.drag_handle, size: 18, color: _muted),
            ),
          ),
          Icon(iconForFlow(ort.flow), size: 18, color: _peach),
          Expanded(
            child: InkWell(
              onTap: () => _aendern(ort),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ort.name,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(hinweise.join(' · '),
                        style: const TextStyle(fontSize: 11, color: _peach)),
                    if ((ort.note ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(ort.note!.trim(),
                          style: const TextStyle(
                              fontSize: 10, color: _muted, height: 1.35)),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: Icon(Icons.chevron_right, color: _muted, size: 18),
          ),
        ],
      ),
    );
  }
}

/// Einen Ort anlegen oder ändern.
///
/// Der Name geht über [PlaceService.rename] und zieht an den Eimern,
/// Schildern und Verlaufszeilen mit; die Haken und der Ablauf gehen über
/// [PlaceService.update]. Beides steht nicht hier, sondern dort — eine
/// Regel an einer Stelle.
class _OrtDialog extends StatefulWidget {
  final PlaceService dienst;

  /// Null heißt: ein neuer Ort.
  final PlaceModel? ort;

  const _OrtDialog({required this.dienst, this.ort});

  @override
  State<_OrtDialog> createState() => _OrtDialogState();
}

class _OrtDialogState extends State<_OrtDialog> {
  late final TextEditingController _name;
  late final TextEditingController _notiz;
  late bool _stores;
  late String? _flow;

  String? _problem;
  bool _laeuft = false;

  bool get _neu => widget.ort == null;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.ort?.name ?? '');
    _notiz = TextEditingController(text: widget.ort?.note ?? '');
    _stores = widget.ort?.stores ?? true;
    _flow = widget.ort?.flow;
  }

  @override
  void dispose() {
    _name.dispose();
    _notiz.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    // Ungetrimmt weitergegeben: Die Rand-Leerzeichen schneiden
    // `PlaceService.create` und `rename` ab. Hier noch einmal zu
    // trimmen hieße, dieselbe Regel an zwei Stellen zu haben.
    final name = _name.text;
    setState(() {
      _problem = null;
      _laeuft = true;
    });

    String? problem;
    final ort = widget.ort;
    if (ort == null) {
      problem = await widget.dienst.create(
          name: name, stores: _stores, flow: _flow, note: _notiz.text);
    } else {
      // Erst die Haken, dann der Name: Schlägt das Umbenennen fehl, steht
      // der Ort noch unter dem alten Namen und nichts ist verwaist.
      problem = await widget.dienst
          .update(ort, stores: _stores, flow: _flow, note: _notiz.text);
      problem ??= await widget.dienst.rename(ort, name);
    }

    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _problem = problem;
        _laeuft = false;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  Future<void> _loeschen() async {
    final ort = widget.ort!;
    final stand = await widget.dienst.usage(ort);
    if (!mounted) return;

    final satz = stand.isFree
        ? 'Die Schilder, die darauf zeigen, gehen mit. Was im Verlauf '
            'steht, bleibt stehen: Dass ein Eimer dort stand, bleibt wahr.'
        : 'Hier liegt noch etwas: ${stand.phrase}. Erst wegstellen, dann '
            'löschen.';

    final ja = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('„${ort.name}“ löschen?'),
        content: Text(satz),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          if (stand.isFree)
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Löschen',
                  style: TextStyle(color: _red)),
            ),
        ],
      ),
    );
    if (ja != true || !mounted) return;

    final problem = await widget.dienst.remove(ort);
    if (!mounted) return;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final ort = widget.ort;
    final umbenannt = ort != null && _name.text.trim() != ort.name;

    return AlertDialog(
      title: Text(_neu ? 'Neuer Ort' : 'Ort ändern'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: _neu,
              decoration: _deco('Name', 'z.B. Keller Regal'),
              onChanged: (_) => setState(() => _problem = null),
            ),
            if (umbenannt)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Der neue Name zieht an den Eimern und Schildern mit. '
                  'Heißt schon ein Ort so, werden die beiden '
                  'zusammengelegt.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                ),
              ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _stores,
              activeThumbColor: _peach,
              title: const Text('Hier liegt was',
                  style: TextStyle(fontSize: 13)),
              subtitle: const Text(
                'Der Ort steht beim Eimer zur Wahl',
                style: TextStyle(fontSize: 11, color: _muted),
              ),
              onChanged: (wert) => setState(() {
                _stores = wert;
                _problem = null;
              }),
            ),
            const SizedBox(height: 4),
            const Text('Hier wird gearbeitet',
                style: TextStyle(fontSize: 13)),
            const SizedBox(height: 2),
            Text(
              PlaceFlows.hint(_flow),
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _chip(null, 'nichts'),
                for (final ablauf in PlaceFlows.all)
                  _chip(ablauf, PlaceFlows.label(ablauf)),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notiz,
              maxLines: 2,
              decoration: _deco('Notiz (freiwillig)', null),
            ),
            DictateButton(
              controller: _notiz,
              prompt: 'Notiz zum Ort',
              accent: _peach,
            ),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_problem!,
                    style: const TextStyle(
                        fontSize: 12, color: _red, height: 1.35)),
              ),
          ],
        ),
      ),
      actions: [
        if (!_neu)
          TextButton(
            onPressed: _laeuft ? null : _loeschen,
            child: const Text('Löschen', style: TextStyle(color: _red)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        ElevatedButton(
          onPressed: _laeuft ? null : _speichern,
          style: ElevatedButton.styleFrom(
              backgroundColor: _peach, foregroundColor: Colors.white),
          child: Text(_neu ? 'Anlegen' : 'Speichern'),
        ),
      ],
    );
  }

  Widget _chip(String? ablauf, String text) {
    final an = _flow == ablauf;
    return ChoiceChip(
      selected: an,
      label: Text(text, style: const TextStyle(fontSize: 12)),
      avatar: ablauf == null
          ? null
          : Icon(iconForFlow(ablauf),
              size: 15, color: an ? Colors.white : _muted),
      selectedColor: _peach,
      onSelected: (_) => setState(() {
        _flow = ablauf;
        // Wo gearbeitet und nichts gelagert wird, nimmt der Haken sich
        // selbst weg: ein Eimer steht nie „im Abfüllplatz".
        if (!PlaceFlows.canStore(ablauf)) _stores = false;
        _problem = null;
      }),
    );
  }

  InputDecoration _deco(String label, String? hinweis) => InputDecoration(
        labelText: label,
        hintText: hinweis,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );
}
