import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/pdf_label_service.dart';
import '../services/scan_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import '../utils/label_sharing.dart';
import '../widgets/chip_write_button.dart';
import '../widgets/scan_codes_card.dart';
import 'hive_edit_screen.dart';
import 'honey_bucket_screen.dart';
import 'stock_item_screen.dart';

/// Was steht hier?
///
/// Der Bildschirm hinter einem Ort — Lagerplatz, Stand oder Wärmeschrank.
/// Was hier steht, wird **gelesen, nicht gespeichert**: Die Eimer suchen
/// sich über ihren Ortsnamen zusammen, die Völker über Standort oder
/// Aufstellungsort, das Material über die Orte am Lagerposten. Zieht ein
/// Eimer um, steht er beim nächsten Aufruf beim neuen Platz, ohne dass
/// jemand eine zweite Liste nachführt.
///
/// Seit Build 63 gibt es den Lagerort auch als Zeile ([PlaceModel]) — die
/// trägt die Haken und den Ablauf, nicht den Inhalt. Die Bienenstände sind
/// weiter nur Namen an den Völkern.
class PlaceScreen extends StatefulWidget {
  /// Der Name des Ortes. Er ist die Kennung.
  final String name;

  /// Das Fach, wenn das Schild eines nennt — dann steht hier nur, was in
  /// diesem Fach liegt.
  final int? number;

  const PlaceScreen({super.key, required this.name, this.number});

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final DatabaseService _db = DatabaseService();
  final ScanService _scan = ScanService();
  final StockService _stock = StockService();

  /// Zählt hoch, wenn sich die Codes geändert haben. Damit lädt
  /// [ScanCodesCard] neu, ohne dass dieser Bildschirm ihre Liste führt.
  int _codeStand = 0;

  bool _laedt = true;
  List<HoneyBucketModel> _eimer = const [];
  List<HiveModel> _voelker = const [];

  /// Das Material, das hier geführt wird, mit dem Bestand dieses Ortes.
  ///
  /// Ohne Fach-Filter, auch wenn das Schild ein Fach nennt: Gezählt wird je
  /// Ort. Ein Fach am Posten sagt, wo der Karton steht, es teilt den
  /// Bestand aber nicht auf — sonst stünde dieselbe Menge in zwei Zahlen.
  List<({StockBalance posten, PlaceStock ort})> _material = const [];

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final alleEimer = await _db.getAllHoneyBuckets();
    final alleVoelker = await _db.getAllHives();
    final bestaende = await _stock.loadBalances();
    if (!mounted) return;
    setState(() {
      // Der Ort muss stimmen; nennt das Schild ein Fach, auch die Nummer.
      _eimer = alleEimer
          .where((e) =>
              PlaceName.sameAs(e.location, widget.name) &&
              (widget.number == null || e.placeNumber == widget.number))
          .toList(growable: false);
      // Ein Volk kann über seinen Standort **oder** seinen Aufstellungsort
      // hier stehen: „Hausstand" ist das eine, „Reihe 2" das andere, und
      // beschriftet wird im Zweifel beides.
      _voelker = alleVoelker
          .where((v) =>
              PlaceName.sameAs(v.location, widget.name) ||
              PlaceName.sameAs(v.position, widget.name))
          .toList(growable: false);
      _material = [
        for (final b in bestaende)
          for (final ort in b.places)
            if (PlaceName.sameAs(ort.place, widget.name))
              (posten: b, ort: ort),
      ]..sort((a, b) => a.posten.name.compareTo(b.posten.name));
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
                    'Zusammengesucht aus den Plätzen an Eimern, Völkern und '
                    'Lagerposten — nicht als Liste gepflegt. Zieht etwas um, '
                    'steht es beim nächsten Aufruf beim neuen Platz.',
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
                  if (_eimer.isEmpty && _voelker.isEmpty && _material.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'Hier steht gerade nichts. Trag den Platz an einem '
                        'Eimer, einem Volk oder einem Lagerposten ein, dann '
                        'erscheint er hier.',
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
                  if (_material.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _ueberschrift('Material', _material.length),
                    for (final e in _material)
                      Card(
                        child: ListTile(
                          leading: Icon(Icons.widgets_outlined,
                              color: e.ort.isBelowMinimum
                                  ? _peach
                                  : _peach.withAlpha(160)),
                          title: Text(e.posten.name,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            [
                              e.ort.quantityLabel,
                              if (e.ort.isBelowMinimum)
                                'nachlegen: '
                                    '${AppUtils.formatQuantity(e.ort.shortfall, e.ort.unit)}',
                              if (e.ort.row.placeNumber != null)
                                'Fach ${e.ort.row.placeNumber}',
                            ].join(' · '),
                            style: TextStyle(
                                fontSize: 12,
                                color: e.ort.isBelowMinimum
                                    ? _peach
                                    : _muted),
                          ),
                          trailing: const Icon(Icons.chevron_right,
                              size: 20, color: _muted),
                          onTap: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  StockItemScreen(itemId: e.posten.item.id),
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
