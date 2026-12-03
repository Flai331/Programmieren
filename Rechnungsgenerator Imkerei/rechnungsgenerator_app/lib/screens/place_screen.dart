import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/pdf_label_service.dart';
import '../services/scan_service.dart';
import '../utils/label_sharing.dart';
import '../widgets/chip_write_button.dart';
import '../widgets/scan_codes_card.dart';
import 'hive_edit_screen.dart';
import 'honey_bucket_screen.dart';

/// Was steht hier?
///
/// Der Bildschirm hinter einem Ort — Lagerplatz, Stand oder Wärmeschrank.
/// Einen Ort gibt es in der Datenbank **nicht als Zeile**: Er ist ein Name,
/// der an Eimern (`location`, `position`) und Völkern (`location`,
/// `position`) steht.
/// Darum trägt dieser Bildschirm nur den Namen und sucht sich den Inhalt
/// jedes Mal zusammen — gelesen, nicht gespeichert. Zieht ein Eimer um,
/// steht er beim nächsten Aufruf beim neuen Platz, ohne dass jemand eine
/// zweite Liste nachführt.
class PlaceScreen extends StatefulWidget {
  /// Der Name des Ortes. Er ist die Kennung.
  final String name;

  const PlaceScreen({super.key, required this.name});

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final DatabaseService _db = DatabaseService();
  final ScanService _scan = ScanService();

  /// Zählt hoch, wenn sich die Codes geändert haben. Damit lädt
  /// [ScanCodesCard] neu, ohne dass dieser Bildschirm ihre Liste führt.
  int _codeStand = 0;

  bool _laedt = true;
  List<HoneyBucketModel> _eimer = const [];
  List<HiveModel> _voelker = const [];

  @override
  void initState() {
    super.initState();
    _laden();
  }

  /// Groß und klein geschrieben ist derselbe Platz: Wer „keller" tippt und
  /// wer „Keller" tippt, meint dasselbe Regal.
  static bool _gleich(String? wert, String name) =>
      (wert ?? '').trim().toLowerCase() == name.trim().toLowerCase();

  Future<void> _laden() async {
    final alleEimer = await _db.getAllHoneyBuckets();
    final alleVoelker = await _db.getAllHives();
    if (!mounted) return;
    setState(() {
      // Wie beim Volk zählen beide Teile: „Keller" ist der Ort, „Regal 1"
      // der Platz darin, und beschriftet wird im Zweifel beides.
      _eimer = alleEimer
          .where((e) =>
              _gleich(e.location, widget.name) ||
              _gleich(e.position, widget.name))
          .toList(growable: false);
      // Ein Volk kann über seinen Standort **oder** seinen Aufstellungsort
      // hier stehen: „Hausstand" ist das eine, „Reihe 2" das andere, und
      // beschriftet wird im Zweifel beides.
      _voelker = alleVoelker
          .where((v) =>
              _gleich(v.location, widget.name) ||
              _gleich(v.position, widget.name))
          .toList(growable: false);
      _laedt = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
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
                  Text(
                    'Was hier steht',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Zusammengesucht aus den Plätzen an Eimern und Völkern — '
                    'nicht als Liste gepflegt. Zieht etwas um, steht es beim '
                    'nächsten Aufruf beim neuen Platz.',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 16),
                  ScanCodesCard(
                    key: ValueKey('codes-$_codeStand'),
                    kind: ScanKinds.place,
                    target: widget.name,
                    accent: _peach,
                    muted: _muted,
                    onChanged: () => setState(() => _codeStand++),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _etikett(drucken: true),
                        icon: const Icon(Icons.print_outlined,
                            size: 15, color: _peach),
                        label: const Text('Etikett drucken',
                            style: TextStyle(fontSize: 12, color: _peach)),
                        style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: _peach)),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _etikett(drucken: false),
                        icon: const Icon(Icons.ios_share,
                            size: 15, color: _peach),
                        label: const Text('Teilen',
                            style: TextStyle(fontSize: 12, color: _peach)),
                        style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: _peach)),
                      ),
                      // Derselbe Wert wie auf dem Etikett: Aufkleber und
                      // Chip an demselben Regal führen zum selben Blatt.
                      ChipWriteButton(
                        resolveValue: () => _scan.placeValue(widget.name),
                        kind: ScanKinds.place,
                        target: widget.name,
                        label: widget.name,
                        accent: _peach,
                        onChanged: () => setState(() => _codeStand++),
                      ),
                    ],
                  ),
                  if (_eimer.isEmpty && _voelker.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'Hier steht gerade nichts. Trag den Platz an einem '
                        'Eimer oder Volk ein, dann erscheint er hier.',
                        style: TextStyle(fontSize: 13, color: _muted),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (_eimer.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _ueberschrift('Eimer', _eimer.length),
                    for (final e in _eimer)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.inventory_2_outlined,
                              color: _peach),
                          title: Text(e.code,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            '${e.varietyLabel} · ${e.stateLabel}',
                            style: const TextStyle(
                                fontSize: 12, color: _muted),
                          ),
                          trailing: const Icon(Icons.chevron_right,
                              size: 20, color: _muted),
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  HoneyBucketScreen(bucketId: e.id),
                            ));
                            await _laden();
                          },
                        ),
                      ),
                  ],
                  if (_voelker.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _ueberschrift('Völker', _voelker.length),
                    for (final v in _voelker)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.hive_outlined,
                              color: _peach),
                          title: Text(v.displayLabel,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            v.status,
                            style: const TextStyle(
                                fontSize: 12, color: _muted),
                          ),
                          trailing: const Icon(Icons.chevron_right,
                              size: 20, color: _muted),
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => HiveEditScreen(hiveId: v.id),
                            ));
                            await _laden();
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  /// Ein Etikett für den Ort — auf Papier oder in eine andere App. Welchen
  /// Wert es trägt, entscheidet [ScanService.placeValue] — dort steht auch,
  /// warum ein zweites Etikett denselben Wert bekommt.
  Future<void> _etikett({required bool drucken}) async {
    try {
      final wert = await _scan.placeValue(widget.name);
      if (!mounted) return;
      setState(() => _codeStand++);
      final etiketten = [LabelSpec.forPlace(widget.name, wert)];
      if (drucken) {
        await printLabels(etiketten, dateiname: 'Etikett_Ort');
      } else {
        await shareLabels(
          etiketten,
          dateiname: 'Etikett_Ort',
          betreff: 'Etikett ${widget.name}',
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Etikett konnte nicht '
              '${drucken ? 'gedruckt' : 'erzeugt'} werden: $e')));
    }
  }

  Widget _ueberschrift(String text, int anzahl) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 8),
        child: Text('$text ($anzahl)',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      );
}
