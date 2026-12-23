import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/apiary_model.dart';
import '../models/bloom_window.dart';
import '../models/hive_model.dart';
import '../services/apiary_service.dart';
import '../services/bloom_service.dart';
import '../utils/feedback_service.dart';
import '../widgets/zeile_mit_anhang.dart';
import 'apiaries_screen.dart' show StandDialog;
import 'apiary_walk_screen.dart';
import 'hive_edit_screen.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _green = Color(0xFF7fd1a0);
const _red = Color(0xFFff6b7a);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Am Stand: wer hier steht, wo er liegt, was gerade blüht.
///
/// Alles **gerechnet**, nichts zusätzlich gespeichert: Die Völker kommen
/// aus `hives.location`, die Lücken zwischen den Nummern aus den Nummern
/// selbst, die Trachten aus dem Blühkalender. Eine Spalte „belegt" wäre
/// eine zweite Wahrheit, die beim ersten Umsetzen falsch wird.
class ApiaryScreen extends StatefulWidget {
  final String apiaryId;

  const ApiaryScreen({super.key, required this.apiaryId});

  @override
  State<ApiaryScreen> createState() => _ApiaryScreenState();
}

class _ApiaryScreenState extends State<ApiaryScreen> {
  final ApiaryService _dienst = ApiaryService();
  final BloomService _bluete = BloomService();

  ApiaryModel? _stand;
  List<ApiarySpot> _plaetze = const [];
  List<BloomWindow> _blueht = const [];
  bool _laedt = true;

  /// Der Stand ist weg — gelöscht oder in einen anderen umbenannt.
  bool _fort = false;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final alle = await _dienst.all();
    ApiaryModel? stand;
    for (final s in alle) {
      if (s.id == widget.apiaryId) stand = s;
    }
    if (stand == null) {
      if (!mounted) return;
      setState(() {
        _laedt = false;
        _fort = true;
      });
      return;
    }

    final plaetze = await _dienst.spots(stand.name);
    // Der Blühkalender darf diesen Bildschirm nicht aufhalten: Steht dort
    // nichts, bleibt die Liste leer, und der Stand steht trotzdem da.
    var trachten = const <BloomWindow>[];
    try {
      trachten = await _bluete.bloomingAt(stand.name);
    } catch (e) {
      FeedbackService.log('🌼 Blühkalender am Stand nicht lesbar: $e');
    }

    if (!mounted) return;
    setState(() {
      _stand = stand;
      _plaetze = plaetze;
      _blueht = trachten;
      _laedt = false;
    });
  }

  Future<void> _aendern() async {
    final stand = _stand;
    if (stand == null) return;
    final fertig = await showDialog<bool>(
      context: context,
      builder: (_) => StandDialog(dienst: _dienst, stand: stand),
    );
    if (fertig != true || !mounted) return;
    await _laden();
    // Gelöscht oder zusammengelegt: Dieser Bildschirm zeigt dann nichts
    // mehr, und ein leerer Bildschirm ist schlimmer als zurückgehen.
    if (mounted && _fort) Navigator.pop(context);
  }

  Future<void> _inDerKarte() async {
    final stand = _stand;
    if (stand == null || !stand.hasCoordinates) return;
    final uri = Uri.parse(
      'geo:${stand.latitude},${stand.longitude}'
      '?q=${stand.latitude},${stand.longitude}'
      '(${Uri.encodeComponent(stand.name)})',
    );
    var ok = false;
    try {
      ok = await launchUrl(uri);
    } catch (e) {
      FeedbackService.log('🗺️ Karte ging nicht auf: $e');
    }
    if (!mounted || ok) return;
    _sagen(
      'Auf diesem Handy ist keine Karten-App, die das öffnet. Die '
      'Koordinaten lassen sich kopieren.',
    );
  }

  Future<void> _koordinatenKopieren() async {
    final stand = _stand;
    if (stand == null || !stand.hasCoordinates) return;
    await Clipboard.setData(ClipboardData(text: stand.coordinateText));
    if (!mounted) return;
    _sagen('Koordinaten kopiert.');
  }

  void _sagen(String satz) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(satz)));

  Future<void> _zumVolk(HiveModel volk) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => HiveEditScreen(hiveId: volk.id)),
    );
    await _laden();
  }

  @override
  Widget build(BuildContext context) {
    final stand = _stand;
    return Scaffold(
      appBar: AppBar(
        title: Text(stand?.name ?? 'Stand'),
        actions: [
          if (stand != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Ändern',
              onPressed: _aendern,
            ),
        ],
      ),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : stand == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Diesen Stand gibt es nicht mehr.',
                  style: TextStyle(fontSize: 13, color: _muted),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _wo(stand),
                if ((stand.landowner ?? '').trim().isNotEmpty ||
                    (stand.landownerNote ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _land(stand),
                ],
                if ((stand.note ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _notiz(stand),
                ],
                if (_blueht.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _trachten(),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Wer hier steht',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Gerechnet aus den Völkern. Abgegebene und eingegangene '
                  'stehen nicht dabei – die haben den Platz freigemacht.',
                  style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                ),
                const SizedBox(height: 10),
                if (_plaetze.isEmpty)
                  const Text(
                    'Hier steht noch kein Volk. Am Volk den Stand wählen – '
                    'dann erscheint es hier.',
                    style: TextStyle(fontSize: 12, color: _muted),
                  )
                else ...[
                  _durchgehenKnopf(stand),
                  const SizedBox(height: 10),
                  for (final platz in _plaetze) _platzKarte(platz),
                  const SizedBox(height: 2),
                  const Text(
                    '„Frei" zählt von Nummer 1 bis zur höchsten, die hier '
                    'vergeben ist. Ob dahinter noch ein Platz ist, weiß '
                    'die App nicht.',
                    style: TextStyle(fontSize: 11, color: _muted, height: 1.35),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _wo(ApiaryModel stand) {
    final adresse = (stand.address ?? '').trim();
    return _karte(
      icon: Icons.place_outlined,
      titel: 'Wo er liegt',
      kinder: [
        if (adresse.isEmpty && !stand.hasCoordinates)
          const Text(
            'Keine Adresse und keine Koordinaten eingetragen.',
            style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
          ),
        if (adresse.isNotEmpty)
          Text(adresse, style: const TextStyle(fontSize: 13, height: 1.4)),
        if (stand.hasCoordinates) ...[
          if (adresse.isNotEmpty) const SizedBox(height: 6),
          Text(
            stand.coordinateText,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              TextButton.icon(
                onPressed: _inDerKarte,
                icon: const Icon(Icons.map_outlined, size: 16),
                label: const Text('In der Karte öffnen'),
              ),
              TextButton.icon(
                onPressed: _koordinatenKopieren,
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Kopieren'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _land(ApiaryModel stand) => _karte(
    icon: Icons.handshake_outlined,
    titel: 'Wem das Land gehört',
    kinder: [
      if ((stand.landowner ?? '').trim().isNotEmpty)
        Text(
          stand.landowner!.trim(),
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
      if ((stand.landownerNote ?? '').trim().isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(
          stand.landownerNote!.trim(),
          style: const TextStyle(fontSize: 12, color: _muted, height: 1.4),
        ),
      ],
    ],
  );

  Widget _notiz(ApiaryModel stand) => _karte(
    icon: Icons.sticky_note_2_outlined,
    titel: 'Notiz',
    kinder: [
      Text(
        stand.note!.trim(),
        style: const TextStyle(fontSize: 12, height: 1.45),
      ),
    ],
  );

  Widget _trachten() => _karte(
    icon: Icons.local_florist_outlined,
    titel: 'Blüht hier gerade',
    farbe: _green,
    kinder: [
      Text(
        [for (final f in _blueht) f.plant].join(' · '),
        style: const TextStyle(fontSize: 13, height: 1.4),
      ),
      const SizedBox(height: 4),
      const Text(
        'Aus dem Blühkalender für diesen Stand.',
        style: TextStyle(fontSize: 11, color: _muted),
      ),
    ],
  );

  /// Den Stand Volk für Volk durchgehen – in der Reihenfolge der Plätze.
  Widget _durchgehenKnopf(ApiaryModel stand) {
    final voelker = [for (final platz in _plaetze) ...platz.hives];
    return OutlinedButton.icon(
      onPressed: voelker.isEmpty
          ? null
          : () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ApiaryWalkScreen(title: stand.name, hives: voelker),
                ),
              );
              await _laden();
            },
      icon: const Icon(Icons.playlist_play, size: 18),
      label: Text(
        voelker.length == 1
            ? 'Am Stand durchgehen (1 Volk)'
            : 'Am Stand durchgehen (${voelker.length} Völker)',
      ),
    );
  }

  Widget _platzKarte(ApiarySpot platz) {
    final luecken = platz.gaps;
    final doppelt = platz.duplicates;
    final titel = platz.name.isEmpty ? 'Ohne Aufstellungsort' : platz.name;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  titel,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                platz.hives.length == 1
                    ? '1 Volk'
                    : '${platz.hives.length} Völker',
                style: const TextStyle(fontSize: 11, color: _peach),
              ),
            ],
          ),
          if (luecken.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              luecken.length == 1
                  ? 'Nummer ${luecken.first} ist frei'
                  : 'Frei: ${luecken.join(', ')}',
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
          ],
          if (doppelt.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              doppelt.length == 1
                  ? 'Nummer ${doppelt.first} ist doppelt vergeben – sieh die '
                        'Völker nach.'
                  : 'Doppelt vergeben: ${doppelt.join(', ')} – sieh die '
                        'Völker nach.',
              style: const TextStyle(fontSize: 11, color: _red, height: 1.35),
            ),
          ],
          const SizedBox(height: 6),
          for (final volk in platz.hives) _volkZeile(volk),
        ],
      ),
    );
  }

  Widget _volkZeile(HiveModel volk) {
    final name = volk.displayLabel;
    final art = (volk.kind ?? '').trim();
    // Die Spalte für die Nummer wächst mit der Schrift mit: Bei der
    // größten Stufe passte eine zweistellige Nummer nicht mehr in die
    // festen 32 Pixel, und die Zeile lief 32 Pixel hinaus.
    final skala = MediaQuery.textScalerOf(context);
    return InkWell(
      onTap: () => _zumVolk(volk),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: ZeileMitAnhang(
          engerAls: 300,
          abstand: 6,
          inhalt: Row(
            children: <Widget>[
              SizedBox(
                width: skala.scale(32),
                child: Text(
                  volk.number == null ? '–' : '${volk.number}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _peach,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          anhang: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (art.isNotEmpty)
                Text(
                  HiveKinds.labelOf(art),
                  style: const TextStyle(fontSize: 11, color: _muted),
                ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, size: 16, color: _muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _karte({
    required IconData icon,
    required String titel,
    required List<Widget> kinder,
    Color farbe = _peach,
  }) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _card,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: farbe),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...kinder,
      ],
    ),
  );
}
