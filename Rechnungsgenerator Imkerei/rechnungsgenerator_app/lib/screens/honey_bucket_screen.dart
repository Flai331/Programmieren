import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/models.dart';
import '../services/booking_service.dart';
import '../services/database_service.dart';
import '../services/honey_service.dart';
import '../services/pdf_label_service.dart';
import '../services/tapo_klap.dart' show TapoResult;
import '../services/tapo_service.dart';
import '../services/warmer_alarms.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../utils/label_sharing.dart';
import '../utils/photo_storage.dart';
import '../widgets/origin_fields.dart';
import '../widgets/chip_write_button.dart';
import '../widgets/scan_codes_card.dart';
import 'booking_rules_screen.dart';
import 'stock_item_screen.dart';

/// Ein Eimer Honig: was drin ist, in welchem Zustand, wo er steht.
///
/// Der Code steht groß oben – er ist die Verbindung zwischen dem, was mit
/// Stift auf dem Eimer steht, und dem Datensatz hier. Darunter der Hinweis,
/// was genau aufzumalen ist.
class HoneyBucketScreen extends StatefulWidget {
  final String bucketId;

  /// Gleich den Abfüll-Dialog öffnen. Kommt von der Kamera-Lesung: Wer
  /// „abgefüllt" antippt, während er den Eimer in der Hand hat, soll
  /// nicht erst durch den Bildschirm suchen müssen.
  final bool startBottling;

  const HoneyBucketScreen({
    Key? key,
    required this.bucketId,
    this.startBottling = false,
  }) : super(key: key);

  @override
  State<HoneyBucketScreen> createState() => _HoneyBucketScreenState();
}

class _HoneyBucketScreenState extends State<HoneyBucketScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  /// Zählt hoch, wenn sich die gelernten Codes geändert haben. Damit
  /// lädt [ScanCodesCard] neu, ohne dass dieser Bildschirm ihre Liste
  /// führt.
  int _codeStand = 0;

  final _db = DatabaseService();
  final _honey = HoneyService();
  final _alarms = WarmerAlarms();
  final _tapo = TapoService();

  /// Darf die App melden? Erst gefragt, wenn eine Uhr läuft – vorher gilt
  /// keine Nachricht als gute Nachricht.
  bool _canNotify = true;

  /// Was der Stecker beim letzten Nachfragen sagte. Null heißt: nicht
  /// eingerichtet, nicht gefragt oder nicht erreichbar – und aus keinem
  /// Befund wird keine Warnung gebaut.
  TapoState? _schrank;

  /// Läuft gerade ein Auftrag an den Stecker? Hält den Knopf fest, damit
  /// nicht zwei Sitzungen gleichzeitig am Gerät hängen.
  bool _schrankBeschaeftigt = false;

  HoneyBucketModel? _bucket;
  double _bottledKg = 0;
  double _withdrawnKg = 0;

  /// Als Tara und Rückstellprobe weggebuchter Rest.
  double _remainderKg = 0;
  List<HoneyBucketEventModel> _events = [];
  bool _loading = true;

  /// Hat sich etwas geändert, das die Liste dahinter neu laden muss?
  bool _dirty = false;

  /// Wurde der Abfüll-Dialog aus [HoneyBucketScreen.startBottling] schon
  /// geöffnet? Nur beim ersten Laden – danach lädt der Bildschirm nach
  /// jeder Buchung neu, und ein zweiter Dialog wäre eine Falle.
  bool _bottlingOffered = false;

  /// Hält die Wärmeschrank-Uhr am Laufen, solange eine läuft.
  ///
  /// Einmal je Minute genügt: die Uhr zählt Stunden. Läuft keine, läuft auch
  /// kein Timer – ein Bildschirm, der ohne Not aufwacht, kostet nur Strom.
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Eimer');
    _load();
  }

  Future<void> _load() async {
    try {
      final bucket = await _db.getHoneyBucket(widget.bucketId);
      final bottled = await _db.getBottledKgPerBucket();
      final withdrawn = await _db.getWithdrawnKgPerBucket();
      final rest = await _db.getRemainderKgPerBucket();
      final events = await _db.getHoneyEvents(widget.bucketId);
      if (!mounted) return;
      setState(() {
        _bucket = bucket;
        _bottledKg = bottled[widget.bucketId] ?? 0;
        _withdrawnKg = withdrawn[widget.bucketId] ?? 0;
        _remainderKg = rest[widget.bucketId] ?? 0;
        _events = events;
        _loading = false;
      });
      final uhr = HoneyWarmer.fromEvents(events);
      _syncTicker(uhr != null);
      if (uhr != null) {
        final darf = await _alarms.canNotify();
        if (mounted && darf != _canNotify) setState(() => _canNotify = darf);
        // Nicht abgewartet: der Bildschirm steht schon, und die Frage an den
        // Stecker darf ihn nicht aufhalten.
        _askPlug();
      } else if (_schrank != null) {
        setState(() => _schrank = null);
      }
      if (widget.startBottling && !_bottlingOffered && bucket != null) {
        _bottlingOffered = true;
        // Erst nach dem Aufbau: Der Dialog braucht einen fertigen
        // Bildschirm hinter sich, sonst steht er über dem Ladekreis.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _bottle();
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('Fehler beim Laden: $e', err: true);
    }
  }

  /// Den Stecker am Wärmeschrank fragen, wie es dort aussieht.
  ///
  /// Nur wenn eine Uhr läuft: ohne Uhr gibt es nichts abzugleichen, und jede
  /// Frage kostet im schlechtesten Fall die Zeitgrenze. Ohne eingerichteten
  /// Stecker wird gar nicht ins Netz gegriffen – das hält der Dienst selbst
  /// so.
  Future<void> _askPlug() async {
    if (!_tapo.isConfigured) return;
    final ergebnis = await _tapo.read();
    if (!mounted) return;
    setState(() => _schrank = ergebnis.ok ? ergebnis.value : null);
  }

  HoneyBucketStatus get _status => HoneyBucketStatus(
        bucket: _bucket!,
        bottledKg: _bottledKg,
        withdrawnKg: _withdrawnKg,
        remainderKg: _remainderKg,
      );

  // ── Zustand ────────────────────────────────────────────────────

  /// Einen Schritt weiter in der Kette – der häufigste Griff.
  Future<void> _advance() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final naechster = HoneyStates.next(bucket.state);
    if (naechster == null) return;
    await _applyState(naechster);
  }

  /// Einen Haken setzen oder wieder wegnehmen.
  ///
  /// Die Kette kennt keine Lücken: Haken 3 heißt, dass 1 und 2 vorbei sind.
  /// Darum hakt ein Antippen alles bis dorthin mit an, und ein gesetzter
  /// Haken nimmt sich selbst und alles danach wieder weg. Haken 1 bleibt
  /// stehen – geschleudert ist der Honig, sonst gäbe es den Eimer nicht.
  Future<void> _toggleTick(int nummer) async {
    final bucket = _bucket;
    if (bucket == null) return;
    final gesetzt = HoneyStates.ticksOf(bucket.state);
    final ziel = HoneyStates.ticksAfterTap(current: gesetzt, tapped: nummer);
    if (ziel == null) {
      _snack('Geschleudert ist er auf jeden Fall – der Haken bleibt.');
      return;
    }

    // Mehr als einen Haken auf einmal zu verlieren ist selten Absicht.
    if (gesetzt - ziel > 1) {
      final zurueck = HoneyStates.labelOf(HoneyStates.stateForTicks(ziel));
      final ok = await _confirm(
        titel: 'Haken zurücknehmen',
        text: 'Das nimmt ${gesetzt - ziel} Haken weg. Der Eimer steht '
            'danach wieder auf „$zurueck".',
        knopf: 'Zurücknehmen',
      );
      if (ok != true) return;
    }

    await _applyState(HoneyStates.stateForTicks(ziel));
  }

  /// Den Zustand schreiben und sagen, was jetzt auf den Eimer gehört.
  Future<void> _applyState(String neuer, {String? note}) async {
    final bucket = _bucket;
    if (bucket == null || neuer == bucket.state) return;
    try {
      await _honey.setState(bucket, neuer, note: note);
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snackState(neuer);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  void _snackState(String zustand) {
    final striche = HoneyStates.strokeHint(zustand);
    _snack(striche.isEmpty
        ? '✓ ${HoneyStates.labelOf(zustand)}'
        : '✓ ${HoneyStates.labelOf(zustand)} – jetzt $striche auf den Eimer');
  }

  // ── Neben die Kette und zurück ─────────────────────────────────

  /// Den Eimer neben die Kette stellen: „nicht zum Abfüllen" oder
  /// „Futter-/Backhonig".
  ///
  /// Der kurze Freitext wird die Notiz der Zustandszeile im Verlauf. Er darf
  /// leer bleiben – „Futterhonig" sagt für sich genug, und eine Pflichtangabe
  /// würde nur mit „x" gefüllt.
  Future<void> _setAside(String zustand) async {
    final bucket = _bucket;
    if (bucket == null) return;
    final grund = await _askText(
      titel: HoneyStates.labelOf(zustand),
      text: 'Wofür ist dieser Honig bestimmt? Steht nachher im Verlauf. '
          'Leer lassen ist in Ordnung.',
      feld: 'wofür?',
      knopf: 'Übernehmen',
    );
    if (grund == null) return;
    await _applyState(zustand, note: grund.isEmpty ? null : grund);
  }

  /// Zurück in die Kette – auf den Haken, der zuletzt gesetzt war.
  ///
  /// Gelesen wird der Verlauf, nicht geraten. Findet sich dort kein
  /// Kettenzustand, wird es der erste Haken: lieber behaupten, es sei noch
  /// nichts getan, als Arbeit als erledigt ausgeben.
  Future<void> _backToChain() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final ziel = _lastChainState();
    final ok = await _confirm(
      titel: 'Zurück in die Kette',
      text: 'Der Eimer steht danach wieder auf '
          '„${HoneyStates.labelOf(ziel)}" und lässt sich abfüllen.',
      knopf: 'Zurückstellen',
    );
    if (ok != true) return;
    await _applyState(ziel, note: 'zurück in die Kette');
  }

  /// Der letzte Zustand aus dem Verlauf, der ein Haken war.
  String _lastChainState() {
    for (final e in _events) {
      if (e.kind != HoneyEventKinds.state) continue;
      final roh = (e.state ?? '').trim();
      if (roh.isEmpty) continue;
      final wert = HoneyStates.normalize(roh);
      if (!HoneyStates.isAside(wert)) return wert;
    }
    return HoneyStates.stateForTicks(1);
  }

  /// Der Freitext, mit dem der Eimer neben die Kette gestellt wurde.
  String? _asideReason(HoneyBucketModel bucket) {
    for (final e in _events) {
      if (e.kind != HoneyEventKinds.state) continue;
      if (e.state != bucket.state) continue;
      final notiz = (e.note ?? '').trim();
      return notiz.isEmpty ? null : notiz;
    }
    return null;
  }

  // ── Entnahme ohne Gläser ───────────────────────────────────────

  /// Honig aus dem Eimer buchen, der nicht in Gläser geht.
  Future<void> _withdraw() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final rest = _status.currentKg;
    if (rest <= 0) {
      _snack('Der Eimer ist leer');
      return;
    }

    final kgCtrl =
        TextEditingController(text: AppUtils.formatNumber(rest));
    final notizCtrl = TextEditingController();
    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF18181c),
        title: const Text('Entnahme buchen', style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ohne Gläser – es wird nichts im Lager gebucht. Im Eimer sind '
              'noch ${AppUtils.formatNumber(rest)} kg.',
              style: const TextStyle(fontSize: 11, color: _muted, height: 1.35),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: kgCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true),
              decoration: const InputDecoration(
                labelText: 'kg',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notizCtrl,
              decoration: const InputDecoration(
                labelText: 'wofür? (kann leer bleiben)',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Abbrechen'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Buchen'),
          ),
        ],
      ),
    );

    // Eine unlesbare Eingabe wird 0 und läuft damit in die Abweisung des
    // Dienstes – mit demselben Satz, den auch eine zu große Menge bekommt.
    final kg = AppUtils.parseNumber(kgCtrl.text) ?? 0;
    final notiz = notizCtrl.text.trim();
    kgCtrl.dispose();
    notizCtrl.dispose();
    if (bestaetigt != true) return;

    try {
      await _honey.withdraw(
        bucket: bucket,
        kg: kg,
        note: notiz.isEmpty ? null : notiz,
      );
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snack('✓ ${AppUtils.formatNumber(kg)} kg entnommen');
    } on HoneyInputException catch (e) {
      // Die Meldung ist für den Imker geschrieben – unverändert zeigen.
      if (mounted) _snack(e.message, err: true);
    } catch (e) {
      if (mounted) _snack('Fehler: $e', err: true);
    }
  }

  // ── Markierung ─────────────────────────────────────────────────

  /// Grob kristallin oder kandiert vermerken – nochmal tippen nimmt es weg.
  ///
  /// Das ist kein Haken: der Honig bleibt stehen, wo er stand. Die Markierung
  /// sagt nur, dass er so nicht abgefüllt werden kann.
  Future<void> _toggleCrystallization(String wert) async {
    final bucket = _bucket;
    if (bucket == null) return;
    final neu = bucket.crystallization == wert ? null : wert;
    try {
      await _honey.setCrystallization(bucket, neu);
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snack(neu == null
          ? 'Markierung abgenommen'
          : '${HoneyCrystallization.labelOf(neu)} vermerkt');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Durch das Melitherm – der Weg zurück aus grob und kandiert.
  Future<void> _throughMelitherm() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final erster = HoneyStates.stateForTicks(1);
    final ok = await _confirm(
      titel: 'Durch das Melitherm',
      text: 'Danach ist der Honig wieder flüssig: die Markierung fällt weg '
          'und der Eimer steht wieder auf '
          '„${HoneyStates.labelOf(erster)}". Impfen und Rühren kommen '
          'also noch einmal.',
      knopf: 'Ist durchgelaufen',
    );
    if (ok != true) return;
    try {
      await _honey.throughMelitherm(bucket);
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snackState(erster);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  // ── Wärmeschrank ───────────────────────────────────────────────

  void _syncTicker(bool laeuft) {
    if (laeuft) {
      _ticker ??= Timer.periodic(
          const Duration(minutes: 1), (_) => mounted ? setState(() {}) : null);
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// Den Eimer in den Schrank stellen. Von Hand – ein Haken sagt nicht, wo
  /// der Eimer steht.
  Future<void> _startWarmer() async {
    final bucket = _bucket;
    if (bucket == null) return;
    try {
      final uhr = await _honey.startWarmer(bucket);
      _dirty = true;

      // Erst jetzt nach der Erlaubnis fragen: hier ist der Grund sichtbar.
      var darf = await _alarms.canNotify();
      if (!darf) darf = await _alarms.requestPermission();
      // Beide Weckzeiten: „fertig" und die Höchstdauer, die den Honig
      // schützt. Gezählt wird nur, ob überhaupt eine steht.
      final gesetzt = darf &&
          await _alarms.scheduleAll(bucket: bucket, warmer: uhr) > 0;

      // Jetzt, und nur jetzt: Wer den Eimer hineinstellt, steht neben dem
      // Schrank und damit im richtigen WLAN. Also wird hier alles erledigt,
      // was später nicht mehr geht – einschalten und die Abschaltzeit in den
      // Stecker schreiben. Die Uhr läuft davon unabhängig: der Stecker ist
      // eine Zugabe, kein Tor.
      final schrank = _tapo.isConfigured
          ? await _tapo.startWarming(Duration(hours: uhr.requiredHours))
          : null;

      await _load();
      if (!mounted) return;
      _snack('Uhr läuft – ${uhr.requiredHours} h, '
          '${_fertigText(uhr.dueAt)}.'
          '${gesetzt ? ' Ich melde mich.' : ' Ohne Meldung: schau am Eimer '
              'nach.'}'
          '${_plugSentence(schrank, uhr)}');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Was mit dem Stecker geschah – als Satz hinter der Uhr-Meldung.
  ///
  /// Null heißt: kein Stecker eingerichtet, dann steht hier nichts. Sonst
  /// genau das, was geprüft ist: `false` ist „an, aber ohne Abschaltung",
  /// und das muss der Imker wissen, sonst verlässt er sich darauf.
  String _plugSentence(TapoResult<bool>? schrank, HoneyWarmer uhr) {
    if (schrank == null) return '';
    if (!schrank.ok) return ' Schrank nicht geschaltet: ${schrank.message}';
    return schrank.value == true
        ? ' Schrank ein – er schaltet sich ${_zeitpunkt(uhr.dueAt)} selbst ab.'
        : ' Schrank ein – aber er schaltet sich nicht selbst ab.';
  }

  Future<void> _stopWarmer() async {
    final bucket = _bucket;
    if (bucket == null) return;
    try {
      await _honey.stopWarmer(bucket);
      await _alarms.cancel(bucket.id);
      // Der Schrank aus und die Abschaltregel weg: eine stehengelassene
      // Regel würde den nächsten Durchgang mitten hinein abschalten.
      final schrank = _tapo.isConfigured ? await _tapo.switchOff() : null;
      if (schrank != null && schrank.ok) await _tapo.clearShutdown();
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snack('Herausgenommen – die Uhr ist aus'
          '${schrank == null ? '' : schrank.ok ? ', der Schrank auch' : '. '
              'Der Schrank aber nicht: ${schrank.message}'}');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Den Schrank ausschalten, ohne den Eimer herauszunehmen – für den Fall,
  /// dass die Uhr durch ist und der Eimer noch drinsteht.
  Future<void> _switchPlugOff() async {
    setState(() => _schrankBeschaeftigt = true);
    final aus = await _tapo.switchOff();
    if (aus.ok) await _tapo.clearShutdown();
    if (!mounted) return;
    setState(() => _schrankBeschaeftigt = false);
    await _askPlug();
    if (!mounted) return;
    _snack(aus.ok ? 'Der Schrank ist aus' : aus.message, err: !aus.ok);
  }

  /// Die Abschaltung nachtragen, wenn der Schrank ohne sie läuft.
  ///
  /// Kommt vor, wenn der Schrank von Hand oder in der Tapo-App eingeschaltet
  /// wurde: dann läuft er, bis jemand kommt. Geschrieben wird die Restzeit
  /// der Uhr, nicht die ganze Dauer.
  Future<void> _addPlugShutdown(HoneyWarmer uhr) async {
    setState(() => _schrankBeschaeftigt = true);
    final rest = uhr.remaining(DateTime.now());
    final ergebnis = await _tapo.setShutdownIn(rest);
    if (!mounted) return;
    setState(() => _schrankBeschaeftigt = false);
    await _askPlug();
    if (!mounted) return;
    if (!ergebnis.ok) {
      _snack(ergebnis.message, err: true);
    } else {
      _snack(ergebnis.value == true
          ? 'Der Schrank schaltet sich ${_zeitpunkt(uhr.dueAt)} selbst ab'
          : 'Der Stecker hat die Abschaltung nicht angenommen – diese '
              'Firmware kann sie wohl nicht.');
    }
  }

  /// Rückfrage im Stil der übrigen – ja oder nein, nichts dazwischen.
  Future<bool?> _confirm({
    required String titel,
    required String text,
    required String knopf,
  }) =>
      showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(titel),
          content:
              Text(text, style: const TextStyle(fontSize: 13, height: 1.4)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(knopf, style: const TextStyle(color: _peach)),
            ),
          ],
        ),
      );

  /// Eine kurze Eingabe erfragen. Null heißt abgebrochen, ein leerer Text
  /// heißt „keine Angabe" – das ist ein Unterschied, den der Aufrufer braucht.
  Future<String?> _askText({
    required String titel,
    required String text,
    required String feld,
    required String knopf,
  }) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titel, style: const TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text,
                style: const TextStyle(
                    fontSize: 11, color: _muted, height: 1.35)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: feld,
                isDense: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onSubmitted: (_) => Navigator.pop(ctx, true),
            ),
          ],
        ),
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
    final eingabe = ctrl.text.trim();
    ctrl.dispose();
    return ok == true ? eingabe : null;
  }

  // ── Lagerplatz ─────────────────────────────────────────────────

  Future<void> _setLocation() async {
    final bucket = _bucket;
    if (bucket == null) return;

    final ctrl = TextEditingController(text: bucket.location ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lagerplatz'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Wo steht der Eimer?',
            hintText: 'z.B. Keller Regal B3',
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            isDense: true,
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Übernehmen'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final platz = ctrl.text.trim();
    if (platz.isEmpty) return;
    try {
      await _honey.setLocation(bucket, platz);
      _dirty = true;
      await _load();
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  // ── Abfüllen ───────────────────────────────────────────────────

  Future<void> _bottle() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final rest = _status.currentKg;
    if (rest <= 0) {
      _snack('Der Eimer ist leer');
      return;
    }
    // Die Kamera-Lesung kommt hier auch bei einem Eimer an, der neben der
    // Kette steht. Dann wird nicht der Abfüll-Dialog geöffnet, sondern
    // gesagt, warum nicht.
    if (bucket.isAside) {
      _snack('${bucket.stateLabel}: dieser Honig geht nicht in Gläser. '
          'Buche eine Entnahme, oder stelle ihn zurück in die Kette.');
      return;
    }

    // Gewählt wird die **Glasgröße**, nicht der Posten: welches Glas es
    // ist, folgt aus der Sorte des Eimers. So kann ein Eimer Sommerblüte
    // nicht mehr in den Raps-Posten laufen.
    var posten = await _db.getAllStockItems();
    var regeln = await _db.getBookingRules(BookingActions.bottling);
    if (!mounted) return;

    final groessen = _angeboteneGroessen(posten, regeln);
    var groesse = _vorauswahlGroesse(bucket, posten, regeln, groessen);

    final kgCtrl =
        TextEditingController(text: AppUtils.formatNumber(rest));
    final glaeserCtrl = TextEditingController();
    var datum = DateTime.now();
    // Welche Seite hat der Nutzer zuletzt angefasst? Die andere wird
    // gerechnet, damit keine Eingabe unter den Händen wegspringt.
    var letzteEingabe = 'kg';
    // Antworten auf Rückfragen des Dialogs: Zeilenkennung → Posten-Id.
    final gewaehlt = <String, String>{};
    // Der Haken „Eimer ist leer". `null` heißt „noch nicht angefasst" – dann
    // entscheidet die Restmenge, ob er vorbelegt ist. Sobald der Imker ihn
    // setzt oder wegnimmt, bleibt seine Wahl stehen, auch wenn sich die
    // Zahlen danach noch ändern: ein Haken, der unter den Händen wegspringt,
    // ist schlimmer als einer, der einmal zu oft nachgesehen werden muss.
    bool? leerHandisch;

    BottlingPlan planen() {
      final kg = AppUtils.parseNumber(kgCtrl.text);
      final anzahl = int.tryParse(glaeserCtrl.text.trim());
      if (letzteEingabe == 'glaeser' && anzahl != null) {
        return HoneyService.planBottling(jarSizeG: groesse, jars: anzahl);
      }
      return HoneyService.planBottling(jarSizeG: groesse, kg: kg);
    }

    /// Wird der Eimer mit dieser Abfüllung leer gebucht?
    ///
    /// Eine Quelle für den Haken im Dialog und für die Buchung danach –
    /// sonst könnte der Haken etwas anderes zeigen als das, was gebucht
    /// wird. Bleibt nichts übrig, ist der Eimer von sich aus leer: dann
    /// steht der Haken nicht da und es gibt nichts wegzubuchen.
    bool istLeer(BottlingPlan plan) {
      final uebrig = rest - plan.kg;
      if (uebrig <= 0.0001) return false;
      return leerHandisch ?? BucketRemainder.looksLikeTare(uebrig);
    }

    // Dieselbe Rechnung für Anzeige und Buchung – siehe
    // [HoneyService.planBookings].
    List<PlannedBooking> buchungen(BottlingPlan plan) =>
        HoneyService.planBookings(
          plan: plan,
          variety: bucket.variety,
          jarSizeG: groesse,
          rules: regeln,
          items: posten,
          varietyLabel: bucket.varietyLabel,
          chosen: gewaehlt,
        );

    final bestaetigt = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          final plan = planen();
          // Die gerechnete Seite nachziehen, ohne die getippte zu
          // überschreiben.
          if (letzteEingabe == 'kg') {
            glaeserCtrl.text = plan.jars == 0 ? '' : plan.jars.toString();
          } else {
            kgCtrl.text = AppUtils.formatNumber(plan.kg);
          }
          final zuViel = plan.kg > rest + 0.0001;
          final liste = buchungen(plan);
          // Was nach dieser Abfüllung rechnerisch im Eimer bliebe.
          final restNachher = rest - plan.kg;
          final leer = istLeer(plan);

          // Einen fehlenden Posten gleich anlegen – mit Warengruppe, Sorte
          // und Füllgewicht schon gesetzt – und danach neu rechnen.
          Future<void> anlegen(BookingGap luecke) async {
            await Navigator.of(ctx).push<bool>(MaterialPageRoute(
              builder: (_) => StockItemScreen(
                initialCategory: luecke.category,
                initialVariety: luecke.variety,
                initialJarSizeG: luecke.jarSizeG,
              ),
            ));
            final frisch = await _db.getAllStockItems();
            if (!mounted) return;
            posten = frisch;
            setLocal(() {});
          }

          Future<void> vorgabeAendern() async {
            await Navigator.of(ctx).push<bool>(MaterialPageRoute(
              builder: (_) => BookingRulesScreen(
                action: BookingActions.bottling,
                highlightSizeG: groesse,
              ),
            ));
            final frischeRegeln =
                await _db.getBookingRules(BookingActions.bottling);
            final frischePosten = await _db.getAllStockItems();
            if (!mounted) return;
            regeln = frischeRegeln;
            posten = frischePosten;
            setLocal(() {});
          }

          return AlertDialog(
            title: const Text('Abfüllen'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Im Eimer ${bucket.code}: '
                    '${AppUtils.formatNumber(rest)} kg',
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                  const SizedBox(height: 14),
                  const Text('In welche Gläser?',
                      style: TextStyle(fontSize: 11, color: _muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final g in groessen)
                        ChoiceChip(
                          label: Text(JarSizes.labelOf(g),
                              style: const TextStyle(fontSize: 11)),
                          selected: groesse == g,
                          onSelected: (_) => setLocal(() => groesse = g),
                          selectedColor: _peach.withAlpha(51),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: kgCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          decoration: _dialogDeco('kg'),
                          onChanged: (_) =>
                              setLocal(() => letzteEingabe = 'kg'),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('=',
                            style: TextStyle(color: _muted, fontSize: 16)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: glaeserCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _dialogDeco('Gläser'),
                          onChanged: (_) =>
                              setLocal(() => letzteEingabe = 'glaeser'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ein Glas wiegt '
                    '${AppUtils.formatNumber(groesse / 1000)} kg',
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
                  if (zuViel) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Das ist mehr, als im Eimer ist. Gebucht wird es '
                      'trotzdem – dann steht der Eimer rechnerisch im '
                      'Minus und du siehst, dass etwas nicht stimmt.',
                      style: const TextStyle(
                          fontSize: 10, color: _red, height: 1.4),
                    ),
                  ],

                  // Der Haken steht nur da, wo er etwas zu sagen hat: wenn
                  // nach dieser Abfüllung rechnerisch noch etwas übrig
                  // bliebe. Kommt alles heraus, ist der Eimer von sich aus
                  // leer und es gibt nichts zu entscheiden.
                  if (restNachher > 0.0001) ...[
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      value: leer,
                      onChanged: (v) =>
                          setLocal(() => leerHandisch = v ?? false),
                      title: const Text('Eimer ist leer',
                          style: TextStyle(fontSize: 12)),
                      subtitle: Text(
                        '${AppUtils.formatNumber(restNachher)} kg bleiben '
                        'rechnerisch übrig. Mit Haken werden sie als '
                        '${HoneyService.remainderReason} gebucht – sie '
                        'zählen dann nicht als abgefüllt.',
                        style: const TextStyle(
                            fontSize: 10, color: _muted, height: 1.35),
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: _peach,
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Was gebucht wird – vor dem Bestätigen, Zeile für Zeile,
                  // samt dem, was fehlt. Genau diese Liste wird gebucht.
                  Row(
                    children: [
                      const Text('Gebucht wird',
                          style: TextStyle(
                              fontSize: 11,
                              color: _muted,
                              fontWeight: FontWeight.w600)),
                      const Spacer(),
                      TextButton(
                        onPressed: vorgabeAendern,
                        style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                        child: const Text('Vorgabe ändern',
                            style: TextStyle(fontSize: 11, color: _peach)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  for (final b in liste)
                    _buchungsZeile(b, anlegen, (postenId) {
                      gewaehlt[b.key] = postenId;
                      setLocal(() {});
                    }),
                  // Keine einzige Abgangszeile heißt: für diese Größe ist
                  // nichts eingestellt, was draufgeht. Gezählt wird das an
                  // der Liste und nicht an ihrer Länge – das gefüllte Glas
                  // ist seit dem Umbau selbst eine Zeile, die es auch
                  // nicht geben muss.
                  if (!liste.any((b) => !b.isInbound))
                    const Text(
                      'Für diese Größe steht keine Regel: Leergut, '
                      'Etiketten und Verschlüsse bleiben unberührt.',
                      style: TextStyle(fontSize: 10, color: _muted, height: 1.4),
                    ),

                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: datum,
                        firstDate: bucket.harvestDate,
                        lastDate:
                            DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked != null) setLocal(() => datum = picked);
                    },
                    icon: const Icon(Icons.calendar_today_outlined,
                        size: 15, color: _peach),
                    label: Text(AppUtils.formatDate(datum),
                        style:
                            const TextStyle(color: _peach, fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _peach),
                        minimumSize: const Size.fromHeight(40)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Abbrechen')),
              ElevatedButton(
                onPressed: plan.jars <= 0 && plan.kg <= 0
                    ? null
                    : () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _peach, foregroundColor: Colors.white),
                child: Text(plan.jars > 0
                    ? '${plan.jars} Gläser'
                    : 'Abfüllen'),
              ),
            ],
          );
        },
      ),
    );

    if (bestaetigt != true) return;
    final plan = planen();
    if (plan.jars <= 0 && plan.kg <= 0) return;

    try {
      // Dieselbe Liste, die im Dialog stand.
      final liste = buchungen(plan);
      final leer = istLeer(plan);
      await _honey.bottle(
          bucket: bucket,
          plan: plan,
          bookings: liste,
          date: datum,
          emptyBucket: leer);
      _dirty = true;
      await _load();
      if (!mounted) return;
      final abgaenge =
          liste.where((b) => b.isBookable && !b.isInbound).length;
      final offen = liste.where((b) => !b.isBookable).length;
      _snack('✓ ${plan.jars} Gläser im Lager'
          '${abgaenge > 0 ? ' · $abgaenge Abgänge gebucht' : ''}'
          '${offen > 0 ? ' · $offen ohne Posten' : ''}'
          '${leer ? ' · Eimer leer' : ''}');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Die Größen, die der Dialog anbietet: die üblichen, dazu jede, zu der
  /// es schon eine Regel oder einen Posten mit Füllgewicht gibt – sonst
  /// wäre eine selbst angelegte Größe unerreichbar.
  List<int> _angeboteneGroessen(
          List<StockItemModel> posten, List<BookingRuleModel> regeln) =>
      JarSizes.offered([
        for (final r in regeln) r.scopeSizeG,
        for (final p in posten) p.jarSizeG,
      ]);

  /// Welche Größe beim Öffnen dasteht: die, in die dieser Honig schon
  /// abgefüllt wird – sonst die, für die eine Regel steht, sonst 500 g.
  int _vorauswahlGroesse(
    HoneyBucketModel bucket,
    List<StockItemModel> posten,
    List<BookingRuleModel> regeln,
    List<int> groessen,
  ) {
    for (final p in posten) {
      if (p.isFilledJar && p.variety == bucket.variety) return p.jarSizeG!;
    }
    for (final g in groessen) {
      if (regeln.any((r) => r.scopeSizeG == g)) return g;
    }
    return groessen.contains(500) ? 500 : groessen.first;
  }

  /// Eine Zeile der Buchungsliste im Abfüll-Dialog.
  ///
  /// Zeilen ohne Posten stehen mit Hinweis da und werden nicht gebucht –
  /// still überspringen wäre genau der Fehler, der den Etikettenbestand
  /// jahrelang falsch gehalten hat.
  Widget _buchungsZeile(
    PlannedBooking b,
    Future<void> Function(BookingGap luecke) anlegen,
    void Function(String postenId) waehlen,
  ) {
    final farbe =
        !b.isBookable ? _red : (b.isInbound ? _green : _muted);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 54,
                child: Text(
                  '${b.isInbound ? '+' : '−'} '
                  '${AppUtils.formatNumber(b.quantity)}',
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: farbe),
                ),
              ),
              Expanded(
                child: Text(
                  b.label,
                  style: TextStyle(
                      fontSize: 12, color: b.isBookable ? null : _red),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (b.gap != null)
            Padding(
              padding: const EdgeInsets.only(left: 54),
              child: Row(
                children: [
                  Expanded(
                    child: Text('⚠ ${b.gap!.message}',
                        style: const TextStyle(
                            fontSize: 10, color: _red, height: 1.3)),
                  ),
                  if (b.gap!.canCreate)
                    TextButton(
                      onPressed: () => anlegen(b.gap!),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 26),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      child: const Text('anlegen',
                          style: TextStyle(fontSize: 11, color: _peach)),
                    ),
                ],
              ),
            ),
          if (b.isAmbiguous)
            Padding(
              padding: const EdgeInsets.only(left: 54, top: 2),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final p in b.candidates)
                    ActionChip(
                      label: Text(p.displayName,
                          style: const TextStyle(fontSize: 10)),
                      onPressed: () => waehlen(p.id),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Etikett-Foto ───────────────────────────────────────────────

  Future<void> _addLabelPhoto(ImageSource source) async {
    final bucket = _bucket;
    if (bucket == null) return;
    try {
      final picked = await ImagePicker()
          .pickImage(source: source, maxWidth: 1600, imageQuality: 80);
      if (picked == null) return;
      final name = await PhotoStorage.save(picked.path);
      final alt = bucket.labelPhoto;
      await _db.updateHoneyBucket(
          bucket.copyWith(labelPhoto: name, updatedAt: DateTime.now()));
      // Erst nach erfolgreichem Speichern das alte Bild löschen.
      if (alt != null && alt != name) await PhotoStorage.delete(alt);
      _dirty = true;
      await _load();
    } catch (e) {
      _snack('Foto konnte nicht übernommen werden: $e', err: true);
    }
  }

  void _photoSourceChooser() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: _peach),
              title: const Text('Etikett fotografieren'),
              subtitle: const Text(
                  'Das handgeschriebene Etikett am Eimer',
                  style: TextStyle(fontSize: 11)),
              onTap: () {
                Navigator.pop(ctx);
                _addLabelPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _peach),
              title: const Text('Aus Galerie wählen'),
              onTap: () {
                Navigator.pop(ctx);
                _addLabelPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ── Stammdaten ändern ──────────────────────────────────────────

  /// Herkunft, Imker, freier Name, Datum, Notiz **und das Gewicht**
  /// nachträglich ändern.
  ///
  /// Es gibt sonst keinen Weg dorthin: angelegt wird der Eimer einmal, und
  /// wer sich beim Imker vertippt hat, soll ihn nicht löschen müssen. Das
  /// gilt für die Einwaage genauso – der häufigste Fall ist der Eimer, der
  /// mit Tara auf der Waage stand.
  ///
  /// Nicht dabei ist die Sorte: Sie steckt im Code, der mit Stift auf dem
  /// Deckel steht. Die Einwaage geht, aber nicht still – sie steht danach
  /// im Verlauf ([HoneyService.correctAmounts]).
  Future<void> _editBasics() async {
    final bucket = _bucket;
    if (bucket == null) return;

    // Die Vorschläge fürs Imker-Feld. Scheitert das, fehlen nur die Chips.
    var alleEimer = <HoneyBucketModel>[];
    String? eigene;
    try {
      alleEimer = await _db.getAllHoneyBuckets();
      final firmen = await _db.getAllCompanies();
      eigene = firmen.isEmpty ? null : firmen.first.name;
    } catch (e) {
      FeedbackService.logError(e.toString(),
          context: 'HoneyBucket._editBasics');
    }
    if (!mounted) return;

    // Das Blatt hält seine Eingabefelder selbst: wird hier aufgeräumt,
    // sobald `showModalBottomSheet` zurückkommt, sind sie weg, während das
    // Blatt noch zuklappt – und baut sich mit entsorgten Feldern neu.
    final geaendert = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _BasicsSheet(
        status: _status,
        buckets: alleEimer,
        ownName: eigene,
        onSave: ({
          required String origin,
          required String originName,
          required String beekeeper,
          required DateTime harvestDate,
          required String note,
          required double filledKg,
          double? bucketSizeKg,
          double? waterContent,
        }) async {
          // Zwei Schritte für ein Speichern, weil es zwei Sachen sind: Die
          // Stammdaten stehen danach anders da, die berichtigten Zahlen
          // stehen zusätzlich im Verlauf. Die Berichtigung zuerst – sie ist
          // die, die scheitern kann, und dann soll gar nichts geschrieben
          // sein.
          final berichtigt = await _honey.correctAmounts(
            _status,
            filledKg: filledKg,
            bucketSizeKg: bucketSizeKg,
            waterContent: waterContent,
          );
          // **Auf dem berichtigten Eimer weiterarbeiten**, nicht auf dem,
          // der beim Öffnen des Blattes dastand: `updateBasics` schreibt
          // eine ganze Zeile, und die aus dem alten Modell trüge die alte
          // Einwaage wieder zurück.
          await _honey.updateBasics(
            berichtigt,
            origin: origin,
            originName: originName,
            beekeeper: beekeeper,
            harvestDate: harvestDate,
            note: note,
          );
        },
      ),
    );

    if (geaendert == true) {
      _dirty = true;
      await _load();
      _snack('Stammdaten geändert');
    }
  }

  // ── Löschen ────────────────────────────────────────────────────

  Future<void> _delete() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eimer löschen'),
        content: Text(
          'Eimer ${bucket.code} wirklich löschen? '
          'Der Verlauf mit ${_events.length} Einträgen verschwindet mit. '
          'Die Gläser, die daraus abgefüllt wurden, bleiben im Lager.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen', style: TextStyle(color: _red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final foto = bucket.labelPhoto;
      await _alarms.cancel(bucket.id);
      await _db.deleteHoneyBucket(bucket.id);
      if (foto != null) await PhotoStorage.delete(foto);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  void _snack(String msg, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: err ? Colors.red : null),
    );
  }

  InputDecoration _dialogDeco(String label) => InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      );

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(t,
            style: const TextStyle(
                color: _peach, fontSize: 14, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Eimer')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final bucket = _bucket;
    if (bucket == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Eimer')),
        body: const Center(
          child: Text('Dieser Eimer ist nicht mehr da',
              style: TextStyle(color: _muted)),
        ),
      );
    }

    final stand = _status;
    final naechster = HoneyStates.next(bucket.state);

    return Scaffold(
      appBar: AppBar(
        // Unter dem Code steht, woher der Honig kommt: „Gekauft von
        // Imkerei Degen · 03.12.2026". Das Datum allein sagte nicht, was
        // es bedeutet.
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bucket.code),
            Text(
              '${bucket.originPhrase} · '
              '${AppUtils.formatDate(bucket.harvestDate)}',
              style: const TextStyle(fontSize: 11, color: _muted),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(_dirty),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: _red),
            tooltip: 'Löschen',
            onPressed: _delete,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _labelCard(bucket),
            const SizedBox(height: 14),
            _contentCard(bucket, stand),
            const SizedBox(height: 18),

            _section('Zustand'),
            _stateCard(bucket, naechster),
            const SizedBox(height: 18),

            _section('Wärmeschrank'),
            _warmerCard(),
            const SizedBox(height: 18),

            _section('Lagerplatz'),
            InkWell(
              onTap: _setLocation,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF18181c),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x14ffffff)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 17, color: _peach),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        bucket.location ?? 'Noch kein Platz vermerkt',
                        style: TextStyle(
                          fontSize: 13,
                          color: bucket.location == null ? _muted : null,
                        ),
                      ),
                    ),
                    const Icon(Icons.edit_outlined, size: 15, color: _muted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            _section('Honig'),
            _facts(bucket),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _editBasics,
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('Stammdaten ändern',
                    style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(foregroundColor: _peach),
              ),
            ),
            const SizedBox(height: 10),

            _section('Foto vom Etikett'),
            _labelPhoto(bucket),
            const SizedBox(height: 18),

            // Welche Aufkleber und Chips auf diesen Eimer zeigen. Steht nur
            // da, wenn es welche gibt – und hier, weil wer einen Aufkleber
            // abzieht, den Eimer vor sich hat und nicht den Scanner.
            ScanCodesCard(
              key: ValueKey('codes-$_codeStand'),
              kind: ScanKinds.bucket,
              target: bucket.id,
              accent: _peach,
              muted: _muted,
              onChanged: () => setState(() => _codeStand++),
            ),

            _section('Verlauf'),
            if (_events.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Noch nichts passiert',
                    style: TextStyle(fontSize: 12, color: _muted)),
              )
            else
              ..._events.map(_eventRow),
          ],
        ),
      ),
      // Neben der Kette tritt die Entnahme an die Stelle des Abfüllens: ein
      // Weg aus dem Eimer, nicht zwei. Wer doch abfüllen will, geht zurück
      // in die Kette.
      floatingActionButton: stand.currentKg <= 0
          ? null
          : (bucket.isAside
              ? FloatingActionButton.extended(
                  onPressed: _withdraw,
                  backgroundColor: Color(HoneyStates.colorOf(bucket.state)),
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.outbox_outlined),
                  label: const Text('Entnahme buchen'),
                )
              : FloatingActionButton.extended(
                  onPressed: _bottle,
                  backgroundColor: _peach,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.local_drink_outlined),
                  label: const Text('Abfüllen'),
                )),
    );
  }

  // ── Was auf den Eimer zu malen ist ─────────────────────────────
  Widget _labelCard(HoneyBucketModel bucket) {
    final striche = HoneyStates.strokeHint(bucket.state);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text('Das steht auf dem Eimer',
                style: TextStyle(
                    fontSize: 10,
                    color: _muted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5)),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  bucket.code,
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                    height: 1.1,
                  ),
                ),
                if (striche.isNotEmpty) ...[
                  const SizedBox(width: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: Color(HoneyStates.colorOf(bucket.state)),
                          width: 2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      striche,
                      style: TextStyle(
                        fontSize: 26,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: Color(HoneyStates.colorOf(bucket.state)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(
              striche.isEmpty
                  ? 'Nur den Code aufschreiben – dieser Zustand braucht '
                      'noch kein Kästchen.'
                  : 'Code aufschreiben, Kästchen dazumalen und $striche '
                      'eintragen. Am Eimer siehst du damit ohne App, '
                      'woran du bist.',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: bucket.labelHint));
                _snack('„${bucket.labelHint}" kopiert');
              },
              icon: const Icon(Icons.copy, size: 14, color: _muted),
              label: Text(bucket.labelHint,
                  style: const TextStyle(fontSize: 11, color: _muted)),
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0x22ffffff))),
            ),
            const Divider(height: 26, color: Color(0x14ffffff)),
            // Derselbe Code als QR – aufgeschrieben oder aufgeklebt, beides
            // führt zum selben Eimer. Gespeichert wird dafür nichts: Der
            // Code steht schon am Eimer.
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: QrImageView(
                    data: bucket.code,
                    version: QrVersions.auto,
                    size: 72,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Oder aufkleben: Der QR-Code trägt denselben Code.',
                        style: TextStyle(
                            fontSize: 11, color: _muted, height: 1.4),
                      ),
                      const SizedBox(height: 8),
                      // Bis Build 41 hieß der einzige Knopf hier „Etikett
                      // drucken" und gab den Bogen in den Teilen-Dialog.
                      // Jetzt steht beides da: Drucken geht an den
                      // Druck-Dialog des Systems, Teilen an eine andere
                      // App.
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () =>
                                _etikett(bucket, drucken: true),
                            icon: const Icon(Icons.print_outlined,
                                size: 14, color: _peach),
                            label: const Text('Etikett drucken',
                                style:
                                    TextStyle(fontSize: 11, color: _peach)),
                            style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: _peach)),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _etikett(bucket, drucken: false),
                            icon: const Icon(Icons.ios_share,
                                size: 14, color: _peach),
                            label: const Text('Teilen',
                                style:
                                    TextStyle(fontSize: 11, color: _peach)),
                            style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: _peach)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // Auf den Chip kommt derselbe Code wie auf das
                      // Etikett. Wer den Eimer umklebt, muss den Chip
                      // nicht neu beschreiben.
                      ChipWriteButton(
                        resolveValue: () async => bucket.code,
                        kind: ScanKinds.bucket,
                        target: bucket.id,
                        label: 'Eimer ${bucket.code}',
                        accent: _peach,
                        onChanged: () => setState(() => _codeStand++),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Ein Etikett für diesen Eimer — auf Papier oder in eine andere App.
  ///
  /// Derselbe Bogen für beides: Was sich unterscheidet, ist nur der
  /// Dialog, der danach aufgeht.
  Future<void> _etikett(HoneyBucketModel bucket,
      {required bool drucken}) async {
    try {
      final etiketten = [LabelSpec.forBucket(bucket)];
      if (drucken) {
        await printLabels(etiketten, dateiname: 'Etikett_${bucket.code}');
      } else {
        await shareLabels(
          etiketten,
          dateiname: 'Etikett_${bucket.code}',
          betreff: 'Etikett ${bucket.code}',
        );
      }
    } catch (e) {
      _snack(
          'Etikett konnte nicht ${drucken ? 'gedruckt' : 'erzeugt'} '
          'werden: $e',
          err: true);
    }
  }

  // ── Inhalt ─────────────────────────────────────────────────────
  Widget _contentCard(HoneyBucketModel bucket, HoneyBucketStatus stand) {
    final anteil = stand.remainingShare.clamp(0.0, 1.0);
    final farbe = stand.currentKg <= 0
        ? _muted
        : (stand.currentKg < 0 ? _red : _green);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Noch drin',
                          style: TextStyle(
                              fontSize: 10,
                              color: _muted,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(stand.currentLabel,
                          style: TextStyle(
                              fontSize: 26,
                              color: farbe,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    _herausText(bucket),
                    style: const TextStyle(fontSize: 11, color: _muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: anteil,
                minHeight: 7,
                backgroundColor: const Color(0x14ffffff),
                valueColor: AlwaysStoppedAnimation(farbe),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Die Menge wird aus Einwaage minus allem gerechnet, was heraus '
              'ist – sie steht nirgends als Zahl, die veralten könnte.',
              style: TextStyle(fontSize: 10, color: _muted, height: 1.35),
            ),
            // Für den Eimer, der schon abgefüllt ist und rechnerisch noch
            // einen Rest trägt. Im Abfüll-Dialog steht derselbe Griff als
            // Haken; hier kommt er nachträglich.
            if (stand.currentKg > 0) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _bookRemainder,
                  icon: const Icon(Icons.inventory_outlined,
                      size: 15, color: _peach),
                  label: const Text('Eimer ist leer',
                      style: TextStyle(fontSize: 12, color: _peach)),
                  style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Den Rest als Tara und Rückstellprobe wegbuchen.
  ///
  /// Mit Rückfrage, weil danach kein Honig mehr in diesem Eimer ist: Wer sich
  /// vertippt hat, soll es vorher sehen – und die Zahl steht in der Frage.
  Future<void> _bookRemainder() async {
    final bucket = _bucket;
    if (bucket == null) return;
    final rest = _status.currentKg;
    if (rest <= 0) return;

    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eimer ist leer', style: TextStyle(fontSize: 16)),
        content: Text(
          'Die restlichen ${AppUtils.formatNumber(rest)} kg werden als '
          '${HoneyService.remainderReason} gebucht. Sie zählen nicht als '
          'abgefüllt, und der Eimer gilt danach als leer.',
          style: const TextStyle(fontSize: 12, height: 1.4),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Leer buchen'),
          ),
        ],
      ),
    );
    if (ja != true) return;

    try {
      final gebucht = await _honey.bookRemainder(bucket);
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snack('✓ Eimer leer · ${AppUtils.formatNumber(gebucht)} kg Rest');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Was aus dem Eimer heraus ist, in einem kurzen Satz.
  ///
  /// Abfüllung, Entnahme und Rest stehen getrennt: „abgefüllt" soll nicht
  /// Honig zählen, der nie in ein Glas kam.
  String _herausText(HoneyBucketModel bucket) {
    final voll = AppUtils.formatNumber(bucket.filledKg);
    final teile = <String>[
      if (_bottledKg > 0) 'abgefüllt ${AppUtils.formatNumber(_bottledKg)} kg',
      if (_withdrawnKg > 0)
        'entnommen ${AppUtils.formatNumber(_withdrawnKg)} kg',
      if (_remainderKg > 0)
        'Rest ${AppUtils.formatNumber(_remainderKg)} kg',
    ];
    if (teile.isEmpty) return 'eingewogen $voll kg';
    return '${teile.join(' · ')} von $voll';
  }

  // ── Hakenliste ─────────────────────────────────────────────────

  /// Die Hakenliste: eine Zeile je Schritt, abgehakt bis zum erreichten.
  ///
  /// Gespeichert wird nur ein Zustand – der weiteste erreichte Schritt. Die
  /// Haken davor ergeben sich daraus, denn die Kette hat keine Lücken: wer
  /// rührt, hat vorher geimpft. Darum hakt ein Antippen alles bis dorthin
  /// mit an.
  Widget _stateCard(HoneyBucketModel bucket, String? naechster) {
    final schritte = HoneyStates.steps;
    final gesetzt = HoneyStates.ticksOf(bucket.state);
    final leer = bucket.isEmpty;

    // Neben der Kette, aber nicht leer: Dann sagt die Hakenliste nichts mehr –
    // an diesem Eimer wartet kein Schritt. An ihre Stelle tritt die Karte.
    if (bucket.isAside && !leer) return _asideCard(bucket);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF18181c),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x14ffffff)),
          ),
          child: Column(
            children: [
              for (var i = 0; i < schritte.length; i++) ...[
                if (i > 0)
                  const Divider(
                      height: 1, thickness: 1, color: Color(0x0dffffff)),
                _tickRow(
                  nummer: i + 1,
                  schritt: schritte[i],
                  erledigt: i + 1 <= gesetzt,
                  aktuell: i + 1 == gesetzt && !leer,
                  tippbar: !leer,
                ),
              ],
            ],
          ),
        ),
        if (leer) ...[
          const SizedBox(height: 8),
          Text(
            '${bucket.stateLabel} – alles aus diesem Eimer ist abgefüllt. '
            'Die Haken sind damit erledigt.',
            style: const TextStyle(fontSize: 10, color: _muted, height: 1.35),
          ),
        ] else if (naechster != null) ...[
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _advance,
            icon: const Icon(Icons.arrow_forward, size: 16),
            label: Text('Weiter zu „${HoneyStates.labelOf(naechster)}"'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(HoneyStates.colorOf(naechster)),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
            ),
          ),
        ] else ...[
          const SizedBox(height: 8),
          const Text(
            'Alle Haken sitzen – weiter geht es beim Abfüllen.',
            style: TextStyle(fontSize: 10, color: _muted, height: 1.35),
          ),
        ],
        if (!leer) ...[
          const SizedBox(height: 10),
          _asideButtons(),
        ],
        const SizedBox(height: 16),
        _markerCard(bucket),
      ],
    );
  }

  /// Die zwei Wege aus der Kette heraus – für Honig, der nicht in Gläser geht.
  Widget _asideButtons() => Row(
        children: [
          for (final zustand in const [
            HoneyStates.otherUse,
            HoneyStates.feedHoney,
          ]) ...[
            if (zustand != HoneyStates.otherUse) const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _setAside(zustand),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Color(HoneyStates.colorOf(zustand)),
                  side: BorderSide(
                      color: Color(HoneyStates.colorOf(zustand))
                          .withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
                child: Text(
                  HoneyStates.labelOf(zustand),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ),
          ],
        ],
      );

  /// Der Eimer steht neben der Kette: was er ist, wofür, und wie viel noch
  /// drin ist. Darunter der Weg zurück.
  Widget _asideCard(HoneyBucketModel bucket) {
    final farbe = Color(HoneyStates.colorOf(bucket.state));
    final grund = _asideReason(bucket);
    final stand = _status;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: farbe.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: farbe.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    HoneyStates.strokeHint(bucket.state),
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: farbe),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      bucket.stateLabel,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: farbe),
                    ),
                  ),
                ],
              ),
              if (grund != null) ...[
                const SizedBox(height: 6),
                Text(grund,
                    style: const TextStyle(fontSize: 12, height: 1.35)),
              ],
              const SizedBox(height: 6),
              Text(
                stand.currentKg <= 0
                    ? 'Nichts mehr drin.'
                    : 'Noch ${stand.fillLabel} im Eimer. Dieser Honig zählt '
                        'nicht mehr als abfüllbare Menge.',
                style: const TextStyle(
                    fontSize: 10, color: _muted, height: 1.35),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _backToChain,
          icon: const Icon(Icons.undo, size: 16),
          label: Text('Zurück zu „${HoneyStates.labelOf(_lastChainState())}"'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _peach,
            minimumSize: const Size.fromHeight(42),
          ),
        ),
        const SizedBox(height: 16),
        _markerCard(bucket),
      ],
    );
  }

  /// Eine Zeile der Hakenliste. Rechts steht, was dann auf den Eimer gehört.
  Widget _tickRow({
    required int nummer,
    required String schritt,
    required bool erledigt,
    required bool aktuell,
    required bool tippbar,
  }) {
    final farbe = Color(HoneyStates.colorOf(schritt));
    final striche = HoneyStates.strokeHint(schritt);
    final hakenFarbe = aktuell ? farbe : (erledigt ? _green : _muted);

    return InkWell(
      onTap: tippbar ? () => _toggleTick(nummer) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Icon(
              erledigt ? Icons.check_box : Icons.check_box_outline_blank,
              size: 20,
              color: hakenFarbe,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                HoneyStates.labelOf(schritt),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  color: aktuell
                      ? farbe
                      : (erledigt ? Colors.white : _muted),
                  fontWeight: aktuell ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
            ),
            if (aktuell && HoneyStates.needsAttention(schritt))
              const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Text('wartet auf dich',
                    style: TextStyle(fontSize: 10, color: _muted)),
              ),
            if (striche.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                striche,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: hakenFarbe,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Die Wärmeschrank-Uhr. Gestartet wird hier und nur hier, von Hand.
  ///
  /// Sie hängt ausdrücklich nicht an der Hakenliste: ein Haken beschreibt den
  /// Honig und heißt nicht, dass der Eimer im Schrank steht.
  Widget _warmerCard() {
    final uhr = HoneyWarmer.fromEvents(_events);
    if (uhr == null) return _warmerStart();

    final jetzt = DateTime.now();
    final faellig = uhr.isDue(jetzt);
    final farbe = faellig ? _green : _peach;
    final anteil = (uhr.elapsed(jetzt).inMinutes / (uhr.requiredHours * 60))
        .clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: farbe.withAlpha(20),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: farbe.withAlpha(140)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.thermostat, size: 17, color: farbe),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      faellig ? 'Fertig – er kann heraus' : 'Im Wärmeschrank',
                      style: TextStyle(
                          fontSize: 14,
                          color: farbe,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text('${uhr.requiredHours} h',
                      style: const TextStyle(fontSize: 11, color: _muted)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'seit ${_dauer(uhr.elapsed(jetzt))} · '
                '${uhr.readableRemaining(jetzt)}',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 2),
              Text(
                '${_fertigText(uhr.dueAt)} · hineingestellt '
                '${AppUtils.formatDateTime(uhr.startedAt)}',
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
              ..._plugLines(uhr, jetzt),
              if (!_canNotify) ...[
                const SizedBox(height: 6),
                const Text(
                  'Meldungen sind für diese App aus – die Uhr läuft, sie '
                  'meldet sich nur nicht. Umschalten geht in den '
                  'Android-Einstellungen.',
                  style:
                      TextStyle(fontSize: 10, color: _muted, height: 1.35),
                ),
              ],
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: anteil,
                  minHeight: 6,
                  backgroundColor: const Color(0x14ffffff),
                  valueColor: AlwaysStoppedAnimation(farbe),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _stopWarmer,
          icon: const Icon(Icons.output, size: 16),
          label: const Text('Herausgenommen'),
          style: OutlinedButton.styleFrom(
            foregroundColor: farbe,
            side: BorderSide(color: farbe),
            minimumSize: const Size.fromHeight(42),
          ),
        ),
        ..._plugButtons(uhr, jetzt),
      ],
    );
  }

  /// Was der Stecker sagt – zwei Zeilen in der Uhr-Karte.
  ///
  /// Leer, solange kein Zustand vorliegt: Dass niemand geantwortet hat, ist
  /// kein Befund, und daraus wird keine Warnung gebaut. Den Satz selbst
  /// schreibt [warmerHinweis], damit dieselbe Lage überall denselben ergibt.
  List<Widget> _plugLines(HoneyWarmer uhr, DateTime jetzt) {
    final schrank = _schrank;
    if (schrank == null) return const [];

    final hinweis = warmerHinweis(
      warmerMatchOf(uhr: uhr, schrank: schrank),
      uhr: uhr,
      now: jetzt,
    );

    return [
      const SizedBox(height: 6),
      Text(
        !schrank.on
            ? 'Schrank: aus'
            : schrank.shutdownAt == null
                ? 'Schrank: an · ohne eigene Abschaltung'
                : 'Schrank: an · schaltet sich '
                    '${_zeitpunkt(schrank.shutdownAt!)} selbst ab',
        style: const TextStyle(fontSize: 11, color: _muted),
      ),
      if (hinweis != null) ...[
        const SizedBox(height: 4),
        Text(
          hinweis,
          style: const TextStyle(
              fontSize: 12,
              color: _red,
              fontWeight: FontWeight.w600,
              height: 1.3),
        ),
      ],
    ];
  }

  /// Die Knöpfe zum Stecker – höchstens einer, und nur wenn er etwas ändert.
  List<Widget> _plugButtons(HoneyWarmer uhr, DateTime jetzt) {
    final schrank = _schrank;
    if (schrank == null || !schrank.on) return const [];

    if (uhr.isDue(jetzt)) {
      return [
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: _schrankBeschaeftigt ? null : _switchPlugOff,
          icon: const Icon(Icons.power_settings_new, size: 16),
          label: const Text('Schrank aus'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _muted,
            side: const BorderSide(color: _muted),
            minimumSize: const Size.fromHeight(42),
          ),
        ),
      ];
    }

    if (schrank.shutdownAt == null) {
      return [
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed:
              _schrankBeschaeftigt ? null : () => _addPlugShutdown(uhr),
          icon: const Icon(Icons.timer, size: 16),
          label: Text(
              'Abschaltung nachtragen · ${uhr.readableRemaining(jetzt)}'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _muted,
            side: const BorderSide(color: _muted),
            minimumSize: const Size.fromHeight(42),
          ),
        ),
      ];
    }

    return const [];
  }

  Widget _warmerStart() {
    final schonEinmal = HoneyWarmer.wasInBeforeFrom(_events);
    final stunden = HoneyWarmer.hoursFor(wasInBefore: schonEinmal);
    final mitStecker = _tapo.isConfigured;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _startWarmer,
          icon: const Icon(Icons.thermostat, size: 16),
          label: Text('Timer starten · $stunden h'
              '${mitStecker ? ' · Schrank ein' : ''}'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _peach,
            side: const BorderSide(color: _peach),
            minimumSize: const Size.fromHeight(44),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          schonEinmal
              ? 'Der Eimer war schon einmal im Schrank, deshalb genügen '
                  '$stunden h. Die Uhr läuft erst, wenn du sie hier '
                  'startest.'
              : 'Beim ersten Mal $stunden h. Die Uhr läuft erst, wenn du sie '
                  'hier startest – ein Haken sagt nichts darüber, wo der '
                  'Eimer steht.',
          style: const TextStyle(fontSize: 10, color: _muted, height: 1.35),
        ),
        if (mitStecker) ...[
          const SizedBox(height: 4),
          Text(
            'Der Stecker wird mit eingeschaltet, und die Abschaltzeit geht '
            'ins Gerät: Der Schrank geht nach $stunden h von allein aus – '
            'auch ohne Handy. Klappt das nicht, läuft die Uhr trotzdem.',
            style: const TextStyle(fontSize: 10, color: _muted, height: 1.35),
          ),
        ],
      ],
    );
  }

  /// „14 h", und unter einer Stunde Minuten – am Schrank hilft nichts anderes.
  String _dauer(Duration d) =>
      d.inMinutes < 60 ? '${d.inMinutes} min' : '${d.inHours} h';

  /// „Do 09:00". Der Wochentag genügt, weil nie mehr als ein paar Tage
  /// dazwischenliegen.
  String _zeitpunkt(DateTime wann) =>
      '${_wochentage[wann.weekday - 1]} ${AppUtils.formatTime(wann)}';

  /// „fertig Do 09:00".
  String _fertigText(DateTime wann) => 'fertig ${_zeitpunkt(wann)}';

  static const List<String> _wochentage = [
    'Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So',
  ];

  /// Die eigene Markierung neben der Kette – grob kristallin, kandiert.
  Widget _markerCard(HoneyBucketModel bucket) {
    final gesetzt = bucket.crystallization;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Eigene Markierung',
            style: TextStyle(
                fontSize: 10,
                color: _muted,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final wert in HoneyCrystallization.all)
              _markerChip(wert, wert == gesetzt),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          gesetzt == null
              ? 'Der Honig ist in Ordnung. Wird er grob oder kandiert, hier '
                  'antippen – die Haken bleiben dabei, wie sie sind.'
              : 'Nochmal antippen nimmt die Markierung weg. Der richtige Weg '
                  'zurück führt durch das Melitherm.',
          style: const TextStyle(fontSize: 10, color: _muted, height: 1.35),
        ),
        if (gesetzt != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _throughMelitherm,
            icon: const Icon(Icons.local_fire_department_outlined, size: 16),
            label: const Text('Durch das Melitherm'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _peach,
              side: const BorderSide(color: _peach),
              minimumSize: const Size.fromHeight(42),
            ),
          ),
        ],
      ],
    );
  }

  Widget _markerChip(String wert, bool aktiv) {
    final farbe = Color(HoneyCrystallization.colorOf(wert));

    return InkWell(
      onTap: () => _toggleCrystallization(wert),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: aktiv ? farbe.withAlpha(38) : const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(20),
          border:
              Border.all(color: aktiv ? farbe : const Color(0x22ffffff)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(aktiv ? Icons.warning_amber_rounded : Icons.add,
                size: 14, color: aktiv ? farbe : _muted),
            const SizedBox(width: 6),
            Text(
              HoneyCrystallization.labelOf(wert),
              style: TextStyle(
                fontSize: 12,
                color: aktiv ? farbe : _muted,
                fontWeight: aktiv ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Stammdaten ─────────────────────────────────────────────────
  Widget _facts(HoneyBucketModel bucket) {
    final zeilen = <List<String>>[
      ['Sorte', bucket.varietyLabel],
      ['Herkunft', bucket.originLabel],
      if (bucket.beekeeper != null) ['Imker', bucket.beekeeper!],
      // Ein Eimer hat ein Datum – wie es heißt, entscheidet die Herkunft.
      [bucket.dateLabel, AppUtils.formatDate(bucket.harvestDate)],
      ['Einwaage', '${AppUtils.formatNumber(bucket.filledKg)} kg'],
      if (bucket.bucketSizeKg != null)
        ['Gebinde', '${AppUtils.formatNumber(bucket.bucketSizeKg!)} kg'],
      if (bucket.waterContent != null)
        ['Wassergehalt', '${AppUtils.formatNumber(bucket.waterContent!)} %'],
      if (bucket.note != null) ['Notiz', bucket.note!],
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x14ffffff)),
      ),
      child: Column(
        children: [
          for (final z in zeilen)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(z[0],
                        style:
                            const TextStyle(fontSize: 11, color: _muted)),
                  ),
                  Expanded(
                    child: Text(z[1],
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Etikett-Foto ───────────────────────────────────────────────
  Widget _labelPhoto(HoneyBucketModel bucket) {
    final name = bucket.labelPhoto;
    if (name == null) {
      return OutlinedButton.icon(
        onPressed: _photoSourceChooser,
        icon: const Icon(Icons.add_a_photo_outlined, size: 16, color: _peach),
        label: const Text('Etikett fotografieren',
            style: TextStyle(color: _peach, fontSize: 12)),
        style: OutlinedButton.styleFrom(
            side: const BorderSide(color: _peach),
            minimumSize: const Size.fromHeight(44)),
      );
    }

    return FutureBuilder<String>(
      future: PhotoStorage.resolve(name),
      builder: (ctx, snap) {
        // Ein Rädchen nur, solange wirklich gesucht wird. Vorher hing es an
        // `snap.data == null` — und das ist auch dann null, wenn das Suchen
        // mit einem Fehler endete. Dann drehte es sich für immer.
        if (snap.connectionState == ConnectionState.waiting) {
          return const SizedBox(
              height: 120, child: Center(child: CircularProgressIndicator()));
        }
        final pfad = snap.data;
        if (pfad == null) {
          return InkWell(
            onTap: _photoSourceChooser,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 120,
              decoration: BoxDecoration(
                color: const Color(0xFF18181c),
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: const Text('Foto nicht gefunden — antippen zum Ersetzen',
                  style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94))),
            ),
          );
        }
        return InkWell(
          onTap: _photoSourceChooser,
          borderRadius: BorderRadius.circular(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(pfad),
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => Container(
                height: 160,
                color: const Color(0xFF18181c),
                alignment: Alignment.center,
                child: const Text('Foto nicht gefunden',
                    style: TextStyle(fontSize: 11, color: _muted)),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Eine Zeile im Verlauf ──────────────────────────────────────
  Widget _eventRow(HoneyBucketEventModel e) {
    final icon = switch (e.kind) {
      HoneyEventKinds.bottling => Icons.local_drink_outlined,
      HoneyEventKinds.withdrawal => Icons.outbox_outlined,
      HoneyEventKinds.remainder => Icons.inventory_outlined,
      HoneyEventKinds.location => Icons.place_outlined,
      HoneyEventKinds.state => Icons.change_circle_outlined,
      HoneyEventKinds.correction => Icons.scale_outlined,
      _ => Icons.sticky_note_2_outlined,
    };
    final farbe = e.kind == HoneyEventKinds.state && e.state != null
        ? Color(HoneyStates.colorOf(e.state!))
        : _peach;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF18181c),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0x14ffffff)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: farbe),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.summary,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 1),
                Text(
                  [
                    AppUtils.formatDate(e.date),
                    HoneyEventKinds.labelOf(e.kind),
                    if (e.note != null && e.kind != HoneyEventKinds.note)
                      e.note!,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 10, color: _muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 16, color: _muted),
            tooltip: 'Diese Zeile',
            padding: EdgeInsets.zero,
            onSelected: (_) => _undo(e),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'zurueck',
                child: Text('Rückgängig', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Eine Verlaufszeile zurückdrehen.
  ///
  /// Mit Rückfrage, und die Rückfrage sagt vorher, was passiert: Der Verlauf
  /// ist kein Papierkorb. Bei einer Abfüllung stehen die Lagerzeilen
  /// daneben – und waren sie nur über Notiz und Datum zu finden (so sind
  /// alle Abfüllungen aus der Zeit vor diesem Knopf), sind sie ein Vorschlag
  /// und kein Befund. Dann ist der Haken nicht vorbelegt.
  Future<void> _undo(HoneyBucketEventModel event) async {
    final plan = await _honey.undoPlan(event);
    if (!mounted) return;
    if (!plan.isPossible) {
      _snack(plan.blocked!, err: true);
      return;
    }

    final posten = plan.hasMovements ? await _db.getAllStockItems() : const [];
    if (!mounted) return;
    String name(String id) {
      for (final p in posten) {
        if (p.id == id) return p.displayName;
      }
      return 'Gelöschter Posten';
    }

    var mitLager = plan.movementsCertain;
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('${HoneyEventKinds.labelOf(event.kind)} zurücknehmen',
              style: const TextStyle(fontSize: 16)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${AppUtils.formatDate(event.date)} · ${event.summary}',
                    style: const TextStyle(fontSize: 11, color: _muted)),
                const SizedBox(height: 10),
                Text(plan.effect,
                    style: const TextStyle(fontSize: 12, height: 1.4)),
                if (plan.hasMovements) ...[
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: mitLager,
                    onChanged: (v) => setLocal(() => mitLager = v ?? false),
                    title: const Text('Diese Lagerbuchungen mit zurücknehmen',
                        style: TextStyle(fontSize: 12)),
                    subtitle: Text(
                      plan.movementsCertain
                          ? 'Sie gehören zu dieser Abfüllung.'
                          : 'Gefunden über Notiz und Datum – diese Abfüllung '
                              'ist älter als dieser Knopf. Sieh die Liste '
                              'durch: Bei zwei Abfüllungen desselben Eimers '
                              'am selben Tag stehen hier zu viele.',
                      style: const TextStyle(
                          fontSize: 10, color: _muted, height: 1.35),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: _peach,
                  ),
                  for (final zeile in plan.movements)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 2),
                      child: Text(
                        '${zeile.quantity > 0 ? '+' : '−'} '
                        '${AppUtils.formatNumber(zeile.quantity.abs())} · '
                        '${name(zeile.itemId)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Abbrechen')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
              child: const Text('Zurücknehmen'),
            ),
          ],
        ),
      ),
    );
    if (ja != true) return;

    try {
      await _honey.undo(event, withMovements: mitLager);
      _dirty = true;
      await _load();
      if (!mounted) return;
      _snack('✓ Zurückgenommen');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }
}

/// Was beim Speichern der Stammdaten zu tun ist. Die Felder kommen so
/// heraus, wie sie dastehen – was leer heißt, entscheidet der Dienst.
///
/// Die Einwaage ist Pflicht und die beiden anderen Zahlen sind es nicht:
/// Ein Eimer ohne Einwaage lässt sich nicht rechnen, ein Eimer ohne
/// Gebindeangabe sehr wohl.
typedef BasicsSaver = Future<void> Function({
  required String origin,
  required String originName,
  required String beekeeper,
  required DateTime harvestDate,
  required String note,
  required double filledKg,
  double? bucketSizeKg,
  double? waterContent,
});

/// Das Blatt „Stammdaten ändern".
///
/// Eigener Baustein mit eigenem Zustand, nicht nur ein `StatefulBuilder` im
/// Bildschirm: so räumt das Blatt seine Eingabefelder selbst auf, wenn es
/// zu ist – und zwar erst dann.
class _BasicsSheet extends StatefulWidget {
  /// Der Eimer **mit seinem gerechneten Inhalt**: Was schon heraus ist, ist
  /// die Grenze für eine berichtigte Einwaage, und das Blatt zeigt sie,
  /// bevor gespeichert wird.
  final HoneyBucketStatus status;

  HoneyBucketModel get bucket => status.bucket;

  /// Alle Eimer, für die Imker-Vorschläge.
  final List<HoneyBucketModel> buckets;

  /// Die eigene Imkerei, steht bei den Vorschlägen oben.
  final String? ownName;

  final BasicsSaver onSave;

  const _BasicsSheet({
    required this.status,
    required this.buckets,
    required this.ownName,
    required this.onSave,
  });

  @override
  State<_BasicsSheet> createState() => _BasicsSheetState();
}

class _BasicsSheetState extends State<_BasicsSheet> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);

  late final TextEditingController _originName;
  late final TextEditingController _beekeeper;
  late final TextEditingController _note;
  late final TextEditingController _filled;
  late final TextEditingController _size;
  late final TextEditingController _water;

  late String _origin;
  late DateTime _date;
  bool _saving = false;

  /// Warum die Einwaage im Feld nicht geht – `null`, wenn sie geht.
  ///
  /// Wird beim Speichern gesetzt und beim Tippen wieder gelöscht: Eine Zahl
  /// mitten im Entstehen (`2`, auf dem Weg zu `23,4`) ist noch keine
  /// falsche Eingabe, und rot blinkende Felder beim Tippen erziehen nur
  /// dazu, nicht hinzusehen. Was währenddessen mitläuft, ist die Zeile
  /// darunter: was der Inhalt mit dieser Einwaage wäre.
  String? _einwaageFehler;

  @override
  void initState() {
    super.initState();
    final eimer = widget.bucket;
    _originName = TextEditingController(text: eimer.originName ?? '');
    _beekeeper = TextEditingController(text: eimer.beekeeper ?? '');
    _note = TextEditingController(text: eimer.note ?? '');
    _filled = TextEditingController(text: _zahl(eimer.filledKg));
    _size = TextEditingController(text: _zahl(eimer.bucketSizeKg));
    _water = TextEditingController(text: _zahl(eimer.waterContent));
    // Nicht `origin`, sondern `originKey`: ein alter Eimer ohne Eintrag
    // steht als „geschleudert" da, nicht als nichts.
    _origin = eimer.originKey;
    _date = eimer.harvestDate;
  }

  @override
  void dispose() {
    _originName.dispose();
    _beekeeper.dispose();
    _note.dispose();
    _filled.dispose();
    _size.dispose();
    _water.dispose();
    super.dispose();
  }

  /// Eine Zahl so ins Feld, wie der Imker sie geschrieben hätte – oder leer.
  static String _zahl(double? wert) =>
      wert == null ? '' : AppUtils.formatNumber(wert);

  /// Was schon aus dem Eimer heraus ist, in kg.
  double get _heraus =>
      widget.status.bottledKg +
      widget.status.withdrawnKg +
      widget.status.remainderKg;

  Future<void> _pickDate() async {
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: '${HoneyOrigins.dateLabelOf(_origin)}?',
    );
    if (gewaehlt != null) setState(() => _date = gewaehlt);
  }

  /// Die Einwaage aus dem Feld prüfen. Gibt die Zahl zurück, oder `null`
  /// und setzt den Satz, der im Feld stehen soll.
  double? _pruefeEinwaage() {
    final kg = AppUtils.parseNumber(_filled.text);
    if (kg == null) {
      setState(() => _einwaageFehler = 'Wie viel Honig ist im Eimer?');
      return null;
    }
    // Dieselbe Prüfung wie im Dienst, und zwar aus derselben Quelle: Zwei
    // Grenzen, die auseinanderlaufen können, sind eine Grenze zu viel.
    final grund = HoneyService.warumKeineEinwaage(kg, widget.status);
    setState(() => _einwaageFehler = grund);
    return grund == null ? kg : null;
  }

  /// Ein Zahlenfeld, dreimal gleich aussehend.
  Widget _zahlenfeld({
    required TextEditingController controller,
    required String label,
    String? fehler,
  }) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        // Jedes Zeichen zieht die Zeile darunter nach – sie ist der Grund,
        // warum die drei Felder hier stehen dürfen.
        onChanged: (_) => setState(() => _einwaageFehler = null),
        decoration: InputDecoration(
          labelText: label,
          errorText: fehler,
          errorMaxLines: 3,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          isDense: true,
        ),
      );

  /// Was die eingetippte Einwaage für den Inhalt bedeutet.
  ///
  /// Das ist der Satz, der diesen Abschnitt verantwortbar macht: Die
  /// Einwaage ist keine Angabe für sich, aus ihr wird gerechnet – und wer
  /// sie ändert, soll vorher sehen, was sich mitändert.
  String _inhaltszeile() {
    final heraus = _heraus;
    if (heraus <= 0) {
      return 'Aus diesem Eimer ist noch nichts heraus – der Inhalt ist die '
          'Einwaage.';
    }
    final schon = 'Schon heraus: ${AppUtils.formatNumber(heraus)} kg.';
    final kg = AppUtils.parseNumber(_filled.text);
    if (kg == null) return schon;
    final rest = kg - heraus;
    if (rest < -0.001) {
      return '$schon So wenig kann die Einwaage nicht gewesen sein – der '
          'Eimer stünde bei ${AppUtils.formatNumber(rest)} kg.';
    }
    return '$schon Der Inhalt wird dann mit '
        '${AppUtils.formatNumber(rest.abs() < 0.001 ? 0 : rest)} kg '
        'gerechnet.';
  }

  Future<void> _save() async {
    final kg = _pruefeEinwaage();
    if (kg == null) return;

    setState(() => _saving = true);
    try {
      await widget.onSave(
        origin: _origin,
        originName: _originName.text,
        beekeeper: _beekeeper.text,
        harvestDate: _date,
        note: _note.text,
        filledKg: kg,
        bucketSizeKg: AppUtils.parseNumber(_size.text),
        waterContent: AppUtils.parseNumber(_water.text),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Stammdaten ändern',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                ),
                Text(widget.bucket.code,
                    style: const TextStyle(
                        fontSize: 12,
                        color: _muted,
                        fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Der Code und die Sorte bleiben, wie sie sind – sie stehen '
              'mit Stift auf dem Eimer im Keller und dürfen nicht '
              'davonlaufen. Das Gewicht darfst du berichtigen: Was sich '
              'dabei ändert, steht danach im Verlauf.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            OriginFields(
              origin: _origin,
              onOriginChanged: (h) => setState(() => _origin = h),
              originName: _originName,
              beekeeper: _beekeeper,
              buckets: widget.buckets,
              ownName: widget.ownName,
              accent: _peach,
              muted: _muted,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined,
                  size: 16, color: _peach),
              label: Text(
                '${HoneyOrigins.dateLabelOf(_origin)}: '
                '${AppUtils.formatDate(_date)}',
                style: const TextStyle(color: _peach, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _peach),
                minimumSize: const Size.fromHeight(44),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Notiz',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                isDense: true,
              ),
            ),
            const SizedBox(height: 18),
            const Text('Gewicht',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .3)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _zahlenfeld(
                    controller: _filled,
                    label: 'Einwaage (kg)',
                    fehler: _einwaageFehler,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _zahlenfeld(
                      controller: _size, label: 'Gebinde (kg)'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _zahlenfeld(controller: _water, label: 'Wassergehalt (%)'),
            const SizedBox(height: 6),
            Text(_inhaltszeile(),
                style: const TextStyle(
                    fontSize: 11, color: _muted, height: 1.35)),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.pop(context, false),
                    child: const Text('Abbrechen'),
                  ),
                ),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _saving ? null : _save,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: _peach,
                        foregroundColor: Colors.white),
                    child: const Text('Speichern'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
