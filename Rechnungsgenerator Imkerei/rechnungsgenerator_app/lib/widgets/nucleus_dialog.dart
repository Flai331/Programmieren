import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../utils/app_utils.dart';
import 'apiary_picker.dart';
import 'name_picker.dart';

const Color _peach = Color(0xFFfda085);
const Color _muted = Color(0xFF9E9E9E);

/// Ein Spendervolk und die Waben, die aus ihm hinausgehen.
///
/// Die Wabenzahl darf leer bleiben: Beim Fegling wird keine Wabe genommen,
/// und wer am Stand nicht gezählt hat, soll keine Zahl erfinden müssen.
class NucleusDonor {
  final String hiveId;
  final int? frames;

  const NucleusDonor({required this.hiveId, this.frames});

  NucleusDonor copyWith({int? frames, bool clearFrames = false}) =>
      NucleusDonor(
        hiveId: hiveId,
        frames: clearFrames ? null : (frames ?? this.frames),
      );
}

/// Was der Imker im Dialog „Ableger bilden" festgelegt hat.
///
/// Der Dialog entscheidet nichts und schreibt nichts – er sammelt nur. Wer
/// den Ableger anlegt, ist der Bildschirm, der ihn aufgerufen hat.
class NucleusPlan {
  /// Die Ablegerart, siehe [NucleusKinds] – null, wenn keine gewählt wurde.
  final String? kind;

  /// Wohin der Ableger kommt. Darf ein anderer Stand sein als der des
  /// Muttervolks: Wer gegen den Rückflug arbeitet, stellt ihn weg.
  final String? location;
  final String? position;

  final DateTime date;

  /// Mindestens ein Eintrag; der erste ist das Volk, von dem aus gebildet
  /// wurde, und gilt als Muttervolk für die Abstammung.
  final List<NucleusDonor> donors;

  const NucleusPlan({
    required this.kind,
    required this.location,
    required this.position,
    required this.date,
    required this.donors,
  });
}

/// Den Dialog „Ableger bilden" zeigen.
///
/// [mutter] ist das Volk, an dem der Knopf sitzt: Es steht als erster
/// Spender fest und lässt sich nicht entfernen – der Ableger wird ja aus
/// ihm heraus gebildet. [alleVoelker] sind die Völker, aus denen weitere
/// Spender gewählt werden können.
Future<NucleusPlan?> askForNucleus(
  BuildContext context, {
  required HiveModel mutter,
  required List<HiveModel> alleVoelker,
  DatabaseService? db,
}) =>
    showDialog<NucleusPlan>(
      context: context,
      builder: (_) => _NucleusDialog(
        mutter: mutter,
        alleVoelker: alleVoelker,
        db: db ?? DatabaseService(),
      ),
    );

class _NucleusDialog extends StatefulWidget {
  final HiveModel mutter;
  final List<HiveModel> alleVoelker;
  final DatabaseService db;

  const _NucleusDialog({
    required this.mutter,
    required this.alleVoelker,
    required this.db,
  });

  @override
  State<_NucleusDialog> createState() => _NucleusDialogState();
}

class _NucleusDialogState extends State<_NucleusDialog> {
  String? _art;
  late String? _standort = widget.mutter.location;
  late String? _platz = widget.mutter.position;
  DateTime _datum = DateTime.now();

  /// Je Spendervolk ein Eingabefeld, in der Reihenfolge der Liste.
  final List<String> _spender = [];
  final Map<String, TextEditingController> _waben = {};

  /// Die Nummer, die der Ableger am gewählten Platz bekäme. Null, solange
  /// sie noch gerechnet wird – dann steht da kein Satz und keine erfundene
  /// Zahl.
  int? _nummer;

  @override
  void initState() {
    super.initState();
    _spender.add(widget.mutter.id);
    _waben[widget.mutter.id] = TextEditingController();
    _nummerHolen();
  }

  @override
  void dispose() {
    for (final c in _waben.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _nummerHolen() async {
    final n = await widget.db.getNextHiveNumber(
      location: _standort,
      position: _platz,
    );
    if (mounted) setState(() => _nummer = n);
  }

  /// Die Völker, die noch als Spender dazukommen können.
  ///
  /// Nur aktive und nur solche, die nicht schon dabei sind: Ein Volk zweimal
  /// zu schwächen wäre dieselbe Zeile doppelt.
  List<HiveModel> get _waehlbar => widget.alleVoelker
      .where((v) => v.isActive && !_spender.contains(v.id))
      .toList(growable: false);

  HiveModel? _volk(String id) {
    for (final v in widget.alleVoelker) {
      if (v.id == id) return v;
    }
    return null;
  }

  Future<void> _spenderDazu() async {
    final auswahl = _waehlbar;
    if (auswahl.isEmpty) return;
    final gewaehlt = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Volk dazunehmen'),
        children: [
          for (final v in auswahl)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, v.id),
              child: Text(v.displayLabel),
            ),
        ],
      ),
    );
    if (gewaehlt == null || !mounted) return;
    setState(() {
      _spender.add(gewaehlt);
      _waben[gewaehlt] = TextEditingController();
    });
  }

  void _spenderWeg(String id) {
    setState(() {
      _spender.remove(id);
      _waben.remove(id)?.dispose();
    });
  }

  InputDecoration _deco(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        border: const OutlineInputBorder(),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ableger bilden'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _artZeile(),
              const SizedBox(height: 16),
              _spenderZeilen(),
              const SizedBox(height: 16),
              _standZeile(),
              const SizedBox(height: 16),
              _datumZeile(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        ElevatedButton(
          onPressed: _fertig,
          style: ElevatedButton.styleFrom(
            backgroundColor: _peach,
            foregroundColor: Colors.white,
          ),
          child: const Text('Bilden'),
        ),
      ],
    );
  }

  void _fertig() {
    Navigator.pop(
      context,
      NucleusPlan(
        kind: _art,
        location: (_standort ?? '').trim().isEmpty ? null : _standort!.trim(),
        position: (_platz ?? '').trim().isEmpty ? null : _platz!.trim(),
        date: _datum,
        donors: [
          for (final id in _spender)
            NucleusDonor(
              hiveId: id,
              frames: int.tryParse(_waben[id]!.text.trim()),
            ),
        ],
      ),
    );
  }

  /// Die Ablegerart: ein Chip je Eintrag des Verzeichnisses.
  ///
  /// Keine Pflicht. Wer am Stand schnell teilt und erst später weiß, wie er
  /// es nennt, soll nicht zu einer Angabe gezwungen werden, die dann geraten
  /// wäre.
  Widget _artZeile() {
    final arten = NucleusKinds.all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Art',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final art in arten)
              ChoiceChip(
                label: Text(NucleusKinds.labelOf(art),
                    style: const TextStyle(fontSize: 12)),
                selected: _art == art,
                onSelected: (an) => setState(() => _art = an ? art : null),
                selectedColor: _peach.withValues(alpha: 0.3),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Steht danach im Verlauf jedes Spendervolks. Darf auch leer '
          'bleiben.',
          style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
        ),
      ],
    );
  }

  /// Die Spendervölker, je eines mit seiner Wabenzahl.
  Widget _spenderZeilen() {
    final weitereMoeglich = _waehlbar.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _spender.length == 1
              ? 'Aus diesem Volk'
              : 'Aus diesen ${_spender.length} Völkern',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < _spender.length; i++) _spenderZeile(i),
        if (weitereMoeglich)
          TextButton.icon(
            onPressed: _spenderDazu,
            icon: const Icon(Icons.add, size: 16, color: _peach),
            label: const Text('Volk dazu',
                style: TextStyle(fontSize: 12, color: _peach)),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 32),
            ),
          ),
        Text(
          _spender.length == 1
              ? 'Die Waben stehen danach im Verlauf des Muttervolks – damit '
                  'du beim nächsten Griff weißt, wie weit du es geschwächt '
                  'hast.'
              : 'Je Volk steht die Schwächung in seinem eigenen Verlauf. '
                  'Für die Abstammung gilt das erste Volk als Muttervolk.',
          style: const TextStyle(fontSize: 11, color: _muted, height: 1.35),
        ),
      ],
    );
  }

  Widget _spenderZeile(int i) {
    final id = _spender[i];
    final volk = _volk(id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Text(
              volk?.displayLabel ?? 'Volk',
              style: const TextStyle(fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(
              controller: _waben[id],
              keyboardType: TextInputType.number,
              decoration: _deco('Waben'),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          // Das erste Volk bleibt: Der Ableger wird aus ihm heraus gebildet,
          // und ein Ableger ohne jedes Spendervolk wäre keiner.
          if (i == 0)
            const SizedBox(width: 40)
          else
            IconButton(
              onPressed: () => _spenderWeg(id),
              icon: const Icon(Icons.close, size: 18, color: _muted),
              tooltip: 'Volk herausnehmen',
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  /// Wohin der Ableger kommt – vorbelegt mit dem Platz des Muttervolks.
  Widget _standZeile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Wohin er kommt',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ApiaryPickerField(
          wert: _standort,
          decoration: _deco('Standort'),
          onChanged: (wert) {
            setState(() {
              _standort = wert;
              _nummer = null;
            });
            _nummerHolen();
          },
        ),
        const SizedBox(height: 8),
        NamePickerField(
          feld: NameFields.hiveSpot,
          wert: _platz,
          decoration: _deco('Aufstellungsort'),
          onChanged: (wert) {
            setState(() {
              _platz = wert;
              _nummer = null;
            });
            _nummerHolen();
          },
        ),
        const SizedBox(height: 4),
        Text(
          _nummer == null
              ? 'Die Nummer wird gesucht …'
              : 'Er bekommt Nummer $_nummer – die nächste freie an diesem '
                  'Platz.',
          style: const TextStyle(fontSize: 11, color: _muted, height: 1.35),
        ),
      ],
    );
  }

  Widget _datumZeile() => InkWell(
        onTap: () async {
          final gewaehlt = await showDatePicker(
            context: context,
            initialDate: _datum,
            firstDate: DateTime(_datum.year - 2),
            lastDate: DateTime(_datum.year + 1),
          );
          if (gewaehlt != null && mounted) {
            setState(() => _datum = gewaehlt);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.event, size: 16, color: _peach),
              const SizedBox(width: 6),
              Text(AppUtils.formatDate(_datum),
                  style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      );
}
