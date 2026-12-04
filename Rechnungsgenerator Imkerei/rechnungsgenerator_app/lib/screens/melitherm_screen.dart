import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/honey_service.dart';
import '../services/melitherm_flow.dart';
import '../utils/app_utils.dart';
import '../widgets/place_prompt.dart';
import 'honey_bucket_screen.dart';

/// Das Melitherm, wie man es am Gerät braucht.
///
/// Hierher führt der Aufkleber am Melitherm ([ScanRoles.melitherm]): Hängt
/// nichts dran, fragt der Bildschirm, welcher Eimer anzuhängen ist und in
/// welchem Takt nachzusehen ist. Hängt etwas dran, zeigt er die Läufe – wann
/// der nächste Blick fällig ist – und schließt sie ab.
///
/// **Gezeigt werden alle laufenden Melitherm-Uhren, nicht nur die mit diesem
/// Ort** – aus demselben Grund wie am Wärmeschrank: eine Uhr hängt am Eimer
/// und nicht am Gerät. Neben jedem Eimer steht, wo er steht.
class MelithermScreen extends StatefulWidget {
  /// Der Ort des Melitherms – der Name, der am Aufkleber hängt.
  final String place;

  const MelithermScreen({super.key, required this.place});

  @override
  State<MelithermScreen> createState() => _MelithermScreenState();
}

class _MelithermScreenState extends State<MelithermScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final HoneyService _honey = HoneyService();
  final MelithermFlow _flow = MelithermFlow();

  bool _laedt = true;
  List<BucketTimerRun> _laeufe = const [];
  List<HoneyBucketModel> _frei = const [];

  /// Je Eimergröße der letzte Lauf – der Vorschlag für den nächsten.
  ///
  /// Nach Größe und nicht je Eimer: der Vorschlag hängt an der Größe, und
  /// eine Abfrage je Eimer wäre bei dreißig Eimern dreißig Abfragen für eine
  /// Handvoll verschiedener Zahlen.
  Map<double?, BucketTimerModel?> _vorschlag = const {};

  /// Hält die Restzeiten in Bewegung. Eine Uhr, die erst beim Antippen
  /// weiterspringt, ist am Gerät keine Hilfe.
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
    final laeufe = await _honey.melithermRuns();
    final imSchrank = await _honey.runningWarmers();
    final alle = await _honey.loadBuckets();
    if (!mounted) return;

    // Wer am Melitherm hängt oder im Wärmeschrank steht, kann nicht noch
    // einmal angehängt werden – er ist schon woanders. Ein leerer Eimer hat
    // nichts zu verflüssigen.
    final belegt = {
      for (final lauf in laeufe) lauf.bucket.id,
      for (final lauf in imSchrank) lauf.bucket.id,
    };
    final frei = [
      for (final stand in alle)
        if (!belegt.contains(stand.bucket.id) &&
            stand.bucket.state != HoneyStates.empty)
          stand.bucket,
    ];

    final vorschlag = <double?, BucketTimerModel?>{};
    for (final bucket in frei) {
      if (vorschlag.containsKey(bucket.bucketSizeKg)) continue;
      vorschlag[bucket.bucketSizeKg] = await _honey.lastMelitherm(bucket);
    }
    if (!mounted) return;

    setState(() {
      _laeufe = laeufe;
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

  // ── Anhängen ───────────────────────────────────────────────────

  Future<void> _anhaengen() async {
    if (_frei.isEmpty) {
      _snack('Es gibt keinen Eimer, der anzuhängen wäre.');
      return;
    }
    final wahl = await showModalBottomSheet<MelithermStartChoice>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          MelithermStartSheet(buckets: _frei, suggestions: _vorschlag),
    );
    if (wahl == null) return;

    // `firstOrNull` gibt es hier nicht: `package:collection` ist keine
    // Abhängigkeit dieses Projekts.
    final treffer = _frei.where((e) => e.id == wahl.bucketId);
    if (treffer.isEmpty) return;
    final bucket = treffer.first;

    try {
      final lauf = await _flow.start(
        bucket,
        minutes: wahl.minutes,
        repeats: wahl.repeats,
        place: widget.place,
      );
      await _laden();
      if (!mounted) return;
      // Null heißt: der Dienst hat aus den Angaben keine Uhr gemacht. Dann
      // wird auch nicht behauptet, eine liefe.
      _snack(lauf?.sentence ??
          'Daraus wird keine Uhr – Takt und Anzahl müssen mindestens 1 sein.');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  // ── Abschließen ────────────────────────────────────────────────

  /// „Durch" – der Honig ist flüssig, der Eimer kommt woandershin.
  Future<void> _durch(BucketTimerRun lauf) async {
    final bucket = lauf.bucket;
    final platz = await askForPlace(
      context,
      titel: 'Wohin kommt Eimer ${bucket.code}?',
      location: bucket.location == widget.place ? null : bucket.location,
      position: bucket.position,
    );
    // Abgebrochen heißt abgebrochen: der Lauf bleibt stehen.
    if (platz == null) return;

    await _abschliessen(lauf,
        location: platz.location, position: platz.position, durch: true);
  }

  /// „Lauf abbrechen" – die Uhr weg, am Honig und am Platz ändert sich
  /// nichts. Dafür muss gesagt sein, dass der Honig **nicht** durch ist.
  Future<void> _abbrechen(BucketTimerRun lauf) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Lauf abbrechen?'),
        content: Text(
          'Die Uhr an Eimer ${lauf.bucket.code} geht weg und die Meldungen '
          'kommen nicht mehr. Am Honig ändert sich nichts – er bleibt '
          '„${lauf.bucket.stateLabel}".',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Weiterlaufen')),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
    if (ja != true) return;
    await _abschliessen(lauf, durch: false);
  }

  Future<void> _abschliessen(
    BucketTimerRun lauf, {
    String? location,
    String? position,
    required bool durch,
  }) async {
    try {
      final zu = await _flow.finish(
        lauf.bucket,
        lauf.timer,
        location: location,
        position: position,
        throughMelitherm: durch,
      );
      await _laden();
      if (!mounted) return;
      _snack(zu.sentence);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  // ── Anzeige ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final jetzt = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Melitherm'),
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
                    _laeufe.isEmpty
                        ? 'Es hängt nichts dran.'
                        : '${_laeufe.length} ${_laeufe.length == 1 ? 'Eimer '
                            'hängt' : 'Eimer hängen'} dran.',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _anhaengen,
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: const Text('Eimer anhängen'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _peach,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final lauf in _laeufe) _zeile(lauf, jetzt),
                ],
              ),
            ),
    );
  }

  Widget _zeile(BucketTimerRun lauf, DateTime jetzt) {
    final bucket = lauf.bucket;
    final uhr = lauf.timer;
    final faellig = uhr.isFinished(jetzt);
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
                  uhr.readableNext(jetzt),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    // Durch heißt: der Takt ist abgelaufen, der Eimer hängt
                    // aber noch dran. Das ist nichts Schlimmes, nur fällig.
                    color: faellig ? Colors.red.shade700 : _peach,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${uhr.readableSchedule} · durch '
              '${AppUtils.weekdayTime(uhr.lastDueAt)}'
              '${steht.isEmpty ? '' : ' · steht: $steht'}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            if (faellig)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Der Takt ist abgelaufen – schließ den Lauf ab, wenn der '
                  'Honig durch ist.',
                  style: TextStyle(fontSize: 12, color: Colors.red),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _durch(lauf),
                  icon: const Icon(Icons.check, size: 15, color: _peach),
                  label: const Text('durch',
                      style: TextStyle(fontSize: 12, color: _peach)),
                  style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _peach)),
                ),
                TextButton(
                  onPressed: () => _abbrechen(lauf),
                  child: const Text('Lauf abbrechen',
                      style: TextStyle(fontSize: 12, color: _muted)),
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

/// Was im Anhäng-Blatt gewählt wurde.
class MelithermStartChoice {
  final String bucketId;

  /// Der Takt in Minuten und wie oft nachzusehen ist.
  final int minutes;
  final int repeats;

  const MelithermStartChoice({
    required this.bucketId,
    required this.minutes,
    required this.repeats,
  });
}

/// Welcher Eimer, in welchem Takt – in einem Blatt.
///
/// **Ein Eimer je Lauf.** Zwei Eimer gleichzeitig anzuhängen hieße, beiden
/// denselben Takt zu geben; der hängt aber an der Größe, und ein 25er braucht
/// länger als ein 12,5er. Nacheinander ist hier ehrlicher als zusammen.
class MelithermStartSheet extends StatefulWidget {
  final List<HoneyBucketModel> buckets;

  /// Je Eimergröße der letzte Lauf – daraus kommen die Vorschläge.
  final Map<double?, BucketTimerModel?> suggestions;

  const MelithermStartSheet({
    super.key,
    required this.buckets,
    required this.suggestions,
  });

  @override
  State<MelithermStartSheet> createState() => _MelithermStartSheetState();
}

class _MelithermStartSheetState extends State<MelithermStartSheet> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  String? _gewaehlt;
  final _minuten = TextEditingController();
  final _wieOft = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Ein Eimer allein ist der Normalfall am Gerät – der steht gleich an.
    if (widget.buckets.length == 1) _waehlen(widget.buckets.first);
  }

  @override
  void dispose() {
    _minuten.dispose();
    _wieOft.dispose();
    super.dispose();
  }

  /// Der letzte Lauf eines Eimers dieser Größe – oder null.
  BucketTimerModel? _letzter(HoneyBucketModel bucket) =>
      widget.suggestions[bucket.bucketSizeKg];

  /// Der gewählte Eimer – null, solange keiner gewählt ist.
  ///
  /// Von Hand gesucht, weil `firstOrNull` zu `package:collection` gehört und
  /// das keine Abhängigkeit dieses Projekts ist.
  HoneyBucketModel? get _eimer {
    for (final bucket in widget.buckets) {
      if (bucket.id == _gewaehlt) return bucket;
    }
    return null;
  }

  void _waehlen(HoneyBucketModel bucket) {
    setState(() {
      _gewaehlt = bucket.id;
      final letzter = _letzter(bucket);
      // Der letzte Lauf dieser Größe geht vor; gab es keinen, steht der
      // übliche Takt aus dem Betrieb da (siehe
      // [BucketTimerModel.melithermStartMinutes]). Dass es ein Startwert und
      // keine gemessene Zahl ist, sagt [_herkunft] darunter.
      if (letzter == null) {
        _minuten.text = '${BucketTimerModel.melithermStartMinutes}';
        _wieOft.text = '${BucketTimerModel.melithermStartRepeats}';
        return;
      }
      _minuten.text = '${letzter.intervalMinutes}';
      _wieOft.text = '${letzter.repeats}';
    });
  }

  /// Woher die Zahlen in den Feldern kommen – oder dass es sie noch nicht
  /// gibt. Ohne diesen Satz stünde eine Zahl da, die niemand erklärt.
  String _herkunft(HoneyBucketModel bucket) {
    final letzter = _letzter(bucket);
    final groesse = bucket.bucketSizeKg == null
        ? 'ohne Größenangabe'
        : '${AppUtils.formatNumber(bucket.bucketSizeKg!)} kg';
    if (letzter == null) {
      final start = BucketTimerModel.readableMinutes(
          BucketTimerModel.melithermStartMinutes);
      return 'Noch kein Melitherm-Lauf an einem Eimer $groesse – darum steht '
          'hier der übliche Takt: alle $start, '
          '${BucketTimerModel.melithermStartRepeats} ×. Ändere ihn, wenn du '
          'anders arbeitest; ab dem nächsten Mal steht hier dein letzter Lauf.';
    }
    return 'Vom letzten Lauf an einem Eimer $groesse: '
        '${letzter.readableSchedule}.';
  }

  void _uebernehmen() {
    final minuten = int.tryParse(_minuten.text.trim()) ?? 0;
    final wieOft = int.tryParse(_wieOft.text.trim()) ?? 0;
    Navigator.of(context).pop(MelithermStartChoice(
      bucketId: _gewaehlt!,
      minutes: minuten,
      repeats: wieOft,
    ));
  }

  /// Übernehmen geht erst, wenn beides brauchbar ist. Die Regel dazu steht im
  /// Dienst ([HoneyService.startTimer]); hier wird nur der Knopf grau, damit
  /// niemand gegen eine Meldung tippt.
  bool get _brauchbar {
    if (_gewaehlt == null) return false;
    final minuten = int.tryParse(_minuten.text.trim()) ?? 0;
    final wieOft = int.tryParse(_wieOft.text.trim()) ?? 0;
    return minuten >= 1 && wieOft >= 1;
  }

  @override
  Widget build(BuildContext context) {
    final gewaehlt = _eimer;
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
              const Text('Welcher Eimer kommt ans Melitherm?',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text(
                'Der Takt sagt, wann die App dich zum Nachsehen ruft. Er '
                'hält den Lauf nicht an; er erinnert nur.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 12),
              for (final bucket in widget.buckets)
                _eimerZeile(bucket, bucket.id == _gewaehlt),
              const Divider(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minuten,
                      enabled: gewaehlt != null,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'alle wie viele Minuten?',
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
                      enabled: gewaehlt != null,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      onChanged: (_) => setState(() {}),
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
              Text(
                gewaehlt == null
                    ? 'Wähle einen Eimer – dann steht hier, was beim letzten '
                        'Lauf dieser Größe eingetragen war.'
                    : _herkunft(gewaehlt),
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _brauchbar ? _uebernehmen : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _peach,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Anhängen'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eimerZeile(HoneyBucketModel bucket, bool an) {
    return InkWell(
      onTap: () => _waehlen(bucket),
      child: Row(
        children: [
          // Ein Punkt und kein `Radio`: die ganze Zeile ist der Knopf, und
          // ein zweites Antippziel darin wäre nur eine zweite Stelle, die
          // dasselbe tut.
          Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(
              an ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              size: 20,
              color: an ? _peach : _muted,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${bucket.code} · ${bucket.varietyLabel}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: an ? FontWeight.bold : FontWeight.normal,
                    )),
                Text(
                  bucket.crystallization == null
                      ? bucket.stateLabel
                      : '${bucket.stateLabel} · '
                          '${HoneyCrystallization.labelOf(bucket.crystallization!)}',
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
