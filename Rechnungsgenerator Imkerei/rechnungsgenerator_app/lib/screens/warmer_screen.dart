import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/honey_service.dart';
import '../services/warmer_flow.dart';
import '../widgets/place_prompt.dart';
import 'honey_bucket_screen.dart';

/// Der Wärmeschrank, wie man ihn am Schrank braucht.
///
/// Hierher führt der Aufkleber am Schrank ([ScanRoles.warmer]): Steht nichts
/// drin, fragt der Bildschirm, welche Eimer hineinkommen, wie lange und was
/// zwischendurch zu tun ist. Steht etwas drin, zeigt er die Uhren – welcher
/// Eimer wie lange noch – und nimmt sie wieder heraus.
///
/// **Gezeigt werden alle laufenden Uhren, nicht nur die mit diesem Ort.**
/// Eine Uhr ist eine Verlaufszeile am Eimer und hängt an keinem Schrank; wer
/// zwei Schränke hat, sieht an jedem beide Listen, und neben jedem Eimer
/// steht, wo er steht. Das ist weniger falsch als eine Auswahl nach dem
/// Ortsnamen, die Eimer aus der Zeit vor Build 48 verschwinden ließe.
class WarmerScreen extends StatefulWidget {
  /// Der Ort des Schranks – der Name, der am Aufkleber hängt.
  final String place;

  const WarmerScreen({super.key, required this.place});

  @override
  State<WarmerScreen> createState() => _WarmerScreenState();
}

class _WarmerScreenState extends State<WarmerScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final HoneyService _honey = HoneyService();
  final WarmerFlow _flow = WarmerFlow();

  bool _laedt = true;
  List<WarmerTimer> _drin = const [];
  Map<String, List<BucketTimerModel>> _uhren = const {};
  List<HoneyBucketModel> _frei = const [];

  /// Je freier Eimer die vorgeschlagene Dauer – gerechnet im Dienst, damit
  /// das Eingabefeld keine andere Zahl zeigt als die Uhr nimmt.
  Map<String, int> _vorschlag = const {};

  /// Hält die Restzeiten in Bewegung. Eine Uhr, die erst beim Antippen
  /// weiterspringt, ist am Schrank keine Hilfe.
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _laden() async {
    final drin = await _honey.runningWarmers();
    final alle = await _honey.loadBuckets();
    final uhren = <String, List<BucketTimerModel>>{};
    for (final lauf in drin) {
      uhren[lauf.bucket.id] = await _honey.timersOf(lauf.bucket);
    }
    if (!mounted) return;

    final imSchrank = {for (final lauf in drin) lauf.bucket.id};
    final frei = [
      for (final stand in alle)
        if (!imSchrank.contains(stand.bucket.id) &&
            stand.bucket.state != HoneyStates.empty)
          stand.bucket,
    ];
    final vorschlag = <String, int>{};
    for (final bucket in frei) {
      vorschlag[bucket.id] = await _honey.suggestedWarmerHours(bucket);
    }
    if (!mounted) return;

    setState(() {
      _drin = drin;
      _uhren = uhren;
      // Ein leerer Eimer hat nichts zu wärmen. Alles andere darf hinein –
      // auch Futterhonig, der zum Abfüllen flüssig sein muss.
      _frei = frei;
      _vorschlag = vorschlag;
      _laedt = false;
    });
    _ticker ??= Timer.periodic(
        const Duration(minutes: 1), (_) => mounted ? setState(() {}) : null);
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: err ? Colors.red.shade700 : null,
    ));
  }

  // ── Hineinstellen ──────────────────────────────────────────────

  Future<void> _hineinstellen() async {
    if (_frei.isEmpty) {
      _snack('Es gibt keinen Eimer, der hineinkönnte.');
      return;
    }
    final wahl = await showModalBottomSheet<WarmerPutInChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          WarmerPutInSheet(buckets: _frei, suggestions: _vorschlag),
    );
    if (wahl == null || wahl.hours.isEmpty) return;

    try {
      var eingestellt = 0;
      String? satz;
      for (final bucket in _frei) {
        if (!wahl.hours.containsKey(bucket.id)) continue;
        final rein = await _flow.putIn(
          bucket,
          hours: wahl.hours[bucket.id],
          place: widget.place,
          wishes: wahl.wishes,
        );
        eingestellt++;
        satz ??= rein.sentence;
      }
      await _laden();
      if (!mounted) return;
      // Bei einem Eimer der ganze Satz, bei mehreren die Zahl: fünf Sätze
      // hintereinander liest am Schrank niemand.
      _snack(eingestellt == 1
          ? satz!
          : '$eingestellt Eimer stehen drin – die Uhren laufen.');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  // ── Herausnehmen ───────────────────────────────────────────────

  Future<void> _herausnehmen(HoneyBucketModel bucket) async {
    final platz = await askForPlace(
      context,
      titel: 'Wohin kommt Eimer ${bucket.code}?',
      location: bucket.location == widget.place ? null : bucket.location,
      position: bucket.position,
    );
    // Abgebrochen heißt abgebrochen: der Eimer bleibt drin, die Uhr läuft.
    if (platz == null) return;

    final danach = await _massnahme(bucket);
    if (danach == null) return;

    try {
      final raus = await _flow.takeOut(
        bucket,
        location: platz.location,
        position: platz.position,
        state: danach.state,
        melitherm: danach.melitherm,
      );
      await _laden();
      if (!mounted) return;
      _snack(raus.sentence);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// „Und was wird daraus?" – die Maßnahme nach dem Schrank.
  ///
  /// Angeboten wird nur, was die App wirklich tut: der Weg durchs Melitherm
  /// und die Haken der Kette. „Gerührt" ist in dieser App kein eigener
  /// Vorgang, sondern der Haken „geimpft – täglich rühren".
  Future<_Massnahme?> _massnahme(HoneyBucketModel bucket) {
    return showDialog<_Massnahme>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Und danach?'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'Was mit dem Eimer geschieht, sobald er heraus ist. '
              '„Nichts" ist eine gute Antwort – der Haken lässt sich am '
              'Eimer jederzeit setzen.',
              style: TextStyle(fontSize: 12, color: _muted),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(const _Massnahme()),
            child: const Text('nichts', style: TextStyle(fontSize: 15)),
          ),
          SimpleDialogOption(
            onPressed: () =>
                Navigator.of(dialog).pop(const _Massnahme(melitherm: true)),
            child: const Text('durch das Melitherm',
                style: TextStyle(fontSize: 15)),
          ),
          for (final zustand in HoneyStates.steps)
            if (zustand != bucket.state)
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.of(dialog).pop(_Massnahme(state: zustand)),
                child: Text(HoneyStates.labelOf(zustand),
                    style: const TextStyle(fontSize: 15)),
              ),
          const Divider(height: 8),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen', style: TextStyle(color: _muted)),
          ),
        ],
      ),
    );
  }

  // ── Anzeige ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final jetzt = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wärmeschrank'),
        backgroundColor: _peach,
        foregroundColor: Colors.white,
      ),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _laden,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(widget.place,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    _drin.isEmpty
                        ? 'Es steht nichts drin.'
                        : '${_drin.length} Eimer drin.',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _hineinstellen,
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Eimer hineinstellen'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _peach,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final lauf in _drin) _zeile(lauf, jetzt),
                ],
              ),
            ),
    );
  }

  Widget _zeile(WarmerTimer lauf, DateTime jetzt) {
    final bucket = lauf.bucket;
    final uhr = lauf.warmer;
    final uhren = _uhren[bucket.id] ?? const <BucketTimerModel>[];
    final zuLang = uhr.isTooLong(jetzt);
    final steht = PlaceName.join(bucket.location, bucket.position);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${bucket.code} · ${bucket.varietyLabel}',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  uhr.readableRemaining(jetzt),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: zuLang ? Colors.red.shade700 : _peach,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${uhr.requiredHours} h · ${WarmerFlow.fertigText(uhr.dueAt)}'
              '${steht.isEmpty ? '' : ' · steht: $steht'}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            if (zuLang)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Steht zu lange: bei 40 °C über Tage steigt der HMF.',
                  style: TextStyle(fontSize: 12, color: Colors.red),
                ),
              ),
            for (final u in uhren)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const Icon(Icons.alarm, size: 14, color: _muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${u.label} – ${u.readableNext(jetzt)}',
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _herausnehmen(bucket),
                  icon: const Icon(Icons.upload_outlined,
                      size: 15, color: _peach),
                  label: const Text('herausnehmen',
                      style: TextStyle(fontSize: 12, color: _peach)),
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _peach)),
                ),
                TextButton(
                  onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => HoneyBucketScreen(bucketId: bucket.id),
                    ));
                    await _laden();
                  },
                  child: const Text('Eimer ansehen',
                      style: TextStyle(fontSize: 12, color: _muted)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Die Maßnahme nach dem Schrank – genau eines von dreien.
class _Massnahme {
  final bool melitherm;
  final String? state;

  const _Massnahme({this.melitherm = false, this.state});
}

/// Was im Einstell-Blatt gewählt wurde.
class WarmerPutInChoice {
  /// Je gewählter Eimer die Stunden – null heißt „nimm deine Regel".
  /// Wer nicht in der Zuordnung steht, kommt nicht hinein.
  final Map<String, int?> hours;

  /// Die Maßnahmen – sie gelten für alle gewählten Eimer, weil sie an der
  /// Arbeit hängen und nicht am einzelnen Eimer: „nach 6 h drehen" meint
  /// alles, was jetzt hineinkommt.
  final List<TimerWish> wishes;

  const WarmerPutInChoice({required this.hours, required this.wishes});
}

/// Welche Eimer, wie lange, und was zwischendurch zu tun ist — in einem
/// Blatt.
///
/// Drei Fragen hintereinander als drei Dialoge wären am Schrank drei
/// Gelegenheiten, sich zu vertippen und von vorn anzufangen. Hier steht
/// alles zusammen und wird mit einem Knopf übernommen.
class WarmerPutInSheet extends StatefulWidget {
  final List<HoneyBucketModel> buckets;

  /// Je Eimer die vorgeschlagene Dauer, gerechnet im Dienst.
  final Map<String, int> suggestions;

  const WarmerPutInSheet({
    super.key,
    required this.buckets,
    required this.suggestions,
  });

  @override
  State<WarmerPutInSheet> createState() => _WarmerPutInSheetState();
}

class _WarmerPutInSheetState extends State<WarmerPutInSheet> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  /// Vorschläge, keine Vorschrift: was am Wärmeschrank zu tun ist, weiß der
  /// Imker besser als diese Liste.
  static const List<String> _vorschlaege = [
    'Eimer drehen',
    'Eimer tauschen',
    'nachsehen',
  ];

  final Set<String> _gewaehlt = {};
  final Map<String, TextEditingController> _stunden = {};
  final List<TimerWish> _massnahmen = [];

  @override
  void initState() {
    super.initState();
    for (final bucket in widget.buckets) {
      _stunden[bucket.id] = TextEditingController();
    }
    // Ein Eimer allein ist der Normalfall am Schrank – der steht gleich an.
    if (widget.buckets.length == 1) _umschalten(widget.buckets.first);
  }

  @override
  void dispose() {
    for (final feld in _stunden.values) {
      feld.dispose();
    }
    super.dispose();
  }

  /// Der Vorschlag für diesen Eimer: beim ersten Mal lang, danach kurz.
  ///
  /// Gerechnet hat ihn der Dienst ([HoneyService.suggestedWarmerHours]);
  /// hier steht nur, wohin er geschrieben wird. Fehlt er, bleibt das Feld
  /// leer und der Dienst entscheidet selbst.
  int? _vorschlag(HoneyBucketModel bucket) => widget.suggestions[bucket.id];

  void _umschalten(HoneyBucketModel bucket) {
    setState(() {
      if (_gewaehlt.remove(bucket.id)) return;
      _gewaehlt.add(bucket.id);
      final vorschlag = _vorschlag(bucket);
      if (vorschlag != null && _stunden[bucket.id]!.text.trim().isEmpty) {
        _stunden[bucket.id]!.text = '$vorschlag';
      }
    });
  }

  Future<void> _massnahmeHinzu() async {
    final wunsch = await showDialog<TimerWish>(
      context: context,
      builder: (_) => const _WishDialog(vorschlaege: _vorschlaege),
    );
    if (wunsch == null) return;
    setState(() => _massnahmen.add(wunsch));
  }

  void _uebernehmen() {
    final stunden = <String, int?>{};
    for (final id in _gewaehlt) {
      final zahl = int.tryParse(_stunden[id]!.text.trim());
      // Unbrauchbares wird nicht geraten: steht keine brauchbare Zahl da,
      // geht der Eimer ohne Angabe hinein und der Dienst nimmt seine eigene
      // Regel. Gewählt hat den Eimer der Imker, das bleibt.
      stunden[id] = (zahl == null || zahl < 1 || zahl > 500) ? null : zahl;
    }
    Navigator.of(context)
        .pop(WarmerPutInChoice(hours: stunden, wishes: _massnahmen));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Welche Eimer kommen hinein?',
                  style:
                      TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text(
                'Die Stunden stehen als Vorschlag da und lassen sich '
                'ändern – ein stark kandierter 25er braucht länger als ein '
                'angetauter Rest.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 12),
              for (final bucket in widget.buckets)
                _eimerZeile(bucket, _gewaehlt.contains(bucket.id)),
              const Divider(height: 24),
              Row(
                children: [
                  const Expanded(
                    child: Text('Maßnahmen zwischendurch',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                  TextButton.icon(
                    onPressed: _massnahmeHinzu,
                    icon: const Icon(Icons.add, size: 16, color: _peach),
                    label: const Text('hinzufügen',
                        style: TextStyle(fontSize: 12, color: _peach)),
                  ),
                ],
              ),
              if (_massnahmen.isEmpty)
                const Text(
                  'Keine. Mit einer meldet sich die App zur Zeit, die du '
                  'angibst – „nach 6 h Eimer drehen".',
                  style: TextStyle(fontSize: 12, color: _muted),
                ),
              for (var i = 0; i < _massnahmen.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.alarm, size: 14, color: _muted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${_massnahmen[i].label} – '
                          '${BucketTimerModel.readableMinutes(_massnahmen[i].minutes)}'
                          '${_massnahmen[i].repeats > 1 ? ', ${_massnahmen[i].repeats} ×' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 16),
                        color: _muted,
                        onPressed: () =>
                            setState(() => _massnahmen.removeAt(i)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _gewaehlt.isEmpty ? null : _uebernehmen,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _peach,
                  foregroundColor: Colors.white,
                ),
                child: Text(_gewaehlt.length <= 1
                    ? 'Hineinstellen'
                    : '${_gewaehlt.length} Eimer hineinstellen'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eimerZeile(HoneyBucketModel bucket, bool an) {
    return Row(
      children: [
        Checkbox(
          value: an,
          activeColor: _peach,
          onChanged: (_) => _umschalten(bucket),
        ),
        Expanded(
          child: GestureDetector(
            onTap: () => _umschalten(bucket),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${bucket.code} · ${bucket.varietyLabel}',
                    style: const TextStyle(fontSize: 14)),
                Text(
                  bucket.stateLabel,
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: 72,
          child: TextField(
            controller: _stunden[bucket.id],
            enabled: an,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(
              labelText: 'h',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ],
    );
  }
}

/// Eine Maßnahme eingeben: was, nach welcher Zeit, wie oft.
class _WishDialog extends StatefulWidget {
  final List<String> vorschlaege;

  const _WishDialog({required this.vorschlaege});

  @override
  State<_WishDialog> createState() => _WishDialogState();
}

class _WishDialogState extends State<_WishDialog> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final _was = TextEditingController();
  final _minuten = TextEditingController(text: '360');
  final _wieOft = TextEditingController(text: '1');

  @override
  void dispose() {
    _was.dispose();
    _minuten.dispose();
    _wieOft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Maßnahme'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _was,
            decoration: const InputDecoration(
              labelText: 'Was ist zu tun?',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (final v in widget.vorschlaege)
                ActionChip(
                  label: Text(v, style: const TextStyle(fontSize: 11)),
                  onPressed: () => setState(() => _was.text = v),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minuten,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'nach wie vielen Minuten?',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 80,
                child: TextField(
                  controller: _wieOft,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    labelText: 'wie oft',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Mehr als einmal heißt: immer wieder nach dieser Zeit – '
            '„alle 12 h drehen, 4 ×".',
            style: TextStyle(fontSize: 11, color: _muted),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        TextButton(
          onPressed: () {
            final was = _was.text.trim();
            final minuten = int.tryParse(_minuten.text.trim()) ?? 0;
            // Unvollständig heißt nichts: eine Maßnahme ohne Namen oder
            // ohne Zeit wäre ein Wecker, der nichts sagt.
            if (was.isEmpty || minuten < 1) {
              Navigator.of(context).pop();
              return;
            }
            final wieOft = int.tryParse(_wieOft.text.trim()) ?? 1;
            Navigator.of(context).pop(TimerWish(
              label: was,
              minutes: minuten,
              repeats: wieOft < 1 ? 1 : wieOft,
            ));
          },
          child: const Text('Übernehmen', style: TextStyle(color: _peach)),
        ),
      ],
    );
  }
}
