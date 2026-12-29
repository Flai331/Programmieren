import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/device_test_mark_model.dart';
import '../models/screen_registry.dart';
import '../services/device_test_service.dart';
import '../services/guided_test_service.dart';
import '../utils/bold_markup.dart';
import '../utils/photo_storage.dart';
import 'photo_viewer.dart';

const Color _peach = Color(0xFFfda085);
const Color _muted = Color(0xFF8a8a94);

/// Das Band, das beim geführten Durchgang unter der App steht.
///
/// Es verdeckt nichts: Die App sitzt darüber und wird dafür kürzer —
/// sonst läge die Leiste unten darunter und der halbe Durchgang wäre
/// blind. Was hier steht, ist die Prüfzeile, die er gerade ausführt.
class GuidedTestBand extends StatefulWidget {
  final GuidedTestService dienst;
  final DeviceTestService prueflisteDienst;

  GuidedTestBand({
    super.key,
    GuidedTestService? dienst,
    DeviceTestService? prueflisteDienst,
  })  : dienst = dienst ?? GuidedTestService.instance,
        prueflisteDienst = prueflisteDienst ?? DeviceTestService();

  @override
  State<GuidedTestBand> createState() => _GuidedTestBandState();
}

class _GuidedTestBandState extends State<GuidedTestBand> {
  final TextEditingController _notiz = TextEditingController();

  /// Die Zeile, zu der [_marke] und das Notizfeld gehören.
  String _gelesen = '';

  DeviceTestMarkModel _marke = const DeviceTestMarkModel(line: '');

  /// Die aufgelösten Pfade zu [DeviceTestMarkModel.photos]. Eigenes
  /// Feld, weil das Auflösen den Ordner sucht und damit wartet — im
  /// Aufbau des Bandes hat das nichts zu suchen.
  List<String> _bildPfade = const [];

  /// Steht im Notizfeld etwas, das noch nicht in der Datenbank ist?
  bool _offeneNotiz = false;

  /// Hat er an dieser Zeile schon etwas gesetzt?
  ///
  /// Dann darf der Vermerk aus der Datenbank, der womöglich noch
  /// unterwegs ist, nicht mehr darüber — sonst wäre der eben gesetzte
  /// Haken wieder weg.
  bool _angefasst = false;

  @override
  void initState() {
    super.initState();
    widget.dienst.addListener(_umgeschaltet);
    _nachziehen();
  }

  @override
  void dispose() {
    widget.dienst.removeListener(_umgeschaltet);
    _notiz.dispose();
    super.dispose();
  }

  void _umgeschaltet() {
    if (!mounted) return;
    final nr = widget.dienst.schritt?.line.number ?? '';
    setState(() {
      // Die Nummer sofort, noch ehe der Vermerk aus der Datenbank da
      // ist: Ein Haken, den er gleich setzt, gehört an diese Zeile —
      // nicht an eine leere, die hinterher niemand zuordnen kann.
      if (nr != _marke.line) {
        _marke = DeviceTestMarkModel(line: nr);
        _bildPfade = const [];
        _notiz.clear();
        _offeneNotiz = false;
        _angefasst = false;
      }
    });
    _nachziehen();
  }

  /// Die Marke der jetzigen Zeile holen, wenn sie gewechselt hat.
  Future<void> _nachziehen() async {
    final nr = widget.dienst.schritt?.line.number ?? '';
    if (nr == _gelesen) return;
    _gelesen = nr;
    if (nr.isEmpty) return;
    try {
      final alle = await widget.prueflisteDienst.marks();
      if (!mounted || _gelesen != nr) return;
      final marke = alle[nr] ?? DeviceTestMarkModel(line: nr);
      final pfade = await PhotoStorage.resolveAll(marke.photos,
          folder: PhotoStorage.deviceTestFolder);
      // Hat er inzwischen etwas gesetzt, gilt seine Eingabe.
      if (!mounted || _gelesen != nr || _angefasst) return;
      setState(() {
        _marke = marke;
        _bildPfade = pfade;
        _notiz.text = marke.note;
        _offeneNotiz = false;
      });
    } catch (_) {
      // Ohne Vermerke lässt sich trotzdem durchgehen — nur der Haken
      // der Zeile fehlt dann, bis sie das nächste Mal drankommt.
    }
  }

  Future<void> _speichern(DeviceTestMarkModel neu) async {
    _angefasst = true;
    setState(() => _marke = neu);
    _pfadeNachziehen(neu);
    try {
      await widget.prueflisteDienst.saveMark(neu);
    } catch (_) {
      // Still: Mitten im Durchgang ist eine Fehlermeldung über dem
      // Band mehr im Weg als nützlich. Beim nächsten Haken geht es
      // wieder mit.
    }
  }

  /// Die Pfade neu auflösen, wenn sich die Bilder geändert haben.
  Future<void> _pfadeNachziehen(DeviceTestMarkModel marke) async {
    final pfade = await PhotoStorage.resolveAll(marke.photos,
        folder: PhotoStorage.deviceTestFolder);
    if (!mounted || !identical(_marke, marke)) return;
    setState(() => _bildPfade = pfade);
  }

  Future<void> _notizSichern() async {
    if (!_offeneNotiz || _marke.line.isEmpty) return;
    _offeneNotiz = false;
    await _speichern(_marke.copyWith(
        note: _notiz.text, changedAt: DateTime.now()));
  }

  Future<void> _haken(bool an) => _speichern(
      _marke.copyWith(checked: an, changedAt: DateTime.now()));

  Future<void> _bild(ImageSource quelle) async {
    try {
      final neu = await widget.prueflisteDienst.addPhoto(_marke, quelle);
      if (neu == null || !mounted) return;
      setState(() => _marke = neu);
      await _pfadeNachziehen(neu);
    } catch (_) {
      // Siehe _speichern: nicht melden, nur nicht übernehmen.
    }
  }

  Future<void> _bildWeg(String name) async {
    try {
      final neu = await widget.prueflisteDienst.removePhoto(_marke, name);
      if (!mounted) return;
      setState(() => _marke = neu);
      await _pfadeNachziehen(neu);
    } catch (_) {
      // Siehe _speichern.
    }
  }

  Future<void> _weiter() async {
    await _notizSichern();
    widget.dienst.weiter();
  }

  Future<void> _zurueck() async {
    await _notizSichern();
    widget.dienst.zurueck();
  }

  Future<void> _beenden() async {
    await _notizSichern();
    widget.dienst.beenden();
  }

  @override
  Widget build(BuildContext context) {
    final dienst = widget.dienst;
    if (!dienst.laeuft) return const SizedBox.shrink();
    return Material(
      elevation: 12,
      color: const Color(0xFF1b1b22),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.55,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: dienst.durch ? _schluss() : _zeile(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _schluss() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Durch.',
              style: TextStyle(
                  color: _peach, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 4),
          const Text(
              'Das Ergebnis holst du dir unter Mehr → Test-App → '
              'Gerätetest, unten mit „Ergebnis ausgeben".',
              style: TextStyle(color: _muted)),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _zurueck,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Zur letzten Zeile'),
              ),
              const Spacer(),
              ElevatedButton(
                  onPressed: _beenden, child: const Text('Fertig')),
            ],
          ),
        ],
      );

  Widget _zeile() {
    final dienst = widget.dienst;
    final schritt = dienst.schritt!;
    final zeile = schritt.line;
    final grund = DefaultTextStyle.of(context).style;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Nr. ${zeile.number}${zeile.star ? ' ★' : ''}',
                style: const TextStyle(
                    color: _peach, fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            if (schritt.screen.isNotEmpty)
              Flexible(
                child: Text(ScreenPlaces.labelOf(schritt.screen),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted)),
              ),
            const Spacer(),
            Text('${dienst.stelle} von ${dienst.anzahl}',
                style: const TextStyle(color: _muted)),
            IconButton(
              onPressed: dienst.umklappen,
              tooltip: dienst.klein ? 'Mehr zeigen' : 'Kleiner machen',
              icon: Icon(dienst.klein
                  ? Icons.keyboard_arrow_up
                  : Icons.keyboard_arrow_down),
            ),
          ],
        ),
        Text.rich(TextSpan(children: fetteTeile(zeile.action, grund)),
            maxLines: dienst.klein ? 2 : null,
            overflow: dienst.klein ? TextOverflow.ellipsis : null),
        if (!dienst.klein) ...[
          const SizedBox(height: 4),
          Text.rich(
              TextSpan(
                  children: fetteTeile(
                      zeile.expected, grund.copyWith(color: _muted))),
              key: const ValueKey('band-soll')),
          const SizedBox(height: 6),
          TextField(
            controller: _notiz,
            maxLines: 2,
            onChanged: (_) => _offeneNotiz = true,
            onTapOutside: (_) => _notizSichern(),
            decoration: const InputDecoration(
              labelText: 'Notiz',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          if (_bildPfade.isNotEmpty) _bilder(),
        ],
        const SizedBox(height: 4),
        Row(
          children: [
            Checkbox(
              value: _marke.checked,
              onChanged: (an) => _haken(an ?? false),
            ),
            const Text('Stimmt'),
            IconButton(
              onPressed: _quelleWaehlen,
              tooltip: 'Bild dazu',
              icon: const Icon(Icons.add_a_photo_outlined),
            ),
            IconButton(
              onPressed: _beenden,
              tooltip: 'Durchgang beenden',
              icon: const Icon(Icons.close),
            ),
            const Spacer(),
            if (!dienst.amAnfang)
              IconButton(
                onPressed: _zurueck,
                tooltip: 'Eine Zeile zurück',
                icon: const Icon(Icons.arrow_back),
              ),
            ElevatedButton.icon(
              onPressed: _weiter,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('Weiter'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _bilder() => SizedBox(
        height: 64,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _bildPfade.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => showPhotos(context, _bildPfade, startIndex: i),
            // Lang drücken nimmt es weg. Ein Kreuz an jedem Bild wäre
            // hier zu klein zum Treffen — das Band ist schmal.
            onLongPress: () => _bildWeg(_marke.photos[i]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.file(File(_bildPfade[i]),
                  width: 64, height: 64, fit: BoxFit.cover, cacheWidth: 192),
            ),
          ),
        ),
      );

  Future<void> _quelleWaehlen() async {
    final quelle = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Foto aufnehmen'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Aus Galerie wählen'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (quelle != null) await _bild(quelle);
  }
}
