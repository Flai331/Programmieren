import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/apiary_model.dart';
import '../services/apiary_service.dart';
import '../services/name_list_service.dart';
import '../widgets/dictate_button.dart';
import 'apiary_screen.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _red = Color(0xFFff6b7a);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Die Bienenstände: wo die Völker stehen.
///
/// Bis Build 81 war der Stand ein Freitext an jedem Volk — derselbe Stand
/// stand als „Hausstand", „hausstand" und „Hausstand " in der Auswahl, und
/// wo er liegt, wem das Land gehört und wie man hinkommt, stand nirgends.
/// Hier ist der Stand eine Zeile, und alles, was über ihn gilt, steht an
/// dieser Zeile.
///
/// Der **Aufstellungsort** steht nicht hier, sondern am Volk: „Hausstand"
/// ist der Stand, „Reihe 2" der Platz darauf. Die Nummer eines Volkes zählt
/// je Aufstellungsort und beginnt dort wieder bei 1.
class ApiariesScreen extends StatefulWidget {
  const ApiariesScreen({super.key});

  @override
  State<ApiariesScreen> createState() => _ApiariesScreenState();
}

class _ApiariesScreenState extends State<ApiariesScreen> {
  final ApiaryService _dienst = ApiaryService();

  List<ApiaryModel>? _staende;

  /// Je Stand, wo sein Name noch steht — für die Zeile und das Löschen.
  Map<String, NameUsage> _benutzung = const {};

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final staende = await _dienst.all();
    final stand = <String, NameUsage>{};
    for (final s in staende) {
      stand[s.id] = await _dienst.usage(s);
    }
    if (!mounted) return;
    setState(() {
      _staende = staende;
      _benutzung = stand;
    });
  }

  Future<void> _neu() async {
    final fertig = await showDialog<bool>(
      context: context,
      builder: (_) => StandDialog(dienst: _dienst),
    );
    if (fertig == true) await _laden();
  }

  Future<void> _oeffnen(ApiaryModel stand) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ApiaryScreen(apiaryId: stand.id)),
    );
    await _laden();
  }

  Future<void> _reorder(int von, int nach) async {
    final liste = [...?_staende];
    if (nach > von) nach -= 1;
    liste.insert(nach, liste.removeAt(von));
    setState(() => _staende = liste);
    await _dienst.reorder(liste);
  }

  @override
  Widget build(BuildContext context) {
    final staende = _staende;
    return Scaffold(
      appBar: AppBar(title: const Text('Bienenstände')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _neu,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Stand'),
      ),
      body: staende == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
              // wird mit ihr größer und deckte sonst den letzten Stand zu.
              padding: EdgeInsets.fromLTRB(16, 16, 16, fabPadding(context)),
              children: [
                const Text(
                  'Ein Stand ist, wo Völker stehen. Hier steht, wo er liegt, '
                  'wem das Land gehört und was man wissen muss, bevor man '
                  'hinfährt.',
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Der Aufstellungsort („Reihe 2") gehört nicht in den Namen '
                  '– der wird am Volk gewählt und trägt das Kürzel. Die '
                  'Nummer eines Volkes zählt je Aufstellungsort und fängt '
                  'dort wieder bei 1 an.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                ),
                const SizedBox(height: 14),
                if (staende.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Text(
                      'Noch kein Stand. Leg einen an – dann steht er beim '
                      'Volk zur Wahl.',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: staende.length,
                    onReorder: _reorder,
                    itemBuilder: (ctx, i) => _zeile(i, staende[i]),
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Lagerorte stehen nicht hier: Keller, Wärmeschrank und '
                  'Abfüllplatz sind unter „Orte".',
                  style: TextStyle(fontSize: 10, color: _muted, height: 1.35),
                ),
              ],
            ),
    );
  }

  Widget _zeile(int index, ApiaryModel stand) {
    final belegt = _benutzung[stand.id] ?? NameUsage.none;

    final hinweise = <String>[
      belegt.total == 0 ? 'unbenutzt' : belegt.phrase,
      if (stand.hasCoordinates) 'in der Karte',
    ];

    final unten = <String>[
      if ((stand.address ?? '').trim().isNotEmpty) stand.address!.trim(),
      if ((stand.landowner ?? '').trim().isNotEmpty)
        'Land: ${stand.landowner!.trim()}',
      if ((stand.note ?? '').trim().isNotEmpty) stand.note!.trim(),
    ];

    return Container(
      key: ValueKey(stand.id),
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
          const Icon(Icons.hive_outlined, size: 18, color: _peach),
          Expanded(
            child: InkWell(
              onTap: () => _oeffnen(stand),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(stand.name,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(hinweise.join(' · '),
                        style: const TextStyle(fontSize: 11, color: _peach)),
                    if (unten.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(unten.join(' · '),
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

/// Einen Stand anlegen oder ändern.
///
/// Der Name geht über [ApiaryService.rename] und zieht an den Völkern,
/// Blütezeiten und Schildern mit; alles andere über
/// [ApiaryService.update]. Beides steht nicht hier, sondern dort — eine
/// Regel an einer Stelle.
class StandDialog extends StatefulWidget {
  final ApiaryService dienst;

  /// Null heißt: ein neuer Stand.
  final ApiaryModel? stand;

  const StandDialog({super.key, required this.dienst, this.stand});

  @override
  State<StandDialog> createState() => _StandDialogState();
}

class _StandDialogState extends State<StandDialog> {
  late final TextEditingController _name;
  late final TextEditingController _adresse;
  late final TextEditingController _koordinaten;
  late final TextEditingController _eigentuemer;
  late final TextEditingController _landNotiz;
  late final TextEditingController _notiz;

  String? _problem;

  /// Der Satz über das Zusammenlegen, sobald der Name auf einen anderen
  /// Stand zeigt. Wird beim Tippen nachgeladen.
  String? _zusammen;

  bool _laeuft = false;

  bool get _neu => widget.stand == null;

  @override
  void initState() {
    super.initState();
    final s = widget.stand;
    _name = TextEditingController(text: s?.name ?? '');
    _adresse = TextEditingController(text: s?.address ?? '');
    _koordinaten = TextEditingController(text: s?.coordinateText ?? '');
    _eigentuemer = TextEditingController(text: s?.landowner ?? '');
    _landNotiz = TextEditingController(text: s?.landownerNote ?? '');
    _notiz = TextEditingController(text: s?.note ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _adresse.dispose();
    _koordinaten.dispose();
    _eigentuemer.dispose();
    _landNotiz.dispose();
    _notiz.dispose();
    super.dispose();
  }

  Future<void> _nameGeaendert() async {
    final stand = widget.stand;
    setState(() => _problem = null);
    if (stand == null) {
      setState(() => _zusammen = null);
      return;
    }
    final satz = await widget.dienst.mergeWarning(stand, _name.text);
    if (!mounted) return;
    setState(() => _zusammen = satz);
  }

  Future<void> _speichern() async {
    final name = _name.text.trim();
    final roh = _koordinaten.text.trim();
    final koordinaten = Coordinates.parse(roh);
    if (roh.isNotEmpty && koordinaten == null) {
      setState(() => _problem =
          'Die Koordinaten lese ich nicht. Zwei Zahlen, so wie das Handy '
          'sie zeigt: 52.1234, 9.5678. Geraten wird daran nichts.');
      return;
    }

    setState(() {
      _problem = null;
      _laeuft = true;
    });

    String? problem;
    final stand = widget.stand;
    if (stand == null) {
      problem = await widget.dienst.create(
        name: name,
        address: _adresse.text,
        coordinates: koordinaten,
        landowner: _eigentuemer.text,
        landownerNote: _landNotiz.text,
        note: _notiz.text,
      );
    } else {
      // Erst die Angaben, dann der Name: Schlägt das Umbenennen fehl, steht
      // der Stand noch unter dem alten Namen und nichts ist verwaist.
      problem = await widget.dienst.update(
        stand,
        address: _adresse.text,
        coordinates: koordinaten,
        clearCoordinates: roh.isEmpty,
        landowner: _eigentuemer.text,
        landownerNote: _landNotiz.text,
        note: _notiz.text,
      );
      problem ??= await widget.dienst.rename(stand, name);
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
    final stand = widget.stand!;
    final belegt = await widget.dienst.usage(stand);
    if (!mounted) return;

    final satz = belegt.isFree
        ? 'Die Schilder, die darauf zeigen, gehen mit.'
        : 'Hier steht noch etwas: ${belegt.phrase}. Erst umsetzen, dann '
            'löschen.';

    final ja = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('„${stand.name}" löschen?'),
        content: Text(satz),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          if (belegt.isFree)
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Löschen', style: TextStyle(color: _red)),
            ),
        ],
      ),
    );
    if (ja != true || !mounted) return;

    final problem = await widget.dienst.remove(stand);
    if (!mounted) return;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_neu ? 'Neuer Stand' : 'Stand ändern'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: _neu,
              textCapitalization: TextCapitalization.sentences,
              decoration: _deco('Name', 'z.B. Hausstand'),
              onChanged: (_) => _nameGeaendert(),
            ),
            if (_zusammen != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_zusammen!,
                    style: const TextStyle(
                        fontSize: 11, color: _peach, height: 1.35)),
              )
            else if (!_neu && _name.text.trim() != widget.stand!.name)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Der neue Name zieht an den Völkern, den Blütezeiten und '
                  'den Schildern mit.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                ),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _adresse,
              textCapitalization: TextCapitalization.sentences,
              decoration: _deco('Adresse oder Flur (freiwillig)',
                  'z.B. Am Bruchgraben, hinter dem Maisfeld'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _koordinaten,
              decoration:
                  _deco('Koordinaten (freiwillig)', '52.1234, 9.5678'),
              onChanged: (_) => setState(() => _problem = null),
            ),
            const SizedBox(height: 2),
            const Text(
              'Breite und Länge, so wie die Karte sie zeigt. Damit steht am '
              'Stand ein Knopf, der ihn in der Karten-App öffnet.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _eigentuemer,
              textCapitalization: TextCapitalization.words,
              decoration: _deco('Wem gehört das Land (freiwillig)', null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _landNotiz,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: _deco('Absprache (freiwillig)',
                  'Pacht, Zufahrt, Telefon'),
            ),
            DictateButton(
              controller: _landNotiz,
              prompt: 'Absprache mit dem Eigentümer',
              accent: _peach,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notiz,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: _deco('Notiz zum Stand (freiwillig)',
                  'Weg, Zaun, was man mitnehmen muss'),
            ),
            DictateButton(
              controller: _notiz,
              prompt: 'Notiz zum Stand',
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

  InputDecoration _deco(String label, String? hinweis) => InputDecoration(
        labelText: label,
        hintText: hinweis,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );
}
