import 'package:flutter/material.dart';

import '../services/name_list_service.dart';
import '../utils/name_suggestions.dart';
import 'text_prompt.dart';

/// Die Felder gehören zur Auswahl: wer sie benutzt, braucht beides, und
/// zwei Importe je Bildschirm wären nur Papier.
export '../services/name_list_service.dart'
    show NameField, NameFields, NameListService, NameUsage;

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);

/// Einen Namen wählen, neu anlegen, umbenennen oder löschen.
///
/// `null` heißt abgebrochen, ein leerer Text heißt „nichts mehr" – das
/// Feld wird geleert.
Future<String?> askForName(
  BuildContext context, {
  required NameField feld,
  String? wert,
  NameListService? dienst,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _NamePicker(
      feld: feld,
      wert: wert,
      dienst: dienst ?? NameListService(),
    ),
  );
}

/// Das Feld dazu: sieht aus wie ein Textfeld, öffnet aber die Auswahl.
///
/// Die [decoration] kommt vom Bildschirm, damit das Feld neben seinen
/// Nachbarn nicht auffällt – jeder Bildschirm hat seinen eigenen
/// Zuschnitt.
class NamePickerField extends StatelessWidget {
  final NameField feld;
  final String? wert;
  final InputDecoration decoration;
  final ValueChanged<String?> onChanged;

  /// Was dasteht, solange nichts gewählt ist.
  final String leerText;

  final NameListService? dienst;

  const NamePickerField({
    super.key,
    required this.feld,
    required this.wert,
    required this.decoration,
    required this.onChanged,
    this.leerText = 'wählen oder tippen',
    this.dienst,
  });

  @override
  Widget build(BuildContext context) {
    final gesetzt = (wert ?? '').trim();
    return InkWell(
      onTap: () async {
        final gewaehlt = await askForName(context,
            feld: feld, wert: gesetzt, dienst: dienst);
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

class _NamePicker extends StatefulWidget {
  final NameField feld;
  final String? wert;
  final NameListService dienst;

  const _NamePicker({
    required this.feld,
    required this.wert,
    required this.dienst,
  });

  @override
  State<_NamePicker> createState() => _NamePickerState();
}

class _NamePickerState extends State<_NamePicker> {
  /// Eigener Zustand, damit das Eingabefeld erst weggeräumt wird, wenn
  /// der Dialog wirklich fort ist – siehe [askForText].
  final TextEditingController _suche = TextEditingController();

  List<String> _namen = const [];
  bool _laedt = true;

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
    final namen = await widget.dienst.names(widget.feld);
    if (!mounted) return;
    setState(() {
      _namen = namen;
      _laedt = false;
    });
  }

  /// Die Eingabe ist Suche und neuer Name in einem.
  String get _eingabe => _suche.text.trim();

  List<String> get _gefiltert => NameSuggestions.matching(_namen, _eingabe);

  /// Gibt es den getippten Namen noch nicht? Dann steht er zum Übernehmen
  /// darunter. Groß- und Kleinschreibung zählt dabei nicht: „keller" wäre
  /// kein zweiter Keller.
  bool get _istNeu =>
      _eingabe.isNotEmpty &&
      !_namen.any((n) => n.toLowerCase() == _eingabe.toLowerCase());

  void _nimm(String name) => Navigator.of(context).pop(name);

  Future<void> _umbenennen(String alt) async {
    final neu = await askForText(
      context,
      titel: 'Umbenennen',
      hinweis: widget.feld.title,
      wert: alt,
      satz: 'Der neue Name ersetzt den alten überall.',
    );
    if (neu == null || !mounted) return;
    final nachher = neu.trim();
    if (nachher.isEmpty || nachher == alt) return;

    final stand = await widget.dienst.usage(widget.feld, alt);
    if (!mounted) return;
    if (stand.total > 0) {
      final weiter = await _frage(
        titel: 'Überall umbenennen?',
        satz: '„$alt" steht an ${stand.phrase}. '
            'Alle heißen danach „$nachher".',
        knopf: 'Umbenennen',
      );
      if (weiter != true || !mounted) return;
    }
    await widget.dienst.rename(widget.feld, alt, nachher);
    if (!mounted) return;
    await _laden();
    // Wer gerade diesen Namen im Feld hatte, soll den neuen bekommen.
    if (mounted && (widget.wert ?? '').trim().toLowerCase() ==
        alt.toLowerCase()) {
      _nimm(nachher);
    }
  }

  Future<void> _loeschen(String name) async {
    final stand = await widget.dienst.usage(widget.feld, name);
    if (!mounted) return;

    if (!stand.isFree) {
      await _hinweis('„$name" steht noch an ${stand.phrase}. '
          'Stell die erst um – dann ist der Name von selbst weg.');
      return;
    }
    final weiter = await _frage(
      titel: 'Löschen?',
      satz: stand.total == 0
          ? '„$name" kommt dann nicht mehr zur Auswahl.'
          : '„$name" kommt dann nicht mehr zur Auswahl. '
              'Das gedruckte Schild zeigt ins Leere.',
      knopf: 'Löschen',
    );
    if (weiter != true || !mounted) return;
    await widget.dienst.delete(widget.feld, name);
    if (mounted) await _laden();
  }

  Future<bool?> _frage({
    required String titel,
    required String satz,
    required String knopf,
  }) =>
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(titel),
          content: Text(satz),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
              child: Text(knopf),
            ),
          ],
        ),
      );

  Future<void> _hinweis(String satz) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(satz),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Verstanden')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final liste = _gefiltert;
    final gesetzt = (widget.wert ?? '').trim();

    return AlertDialog(
      title: Text(widget.feld.title),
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
                hintText: widget.feld.hint,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_eingabe.isNotEmpty) _nimm(_eingabe);
              },
            ),
            if (_istNeu) ...[
              const SizedBox(height: 8),
              // Was auf keine Zeile passt, ist ein neuer Name. Gespeichert
              // wird er dort, wo er hingehört: am Volk, am Eimer, am Beleg.
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.add, size: 20, color: _peach),
                title: Text('„$_eingabe" übernehmen'),
                onTap: () => _nimm(_eingabe),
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
                  _namen.isEmpty
                      ? 'Noch keinen Namen vergeben – tipp den ersten.'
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
                    final istVorgabe = widget.feld.isSuggestion(name);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(name,
                          style: TextStyle(
                              fontWeight:
                                  name.toLowerCase() == gesetzt.toLowerCase()
                                      ? FontWeight.w700
                                      : null)),
                      onTap: () => _nimm(name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            tooltip: 'Umbenennen',
                            onPressed: () => _umbenennen(name),
                          ),
                          // Eine Vorgabe der App steht im Quelltext, die
                          // kann kein Knopf wegnehmen.
                          if (!istVorgabe)
                            IconButton(
                              icon:
                                  const Icon(Icons.delete_outline, size: 18),
                              tooltip: 'Löschen',
                              onPressed: () => _loeschen(name),
                            ),
                        ],
                      ),
                    );
                  },
                ),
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
