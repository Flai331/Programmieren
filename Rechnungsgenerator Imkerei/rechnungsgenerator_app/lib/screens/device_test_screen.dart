import 'dart:io';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams, XFile;

import '../build_info.dart';
import '../models/device_test_list.dart';
import '../models/device_test_mark_model.dart';
import '../models/screen_registry.dart';
import '../services/device_test_service.dart';
import '../services/guided_test_service.dart';
import '../services/personalization_service.dart';
import '../utils/bold_markup.dart';
import '../utils/feedback_service.dart';
import '../utils/photo_storage.dart';
import '../widgets/photo_viewer.dart';
import 'screen_builders.dart';

const Color _peach = Color(0xFFfda085);
const Color _muted = Color(0xFF8a8a94);

/// Die Prüfliste für den Gerätetest, zum Abarbeiten am Handy.
///
/// Nur in der Test-App erreichbar: Der einzige Weg hierher ist die
/// Test-App-Karte unter „Mehr".
class DeviceTestScreen extends StatefulWidget {
  const DeviceTestScreen({super.key});

  @override
  State<DeviceTestScreen> createState() => _DeviceTestScreenState();
}

class _DeviceTestScreenState extends State<DeviceTestScreen>
    with WidgetsBindingObserver
    implements ScreenHost {
  final _dienst = DeviceTestService();
  final _gefuehrt = GuidedTestService.instance;

  DeviceTestList? _liste;
  String? _fehler;
  Map<String, DeviceTestMarkModel> _marken = {};

  /// Zeilen, deren Notiz getippt, aber noch nicht gespeichert ist.
  final Set<String> _offeneNotizen = {};

  /// Die aufgeklappten Abschnitte, nach Überschrift.
  final Set<String> _offen = {};

  bool _nurSterne = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _laden();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alleNotizenSichern();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Wer die App wegwischt, verlässt das Notizfeld nicht.
    if (state != AppLifecycleState.resumed) _alleNotizenSichern();
  }

  Future<void> _laden() async {
    try {
      final liste = await _dienst.load();
      final marken = await _dienst.marks();
      if (!mounted) return;
      setState(() {
        _liste = liste;
        _marken = marken;
        _nurSterne = PersonalizationService()
                .text(AppTexts.deviceTestStarsOnly, '0') ==
            '1';
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = '$e');
    }
  }

  // ── Vermerke ───────────────────────────────────────────────────

  DeviceTestMarkModel _marke(String nr) =>
      _marken[nr] ?? DeviceTestMarkModel(line: nr);

  // Bilder nicht: Die gehen über addPhoto und removePhoto im Dienst,
  // weil sie außer dem Vermerk auch die Platte anfassen.
  void _aendern(String nr,
      {bool? checked, String? note, String? screen}) {
    _marken[nr] = _marke(nr).copyWith(
        checked: checked,
        note: note,
        screen: screen,
        changedAt: DateTime.now());
  }

  Future<void> _speichern(String nr) async {
    _offeneNotizen.remove(nr);
    try {
      await _dienst.saveMark(_marke(nr));
    } catch (e) {
      FeedbackService.log('⚠️ Prüfzeile $nr nicht gespeichert: $e');
      _melden('Zeile $nr wurde nicht gespeichert: $e');
    }
  }

  void _notizSichern(String nr) {
    if (_offeneNotizen.contains(nr)) _speichern(nr);
  }

  void _alleNotizenSichern() {
    for (final nr in _offeneNotizen.toList()) {
      _speichern(nr);
    }
  }

  Future<void> _bildDazu(String nr, ImageSource quelle) async {
    try {
      final neu = await _dienst.addPhoto(_marke(nr), quelle);
      if (neu == null) return;
      _marken[nr] = neu;
      if (mounted) setState(() {});
    } catch (e) {
      _melden('Foto konnte nicht übernommen werden: $e');
    }
  }

  Future<void> _bildWeg(String nr, String name) async {
    try {
      _marken[nr] = await _dienst.removePhoto(_marke(nr), name);
      if (mounted) setState(() {});
    } catch (e) {
      _melden('Bild wurde nicht weggenommen: $e');
    }
  }

  void _melden(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text), backgroundColor: Colors.red));
  }

  // ── Wege ───────────────────────────────────────────────────────

  @override
  String get invoiceFilter => 'all';

  @override
  void goToScreen(String key, {String? invoiceStatusFilter}) {
    var ziel = ScreenBuilders.build(key, this);
    if (ziel == null || !mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    // Diese beiden sind sonst nur Reiter und bringen kein Gerüst mit.
    if (key == ScreenRegistry.more || key == ScreenRegistry.hives) {
      ziel = Scaffold(
        appBar: AppBar(title: Text(ScreenPlaces.labelOf(key))),
        body: ziel,
      );
    }
    final seite = ziel;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => seite));
  }

  Future<void> _ausgeben() async {
    try {
      final text = _dienst.asText(_liste!, _marken);
      final ordner = await getTemporaryDirectory();
      final datei = File(
          '${ordner.path}/BeeBrain-Geraetetest-Build$kBuildNumber.txt');
      await datei.writeAsString(text);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(datei.path, mimeType: 'text/plain')],
        subject: 'BeeBrain-Gerätetest',
      ));
    } catch (e) {
      _melden('Ausgeben ging nicht: $e');
    }
  }

  // ── Anzeige ────────────────────────────────────────────────────

  Future<void> _sterneUmschalten(bool an) async {
    setState(() => _nurSterne = an);
    await PersonalizationService()
        .setText(AppTexts.deviceTestStarsOnly, an ? '1' : '0');
  }

  bool _abgehakt(DeviceTestLine zeile) =>
      _marken[zeile.number]?.checked ?? false;

  @override
  Widget build(BuildContext context) {
    final liste = _liste;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gerätetest'),
        actions: [
          if (liste != null)
            IconButton(
              onPressed: () => _gefuehrtStarten(liste),
              tooltip: 'Geführt durchgehen',
              icon: const Icon(Icons.play_circle_outline),
            ),
        ],
      ),
      body: liste == null
          ? Center(
              child: _fehler == null
                  ? const CircularProgressIndicator()
                  : Text('Die Prüfliste ließ sich nicht laden: $_fehler'))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _stand(liste),
                Expanded(child: _zeilen(liste)),
              ],
            ),
      bottomNavigationBar: liste == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: ElevatedButton.icon(
                  onPressed: _ausgeben,
                  icon: const Icon(Icons.share),
                  label: const Text('Ergebnis ausgeben'),
                ),
              ),
            ),
    );
  }

  Widget _stand(DeviceTestList liste) {
    final alle = liste.lines.toList();
    final sterne = alle.where((z) => z.star).toList();
    const fett = TextStyle(fontWeight: FontWeight.bold);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text.rich(TextSpan(children: [
        TextSpan(
            text: '${alle.where(_abgehakt).length} von ${alle.length}',
            style: fett),
        const TextSpan(text: ' abgehakt, davon '),
        TextSpan(
            text: '${sterne.where(_abgehakt).length} von ${sterne.length}',
            style: fett),
        const TextSpan(text: ' mit Stern'),
      ])),
    );
  }

  /// Den geführten Durchgang anwerfen.
  ///
  /// Die Reihenfolge ist die der Prüfliste — das Bienenjahr, so wie er
  /// es abarbeitet. Steht der Schalter auf „nur die Sternzeilen", führt
  /// er auch nur durch die.
  ///
  /// Er steigt dort ein, wo er zuletzt aufgehört hat; beim allerersten
  /// Mal bei der ersten Zeile ohne Haken. Steht überall ein Haken,
  /// fängt er vorn an — ein zweiter Durchgang ist dann gewollt.
  void _gefuehrtStarten(DeviceTestList liste) {
    final schritte = <GuidedTestStep>[];
    for (final abschnitt in liste.sections) {
      for (final zeile in abschnitt.lines) {
        if (_nurSterne && !zeile.star) continue;
        schritte.add(
            GuidedTestStep(zeile, _zielVon(zeile, abschnitt) ?? ''));
      }
    }
    if (schritte.isEmpty) return;
    final gemerkt = _gefuehrt.letzterStand();
    final ab = gemerkt.isNotEmpty
        ? gemerkt
        : schritte
            .firstWhere((s) => !_abgehakt(s.line),
                orElse: () => schritte.first)
            .line
            .number;
    _gefuehrt.starten(schritte, abNummer: ab);
    // Aus der Liste heraus: Sonst stünde das Band unter einem
    // Bildschirm, der mit der ersten Zeile nichts zu tun hat.
    Navigator.of(context).pop();
  }

  /// Wohin eine Zeile gehört.
  ///
  /// Was am Gerät gesetzt wurde, sonst das Ziel der Zeile selbst, sonst
  /// das ihres Abschnitts, sonst keines. Ein Schlüssel, den diese App
  /// nicht bauen kann, zählt wie keiner — sonst liefe der Knopf ins
  /// Leere.
  String? _zielVon(DeviceTestLine zeile, DeviceTestSection abschnitt) {
    for (final k in [
      _marke(zeile.number).screen,
      zeile.screen,
      abschnitt.screen,
    ]) {
      if (ScreenBuilders.all.containsKey(k)) return k;
    }
    return null;
  }

  Widget _zeilen(DeviceTestList liste) {
    // Flach statt geschachtelt: So baut die Liste nur, was zu sehen ist –
    // ein Abschnitt hat bis zu 95 Zeilen mit je einem Textfeld.
    final eintraege = <Widget Function()>[
      () => SwitchListTile(
            title: const Text('Nur die Sternzeilen'),
            value: _nurSterne,
            onChanged: _sterneUmschalten,
          ),
    ];
    for (final abschnitt in liste.sections) {
      final zeilen = _nurSterne
          ? abschnitt.lines.where((z) => z.star).toList()
          : abschnitt.lines;
      // Eine Überschrift, unter der nichts aufginge, steht nicht da.
      if (zeilen.isEmpty) continue;
      final offen = _offen.contains(abschnitt.title);
      eintraege.add(() => ListTile(
            key: ValueKey(abschnitt.title),
            title: Text(abschnitt.title,
                style: const TextStyle(
                    color: _peach, fontWeight: FontWeight.bold)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${zeilen.where(_abgehakt).length}/${zeilen.length}'),
                Icon(offen ? Icons.expand_less : Icons.expand_more),
              ],
            ),
            onTap: () => setState(() => offen
                ? _offen.remove(abschnitt.title)
                : _offen.add(abschnitt.title)),
          ));
      if (!offen) continue;
      for (final zeile in zeilen) {
        final nr = zeile.number;
        final ziel = _zielVon(zeile, abschnitt);
        eintraege.add(() => _DeviceTestRow(
              key: ValueKey('zeile-$nr'),
              line: zeile,
              mark: _marke(nr),
              onChecked: (an) {
                setState(() => _aendern(nr, checked: an));
                _speichern(nr);
              },
              // Ohne setState: Am Stand ändert eine Notiz nichts.
              onNoteTyped: (text) {
                _aendern(nr, note: text);
                _offeneNotizen.add(nr);
              },
              onNoteLeft: () => _notizSichern(nr),
              onPhoto: (quelle) => _bildDazu(nr, quelle),
              onPhotoRemoved: (name) => _bildWeg(nr, name),
              onScreenPicked: (k) {
                setState(() => _aendern(nr, screen: k));
                _speichern(nr);
              },
              // Der Knopf trägt den Namen, unter dem der Bildschirm in
              // dieser App steht — umbenannt oder ab Werk. Wer ihn in
              // „Wo was steht“ anders genannt hat, liest hier seinen
              // eigenen Namen.
              ziel: ziel == null
                  ? null
                  : (
                      hin: () => goToScreen(ziel),
                      name: ScreenPlaces.labelOf(ziel),
                    ),
            ));
      }
    }
    return ListView.builder(
      itemCount: eintraege.length,
      itemBuilder: (_, i) => eintraege[i](),
    );
  }
}

/// Eine Prüfzeile mit Haken, Text, Notizfeld und Bildern.
class _DeviceTestRow extends StatefulWidget {
  final DeviceTestLine line;
  final DeviceTestMarkModel mark;
  final ValueChanged<bool> onChecked;
  final ValueChanged<String> onNoteTyped;
  final VoidCallback onNoteLeft;
  final ValueChanged<ImageSource> onPhoto;

  /// Bekommt den Dateinamen des Bildes, das weg soll.
  final ValueChanged<String> onPhotoRemoved;

  /// Bekommt den Schlüssel des selbst gewählten Ziels. Ein leerer Text
  /// heißt: wieder das, was in der Prüfliste steht.
  final ValueChanged<String> onScreenPicked;

  /// Wohin „Hin da“ führt und wie das heißt. Null, wenn diese Zeile
  /// und ihr Abschnitt keinen Bildschirm nennen, den die App bauen kann.
  ///
  /// Beides in einem Feld, weil es nur zusammen stimmt: ein Knopf ohne
  /// Namen oder ein Name ohne Knopf wäre ein Versprechen, das ins Leere
  /// führt.
  final ({VoidCallback hin, String name})? ziel;

  const _DeviceTestRow({
    super.key,
    required this.line,
    required this.mark,
    required this.onChecked,
    required this.onNoteTyped,
    required this.onNoteLeft,
    required this.onPhoto,
    required this.onPhotoRemoved,
    required this.onScreenPicked,
    required this.ziel,
  });

  @override
  State<_DeviceTestRow> createState() => _DeviceTestRowState();
}

class _DeviceTestRowState extends State<_DeviceTestRow> {
  late final TextEditingController _notiz;
  final FocusNode _fokus = FocusNode();
  late Future<List<String>> _bilder;

  @override
  void initState() {
    super.initState();
    _notiz = TextEditingController(text: widget.mark.note);
    _fokus.addListener(() {
      if (!_fokus.hasFocus) widget.onNoteLeft();
    });
    _bilder = PhotoStorage.resolveAll(widget.mark.photos,
        folder: PhotoStorage.deviceTestFolder);
  }

  @override
  void didUpdateWidget(_DeviceTestRow alt) {
    super.didUpdateWidget(alt);
    if (!listEquals(alt.mark.photos, widget.mark.photos)) {
      _bilder = PhotoStorage.resolveAll(widget.mark.photos,
        folder: PhotoStorage.deviceTestFolder);
    }
  }

  @override
  void dispose() {
    widget.onNoteLeft();
    _fokus.dispose();
    _notiz.dispose();
    super.dispose();
  }

  // Wohin diese Zeile gehört. Jeder Bildschirm, den die App bauen kann,
  // unter dem Namen, unter dem er hier steht — nach Namen sortiert, nicht
  // nach Schlüssel: Gesucht wird nach dem, was man liest.
  void _zielWaehlen() {
    final schluessel = ScreenBuilders.all.keys.toList()
      ..sort((a, b) =>
          ScreenPlaces.labelOf(a).compareTo(ScreenPlaces.labelOf(b)));
    final gesetzt = widget.mark.screen;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Nr. ${widget.line.number}: Wohin gehört das?',
                    style: Theme.of(ctx).textTheme.titleMedium),
              ),
              ListTile(
                leading: Icon(
                  gesetzt.isEmpty
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: _peach,
                ),
                title: const Text('Wie in der Prüfliste'),
                subtitle: const Text(
                    'Das Ziel, das im Ausdruck zu dieser Zeile steht'),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onScreenPicked('');
                },
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  key: const ValueKey('zielliste'),
                  itemCount: schluessel.length,
                  itemBuilder: (_, i) {
                    final k = schluessel[i];
                    return ListTile(
                      leading: Icon(
                        k == gesetzt
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: _peach,
                      ),
                      title: Text(ScreenPlaces.labelOf(k)),
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.onScreenPicked(k);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _quelleWaehlen() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined, color: _peach),
              title: const Text('Foto aufnehmen'),
              onTap: () {
                Navigator.pop(ctx);
                widget.onPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _peach),
              title: const Text('Aus Galerie wählen'),
              onTap: () {
                Navigator.pop(ctx);
                widget.onPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final zeile = widget.line;
    final grund = DefaultTextStyle.of(context).style;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: widget.mark.checked,
            onChanged: (an) => widget.onChecked(an ?? false),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Text('${zeile.number}${zeile.star ? ' ★' : ''}',
                    style: const TextStyle(
                        color: _peach, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text.rich(TextSpan(
                    children: fetteTeile(zeile.action, grund))),
                const SizedBox(height: 4),
                Text.rich(TextSpan(
                    children: fetteTeile(
                        zeile.expected, grund.copyWith(color: _muted)))),
                const SizedBox(height: 8),
                TextField(
                  controller: _notiz,
                  focusNode: _fokus,
                  maxLines: null,
                  onChanged: widget.onNoteTyped,
                  onTapOutside: (_) => _fokus.unfocus(),
                  decoration: const InputDecoration(
                    labelText: 'Notiz',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _quelleWaehlen,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: const Text('Bild dazu'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _zielWaehlen,
                      icon: const Icon(Icons.edit_location_alt_outlined,
                          size: 18),
                      label: const Text('Ziel ändern'),
                    ),
                    if (widget.ziel != null)
                      OutlinedButton.icon(
                        onPressed: widget.ziel!.hin,
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        // Wohin es springt, steht am Knopf. Vorher stand
                        // dort nur „Hin da“ — man musste tippen, um zu
                        // sehen, wo man landet, und bei einer Liste
                        // dieser Länge ist das jedes Mal ein Weg
                        // zurück.
                        label: Text('Hin da → ${widget.ziel!.name}'),
                      ),
                  ],
                ),
                if (widget.mark.photos.isNotEmpty) _vorschauen(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _wegFragen(String name) async {
    final weg = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bild wegnehmen?'),
        content: const Text(
            'Das Bild wird von der Pr\u00fcfzeile genommen und gel\u00f6scht.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Behalten')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Wegnehmen')),
        ],
      ),
    );
    if (weg == true) widget.onPhotoRemoved(name);
  }

  Widget _vorschauen() => FutureBuilder<List<String>>(
        future: _bilder,
        builder: (context, snap) {
          final pfade = snap.data ?? const <String>[];
          final namen = widget.mark.photos;
          // Die Pfade kommen aus einem Future und k\u00f6nnen eine Fassung
          // hinterherhinken. Gezeigt wird nur, was zu beiden passt \u2014 sonst
          // st\u00fcnde unter einem Bild der Name eines anderen, und das
          // Wegnehmen tr\u00e4fe das falsche.
          if (pfade.length != namen.length) return const SizedBox.shrink();
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < pfade.length; i++)
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: InkWell(
                          onTap: () =>
                              showPhotos(context, pfade, startIndex: i),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(pfade[i]),
                              fit: BoxFit.cover,
                              cacheWidth: 216,
                              errorBuilder: (_, _, _) => const ColoredBox(
                                color: Color(0x22000000),
                                child: Icon(Icons.broken_image_outlined,
                                    color: _muted),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Ganz innen, nicht \u00fcberstehend: Ein Kind, das \u00fcber
                      // den Rand seines Eltern hinausragt, wird zwar
                      // gezeichnet, nimmt dort aber keine Ber\u00fchrung an.
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Semantics(
                          label: 'Bild wegnehmen',
                          button: true,
                          child: InkWell(
                            onTap: () => _wegFragen(namen[i]),
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                color: Color(0xCC000000),
                                borderRadius: BorderRadius.only(
                                  topRight: Radius.circular(8),
                                  bottomLeft: Radius.circular(8),
                                ),
                              ),
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: Icon(Icons.close,
                                    size: 18, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      );
}
