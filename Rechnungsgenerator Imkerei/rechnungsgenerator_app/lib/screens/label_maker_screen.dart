import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/pdf_label_service.dart';
import '../services/place_service.dart';
import '../services/scan_service.dart';
import '../utils/label_sharing.dart';
import '../widgets/place_target_picker.dart';
import '../widgets/dialog_fields.dart';
import 'place_screen.dart';

/// Aufkleber selbst machen — die Seite, auf der ein Code entsteht.
///
/// **Warum es sie gibt:** Einen Ort-Aufkleber bekam man bisher nur auf dem
/// Ort-Blatt zu drucken, und aufs Ort-Blatt kam man nur, indem man einen
/// Code scannte. Wer noch keinen hat, kann keinen scannen — der Wärmeschrank
/// war ohne einen fremden Aufkleber aus der Schublade nicht erreichbar.
///
/// Hier wird das Ziel gewählt und gedruckt. Die Liste
/// darunter zeigt, welche Aufkleber es gibt und wohin jeder führt; mehrere
/// Haken drucken einen Bogen mit allen auf einmal — zehn gehen auf ein
/// Blatt, und vier einzelne Blätter für vier Regale wären Papier für nichts.
class LabelMakerScreen extends StatefulWidget {
  const LabelMakerScreen({super.key});

  /// Welche Zeilen auf den Bogen gehen.
  ///
  /// Steht für sich, damit die Regel geprüft werden kann, ohne einen
  /// Drucker zu brauchen: Es kommt genau das auf das Blatt, was angehakt
  /// ist — in der Reihenfolge der Liste, damit der Bogen so aussieht wie
  /// der Bildschirm.
  @visibleForTesting
  static List<ScanCodeModel> auswahl(
          List<ScanCodeModel> codes, Set<String> gewaehlt) =>
      [
        for (final c in codes)
          if (gewaehlt.contains(c.value)) c,
      ];

  @override
  State<LabelMakerScreen> createState() => _LabelMakerScreenState();
}

class _LabelMakerScreenState extends State<LabelMakerScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final ScanService _scan = ScanService();
  final PlaceService _places = PlaceService();

  List<ScanCodeModel>? _codes;

  /// Je Ortsname sein Ablauf — für das Sinnbild und die Zeile darunter.
  ///
  /// Gelesen und nicht am Aufkleber gespeichert: Was an einem Ort getan
  /// wird, steht am Ort. Ein Name, der hier fehlt, ist ein Bienenstand
  /// oder ein Ort, den es nicht mehr gibt.
  Map<String, String?> _ablaeufe = const {};

  /// Die Werte der angehakten Zeilen. Der **Wert** und nicht die Stelle in
  /// der Liste: Nach dem Anlegen eines Aufklebers verschiebt sich die Liste,
  /// und dann wäre der Haken plötzlich an einer anderen Zeile.
  final Set<String> _gewaehlt = {};

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final codes = await _scan.allPlaceCodes();
    final orte = await _places.all();
    if (!mounted) return;
    setState(() {
      _codes = codes;
      _ablaeufe = {for (final o in orte) o.name.toLowerCase(): o.flow};
      // Was es nicht mehr gibt, bleibt nicht angehakt.
      _gewaehlt.removeWhere((wert) => !codes.any((c) => c.value == wert));
    });
  }

  /// Einen neuen Aufkleber anlegen: Ziel, Fach, und auf Wunsch die Nummer
  /// eines Aufklebers, der schon klebt.
  Future<void> _anlegen() async {
    final ziel = await askForPlaceTarget(context,
        titel: 'Worauf soll der Aufkleber zeigen?');
    // Abgebrochen heißt abgebrochen: sonst entstünde ein Aufkleber, dessen
    // Ziel niemand gesagt hat.
    if (ziel == null || !mounted) return;
    final ort = ziel.name;

    final nummer = await _nummerVonHand(ort);
    // Null heißt abgebrochen, leer heißt „erzeug eine".
    if (nummer == null) return;

    final zeile = await _scan.createPlaceCode(
        name: ort, number: ziel.number, value: nummer);
    if (!mounted) return;

    if (zeile == null) {
      _sagen('Die Nummer „$nummer“ zeigt schon auf etwas anderes. '
          'Lös sie dort erst, oder nimm eine andere.');
      return;
    }

    await _laden();
    if (!mounted) return;
    setState(() => _gewaehlt.add(zeile.value));
    await _etikett([zeile], drucken: true);
  }

  /// „Nummer von Hand" — für einen Aufkleber, der schon auf der Kiste klebt.
  ///
  /// Ein leerer Text heißt „erzeug eine Nummer", null heißt abgebrochen.
  /// Gefragt wird in einem eigenen Schritt und nicht neben dem Namen, weil
  /// es der Ausnahmefall ist: Wer selbst druckt, braucht keine Nummer.
  Future<String?> _nummerVonHand(String ort) async {
    final ctrl = TextEditingController();
    return await showFieldDialog<String>(
      context: context,
      fields: [ctrl],
      builder: (dialog) => AlertDialog(
        title: const Text('Nummer von Hand?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Klebt an „$ort“ schon ein Aufkleber oder Chip mit einer '
              'Nummer, tipp sie hier ein — dann führt der. Sonst lass das '
              'Feld leer: Die App erzeugt eine und druckt sie als QR-Code.',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nummer',
                hintText: 'leer lassen für eine neue',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('Abbrechen')),
          ElevatedButton(
            onPressed: () => Navigator.of(dialog).pop(ctrl.text.trim()),
            child: const Text('Weiter'),
          ),
        ],
      ),
    );
  }

  /// Einen Bogen aus den angehakten Zeilen.
  Future<void> _ausgewaehlte({required bool drucken}) async {
    final dran = LabelMakerScreen.auswahl(_codes ?? const [], _gewaehlt);
    if (dran.isEmpty) {
      _sagen('Hak erst an, welche Aufkleber auf den Bogen sollen.');
      return;
    }
    await _etikett(dran, drucken: drucken);
  }

  Future<void> _etikett(List<ScanCodeModel> codes,
      {required bool drucken}) async {
    try {
      final etiketten = [
        for (final c in codes) LabelSpec.forPlace(c.target, c.value),
      ];
      if (drucken) {
        await printLabels(etiketten, dateiname: 'Aufkleber');
      } else {
        await shareLabels(etiketten,
            dateiname: 'Aufkleber',
            betreff: etiketten.length == 1
                ? 'Aufkleber ${codes.single.target}'
                : 'Aufkleber (${etiketten.length})');
      }
    } catch (e) {
      _sagen('Der Bogen konnte nicht '
          '${drucken ? 'gedruckt' : 'erzeugt'} werden: $e');
    }
  }

  /// Der Ablauf des Ortes, auf den dieser Aufkleber zeigt.
  String? _ablauf(ScanCodeModel code) =>
      _ablaeufe[code.target.trim().toLowerCase()];

  IconData _symbol(ScanCodeModel code) =>
      _ablaeufe.containsKey(code.target.trim().toLowerCase())
          ? iconForFlow(_ablauf(code))
          // Kein Ort in der Liste: ein Bienenstand, oder einer, den es
          // nicht mehr gibt. Beides zeigt das Ort-Blatt.
          : Icons.hive_outlined;

  /// Was an diesem Ziel geschieht — für die graue Zeile unter dem Namen.
  String _wasDortGeschieht(ScanCodeModel code) =>
      _ablaeufe.containsKey(code.target.trim().toLowerCase())
          ? PlaceFlows.label(_ablauf(code))
          : 'Stand';

  Future<void> _zielAendern(ScanCodeModel code) async {
    final wahl = await askForPlaceTarget(context,
        titel: 'Wohin führt „${code.value}“?',
        name: code.target,
        number: code.targetNumber);
    if (wahl == null) return;
    await _scan.setTarget(code.value, wahl.name, number: wahl.number);
    await _laden();
  }

  Future<void> _loesen(ScanCodeModel code) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Aufkleber lösen?'),
        content: Text(
          '„${code.value}“ zeigt dann auf nichts mehr. Der nächste Scan '
          'fragt wieder, wozu die Nummer gehört. „${code.target}“ selbst '
          'bleibt — der Ort steht an den Eimern und Völkern, die dort '
          'stehen.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Lösen')),
        ],
      ),
    );
    if (ja != true) return;
    await _scan.forget(code.value);
    await _laden();
    if (!mounted) return;
    _sagen('✓ Aufkleber gelöst');
  }

  void _sagen(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final codes = _codes;
    return Scaffold(
      appBar: AppBar(title: const Text('Aufkleber')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _anlegen,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Neuer Aufkleber'),
      ),
      body: codes == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _laden,
              child: ListView(
                // Das Polster unten wächst mit der Schrift: Der
                // Schwebeknopf wird mit ihr größer und deckte sonst die
                // letzte Zeile zu.
                padding: EdgeInsets.fromLTRB(16, 16, 16, fabPadding(context)),
                children: [
                  const Text(
                    'Ein Aufkleber trägt einen QR-Code und den Namen im '
                    'Klartext. Gescannt führt er dahin, was an dem Platz '
                    'getan wird — in den Wärmeschrank, ans Melitherm, an '
                    'den Abfüllplatz, ans Regal.',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 16),
                  if (codes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Text(
                        'Noch kein Aufkleber. Mit „Neuer Aufkleber“ unten '
                        'entsteht der erste — du brauchst dafür nichts zu '
                        'scannen.',
                        style: TextStyle(fontSize: 13, color: _muted),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _ausgewaehlte(drucken: true),
                            icon: const Icon(Icons.print_outlined,
                                size: 15, color: _peach),
                            label: const Text('Ausgewählte drucken',
                                style:
                                    TextStyle(fontSize: 12, color: _peach)),
                            style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: _peach)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _ausgewaehlte(drucken: false),
                          icon: const Icon(Icons.ios_share,
                              size: 15, color: _peach),
                          label: const Text('Teilen',
                              style: TextStyle(fontSize: 12, color: _peach)),
                          style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: _peach)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final code in codes) _zeile(code),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _zeile(ScanCodeModel code) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              Checkbox(
                value: _gewaehlt.contains(code.value),
                activeColor: _peach,
                onChanged: (an) => setState(() {
                  if (an == true) {
                    _gewaehlt.add(code.value);
                  } else {
                    _gewaehlt.remove(code.value);
                  }
                }),
              ),
              Expanded(
                child: InkWell(
                  // Antippen führt auf das Blatt des Ortes — dasselbe, das
                  // ein Scan dieses Aufklebers öffnen würde.
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => PlaceScreen(
                            name: code.target,
                            number: code.targetNumber)));
                    await _laden();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_symbol(code), size: 15, color: _peach),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(code.targetLabel,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_wasDortGeschieht(code)} · ${code.value}',
                          style:
                              const TextStyle(fontSize: 11, color: _muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.tune, size: 18),
                color: _muted,
                tooltip: 'Wohin dieser Aufkleber führt',
                onPressed: () => _zielAendern(code),
              ),
              IconButton(
                icon: const Icon(Icons.link_off, size: 18),
                color: _muted,
                tooltip: 'Aufkleber lösen',
                onPressed: () => _loesen(code),
              ),
            ],
          ),
        ),
      );
}
