import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/place_model.dart';
import '../models/place_name.dart';
import '../services/place_service.dart';
import '../utils/app_utils.dart';

/// Die Auswahl steckt im Dialog: wer den Lagerplatz fragt, braucht sonst
/// zwei Importe für eine Frage.
export 'name_picker.dart' show NameField, NameFields, NameListService;

const _peach = Color(0xFFfda085);
const _grau = Color(0xFF6b7280);

/// Ein Lagerplatz: der Ort „Keller Regal" und die Nummer 1 darin.
///
/// Der Ort kommt aus der Liste ([PlaceModel]), die Nummer wird getippt.
/// Nur Orte, an denen etwas liegen kann, stehen zur Wahl — am Abfüllplatz
/// steht kein Eimer.
class PlaceChoice {
  final String? location;
  final int? number;

  /// Der Mindestbestand an diesem Ort – nur gefüllt, wenn [askForPlace] mit
  /// einer Einheit gefragt hat. Am Eimer bleibt er leer: Ein Eimer ist
  /// einer, und „mindestens ein Eimer im Keller" wäre keine Grenze.
  final double? minimum;

  const PlaceChoice({this.location, this.number, this.minimum});

  /// „Keller Regal · 1" – aus derselben Stelle wie der Name des Volkes.
  String get label => PlaceName.numbered(location, number);

  bool get isEmpty => label.isEmpty;
}

/// Nach Ort und Platznummer fragen.
///
/// `null` heißt abgebrochen. Ein Ergebnis ohne Ort heißt „nirgends mehr" –
/// der Eimer steht dann nirgends. Eine Nummer ohne Ort gibt der Dialog
/// nicht heraus: dafür ist „Übernehmen" gesperrt.
///
/// [minimumUnit] schaltet das Feld für den Mindestbestand frei – die
/// Einheit des Postens, damit neben der Zahl steht, wovon die Rede ist.
/// Ohne Einheit kommt die Frage nicht, und [PlaceChoice.minimum] bleibt
/// leer.
Future<PlaceChoice?> askForPlace(
  BuildContext context, {
  String? titel,
  String? location,
  int? number,
  String? minimumUnit,
  double? minimum,
  PlaceService? dienst,
}) {
  return showDialog<PlaceChoice>(
    context: context,
    builder: (_) => _PlacePrompt(
      titel: titel ?? 'Lagerplatz',
      location: location,
      number: number,
      minimumUnit: minimumUnit,
      minimum: minimum,
      dienst: dienst ?? PlaceService(),
    ),
  );
}

/// Einen Ort anlegen — der Name genügt.
///
/// Zweimal gebraucht (beim Einlagern und beim Beschildern) und darum
/// einmal geschrieben. Gibt den Namen zurück, oder null bei Abbruch.
Future<String?> askForNewPlace(BuildContext context, {PlaceService? dienst}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _NeuerOrtDialog(dienst: dienst ?? PlaceService()),
    );

class _PlacePrompt extends StatefulWidget {
  final String titel;
  final String? location;
  final int? number;
  final String? minimumUnit;
  final double? minimum;
  final PlaceService dienst;

  const _PlacePrompt({
    required this.titel,
    required this.location,
    required this.number,
    required this.dienst,
    this.minimumUnit,
    this.minimum,
  });

  @override
  State<_PlacePrompt> createState() => _PlacePromptState();
}

class _PlacePromptState extends State<_PlacePrompt> {
  final _nummer = TextEditingController();
  final _mindest = TextEditingController();
  List<PlaceModel> _orte = const [];
  List<int> _belegt = const [];
  String? _ort;
  bool _laedt = true;

  @override
  void initState() {
    super.initState();
    _ort = (widget.location ?? '').trim().isEmpty ? null : widget.location;
    if (widget.number != null) _nummer.text = '${widget.number}';
    if (widget.minimum != null) {
      _mindest.text = AppUtils.formatNumber(widget.minimum!);
    }
    _laden();
  }

  @override
  void dispose() {
    _nummer.dispose();
    _mindest.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    final orte = await widget.dienst.storing();
    final belegt = await widget.dienst.usedNumbers(_ort);
    if (!mounted) return;
    setState(() {
      _orte = orte;
      // Der Ort am Eimer kann von der Liste verschwunden sein — gelöscht
      // oder als Lagerort abgewählt. Dann steht er trotzdem zur Wahl:
      // Ein Dialog, der den eingetragenen Ort verschweigt, würde ihn beim
      // Übernehmen stumm wegwerfen.
      final eigen = (_ort ?? '').trim();
      if (eigen.isNotEmpty &&
          !orte.any((o) => PlaceName.sameAs(o.name, eigen))) {
        _orte = [
          PlaceModel(
              id: 'ausserhalb',
              name: eigen,
              createdAt: DateTime.now()),
          ...orte,
        ];
      }
      _belegt = belegt;
      _laedt = false;
    });
  }

  Future<void> _nummernLesen() async {
    final belegt = await widget.dienst.usedNumbers(_ort);
    if (!mounted) return;
    setState(() => _belegt = belegt);
  }

  /// Einen Ort anlegen, ohne den Dialog zu verlassen.
  ///
  /// Beim Einlagern steht man am Regal und nicht in den Einstellungen; ein
  /// Weg zurück über zwei Bildschirme hieße, den Eimer abzusetzen.
  Future<void> _neuerOrt() async {
    final name = await askForNewPlace(context, dienst: widget.dienst);
    if (name == null || !mounted) return;
    setState(() => _ort = name);
    await _laden();
    await _nummernLesen();
  }

  int? get _getippt {
    final text = _nummer.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  /// Der getippte Mindestbestand, oder null.
  double? get _getippterMindest {
    if (widget.minimumUnit == null) return null;
    final text = _mindest.text.trim();
    if (text.isEmpty) return null;
    return AppUtils.parseNumber(text);
  }

  /// Was der Eingabe im Weg steht, oder null.
  String? get _problem {
    final ort = (_ort ?? '').trim();
    final mindestText = _mindest.text.trim();
    if (widget.minimumUnit != null && mindestText.isNotEmpty) {
      final zahl = AppUtils.parseNumber(mindestText);
      if (zahl == null) return 'Der Mindestbestand ist eine Zahl.';
      if (zahl < 0) return 'Ein Mindestbestand unter 0 wäre keine Grenze.';
      if (ort.isEmpty) return 'Zum Mindestbestand gehört ein Ort.';
    }
    final text = _nummer.text.trim();
    if (text.isEmpty) return null;
    final zahl = int.tryParse(text);
    if (zahl == null) return 'Die Platznummer ist eine Zahl.';
    if (zahl < 1) return 'Gezählt wird ab 1.';
    // Die Nummer geht mit dem Ort – das sagt schon das Modell beim Eimer.
    // Eine 1 ohne Keller ließe sich gar nicht speichern; sie
    // stillschweigend anzunehmen hieße, den Eimer nirgends stehen zu
    // lassen.
    if (ort.isEmpty) return 'Zur Nummer gehört ein Ort.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return AlertDialog(
      title: Text(widget.titel),
      content: _laedt
          ? const SizedBox(
              height: 60, child: Center(child: CircularProgressIndicator()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_orte.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Es gibt noch keinen Ort, an dem etwas liegen kann. '
                      'Leg einen an.',
                      style: TextStyle(fontSize: 13, color: _grau),
                    ),
                  ),
                DropdownButtonFormField<String?>(
                  initialValue: _ort,
                  isExpanded: true,
                  decoration: _deco('Ort', null),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('— nirgends —'),
                    ),
                    for (final ort in _orte)
                      DropdownMenuItem<String?>(
                        value: ort.name,
                        child: Text(ort.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (wert) {
                    setState(() => _ort = wert);
                    _nummernLesen();
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nummer,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration:
                      _deco('Platznummer (freiwillig)', 'z.B. 1'),
                  onChanged: (_) => setState(() {}),
                ),
                if (_belegt.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Belegt in „$_ort": ${_belegt.join(', ')}',
                      style: const TextStyle(fontSize: 12, color: _grau),
                    ),
                  ),
                if (widget.minimumUnit != null) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _mindest,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _deco('Mindestbestand hier (freiwillig)',
                        widget.minimumUnit!.isEmpty
                            ? 'z.B. 200'
                            : 'z.B. 200 ${widget.minimumUnit}'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Diese Grenze gilt nur für diesen Ort. Die App meldet '
                      'sich, wenn hier nachgelegt werden muss.',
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
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        ElevatedButton(
          // Gesperrt, solange die Eingabe nicht geht: ein Knopf, der sie
          // stumm wegwirft, wäre schlimmer als ein gesperrter.
          onPressed: (_laedt || problem != null)
              ? null
              : () => Navigator.pop(
                    context,
                    PlaceChoice(
                      location: _ort,
                      number: _getippt,
                      minimum: _getippterMindest,
                    ),
                  ),
          style: ElevatedButton.styleFrom(
              backgroundColor: _peach, foregroundColor: Colors.white),
          child: const Text('Übernehmen'),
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

/// „Neuen Ort anlegen" — der Name genügt.
///
/// Haken, Ablauf und Notiz stehen auf dem Ortsbildschirm. Hier wird
/// eingelagert, und ein Ort, an dem etwas liegt, ist genau die Vorgabe.
class _NeuerOrtDialog extends StatefulWidget {
  final PlaceService dienst;
  const _NeuerOrtDialog({required this.dienst});

  @override
  State<_NeuerOrtDialog> createState() => _NeuerOrtDialogState();
}

class _NeuerOrtDialogState extends State<_NeuerOrtDialog> {
  final _name = TextEditingController();
  String? _problem;
  bool _laeuft = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _anlegen() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _problem = 'Ein Ort braucht einen Namen.');
      return;
    }
    setState(() => _laeuft = true);
    final problem = await widget.dienst.create(name: name);
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _problem = problem;
        _laeuft = false;
      });
      return;
    }
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Neuer Ort'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Name',
                hintText: 'z.B. Keller Regal',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
              onChanged: (_) => setState(() => _problem = null),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Die Nummer des Fachs kommt nicht in den Namen – die wird '
                'am Eimer getippt.',
                style: TextStyle(fontSize: 12, color: _grau),
              ),
            ),
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_problem!,
                    style: const TextStyle(
                        fontSize: 12, color: Colors.redAccent)),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          ElevatedButton(
            onPressed: _laeuft ? null : _anlegen,
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Anlegen'),
          ),
        ],
      );
}
