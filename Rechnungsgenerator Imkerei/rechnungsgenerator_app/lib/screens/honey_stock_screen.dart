import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../services/bucket_scan_service.dart';
import '../services/frame_reader.dart';
import '../services/honey_service.dart';
import '../services/pdf_label_service.dart';
import '../utils/app_utils.dart';
import '../utils/bucket_code.dart';
import '../utils/bucket_code_input.dart';
import '../utils/feedback_service.dart';
import '../utils/label_sharing.dart';
import '../widgets/place_prompt.dart';
import '../widgets/dialog_fields.dart';
import 'camera_scan_screen.dart';
import 'honey_bucket_new_screen.dart';
import 'honey_bucket_screen.dart';

/// Honiglager: alle Eimer mit Sorte, Menge und Zustand.
///
/// Die wichtigste Frage beantwortet die Liste oben: Was wartet auf mich?
/// „Zeig mir alles, was gerührt werden muss" ist ein Tipp auf einen Chip.
class HoneyStockScreen extends StatefulWidget {
  const HoneyStockScreen({super.key});

  /// Der Satz zum Fehlschlag der Lesung. Rein, und darum prüfbar.
  ///
  /// **Drei Lagen, drei Sätze** – und der dritte ist der Grund, warum
  /// das hier eigen dasteht: Bis Build 39 bekam ein Fehlschlag der
  /// Erkennung denselben Satz wie ein Bild ohne Text. Wer „kein Text zu
  /// finden" las, konnte nicht wissen, ob seine Handschrift zu schwierig
  /// war oder ob die Erkennung gar nicht erst anlief. Das sind
  /// verschiedene Krankheiten: Bei der einen hilft besseres Licht, bei
  /// der anderen hilft nichts, was der Imker tun kann — und dann soll er
  /// nicht in den Keller zurückgehen und es nochmal probieren.
  @visibleForTesting
  static String scanFailedText({required String gelesen, String? fehler}) {
    if (fehler != null) {
      return 'Die Texterkennung ließ sich nicht starten. Das liegt nicht '
          'am Bild und nicht an deiner Schrift – bitte melde es. Bis '
          'dahin: eintippen geht immer.';
    }
    if (gelesen.isEmpty) return 'Auf dem Bild war kein Text zu finden.';
    return 'Gelesen wurde „$gelesen“ – darin steckt kein vergebener '
        'Eimer-Code.';
  }

  /// Warum gerade kein Eimer dasteht, obwohl es Eimer gibt.
  ///
  /// Drei Lagen, und die dritte ist der Grund, warum das hier eigen
  /// dasteht: Sind **alle** Eimer leer und die leeren ausgeblendet, stand
  /// hier bis Build 51 „Kein Eimer in diesem Zustand" — obwohl gar kein
  /// Zustand gewählt war. Wer das liest, sucht den Fehler bei sich und
  /// findet den Chip nicht, der ihm die Eimer zurückholt.
  ///
  /// Die ersten zwei Lagen stehen für die Filter, die der Bildschirm
  /// setzen kann. Heute führt keiner von beiden auf eine leere Auswahl –
  /// die Chips zeigen nur Zustände, in denen ein Eimer steht, und was
  /// wartet, ist nie leer. Sie bleiben trotzdem stehen: Ändert sich ein
  /// Filter, soll der Satz mitkommen und nicht zur Lüge werden.
  @visibleForTesting
  static String noMatchesText({required bool onlyOpen, String? state}) {
    if (onlyOpen) return 'Nichts zu tun – alle Eimer ruhen';
    if (state != null) return 'Kein Eimer in diesem Zustand';
    return 'Alle Eimer sind leer. Sie stehen als Nachweis weiter da – '
        '„Leere zeigen“ holt sie auf den Schirm.';
  }

  @override
  State<HoneyStockScreen> createState() => _HoneyStockScreenState();
}

class _HoneyStockScreenState extends State<HoneyStockScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  final _honey = HoneyService();
  final _scan = BucketScanService();

  List<HoneyBucketStatus> _all = [];
  bool _loading = true;

  /// Zustands-Filter, null = alle.
  String? _state;

  /// Nur Eimer, an denen etwas zu tun ist.
  bool _onlyOpen = false;

  /// Leere Eimer ausblenden – sie sind erledigt, aber als Nachweis da.
  bool _hideEmpty = true;

  /// Läuft gerade eine Texterkennung? Sie dauert einen Augenblick, und so
  /// lange soll der Knopf nicht ein zweites Mal gedrückt werden.
  bool _scanning = false;

  /// Was dieses Jahr wirklich in Gläsern gelandet ist.
  BottledTotal _abgefuellt = const BottledTotal();

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Honiglager');
    _load();
  }

  @override
  void dispose() {
    // Die Texterkennung hält natives Gerät und muss zurückgegeben werden.
    _scan.dispose();
    super.dispose();
  }

  /// Die Eimer neu lesen.
  ///
  /// [spinner] nur beim ersten Mal: Beim Ziehen am Finger hängt schon ein
  /// Ring in der Hand. Würde hier auch noch `_loading` gesetzt, nähme der
  /// Vollbild-Spinner die Liste samt Ring mitten in der Bewegung vom
  /// Schirm — und der Imker hätte das Gefühl, der Bildschirm sei
  /// abgestürzt.
  Future<void> _load({bool spinner = true}) async {
    if (spinner) setState(() => _loading = true);
    final list = await _honey.loadBuckets();
    final abfuellungen = await _honey.bottlingEvents();
    if (!mounted) return;
    setState(() {
      _all = list;
      _abgefuellt =
          HoneyService.bottledIn(abfuellungen, DateTime.now().year);
      _loading = false;
    });
  }

  List<HoneyBucketStatus> get _visible => _all.where((s) {
        if (_hideEmpty && s.bucket.isEmpty) return false;
        if (_onlyOpen && !s.needsAttention) return false;
        if (_state != null && s.bucket.state != _state) return false;
        return true;
      }).toList(growable: false);

  Future<void> _openBucket(String id, {bool startBottling = false}) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            HoneyBucketScreen(bucketId: id, startBottling: startBottling),
      ),
    );
    // Immer neu laden: Im Eimer kann abgefüllt oder gelöscht worden sein,
    // und über die Systemgeste verlassen meldet er nichts zurück.
    if (mounted) await _load();
  }

  Future<void> _newBucket() async {
    final angelegt = await Navigator.of(context).push<HoneyBucketModel>(
      MaterialPageRoute(builder: (_) => const HoneyBucketNewScreen()),
    );
    if (!mounted) return;
    await _load();
    if (angelegt != null && mounted) await _openBucket(angelegt.id);
  }

  // ── Code eingeben ──────────────────────────────────────────────

  /// Code von Hand eintippen – der Weg, der immer geht.
  ///
  /// Drei Ziffern genügen: Die Nummer läuft global, also identifiziert sie
  /// den Eimer auch ohne Sortenkürzel.
  Future<void> _enterCode() async {
    final ctrl = TextEditingController();
    final ok = await showFieldDialog<bool>(
      context: context,
      fields: [ctrl],
      builder: (ctx) => AlertDialog(
        title: const Text('Code eingeben'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Was steht auf dem Eimer? Die drei Ziffern genügen – das '
              'Sortenkürzel darf fehlen oder verwischt sein.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: ctrl,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: const [BucketCodeInputFormatter()],
              decoration: InputDecoration(
                labelText: 'Code',
                hintText: 'z.B. 002 oder FR-26-002',
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                isDense: true,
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
            child: const Text('Suchen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final eingabe = ctrl.text.trim();
    if (eingabe.isEmpty) return;
    await _resolveCode(eingabe);
  }

  /// Eine getippte Eingabe einem Eimer zuordnen.
  Future<void> _resolveCode(String read) async {
    final treffer = await _honey.lookupCode(read);
    if (!mounted) return;
    await _present(treffer, read: read, fromCamera: false);
  }

  /// Eine Kamera-Lesung einem Eimer zuordnen.
  ///
  /// Der Abgleich ist derselbe; der Unterschied liegt danach. Wer den
  /// Eimer gerade in der Hand hält, will ihm einen Platz geben oder ihn
  /// abfüllen – nicht erst einen Bildschirm lesen.
  Future<void> _resolveReading(BucketScanReading reading) async {
    final treffer = await _honey.lookupReading(reading.fragments);
    if (!mounted) return;
    await _present(treffer, read: reading.rawText, fromCamera: true);
  }

  /// Das Ergebnis eines Abgleichs zeigen – oder fragen, statt zu raten.
  Future<void> _present(
    HoneyCodeLookup treffer, {
    required String read,
    required bool fromCamera,
  }) async {

    // Eindeutig und Zeichen für Zeichen getroffen: direkt öffnen.
    if (treffer.isResolved && !treffer.needsConfirmation) {
      await _onFound(treffer.bucket!, fromCamera: fromCamera);
      return;
    }

    // Erst nach Ausgleich typischer Verwechslungen getroffen: zeigen,
    // worauf die App gekommen ist.
    if (treffer.isResolved) {
      final bucket = treffer.bucket!;
      final ja = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Meinst du diesen?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(bucket.code,
                  style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2)),
              const SizedBox(height: 8),
              Text(
                '${bucket.varietyLabel} · '
                '${AppUtils.formatDate(bucket.harvestDate)}'
                '${bucket.placeLabel.isEmpty ? '' : ' · ${bucket.placeLabel}'}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 10),
              Text('Gelesen: „${_readable(read)}“',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: _muted)),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Nein')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
              child: const Text('Ja, der'),
            ),
          ],
        ),
      );
      if (ja == true && mounted) {
        await _onFound(bucket, fromCamera: fromCamera);
      }
      return;
    }

    // Mehrere kommen in Frage: auswählen lassen.
    if (treffer.isAmbiguous && treffer.match.candidates.isNotEmpty) {
      final gewaehlt = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text('Mehrere kommen in Frage',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Text(
                  'Die App rät nicht. Welcher ist es?',
                  style: TextStyle(fontSize: 11, color: _muted),
                ),
              ),
              for (final code in treffer.match.candidates)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.inventory_2_outlined,
                      size: 18, color: _peach),
                  title: Text(code,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, letterSpacing: 1)),
                  subtitle: Text(_describeCode(code),
                      style: const TextStyle(fontSize: 10, color: _muted)),
                  onTap: () => Navigator.pop(ctx, code),
                ),
            ],
          ),
        ),
      );
      if (gewaehlt == null || !mounted) return;
      var gefunden = _bucketByCode(gewaehlt);
      if (gefunden == null) {
        // Der Code kommt frisch aus der Datenbank, die geladene Liste ist
        // also veraltet. Einmal neu laden und noch einmal nachsehen.
        await _load();
        if (!mounted) return;
        gefunden = _bucketByCode(gewaehlt);
      }
      if (gefunden != null) {
        await _onFound(gefunden, fromCamera: fromCamera);
      } else {
        _snack('Eimer „$gewaehlt“ nicht gefunden');
      }
      return;
    }

    // Nichts gefunden. Aus der Kamera heraus ist das bei schlechtem Licht
    // der Regelfall und keine Panne – der Weg führt deshalb zur Tastatur
    // und nicht in eine Sackgasse.
    if (fromCamera) {
      await _scanFailed(read);
      return;
    }
    _snack(BucketCode.isWellFormed(read)
        ? 'Keinen Eimer mit „$read“ gefunden'
        : '„$read“ sieht nach keinem Eimer-Code aus');
  }

  /// Eimer aus der geladenen Liste, null wenn sie ihn nicht kennt.
  HoneyBucketModel? _bucketByCode(String code) {
    for (final s in _all) {
      if (s.bucket.code == code) return s.bucket;
    }
    return null;
  }

  /// Eine Lesung auf eine Zeile bringen. Aus der Kamera kommt der ganze
  /// Text des Etiketts, nicht nur der Code.
  String _readable(String read) {
    final eine = read.replaceAll(RegExp(r'\s+'), ' ').trim();
    return eine.length <= 48 ? eine : '${eine.substring(0, 48)}…';
  }

  // ── Code im Sucher lesen ───────────────────────────────────────

  /// Den handgeschriebenen Code aus dem laufenden Kamerabild lesen.
  ///
  /// Der Weg, der am ehesten trifft: Ein Foto ist **ein** Versuch, und
  /// war der unscharf, war er es. Der Sucher gibt fünf Lesungen je
  /// Sekunde, und es genügt, wenn eine davon scharf ist.
  ///
  /// Zurück kommt ein Code, den es **gibt** – der Sucher gleicht schon
  /// gegen die vergebenen ab. Trotzdem geht er hier durch denselben
  /// `lookupCode` wie eine getippte Eingabe: Es soll einen Weg vom Code
  /// zum Eimer geben und nicht zwei.
  Future<void> _sucher() async {
    // Die Liste steht hier schon; sie noch einmal aus der Datenbank zu
    // holen hieße, zwei Wahrheiten über dieselbe Frage zu haben.
    final codes = [
      for (final s in _all)
        if (s.bucket.code.isNotEmpty) s.bucket.code,
    ];
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CameraScanScreen(
          leser: () => BucketCodeFrameReader(codes: codes),
        ),
      ),
    );
    if (code == null || !mounted) return;
    final treffer = await _honey.lookupCode(code);
    if (!mounted) return;
    await _present(treffer, read: code, fromCamera: true);
  }

  // ── Code abfotografieren ───────────────────────────────────────

  /// Den handgeschriebenen Code mit der Kamera lesen.
  ///
  /// Ehrlich zur Erwartung: Handschrift auf gewölbtem Eimer, bei
  /// Kellerlicht, womöglich mit klebriger Linse – das trifft nicht immer.
  /// Der Abgleich gegen die vergebenen Codes rettet die meisten
  /// Lesefehler, aber nicht alle. Die Tastatur daneben ist deshalb kein
  /// Notnagel, sondern der gleichwertige Weg.
  Future<void> _scanCode() async {
    try {
      final bild = await ImagePicker().pickImage(
        source: ImageSource.camera,
        // Reichlich Auflösung: Handschrift lebt von Kanten, und das Bild
        // wird nicht aufbewahrt – es ist nur Zwischenstand der Lesung.
        maxWidth: 2400,
        imageQuality: 95,
      );
      if (bild == null || !mounted) return;
      setState(() => _scanning = true);
      final lesung = await _scan.read(bild.path);
      if (!mounted) return;
      setState(() => _scanning = false);
      if (lesung.isEmpty) {
        await _scanFailed('', fehler: lesung.error);
        return;
      }
      await _resolveReading(lesung);
    } catch (e) {
      if (!mounted) return;
      setState(() => _scanning = false);
      _snack('Kamera nicht verfügbar: $e');
    }
  }

  /// Nichts erkannt: zeigen, was gelesen wurde, und weiterhelfen.
  ///
  /// „Nicht erkannt" allein lässt den Imker ratlos vor dem Eimer stehen.
  /// Der gelesene Text sagt ihm, ob die Kamera daneben gehalten hat oder
  /// ob der Code selbst unleserlich geworden ist.
  Future<void> _scanFailed(String rawText, {String? fehler}) async {
    final kurz = _readable(rawText);
    final weg = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kein Code erkannt'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              HoneyStockScreen.scanFailedText(gelesen: kurz, fehler: fehler),
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            // Der Ratschlag taugt nur, solange es am Bild liegen kann.
            // Einer Erkennung, die nicht anläuft, hilft kein Licht.
            if (fehler == null)
              const Text(
                'Hilft meistens: den Code groß und gerade ins Bild, Licht '
                'von vorn, Schatten der Hand vermeiden. Und wenn nicht: '
                'die drei Ziffern eintippen geht immer.',
                style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
              ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, 'nochmal'),
              child: const Text('Noch mal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'tippen'),
            style: ElevatedButton.styleFrom(
                backgroundColor: _peach, foregroundColor: Colors.white),
            child: const Text('Eintippen'),
          ),
        ],
      ),
    );
    if (weg == null || !mounted) return;
    if (weg == 'nochmal') {
      await _scanCode();
    } else {
      await _enterCode();
    }
  }

  /// Was nach einem Treffer passiert – und das hängt am Weg dorthin.
  Future<void> _onFound(HoneyBucketModel bucket,
      {required bool fromCamera}) async {
    if (!fromCamera) {
      await _openBucket(bucket.id);
      return;
    }
    await _quickActions(bucket);
  }

  /// Nach einer erkannten Lesung: die beiden Handgriffe, um die es am
  /// Eimer geht.
  ///
  /// Genau das wollte der Imker vom Scannen – „dem dann einen Lagerplatz
  /// oder wurde abgefüllt geben". Der Weg in den Eimer steht daneben,
  /// für alles andere.
  Future<void> _quickActions(HoneyBucketModel bucket) async {
    final beschreibung = _describeCode(bucket.code);
    final wahl = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, size: 18, color: _green),
                  const SizedBox(width: 8),
                  // Der Code wird nie umgebrochen und nie gekürzt: Er ist
                  // die Kennung des Eimers. Passt er nicht, wird er kleiner.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(bucket.code,
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  beschreibung.isEmpty
                      ? bucket.varietyLabel
                      : beschreibung,
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.place_outlined,
                  size: 20, color: _peach),
              title: const Text('Lagerplatz setzen'),
              subtitle: Text(
                bucket.placeLabel.isEmpty
                    ? 'bisher kein Platz vermerkt'
                    : 'steht jetzt: ${bucket.placeLabel}',
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
              onTap: () => Navigator.pop(ctx, 'platz'),
            ),
            ListTile(
              leading: const Icon(Icons.local_drink_outlined,
                  size: 20, color: _peach),
              title: const Text('Abfüllen'),
              subtitle: const Text('in Gläser umfüllen und buchen',
                  style: TextStyle(fontSize: 10, color: _muted)),
              onTap: () => Navigator.pop(ctx, 'abfuellen'),
            ),
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined,
                  size: 20, color: _muted),
              title: const Text('Eimer öffnen'),
              subtitle: const Text('Zustand, Verlauf, alles andere',
                  style: TextStyle(fontSize: 10, color: _muted)),
              onTap: () => Navigator.pop(ctx, 'oeffnen'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (wahl == null || !mounted) return;
    if (wahl == 'platz') {
      await _setLocationFor(bucket);
    } else if (wahl == 'abfuellen') {
      await _openBucket(bucket.id, startBottling: true);
    } else {
      await _openBucket(bucket.id);
    }
  }

  /// Lagerplatz setzen, ohne den Eimer zu öffnen.
  ///
  /// Dieselbe Auswahl wie am Volk: Beim Einlagern wandern mehrere Eimer ins
  /// selbe Regal, und Tippen mit klebrigen Fingern ist nichts, was man
  /// zehnmal will.
  Future<void> _setLocationFor(HoneyBucketModel bucket) async {
    final wahl = await askForPlace(
      context,
      titel: 'Lagerplatz für ${bucket.code}',
      location: bucket.location,
      number: bucket.placeNumber,
    );
    if (wahl == null || !mounted) return;
    try {
      await _honey.setLocation(bucket, wahl.location, number: wahl.number);
      if (!mounted) return;
      _snack(wahl.isEmpty
          ? '${bucket.code} steht jetzt nirgends'
          : '${bucket.code} steht jetzt: ${wahl.label}');
      await _load();
    } catch (e) {
      if (mounted) _snack('Fehler: $e');
    }
  }

  /// Kurzbeschreibung zu einem Code aus der geladenen Liste.
  String _describeCode(String code) {
    for (final s in _all) {
      if (s.bucket.code == code) {
        return '${s.bucket.varietyLabel} · ${s.currentLabel} · '
            '${s.bucket.stateLabel}';
      }
    }
    return '';
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Etiketten für die sichtbare Auswahl.
  ///
  /// Zehn gehen auf ein Blatt; wie viele Blätter es werden, sagt die
  /// Rückfrage vorher — ein Dutzend Bogen ungefragt loszuschicken wäre
  /// unhöflich gegen das Papier. Die Rückfrage war da, bevor es den
  /// Drucker gab, und darum stehen die beiden Wege jetzt in ihr: Bis
  /// Build 41 hieß der Knopf „Drucken" und teilte.
  Future<void> _printLabels(List<HoneyBucketStatus> auswahl) async {
    final blaetter = PdfLabelService.sheetsFor(auswahl.length);
    final weg = await showDialog<_Etikettenweg>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Etiketten drucken'),
        content: Text(
          '${auswahl.length} ${auswahl.length == 1 ? 'Etikett' : 'Etiketten'} '
          'auf $blaetter ${blaetter == 1 ? 'Blatt' : 'Blättern'} A4, '
          'zehn je Bogen. Der Code steht groß im Klartext dabei.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () =>
                  Navigator.of(dialog).pop(_Etikettenweg.teilen),
              child: const Text('Teilen')),
          TextButton(
              onPressed: () =>
                  Navigator.of(dialog).pop(_Etikettenweg.drucken),
              child: const Text('Drucken')),
        ],
      ),
    );
    if (weg == null) return;
    final drucken = weg == _Etikettenweg.drucken;
    try {
      final etiketten = [
        for (final s in auswahl) LabelSpec.forBucket(s.bucket)
      ];
      if (drucken) {
        await printLabels(etiketten, dateiname: 'Etiketten_Honiglager');
      } else {
        await shareLabels(
          etiketten,
          dateiname: 'Etiketten_Honiglager',
          betreff: 'Etiketten für ${auswahl.length} Eimer',
        );
      }
    } catch (e) {
      _snack('Etiketten konnten nicht '
          '${drucken ? 'gedruckt' : 'erzeugt'} werden: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sichtbar = _visible;
    final offen = HoneyService.needingAttention(_all);

    return Scaffold(
      appBar: AppBar(
        // Neben vier Sinnbildern bleibt für den Titel wenig Platz, und bei
        // großer Systemschrift stand dort nur noch „Honigl…". Verkleinert
        // wird erst, wenn es sonst nicht passt — nie vergrößert.
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text('Honiglager'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.center_focus_strong_outlined),
            tooltip: 'Code im Sucher lesen',
            onPressed: _scanning ? null : _sucher,
          ),
          IconButton(
            icon: const Icon(Icons.photo_camera_outlined),
            tooltip: 'Code abfotografieren',
            onPressed: _scanning ? null : _scanCode,
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_alt_outlined),
            tooltip: 'Code eingeben',
            onPressed: _enterCode,
          ),
          // Für die Auswahl, die gerade dasteht – nicht für alle Eimer im
          // Keller. Welche gedruckt werden, entscheiden die Filter darunter,
          // und das ist auf dem Bildschirm zu sehen.
          IconButton(
            icon: const Icon(Icons.local_offer_outlined),
            tooltip: 'Etiketten drucken',
            onPressed: sichtbar.isEmpty ? null : () => _printLabels(sichtbar),
          ),
        ],
        bottom: _scanning
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _load(spinner: false),
              child: ListView(
                // Der Platz unten wächst mit der Schrift: Der Knopf
                // „Eimer" wird mit ihr größer, und sonst legt er sich auf
                // den letzten Eimer der Liste.
                padding: EdgeInsets.fromLTRB(16, 12, 16, fabPadding(context)),
                children: [
                  if (_all.isNotEmpty) ...[
                    _summary(offen.length),
                    const SizedBox(height: 12),
                    _varietyBreakdown(),
                    const SizedBox(height: 12),
                    _filterChips(offen.length),
                    const SizedBox(height: 12),
                  ],
                  if (_all.isEmpty)
                    _emptyState()
                  else if (sichtbar.isEmpty)
                    _noMatches()
                  else
                    ...sichtbar.map(_row),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newBucket,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Eimer'),
      ),
    );
  }

  // ── Kennzahlen ─────────────────────────────────────────────────
  Widget _summary(int offeneAnzahl) {
    final kg = HoneyService.totalKg(_all);
    final daneben = HoneyService.asideKg(_all);
    final voll = _all.where((s) => s.currentKg > 0).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                    child: _metric(
                        'Honig', '${AppUtils.formatNumber(kg)} kg', _peach)),
                // „mit Inhalt" steht dabei, weil die Zahl das zählt und
                // nicht die Zeilen darunter: Mit „Leere zeigen" stehen
                // dort mehr Eimer, als hier eine Zahl namens „Eimer"
                // versprechen würde.
                Expanded(child: _metric('Eimer mit Inhalt', '$voll', _muted)),
                Expanded(
                  child: _metric('wartet auf dich', '$offeneAnzahl',
                      offeneAnzahl > 0 ? _red : const Color(0xFF22c55e)),
                ),
              ],
            ),
            // Was nicht in Gläser geht, zählt nicht als Honigmenge – aber es
            // liegt im Keller, also wird es genannt und nicht verschwiegen.
            if (daneben > 0) ...[
              const SizedBox(height: 8),
              Text(
                '+ ${AppUtils.formatNumber(daneben)} kg nicht zum Abfüllen',
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
            ],
            // Die andere Richtung: was dieses Jahr schon heraus ist. Gezählt
            // wird, was in Gläsern steht – Tara und Rückstellprobe sind
            // keine Ware und stehen hier nicht mit drin.
            if (!_abgefuellt.isEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'abgefüllt ${DateTime.now().year}: ${_abgefuellt.label}',
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10, color: _muted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 16, color: color, fontWeight: FontWeight.w700)),
        ],
      );

  // ── kg je Sorte ────────────────────────────────────────────────
  Widget _varietyBreakdown() {
    final jeSorte = HoneyService.kgPerVariety(_all);
    if (jeSorte.isEmpty) return const SizedBox.shrink();

    // Die größte Menge zuerst – so steht oben, was den Keller füllt.
    final sortiert = jeSorte.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Auch hier wird umgebrochen und nicht seitwärts geschoben: Eine
    // Sorte, die aus dem Bild läuft, fehlt für den, der hinsieht.
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in sortiert)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF18181c),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0x14ffffff)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Nachgiebig, damit ein langer Sortenname bei großer
                // Schrift umbricht statt über den Rand zu laufen.
                Flexible(
                  child: Text(HoneyVarieties.labelOf(e.key),
                      style: const TextStyle(fontSize: 11, color: _muted)),
                ),
                const SizedBox(width: 6),
                Text('${AppUtils.formatNumber(e.value)} kg',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
      ],
    );
  }

  // ── Filterleiste ───────────────────────────────────────────────
  Widget _filterChips(int offeneAnzahl) {
    // Nur Zustände zeigen, in denen tatsächlich ein Eimer steht.
    final vorhanden = HoneyStates.all
        .where((z) => _all.any((s) => s.bucket.state == z))
        .toList(growable: false);
    final hatLeere = _all.any((s) => s.bucket.isEmpty);

    // Umgebrochen statt seitwärts gescrollt: Ein Zustand, der rechts aus
    // dem Bild läuft, ist einer, den der Imker nicht findet — es sieht
    // aus, als gäbe es ihn nicht. Hier stehen alle untereinander.
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (offeneAnzahl > 0)
          FilterChip(
            label: Text('Zu tun ($offeneAnzahl)'),
            selected: _onlyOpen,
            onSelected: (v) => setState(() {
              _onlyOpen = v;
              if (v) _state = null;
            }),
            selectedColor: _red.withAlpha(51),
            checkmarkColor: _red,
          ),
        if (hatLeere)
          FilterChip(
            label: const Text('Leere zeigen'),
            selected: !_hideEmpty,
            onSelected: (v) => setState(() => _hideEmpty = !v),
            selectedColor: _muted.withAlpha(51),
            checkmarkColor: _muted,
          ),
        ChoiceChip(
          label: const Text('Alle'),
          selected: _state == null,
          onSelected: (_) => setState(() => _state = null),
          selectedColor: _peach.withAlpha(51),
        ),
        for (final z in vorhanden)
          ChoiceChip(
            label: Text(HoneyStates.labelOf(z),
                style: const TextStyle(fontSize: 11)),
            selected: _state == z,
            onSelected: (_) => setState(() {
              _state = z;
              _onlyOpen = false;
              // Wer nach „leer" filtert, will die leeren auch sehen.
              if (z == HoneyStates.empty) _hideEmpty = false;
            }),
            selectedColor: Color(HoneyStates.colorOf(z)).withAlpha(51),
          ),
      ],
    );
  }

  // ── Eine Zeile ─────────────────────────────────────────────────
  /// Innenbreite, ab der Code, Sorte und Menge nebeneinander Platz haben –
  /// bei gewöhnlicher Schriftgröße.
  ///
  /// Die Schwelle wird mit der Systemschrift hochgerechnet: Wer sie
  /// vergrößert, braucht für dieselben drei Spalten mehr Platz. Vorher
  /// stand hier eine feste Breite von 74 für den Code; bei großer Schrift
  /// brach „SO-26-011" darin um, und der Zustand daneben wurde
  /// abgeschnitten. Gemessen wird der Platz, nicht die Schriftgröße
  /// allein — auf einem breiten Schirm passt auch große Schrift noch
  /// nebeneinander.
  static const double _sideBySideWidth = 260;

  /// Breite der Code-Spalte bei gewöhnlicher Schrift. Wächst mit.
  static const double _codeWidth = 84;

  Widget _row(HoneyBucketStatus s) {
    final bucket = s.bucket;
    final farbe = Color(HoneyStates.colorOf(bucket.state));
    final striche = HoneyStates.strokeHint(bucket.state);
    final markierung = bucket.crystallization;
    // Eine Markierung sticht hervor: sie ist der Grund, warum der Eimer
    // wartet, nicht der Zustand.
    final hinweisFarbe = markierung == null
        ? farbe
        : Color(HoneyCrystallization.colorOf(markierung));
    final zustandsatz = [
      bucket.stateLabel,
      if (markierung != null) HoneyCrystallization.labelOf(markierung),
      if (bucket.placeLabel.isNotEmpty) bucket.placeLabel,
    ].join(' · ');
    final skala = MediaQuery.textScalerOf(context);

    // Die Bausteine stehen einmal da und werden nur anders angeordnet.
    // Zweimal hingeschrieben liefen die beiden Fassungen auseinander,
    // sobald eine von ihnen etwas dazubekommt.

    // Der Code, wie er auf dem Eimer steht – samt Strichkästchen.
    final codeSpalte = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Der Code wird nie umgebrochen und nie gekürzt: Er ist die
        // Kennung des Eimers, und ein halber Code ist keiner. Passt er
        // einmal nicht, wird er kleiner statt zweizeilig — „SO-26-01"
        // mit einer einsamen „1" darunter war nicht zu lesen.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(bucket.code,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: bucket.isEmpty ? _muted : null,
              )),
        ),
        if (striche.isNotEmpty)
          Text(striche,
              style: TextStyle(
                  fontSize: 11,
                  color: farbe,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1)),
      ],
    );

    // `zeilen` ist null, wo der Text umbrechen darf: gestapelt ist Platz
    // nach unten, nebeneinander nicht.
    Widget sorte(int? zeilen) => Text(
          bucket.varietyLabel,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          maxLines: zeilen,
          overflow: zeilen == null ? null : TextOverflow.ellipsis,
        );

    Widget zustand(int? zeilen) => Text(
          zustandsatz,
          style: TextStyle(fontSize: 10, color: hinweisFarbe),
          maxLines: zeilen,
          overflow: zeilen == null ? null : TextOverflow.ellipsis,
        );

    final mengeSpalte = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(s.currentLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: bucket.isEmpty ? _muted : null,
            )),
        Text(AppUtils.formatDate(bucket.harvestDate),
            style: const TextStyle(fontSize: 9, color: _muted)),
      ],
    );

    final ruf = s.needsAttention
        ? Icon(Icons.priority_high, size: 15, color: hinweisFarbe)
        : null;

    return InkWell(
      onTap: () => _openBucket(bucket.id),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF18181c),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: s.needsAttention
                ? hinweisFarbe.withAlpha(140)
                : const Color(0x14ffffff),
          ),
        ),
        // Der Baumeister steht innerhalb des Rahmens: gemessen wird der
        // Platz, den die Zeile wirklich hat, nicht der vor dem Polster.
        child: LayoutBuilder(
          builder: (context, raum) {
            if (raum.maxWidth >= skala.scale(_sideBySideWidth)) {
              return Row(
                children: [
                  SizedBox(
                      width: skala.scale(_codeWidth), child: codeSpalte),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        sorte(1),
                        const SizedBox(height: 2),
                        zustand(1),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  mengeSpalte,
                  if (ruf != null) ...[const SizedBox(width: 6), ruf],
                ],
              );
            }

            // Zu eng für drei Spalten: gestapelt steht alles vollständig
            // da. Lieber eine höhere Karte als ein halber Zustand.
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: codeSpalte),
                    const SizedBox(width: 8),
                    Flexible(child: mengeSpalte),
                    if (ruf != null) ...[const SizedBox(width: 6), ruf],
                  ],
                ),
                const SizedBox(height: 6),
                sorte(null),
                const SizedBox(height: 2),
                zustand(null),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _noMatches() {
    final satz =
        HoneyStockScreen.noMatchesText(onlyOpen: _onlyOpen, state: _state);
    // Der Knopf hängt an dem Satz, der ihn nennt, und nicht an einer
    // zweiten Bedingung daneben: Die beiden könnten auseinanderlaufen,
    // und dann stünde entweder ein Knopf ohne Grund oder ein Satz, der
    // auf etwas zeigt, was nicht da ist.
    final mitKnopf = satz.contains('Leere zeigen');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Text(
            satz,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 13),
          ),
          if (mitKnopf)
            TextButton(
              onPressed: () => setState(() => _hideEmpty = false),
              child: const Text('Leere zeigen'),
            ),
        ],
      ),
    );
  }

  Widget _emptyState() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            const Icon(Icons.hive_outlined, size: 56, color: _muted),
            const SizedBox(height: 16),
            const Text('Noch kein Eimer im Lager',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Leg einen Eimer an – die App vergibt einen Code wie '
                '„SO-042“, den du mit Stift auf den Deckel schreibst. '
                'Dazu ein Kästchen mit Strichen für den Zustand. Später '
                'genügen die drei Ziffern, um den Eimer wiederzufinden.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _newBucket,
              icon: const Icon(Icons.add),
              label: const Text('Ersten Eimer anlegen'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
            ),
          ],
        ),
      );
}

/// Wohin der Etikettenbogen geht. Abbrechen ist kein Weg, sondern `null`.
enum _Etikettenweg {
  /// In den Druck-Dialog des Systems.
  drucken,

  /// In den Teilen-Dialog, also in eine andere App.
  teilen,
}
