import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/sender_model.dart';
import '../services/database_service.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _red = Color(0xFFff6b7a);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Die Absenderanschriften: von wo ein Beleg kommt.
///
/// Eine eigene Liste, wie bei den Orten – nicht ein Feld am Dokument. Wer
/// zwei Standorte hat, tippt die Anschrift einmal und wählt sie danach an
/// jeder Rechnung und jedem Brief aus. Ein Freitext am Beleg wäre bei der
/// dritten Rechnung dreimal anders geschrieben.
///
/// Was hier **nicht** steht: Konto, Steuernummer, Netzadresse. Die gehören
/// dem Betrieb und stehen in den Einstellungen. Das Geld geht auf dasselbe
/// Konto, auch wenn der Umschlag von anderswo kommt.
class SendersScreen extends StatefulWidget {
  const SendersScreen({super.key});

  @override
  State<SendersScreen> createState() => _SendersScreenState();
}

class _SendersScreenState extends State<SendersScreen> {
  final DatabaseService _db = DatabaseService();

  List<SenderModel>? _absender;

  /// Je Absender: wie viele Belege ihn tragen. Für die Zeile und die
  /// Rückfrage vor dem Löschen.
  Map<String, int> _belege = const {};

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final liste = await _db.getAllSenders();
    final stand = <String, int>{};
    for (final a in liste) {
      stand[a.id] = await _db.countDocumentsForSender(a.id);
    }
    if (!mounted) return;
    setState(() {
      _absender = liste;
      _belege = stand;
    });
  }

  Future<void> _neu() async {
    final fertig = await showDialog<bool>(
      context: context,
      builder: (_) => _AbsenderDialog(db: _db),
    );
    if (fertig == true) await _laden();
  }

  Future<void> _aendern(SenderModel a) async {
    final fertig = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _AbsenderDialog(db: _db, absender: a, belege: _belege[a.id] ?? 0),
    );
    if (fertig == true) await _laden();
  }

  @override
  Widget build(BuildContext context) {
    final liste = _absender;
    return Scaffold(
      appBar: AppBar(title: const Text('Absenderanschriften')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _neu,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Absender'),
      ),
      body: liste == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
              // wird mit ihr größer und deckte sonst die letzte Zeile zu.
              padding: EdgeInsets.fromLTRB(16, 16, 16, fabPadding(context)),
              children: [
                const Text(
                  'Von welcher Anschrift ein Beleg kommt. Ohne Auswahl nimmt '
                  'jede Rechnung, jedes Angebot und jeder Brief die '
                  'Betriebsanschrift aus den Einstellungen – das ist der '
                  'Normalfall.',
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Konto, Steuernummer und Netzadresse bleiben die des '
                  'Betriebs: Das Geld geht auf dasselbe Konto, auch wenn der '
                  'Umschlag von anderswo kommt.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                ),
                const SizedBox(height: 14),
                if (liste.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: Text(
                      'Noch keine abweichende Anschrift. Leg eine an – dann '
                      'steht sie an der Rechnung und am Brief zur Wahl.',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                  )
                else
                  for (final a in liste) _zeile(a),
              ],
            ),
    );
  }

  Widget _zeile(SenderModel a) {
    final anzahl = _belege[a.id] ?? 0;
    final hinweis = anzahl == 0
        ? 'auf keinem Beleg'
        : anzahl == 1
            ? 'auf 1 Beleg'
            : 'auf $anzahl Belegen';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: InkWell(
        onTap: () => _aendern(a),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.markunread_mailbox_outlined,
                  size: 18, color: _peach),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text('${a.street} · ${a.zipcode} ${a.city}',
                        style: const TextStyle(fontSize: 11, color: _muted)),
                    const SizedBox(height: 3),
                    Text(hinweis,
                        style: const TextStyle(fontSize: 10, color: _peach)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: _muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Einen Absender anlegen oder ändern.
class _AbsenderDialog extends StatefulWidget {
  final DatabaseService db;

  /// Null heißt: ein neuer Absender.
  final SenderModel? absender;

  /// Wie viele Belege ihn tragen – für den Satz vor dem Löschen.
  final int belege;

  const _AbsenderDialog({required this.db, this.absender, this.belege = 0});

  @override
  State<_AbsenderDialog> createState() => _AbsenderDialogState();
}

class _AbsenderDialogState extends State<_AbsenderDialog> {
  late final TextEditingController _name;
  late final TextEditingController _strasse;
  late final TextEditingController _plz;
  late final TextEditingController _ort;

  String? _problem;
  bool _laeuft = false;

  bool get _neu => widget.absender == null;

  @override
  void initState() {
    super.initState();
    final a = widget.absender;
    _name = TextEditingController(text: a?.name ?? '');
    _strasse = TextEditingController(text: a?.street ?? '');
    _plz = TextEditingController(text: a?.zipcode ?? '');
    _ort = TextEditingController(text: a?.city ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _strasse.dispose();
    _plz.dispose();
    _ort.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    final name = _name.text.trim();
    final strasse = _strasse.text.trim();
    final plz = _plz.text.trim();
    final ort = _ort.text.trim();

    // Alle vier gehören auf den Umschlag. Eine halbe Anschrift auf dem Beleg
    // ist schlimmer als keine: der Brief kommt nicht zurück.
    if (name.isEmpty || strasse.isEmpty || plz.isEmpty || ort.isEmpty) {
      setState(() => _problem =
          'Name, Straße, Postleitzahl und Ort müssen alle dastehen – '
              'sie stehen zusammen auf dem Umschlag.');
      return;
    }

    setState(() {
      _problem = null;
      _laeuft = true;
    });

    final alt = widget.absender;
    if (alt == null) {
      await widget.db.insertSender(SenderModel(
        id: const Uuid().v4(),
        name: name,
        street: strasse,
        zipcode: plz,
        city: ort,
        createdAt: DateTime.now(),
      ));
    } else {
      await widget.db.updateSender(alt.copyWith(
        name: name,
        street: strasse,
        zipcode: plz,
        city: ort,
        updatedAt: DateTime.now(),
      ));
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _loeschen() async {
    final a = widget.absender!;
    final satz = widget.belege == 0
        ? 'Er steht auf keinem Beleg.'
        : 'Er steht auf ${widget.belege} ${widget.belege == 1 ? 'Beleg' : 'Belegen'}. '
            'Die bleiben stehen und kommen beim nächsten Drucken wieder mit '
            'der Betriebsanschrift – nicht mit einer leeren.';

    final ja = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('„${a.name}" löschen?'),
        content: Text(satz),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Löschen', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ja != true || !mounted) return;

    await widget.db.deleteSender(a.id);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_neu ? 'Neuer Absender' : 'Absender ändern'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: _neu,
              decoration: _deco('Name', 'wie er auf dem Beleg steht'),
              onChanged: (_) => setState(() => _problem = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _strasse,
              decoration: _deco('Straße und Nummer', null),
              onChanged: (_) => setState(() => _problem = null),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _plz,
                    keyboardType: TextInputType.number,
                    decoration: _deco('PLZ', null),
                    onChanged: (_) => setState(() => _problem = null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _ort,
                    decoration: _deco('Ort', null),
                    onChanged: (_) => setState(() => _problem = null),
                  ),
                ),
              ],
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
