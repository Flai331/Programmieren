import 'package:flutter/material.dart';

import '../models/apiary_model.dart';
import '../services/apiary_service.dart';
import '../utils/name_suggestions.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _red = Color(0xFFff6b7a);

/// Einen Bienenstand wählen oder einen neuen anlegen.
///
/// `null` heißt abgebrochen, ein leerer Text heißt „kein Stand mehr" — das
/// Feld wird geleert.
///
/// Umbenennen und Löschen stehen hier **nicht**: Seit Build 82 ist der
/// Stand eine Zeile mit Adresse, Koordinaten und Eigentümer, und die
/// gehören auf den Stände-Bildschirm. Zwei Stellen zum Umbenennen wären
/// zwei Wahrheiten — wie beim Ort seit Build 63.
Future<String?> askForApiary(
  BuildContext context, {
  String? wert,
  ApiaryService? dienst,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ApiaryPicker(
      wert: wert,
      dienst: dienst ?? ApiaryService(),
    ),
  );
}

/// Das Feld dazu: sieht aus wie ein Textfeld, öffnet aber die Auswahl.
class ApiaryPickerField extends StatelessWidget {
  final String? wert;
  final InputDecoration decoration;
  final ValueChanged<String?> onChanged;

  /// Was dasteht, solange nichts gewählt ist.
  final String leerText;

  final ApiaryService? dienst;

  const ApiaryPickerField({
    super.key,
    required this.wert,
    required this.decoration,
    required this.onChanged,
    this.leerText = 'Stand wählen',
    this.dienst,
  });

  @override
  Widget build(BuildContext context) {
    final gesetzt = (wert ?? '').trim();
    return InkWell(
      onTap: () async {
        final gewaehlt =
            await askForApiary(context, wert: gesetzt, dienst: dienst);
        if (gewaehlt == null) return;
        onChanged(gewaehlt.isEmpty ? null : gewaehlt);
      },
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: decoration.copyWith(
          suffixIcon: const Icon(Icons.arrow_drop_down, color: _muted),
        ),
        child: Text(
          gesetzt.isEmpty ? leerText : gesetzt,
          style: TextStyle(color: gesetzt.isEmpty ? _muted : null),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class _ApiaryPicker extends StatefulWidget {
  final String? wert;
  final ApiaryService dienst;

  const _ApiaryPicker({required this.wert, required this.dienst});

  @override
  State<_ApiaryPicker> createState() => _ApiaryPickerState();
}

class _ApiaryPickerState extends State<_ApiaryPicker> {
  final TextEditingController _suche = TextEditingController();

  List<ApiaryModel> _staende = const [];
  bool _laedt = true;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _suche.dispose();
    super.dispose();
  }

  Future<void> _laden() async {
    final staende = await widget.dienst.all();
    if (!mounted) return;
    setState(() {
      _staende = staende;
      _laedt = false;
    });
  }

  String get _eingabe => _suche.text.trim();

  List<String> get _namen => [for (final s in _staende) s.name];

  List<String> get _gefiltert => NameSuggestions.matching(_namen, _eingabe);

  /// Gibt es den getippten Namen noch nicht? Dann steht er zum Anlegen
  /// darunter. Groß und klein zählt dabei nicht: „hausstand" wäre kein
  /// zweiter Hausstand.
  bool get _istNeu =>
      _eingabe.isNotEmpty &&
      !_namen.any((n) => n.toLowerCase() == _eingabe.toLowerCase());

  Future<void> _anlegen() async {
    final name = _eingabe;
    setState(() => _problem = null);
    final problem = await widget.dienst.create(name: name);
    if (!mounted) return;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final liste = _gefiltert;
    final gesetzt = (widget.wert ?? '').trim();

    return AlertDialog(
      title: const Text('Bienenstand'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _suche,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Suchen oder neu tippen',
                hintText: 'z.B. Hausstand',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
              onChanged: (_) => setState(() => _problem = null),
              onSubmitted: (_) {
                if (_istNeu) _anlegen();
              },
            ),
            if (_istNeu) ...[
              const SizedBox(height: 8),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.add, size: 20, color: _peach),
                title: Text('Stand „$_eingabe“ anlegen'),
                subtitle: const Text(
                  'Adresse, Koordinaten und Eigentümer trägst du unter '
                  'Mehr → Bienenstände nach.',
                  style: TextStyle(fontSize: 11, color: _muted),
                ),
                onTap: _anlegen,
              ),
            ],
            const Divider(height: 12),
            if (_laedt)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (liste.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  _staende.isEmpty
                      ? 'Noch kein Bienenstand – tipp den ersten.'
                      : 'Kein Treffer.',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: liste.length,
                  itemBuilder: (_, i) {
                    final name = liste[i];
                    final stand =
                        _staende.firstWhere((s) => s.name == name);
                    final unten = <String>[
                      if ((stand.address ?? '').trim().isNotEmpty)
                        stand.address!.trim(),
                      if (stand.hasCoordinates) stand.coordinateText,
                    ];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.hive_outlined,
                          size: 18, color: _peach),
                      title: Text(name,
                          style: TextStyle(
                              fontWeight:
                                  name.toLowerCase() == gesetzt.toLowerCase()
                                      ? FontWeight.w700
                                      : null)),
                      subtitle: unten.isEmpty
                          ? null
                          : Text(unten.join(' · '),
                              style: const TextStyle(
                                  fontSize: 11, color: _muted)),
                      onTap: () => Navigator.of(context).pop(name),
                    );
                  },
                ),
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
        if (gesetzt.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: const Text('Leeren', style: TextStyle(color: _muted)),
          ),
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Abbrechen')),
      ],
    );
  }
}
