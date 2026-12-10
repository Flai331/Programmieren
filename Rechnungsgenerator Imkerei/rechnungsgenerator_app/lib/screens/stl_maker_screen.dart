import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/scan_service.dart';
import '../services/stl_service.dart';
import '../utils/stl_sharing.dart';
import '../widgets/place_target_picker.dart';

/// Schilder für den 3D-Drucker.
///
/// **Warum es die Seite gibt:** Ein Zettel am Volk hält eine Saison, wenn es
/// gut läuft. Am Stand steht er im Regen, am Eimer wandert er in den
/// Kühlraum, am Wärmeschrank wird er fettig. Ein gedrucktes Schild hält so
/// lange wie die Kiste.
///
/// Hier wird gewählt, **was** auf das Schild soll, **wie** es hält und
/// **welche Maße** es hat; heraus kommt eine STL-Datei zum Weitergeben.
/// Gedruckt wird am Rechner — ein 3D-Drucker hängt nicht am Handy, und das
/// steht auch so auf dem Bildschirm.
class StlMakerScreen extends StatefulWidget {
  const StlMakerScreen({super.key});

  @override
  State<StlMakerScreen> createState() => _StlMakerScreenState();
}

class _StlMakerScreenState extends State<StlMakerScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final DatabaseService _db = DatabaseService();
  final ScanService _scan = ScanService();
  final StlService _stl = StlService();

  SignTemplate _vorlage = SignTemplate.place;
  SignMount _halt = SignMount.screwHoles;

  /// Was auf dem Schild steht. Null heißt: noch nichts gewählt.
  SignSpec? _inhalt;

  /// Der freie Text des Platzhalters — der hat kein Ziel in der Datenbank.
  final TextEditingController _freitext = TextEditingController();

  final Map<String, TextEditingController> _masse = {
    for (final feld in [
      'breite',
      'hoehe',
      'dicke',
      'relief',
      'schrift',
      'strich',
      'loch',
      'magnet',
      'magnettiefe',
      'zarge',
      'lippe',
    ])
      feld: TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    _masseSetzen(SignDimensions.forTemplate(_vorlage));
    _freitext.addListener(_freitextGeaendert);
  }

  @override
  void dispose() {
    _freitext.removeListener(_freitextGeaendert);
    _freitext.dispose();
    for (final c in _masse.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _freitextGeaendert() {
    if (_vorlage != SignTemplate.blank) return;
    final text = _freitext.text.trim();
    setState(() => _inhalt = text.isEmpty ? null : SignSpec.blank(text));
  }

  /// Die Felder auf die Maße einer Vorlage stellen.
  void _masseSetzen(SignDimensions dim) {
    _masse['breite']!.text = _text(dim.width);
    _masse['hoehe']!.text = _text(dim.height);
    _masse['dicke']!.text = _text(dim.thickness);
    _masse['relief']!.text = _text(dim.relief);
    _masse['schrift']!.text = _text(dim.titleHeight);
    _masse['strich']!.text = _text(dim.stroke);
    _masse['loch']!.text = _text(dim.holeDiameter);
    _masse['magnet']!.text = _text(dim.magnetSize);
    _masse['magnettiefe']!.text = _text(dim.magnetDepth);
    _masse['zarge']!.text = _text(dim.clipGap);
    _masse['lippe']!.text = _text(dim.clipLip);
  }

  static String _text(double wert) =>
      wert == wert.roundToDouble() ? wert.round().toString() : '$wert';

  /// Die Maße aus den Feldern. Was nicht zu lesen ist, bleibt bei dem Wert
  /// der Vorlage — geraten wird nichts.
  SignDimensions get _dim {
    final vorlage = SignDimensions.forTemplate(_vorlage);
    double z(String feld, double ersatz) {
      final roh = _masse[feld]!.text.trim().replaceAll(',', '.');
      final wert = double.tryParse(roh);
      return (wert == null || wert <= 0) ? ersatz : wert;
    }

    return SignDimensions(
      width: z('breite', vorlage.width),
      height: z('hoehe', vorlage.height),
      thickness: z('dicke', vorlage.thickness),
      relief: z('relief', vorlage.relief),
      titleHeight: z('schrift', vorlage.titleHeight),
      stroke: z('strich', vorlage.stroke),
      holeDiameter: z('loch', vorlage.holeDiameter),
      magnetSize: z('magnet', vorlage.magnetSize),
      magnetDepth: z('magnettiefe', vorlage.magnetDepth),
      clipGap: z('zarge', vorlage.clipGap),
      clipLip: z('lippe', vorlage.clipLip),
    );
  }

  // ── Was auf das Schild kommt ───────────────────────────────────────────

  void _vorlageWechseln(SignTemplate neu) {
    setState(() {
      _vorlage = neu;
      _inhalt = null;
      _freitext.clear();
      _masseSetzen(SignDimensions.forTemplate(neu));
    });
  }

  Future<void> _zielWaehlen() async {
    switch (_vorlage) {
      case SignTemplate.hive:
        final voelker = await _db.getAllHives();
        if (!mounted) return;
        final volk = await _ausListe<HiveModel>(
            'Welches Volk?', voelker, (v) => v.displayLabel);
        if (volk == null) return;
        setState(() => _inhalt = SignSpec.forHive(volk));
      case SignTemplate.bucket:
        final eimer = await _db.getAllHoneyBuckets();
        if (!mounted) return;
        final gewaehlt = await _ausListe<HoneyBucketModel>('Welcher Eimer?',
            eimer, (e) => '${e.code} · ${e.varietyLabel}');
        if (gewaehlt == null) return;
        setState(() => _inhalt = SignSpec.forBucket(gewaehlt));
      case SignTemplate.stand:
        final ziel = await askForPlaceTarget(context,
            titel: 'Welcher Stand soll aufs Schild?');
        if (ziel == null) return;
        // Ohne Code: Ein Standschild sagt, wo man ist. Dafür braucht es
        // kein Handy.
        setState(() => _inhalt = SignSpec.forPlace(ziel.label));
      case SignTemplate.place:
        final ziel =
            await askForPlaceTarget(context, titel: 'Welcher Ort?');
        if (ziel == null) return;
        // Mit Code: Wer das Schild scannt, landet auf dem Ort-Blatt und kann
        // dort tun, was dort zu tun ist. Zeigt schon ein Aufkleber hierher,
        // trägt das Schild denselben Code — zwei verschiedene wären zwei
        // verschiedene Orte.
        final code = await _scan.placeValue(ziel.name);
        if (!mounted) return;
        setState(() =>
            _inhalt = SignSpec.forPlace(ziel.label, code: code));
      case SignTemplate.blank:
        break;
    }
  }

  Future<T?> _ausListe<T>(
      String titel, List<T> zeilen, String Function(T) beschriften) {
    if (zeilen.isEmpty) {
      _sagen('Dazu gibt es noch keine Zeile in der App.');
      return Future.value(null);
    }
    return showDialog<T>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(titel),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: zeilen.length,
            itemBuilder: (_, i) => ListTile(
              title: Text(beschriften(zeilen[i]),
                  style: const TextStyle(fontSize: 15)),
              onTap: () => Navigator.of(dialog).pop(zeilen[i]),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('Abbrechen')),
        ],
      ),
    );
  }

  // ── Prüfen und teilen ──────────────────────────────────────────────────

  /// Was dem Schild noch fehlt, oder null, wenn es gebaut werden kann.
  ///
  /// Steht für sich, damit der Knopf und der Hinweis **dieselbe** Antwort
  /// benutzen: Ein Knopf, der sich drücken lässt und dann eine Meldung
  /// wirft, ist schlimmer als ein Knopf, der grau ist und sagt, warum.
  String? get _fehlt {
    final inhalt = _inhalt;
    if (inhalt == null) return 'Wähl erst, was auf das Schild soll.';
    final unbekannt = {
      ...StrokeFont.unsupported(inhalt.title),
      ...StrokeFont.unsupported(inhalt.subtitle),
    };
    if (unbekannt.isNotEmpty) {
      return 'Diese Zeichen kann die Schrift nicht: '
          '${unbekannt.join(' ')}. Nimm sie aus dem Namen heraus.';
    }
    try {
      SignLayout.of(inhalt, _dim);
    } on ArgumentError catch (e) {
      return e.message.toString();
    }
    return null;
  }

  Future<void> _teilen() async {
    final inhalt = _inhalt;
    if (inhalt == null) return;
    try {
      final bytes = _stl.build(inhalt, mount: _halt, dim: _dim);
      await shareStl(bytes,
          dateiname: StlService.fileName(inhalt, _vorlage));
    } on ArgumentError catch (e) {
      _sagen(e.message.toString());
    } catch (e) {
      _sagen('Die Datei konnte nicht erzeugt werden: $e');
    }
  }

  void _sagen(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  // ── Oberfläche ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final inhalt = _inhalt;
    final fehlt = _fehlt;
    SignLayout? layout;
    if (inhalt != null) {
      try {
        layout = SignLayout.of(inhalt, _dim);
      } on ArgumentError {
        layout = null;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Schild drucken (3D)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _hinweisKarte(),
          const SizedBox(height: 20),
          _ueberschrift('Vorlage'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in SignTemplate.values)
                ChoiceChip(
                  label: Text(_vorlageName(v)),
                  selected: _vorlage == v,
                  onSelected: (_) => _vorlageWechseln(v),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_vorlageSatz(_vorlage),
              style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 20),
          _ueberschrift('Was draufsteht'),
          const SizedBox(height: 8),
          if (_vorlage == SignTemplate.blank)
            TextField(
              controller: _freitext,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Text',
                hintText: 'PLATZ 4',
                border: OutlineInputBorder(),
              ),
            )
          else
            Card(
              child: ListTile(
                leading: const Icon(Icons.label_outline, color: _peach),
                title: Text(inhalt?.title ?? 'Noch nichts gewählt',
                    style: const TextStyle(fontSize: 16)),
                subtitle: Text(
                  inhalt == null
                      ? 'Antippen und wählen'
                      : [
                          if (inhalt.subtitle.isNotEmpty) inhalt.subtitle,
                          if (inhalt.code != null)
                            'QR-Code: ${inhalt.code}'
                          else
                            'ohne QR-Code',
                        ].join(' · '),
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _zielWaehlen,
              ),
            ),
          const SizedBox(height: 20),
          _ueberschrift('Wie es hält'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in SignMount.values)
                ChoiceChip(
                  label: Text(_haltName(h)),
                  selected: _halt == h,
                  onSelected: (_) => setState(() => _halt = h),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(_haltSatz(_halt),
              style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 20),
          _ueberschrift('Maße in Millimeter'),
          const SizedBox(height: 8),
          _zahlenzeile([
            ('breite', 'Breite'),
            ('hoehe', 'Höhe'),
          ]),
          const SizedBox(height: 12),
          _zahlenzeile([
            ('dicke', 'Dicke der Platte'),
            ('relief', 'Relief (Höhe der Schrift)'),
          ]),
          const SizedBox(height: 12),
          _zahlenzeile([
            ('schrift', 'Schrifthöhe'),
            ('strich', 'Strichbreite'),
          ]),
          if (_halt == SignMount.screwHoles) ...[
            const SizedBox(height: 12),
            _zahlenzeile([('loch', 'Durchmesser der Löcher')]),
          ],
          if (_halt == SignMount.magnetPocket) ...[
            const SizedBox(height: 12),
            _zahlenzeile([
              ('magnet', 'Magnet, Maß'),
              ('magnettiefe', 'Magnet, Dicke'),
            ]),
          ],
          if (_halt == SignMount.clip) ...[
            const SizedBox(height: 12),
            _zahlenzeile([
              ('zarge', 'Wanddicke der Zarge'),
              ('lippe', 'Lippe hinten'),
            ]),
          ],
          const SizedBox(height: 20),
          if (layout != null) _aufteilung(layout),
          if (fehlt != null) ...[
            const SizedBox(height: 12),
            Text(fehlt,
                style: const TextStyle(fontSize: 13, color: Colors.redAccent)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: fehlt == null ? _teilen : null,
              icon: const Icon(Icons.share),
              label: const Text('STL-Datei teilen'),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _ueberschrift(String text) => Text(text,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold));

  /// Der Hinweis, ohne den jemand umsonst druckt.
  Widget _hinweisKarte() => Card(
        color: const Color(0xFF2a2320),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Row(children: [
                Icon(Icons.info_outline, color: _peach, size: 20),
                SizedBox(width: 8),
                // Expanded, damit die Überschrift bei großer Schrift
                // umbricht, statt rechts aus dem Bild zu laufen.
                Expanded(
                  child: Text('Bevor du druckst',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ]),
              SizedBox(height: 10),
              Text(
                'Der QR-Code steht erhaben auf der Platte. Einfarbig '
                'gedruckt liest ihn kein Handy — er braucht Hell gegen '
                'Dunkel. Entweder beim Filamentwechsel die Farbe tauschen, '
                'sobald die Platte fertig ist, oder die Zwischenräume '
                'hinterher mit einem Stift ausziehen.',
                style: TextStyle(fontSize: 13, height: 1.35),
              ),
              SizedBox(height: 8),
              Text(
                'Die App erzeugt die Datei. Gedruckt wird am Rechner über '
                'den Slicer — ein 3D-Drucker hängt nicht am Handy.',
                style: TextStyle(fontSize: 12, color: _muted, height: 1.35),
              ),
            ],
          ),
        ),
      );

  /// Was aus den Maßen wird — damit niemand erst am Drucker sieht, dass die
  /// Schrift kleiner geworden ist.
  Widget _aufteilung(SignLayout layout) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('So wird es aufgeteilt',
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                layout.hasQr
                    ? 'QR-Feld ${_text(_gerundet(layout.qrSize))} mm links, '
                        'Klartext rechts daneben.'
                    : 'Kein QR-Code — der Klartext nimmt die ganze Breite.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                'Schrift ${_text(_gerundet(layout.titleHeight))} mm'
                '${layout.hasSubtitle ? ', zweite Zeile '
                    '${_text(_gerundet(layout.subtitleHeight))} mm' : ''}.',
                style: const TextStyle(fontSize: 13),
              ),
              if (layout.shrunk) ...[
                const SizedBox(height: 6),
                Text(
                  'Die Schrift wurde kleiner gemacht, damit sie aufs Schild '
                  'paßt. Willst du sie größer, nimm das Schild breiter oder '
                  'den Text kürzer.',
                  style: const TextStyle(
                      fontSize: 12, color: _peach, height: 1.3),
                ),
              ],
            ],
          ),
        ),
      );

  static double _gerundet(double wert) => (wert * 10).round() / 10;

  Widget _zahlenzeile(List<(String, String)> felder) => Row(
        children: [
          for (var i = 0; i < felder.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _masse[felder[i].$1],
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: felder[i].$2,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
          ],
        ],
      );

  static String _vorlageName(SignTemplate v) => switch (v) {
        SignTemplate.hive => 'Volk',
        SignTemplate.bucket => 'Eimer',
        SignTemplate.stand => 'Stand',
        SignTemplate.place => 'Ort',
        SignTemplate.blank => 'Platzhalter',
      };

  static String _vorlageSatz(SignTemplate v) => switch (v) {
        SignTemplate.hive =>
          'QR-Code und Bezeichnung des Volkes. Der Code ist derselbe wie auf '
              'der Stockkarte.',
        SignTemplate.bucket =>
          'Der Eimercode groß, Sorte und Jahr klein — wie auf dem Aufkleber.',
        SignTemplate.stand =>
          'Nur der Name, groß und ohne Code. Ein Standschild sagt, wo man '
              'ist.',
        SignTemplate.place =>
          'Name und QR-Code. Wer ihn scannt, landet auf dem Ort-Blatt — '
              'Wärmeschrank, Abfüllplatz, Regal.',
        SignTemplate.blank =>
          'Freier Text, kein Code. Für einen Platz, auf dem noch nichts '
              'steht.',
      };

  static String _haltName(SignMount h) => switch (h) {
        SignMount.flat => 'Nur Platte',
        SignMount.screwHoles => 'Zwei Löcher',
        SignMount.magnetPocket => 'Magnet',
        SignMount.clip => 'Klemme',
      };

  static String _haltSatz(SignMount h) => switch (h) {
        SignMount.flat =>
          'Flache Platte zum Kleben oder in eine Nut geschoben. Druckt sich '
              'ohne Stützen.',
        SignMount.screwHoles =>
          'Ein Loch links, eines rechts — für Schrauben, Nägel oder Draht. '
              'Druckt sich ohne Stützen.',
        SignMount.magnetPocket =>
          'Eine Tasche hinten, in die der Magnet geklebt wird. Mit der '
              'Rückseite nach oben drucken.',
        SignMount.clip =>
          'Greift oben über die Zargenkante. Braucht Stützen oder wird '
              'stehend gedruckt.',
      };
}
