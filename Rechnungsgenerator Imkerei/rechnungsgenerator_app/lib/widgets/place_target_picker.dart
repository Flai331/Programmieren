import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/place_model.dart';
import '../models/place_name.dart';
import '../services/apiary_service.dart';
import '../services/name_list_service.dart';
import '../services/place_service.dart';
import 'place_prompt.dart' show askForNewPlace;

const Color _peach = Color(0xFFfda085);
const Color _grau = Color(0xFF8a8a94);

/// Worauf ein Schild zeigt: ein Name und, bei einem Lagerort, ein Fach.
class PlaceTarget {
  final String name;

  /// Das Fach im Ort — „Keller Regal · 3". Null heißt: das ganze Regal.
  final int? number;

  const PlaceTarget(this.name, [this.number]);

  String get label => PlaceName.numbered(name, number);
}

/// „Worauf zeigt dieses Schild?"
///
/// Dreimal gebraucht und darum einmal geschrieben: beim ersten Scan eines
/// unbekannten Codes, nachträglich in der Karte „Aufkleber und Chips" und
/// beim Anlegen eines Aufklebers auf der Aufkleber-Seite.
///
/// Bis Build 62 stand hier die **Rollenwahl** — was der Aufkleber tut. Das
/// war der falsche Ort: Kleben zwei Schilder am Wärmeschrank, dürfen sie
/// nicht zwei verschiedene Dinge behaupten. Jetzt wird nur das **Ziel**
/// gewählt; was dort getan wird, steht am Ort ([PlaceFlows]) und ist unter
/// der Wahl zu lesen.
///
/// Zur Wahl stehen die Orte aus der Liste **und** die Bienenstände — ein
/// Schild an „Reihe 2" ist so gut wie eines am „Keller". Die Stände kommen
/// aus ihrer eigenen Liste, die Aufstellungsorte weiter von den Völkern.
/// Darum bekommt auch ein frisch angelegter Stand ohne Volk ein Schild.
///
/// `null` heißt abgebrochen.
Future<PlaceTarget?> askForPlaceTarget(
  BuildContext context, {
  required String titel,
  String? name,
  int? number,
  PlaceService? dienst,
  NameListService? namen,
  ApiaryService? staende,
}) =>
    showDialog<PlaceTarget>(
      context: context,
      builder: (_) => _TargetPicker(
        titel: titel,
        name: name,
        number: number,
        dienst: dienst ?? PlaceService(),
        namen: namen ?? NameListService(),
        staende: staende ?? ApiaryService(),
      ),
    );

/// Jedes Ziel sein eigenes Sinnbild. Vorher trugen alle den Thermostat —
/// am Regal wäre das schlicht falsch.
IconData iconForFlow(String? flow) => switch (flow) {
      PlaceFlows.warmer => Icons.thermostat,
      PlaceFlows.melitherm => Icons.sync,
      PlaceFlows.bottling => Icons.local_drink_outlined,
      PlaceFlows.shelf => Icons.shelves,
      _ => Icons.place_outlined,
    };

class _TargetPicker extends StatefulWidget {
  final String titel;
  final String? name;
  final int? number;
  final PlaceService dienst;
  final NameListService namen;
  final ApiaryService staende;

  const _TargetPicker({
    required this.titel,
    required this.name,
    required this.number,
    required this.dienst,
    required this.namen,
    required this.staende,
  });

  @override
  State<_TargetPicker> createState() => _TargetPickerState();
}

class _TargetPickerState extends State<_TargetPicker> {
  final _nummer = TextEditingController();

  List<PlaceModel> _orte = const [];
  List<String> _staende = const [];
  String? _ziel;
  bool _laedt = true;

  @override
  void initState() {
    super.initState();
    _ziel = (widget.name ?? '').trim().isEmpty ? null : widget.name!.trim();
    if (widget.number != null) _nummer.text = '${widget.number}';
    _laden();
  }

  @override
  void dispose() {
    _nummer.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    final orte = await widget.dienst.all();
    // Die Stände stehen in ihrer eigenen Liste; die Aufstellungsorte („WS",
    // „Reihe 2") hängen weiter an den Völkern.
    final standorte = await widget.staende.all();
    final plaetze = await widget.namen.names(NameFields.hiveSpot);
    if (!mounted) return;
    setState(() {
      _orte = orte;
      // Doppelte weg und die Orte heraus: Ein Name, der beides ist, steht
      // oben bei den Orten und nicht noch einmal als Stand.
      final gesehen = {for (final o in orte) o.name.toLowerCase()};
      _staende = [
        for (final n in [...standorte.map((s) => s.name), ...plaetze])
          if (gesehen.add(n.toLowerCase())) n,
      ];
      final eigen = (_ziel ?? '').trim();
      // Ein Schild, das schon klebt, kann auf einen Namen zeigen, den
      // niemand mehr trägt. Der steht trotzdem zur Wahl — sonst würde das
      // Übernehmen das Ziel stumm ändern.
      if (eigen.isNotEmpty &&
          !orte.any((o) => PlaceName.sameAs(o.name, eigen)) &&
          !_staende.any((n) => PlaceName.sameAs(n, eigen))) {
        _staende = [eigen, ..._staende];
      }
      _laedt = false;
    });
  }

  PlaceModel? get _gewaehlterOrt {
    final ziel = (_ziel ?? '').trim();
    if (ziel.isEmpty) return null;
    for (final o in _orte) {
      if (PlaceName.sameAs(o.name, ziel)) return o;
    }
    return null;
  }

  /// Ein Fach gibt es nur, wo etwas liegt: Am Melitherm hängt ein Eimer am
  /// Gerät, nicht in einem Fach, und ein Stand hat Völker, keine Nummern.
  bool get _fachMoeglich => _gewaehlterOrt?.stores ?? false;

  String get _hinweis {
    final ort = _gewaehlterOrt;
    if (ort != null) return PlaceFlows.hint(ort.flow);
    if ((_ziel ?? '').trim().isEmpty) return '';
    return 'zeigt, welche Völker dort stehen';
  }

  int? get _getippt {
    final text = _nummer.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  String? get _problem {
    if ((_ziel ?? '').trim().isEmpty) return 'Wähle, worauf das Schild zeigt.';
    final text = _nummer.text.trim();
    if (text.isEmpty) return null;
    final zahl = int.tryParse(text);
    if (zahl == null) return 'Das Fach ist eine Zahl.';
    if (zahl < 1) return 'Gezählt wird ab 1.';
    return null;
  }

  Future<void> _neuerOrt() async {
    // Derselbe Dialog wie beim Einlagern: Was ein Ort ist, steht an einer
    // Stelle.
    final name = await askForNewPlace(context, dienst: widget.dienst);
    if (name == null || !mounted) return;
    setState(() => _ziel = name);
    await _laden();
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return AlertDialog(
      title: Text(widget.titel),
      content: _laedt
          ? const SizedBox(
              height: 60, child: Center(child: CircularProgressIndicator()))
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Was an diesem Ziel getan wird, steht am Ort selbst – '
                    'zu ändern auf dem Bildschirm „Orte".',
                    style: TextStyle(fontSize: 12, color: _grau),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _ziel,
                    isExpanded: true,
                    decoration: _deco('Ziel'),
                    items: [
                      for (final ort in _orte)
                        DropdownMenuItem<String>(
                          value: ort.name,
                          child: _zeile(iconForFlow(ort.flow), ort.name),
                        ),
                      for (final stand in _staende)
                        DropdownMenuItem<String>(
                          value: stand,
                          child: _zeile(Icons.hive_outlined, stand),
                        ),
                    ],
                    onChanged: (wert) => setState(() {
                      _ziel = wert;
                      if (!_fachMoeglich) _nummer.clear();
                    }),
                  ),
                  if (_hinweis.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_hinweis,
                          style:
                              const TextStyle(fontSize: 12, color: _grau)),
                    ),
                  if (_fachMoeglich) ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nummer,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly
                      ],
                      decoration: _deco('Fach (freiwillig)'),
                      onChanged: (_) => setState(() {}),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Ohne Fach gilt das Schild für den ganzen Ort.',
                        style: TextStyle(fontSize: 12, color: _grau),
                      ),
                    ),
                  ],
                  if (problem != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(problem,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.redAccent)),
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _neuerOrt,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Neuen Ort anlegen'),
                    ),
                  ),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        ElevatedButton(
          onPressed: (_laedt || problem != null)
              ? null
              : () => Navigator.pop(
                  context,
                  PlaceTarget(_ziel!.trim(),
                      _fachMoeglich ? _getippt : null)),
          style: ElevatedButton.styleFrom(
              backgroundColor: _peach, foregroundColor: Colors.white),
          child: const Text('Übernehmen'),
        ),
      ],
    );
  }

  Widget _zeile(IconData symbol, String text) => Row(
        children: [
          Icon(symbol, size: 16, color: _peach),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      );

  InputDecoration _deco(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );
}
