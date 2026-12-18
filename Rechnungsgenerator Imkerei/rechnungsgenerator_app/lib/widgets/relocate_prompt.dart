import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/hive_model.dart';
import '../models/hive_move.dart';
import '../services/relocation_service.dart';
import 'apiary_picker.dart';
import 'name_picker.dart';

const _peach = Color(0xFFfda085);
const _grau = Color(0xFF8a8a94);

/// Völker umsetzen – einzeln oder mehrere auf einmal.
///
/// Gibt zurück, wie viele wirklich umgezogen sind; `null` heißt abgebrochen,
/// `0` heißt „nichts hat sich geändert". Geschrieben wird erst beim
/// Übernehmen, und zwar von [RelocationService.apply] – hier steht nur die
/// Frage.
Future<int?> askToRelocate(
  BuildContext context, {
  required List<HiveModel> hives,
  RelocationService? dienst,
}) {
  if (hives.isEmpty) return Future.value(null);
  return showDialog<int>(
    context: context,
    builder: (_) => _RelocatePrompt(
      hives: hives,
      dienst: dienst ?? RelocationService(),
    ),
  );
}

class _RelocatePrompt extends StatefulWidget {
  final List<HiveModel> hives;
  final RelocationService dienst;

  const _RelocatePrompt({required this.hives, required this.dienst});

  @override
  State<_RelocatePrompt> createState() => _RelocatePromptState();
}

class _RelocatePromptState extends State<_RelocatePrompt> {
  String _location = '';
  String _position = '';
  final _note = TextEditingController();

  /// Die vorgeschlagenen Nummern, je Volk eines – von Hand überschreibbar.
  late final Map<String, TextEditingController> _nummern = {
    for (final h in widget.hives) h.id: TextEditingController(),
  };

  bool _rechnet = false;
  bool _speichert = false;

  @override
  void initState() {
    super.initState();
    // Vorbelegung: Stehen alle Völker schon am selben Stand, ist der das
    // Ziel – dann geht es nur eine Reihe weiter, und niemand muss den Stand
    // noch einmal wählen.
    final orte = widget.hives.map((h) => (h.location ?? '').trim()).toSet();
    if (orte.length == 1) _location = orte.first;
    _vorschlagen();
  }

  @override
  void dispose() {
    _note.dispose();
    for (final c in _nummern.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Die Nummern am Ziel neu vorschlagen.
  ///
  /// Überschreibt auch von Hand geänderte Zahlen: Nach einem Wechsel des
  /// Ziels zählt dort eine andere Reihe, und eine stehengebliebene Nummer
  /// vom alten Ziel wäre falsch, ohne dass man es sieht.
  Future<void> _vorschlagen() async {
    setState(() => _rechnet = true);
    final plaene = await widget.dienst.plan(
      hives: widget.hives,
      location: _location,
      position: _position,
    );
    if (!mounted) return;
    setState(() {
      for (final p in plaene) {
        _nummern[p.hive.id]?.text = p.number?.toString() ?? '';
      }
      _rechnet = false;
    });
  }

  List<HiveMovePlan> get _plaene => [
        for (final h in widget.hives)
          HiveMovePlan(
            hive: h,
            number: int.tryParse((_nummern[h.id]?.text ?? '').trim()),
          ),
      ];

  /// Wie viele Völker sich durch die Eingabe überhaupt ändern.
  int get _betroffen => _plaene
      .where((p) => HiveMove.changesAnything(
            p.hive,
            location: _location,
            position: _position,
            number: p.number,
          ))
      .length;

  /// Nummern, die am Ziel doppelt vergeben wären.
  ///
  /// Nur unter den Völkern dieses Dialogs: Ob die Zahl dort schon an einem
  /// anderen Volk steht, sagt der Stand selbst – und dort steht sie dann
  /// rot. Hier wird nichts behauptet, was nicht sicher ist.
  Set<int> get _doppelt {
    final gesehen = <int>{};
    final doppelt = <int>{};
    for (final p in _plaene) {
      final n = p.number;
      if (n == null) continue;
      if (!gesehen.add(n)) doppelt.add(n);
    }
    return doppelt;
  }

  InputDecoration _deco(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        border: const OutlineInputBorder(),
      );

  Future<void> _uebernehmen() async {
    setState(() => _speichert = true);
    final bewegt = await widget.dienst.apply(
      plans: _plaene,
      location: _location,
      position: _position,
      note: _note.text,
    );
    if (!mounted) return;
    Navigator.pop(context, bewegt);
  }

  @override
  Widget build(BuildContext context) {
    final doppelt = _doppelt;
    final mehrere = widget.hives.length > 1;

    return AlertDialog(
      title: Text(mehrere
          ? '${widget.hives.length} Völker umsetzen'
          : 'Volk umsetzen'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ApiaryPickerField(
                wert: _location,
                decoration: _deco('Neuer Standort', hint: 'z.B. Hausstand'),
                onChanged: (wert) {
                  setState(() => _location = (wert ?? '').trim());
                  _vorschlagen();
                },
              ),
              const SizedBox(height: 10),
              NamePickerField(
                feld: NameFields.hiveSpot,
                wert: _position,
                decoration:
                    _deco('Aufstellungsort', hint: 'z.B. Wirtschaftsstand'),
                onChanged: (wert) {
                  setState(() => _position = (wert ?? '').trim());
                  _vorschlagen();
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text('Nummer am neuen Platz',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _grau)),
                  ),
                  if (_rechnet)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              for (final h in widget.hives) _zeile(h, doppelt),
              const SizedBox(height: 6),
              const Text(
                'Leer lassen heißt: die bisherige Nummer bleibt stehen.',
                style: TextStyle(fontSize: 11, color: _grau),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _note,
                decoration: _deco('Notiz zum Umzug', hint: 'freiwillig'),
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              Text(
                _betroffen == 0
                    ? 'Es ändert sich nichts – die Völker stehen schon so.'
                    : 'Der Umzug kommt bei ${_betroffen == 1 ? "einem Volk" : "$_betroffen Völkern"} '
                        'als Maßnahme in den Verlauf.',
                style: const TextStyle(fontSize: 11, color: _grau),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _speichert ? null : () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _peach),
          // Zwei Völker auf derselben Nummer sind hier kein Zweifelsfall,
          // sondern ein Vertipper: Beide stünden am selben Platz mit
          // derselben Zahl.
          onPressed:
              _speichert || _rechnet || _betroffen == 0 || doppelt.isNotEmpty
                  ? null
                  : _uebernehmen,
          child: const Text('Umsetzen'),
        ),
      ],
    );
  }

  Widget _zeile(HiveModel h, Set<int> doppelt) {
    final controller = _nummern[h.id]!;
    final n = int.tryParse(controller.text.trim());
    final kollision = n != null && doppelt.contains(n);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.effectiveName,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
                Text(
                  HiveMove.traceNote(
                    h,
                    location: _location,
                    position: _position,
                    number: n,
                  ),
                  style: const TextStyle(fontSize: 11, color: _grau),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 76,
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                isDense: true,
                border: const OutlineInputBorder(),
                errorText: kollision ? 'doppelt' : null,
                errorStyle: const TextStyle(fontSize: 9),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }
}
