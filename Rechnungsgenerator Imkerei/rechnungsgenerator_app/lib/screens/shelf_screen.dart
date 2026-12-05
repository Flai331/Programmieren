import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/honey_service.dart';
import '../services/stock_service.dart';
import '../utils/app_utils.dart';
import 'honey_bucket_screen.dart';
import 'purchase_edit_screen.dart';

/// Das Regal, wie man es am Gerät braucht.
///
/// Hierher führt der Aufkleber am Regal ([ScanRoles.shelf]). Zwei Dinge
/// stehen in einem Regal, und für beide gibt es hier den kurzen Weg:
///
/// * **Eimer** — hinstellen und wegnehmen. Der Lagerplatz des Eimers zieht
///   mit: Er *ist* die Angabe, nicht eine Nebenbuchung dazu. Darum führt
///   dieser Bildschirm keine eigene Liste, sondern liest wie [PlaceScreen]
///   aus den Plätzen an den Eimern heraus, was hier steht.
/// * **Material** — Gläser, Deckel, Etiketten. Entnommen wird hier, gebucht
///   als Verbrauch **an diesem Ort**: Seit Build 64 hat jeder Ort seinen
///   eigenen Bestand, und darum zeigt dieser Bildschirm, was hier liegt,
///   und nicht, was im Haus ist. Gezählt wird je Ort, nicht je Fach — ein
///   Schild an Fach 3 öffnet denselben Bestand wie das Schild am Regal.
///
/// **Der Eingang von Material läuft nicht über das Regal.** Ein Karton
/// Gläser kommt über „Lieferung eintragen" ins Lager, mit Beleg und Preis;
/// würde er hier noch einmal als Zugang gebucht, stünde er doppelt im
/// Bestand. Der Knopf führt deshalb dorthin, statt eine zweite Tür
/// aufzumachen.
class ShelfScreen extends StatefulWidget {
  /// Der Ort des Regals — der Name, der am Aufkleber hängt.
  final String place;

  /// Das Fach, wenn das Schild eines nennt. Dann gilt dieser Bildschirm
  /// genau für dieses Fach: Was hier hineingestellt wird, bekommt die
  /// Nummer, und gezeigt wird, was darin steht.
  final int? number;

  const ShelfScreen({super.key, required this.place, this.number});

  @override
  State<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends State<ShelfScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final HoneyService _honey = HoneyService();
  final StockService _stock = StockService();

  /// Das Mengenfeld des Entnahme-Dialogs.
  ///
  /// Es gehört dem Bildschirm und nicht dem Dialog: Ein Feld, das mit dem
  /// Dialog entsteht und gleich nach dessen Schließen weggeräumt wird, wird
  /// währenddessen noch einmal gezeichnet — der Dialog blendet ja erst aus —
  /// und das wirft „A TextEditingController was used after being disposed".
  final TextEditingController _menge = TextEditingController();

  bool _laedt = true;

  /// Alle Eimer, mit Stand — gebraucht werden beide Gruppen: die hier
  /// stehen, und die man herstellen kann.
  List<HoneyBucketStatus> _alleEimer = const [];
  List<StockBalance> _posten = const [];

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void dispose() {
    _menge.dispose();
    super.dispose();
  }

  /// Steht dieser Eimer hier?
  ///
  /// Der Ort muss stimmen; nennt das Schild ein Fach, auch die Nummer.
  /// Ein Schild am ganzen Regal zeigt alles darin — eines an Fach 3 nur
  /// das, was in Fach 3 steht.
  bool _stehtHier(HoneyBucketModel bucket) =>
      PlaceName.sameAs(bucket.location, widget.place) &&
      (widget.number == null || bucket.placeNumber == widget.number);

  Future<void> _laden() async {
    final eimer = await _honey.loadBuckets();
    final posten = await _stock.loadBalances();
    if (!mounted) return;
    setState(() {
      _alleEimer = eimer;
      _posten = posten;
      _laedt = false;
    });
  }

  List<HoneyBucketStatus> get _hier =>
      [for (final s in _alleEimer) if (_stehtHier(s.bucket)) s]
        ..sort((a, b) => a.bucket.code.compareTo(b.bucket.code));

  /// Das Material, das an diesem Ort geführt wird — mit dem Bestand **des
  /// Ortes**.
  ///
  /// Nicht das ganze Lager: Vor dem Regal hilft die Zahl, die man im Regal
  /// nachzählen kann. Was das Haus insgesamt hat, steht im Lager.
  List<({StockBalance posten, PlaceStock ort})> get _materialHier {
    final liste = <({StockBalance posten, PlaceStock ort})>[];
    for (final b in _posten) {
      for (final ort in b.places) {
        if (PlaceName.sameAs(ort.place, widget.place)) {
          liste.add((posten: b, ort: ort));
        }
      }
    }
    liste.sort((a, b) => a.posten.name.compareTo(b.posten.name));
    return liste;
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: err ? Colors.red.shade700 : null,
    ));
  }

  // ── Eimer ──────────────────────────────────────────────────────

  /// Einen Eimer herstellen: aus denen wählen, die nicht schon hier stehen.
  Future<void> _hinstellen() async {
    final andere = [
      for (final s in _alleEimer)
        if (!_stehtHier(s.bucket)) s,
    ]..sort((a, b) => a.bucket.code.compareTo(b.bucket.code));

    if (andere.isEmpty) {
      _snack(_alleEimer.isEmpty
          ? 'Es gibt noch keinen Eimer.'
          : 'Alle Eimer stehen schon hier.');
      return;
    }

    final gewaehlt = await showDialog<HoneyBucketStatus>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Welcher Eimer kommt nach „${widget.place}"?'),
        children: [
          for (final s in andere)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(s),
              child: _eimerZeile(s),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
    if (gewaehlt == null) return;

    final vorher = gewaehlt.bucket.placeLabel;
    try {
      // Der Aufkleber kennt einen Namen, keinen zweiten darunter. Darum
      // wird er der Ort und ein früher eingetragener Platz fällt weg —
      // „Regal 1" im Keller gilt nicht weiter, wenn der Eimer jetzt hier
      // steht. Was wegfällt, steht in der Meldung.
      await _honey.setLocation(gewaehlt.bucket, widget.place,
          number: widget.number);
      await _laden();
      _snack(vorher.isEmpty
          ? '${gewaehlt.bucket.code} steht jetzt: ${widget.place}'
          : '${gewaehlt.bucket.code}: $vorher → ${widget.place}');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Einen Eimer wegnehmen. Danach steht er nirgends — und das ist die
  /// Wahrheit: Wo er hingetragen wurde, weiß dieser Bildschirm nicht.
  Future<void> _wegnehmen(HoneyBucketStatus stand) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('${stand.bucket.code} wegnehmen?'),
        content: const Text(
          'Der Eimer steht danach nirgends. Trag ihn am neuen Platz ein '
          'oder scann dort das Regal, dann steht er wieder irgendwo.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Wegnehmen')),
        ],
      ),
    );
    if (ja != true) return;
    try {
      await _honey.setLocation(stand.bucket, null);
      await _laden();
      _snack('${stand.bucket.code} steht jetzt nirgends.');
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  Future<void> _oeffnen(HoneyBucketModel bucket) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => HoneyBucketScreen(bucketId: bucket.id),
    ));
    await _laden();
  }

  // ── Material ───────────────────────────────────────────────────

  /// Material entnehmen: Menge eingeben, als Verbrauch buchen.
  ///
  /// [ort] ist der Bestand dieses Ortes, wenn der Posten hier geführt wird.
  /// Fehlt er, kommt der Ort mit der Entnahme an den Posten — darum sagt
  /// der Dialog das dann auch.
  Future<void> _entnehmen(StockBalance posten,
      {PlaceStock? ort}) async {
    _menge.text = '1';
    // Zurück kommt der **Text**, nicht die Zahl: Käme die Zahl, wäre
    // „abc" dasselbe wie „Abbrechen", und der Imker stünde vor einem
    // Knopf, der nichts tut und nichts sagt.
    final eingabe = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('${posten.name} entnehmen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ort == null
                  ? 'Hier wird dieser Posten noch nicht geführt — mit der '
                      'Entnahme kommt „${widget.place}" an den Posten. '
                      'Im Haus: ${posten.quantityLabel}.'
                  : 'Hier: ${ort.quantityLabel} · im Haus: '
                      '${posten.quantityLabel}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _menge,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Menge',
                suffixText: posten.unit.isEmpty ? null : posten.unit,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(_menge.text),
            child: const Text('Entnehmen'),
          ),
        ],
      ),
    );
    if (eingabe == null) return;

    final menge = AppUtils.parseNumber(eingabe);
    if (menge == null) {
      _snack('„$eingabe" ist keine Menge.', err: true);
      return;
    }
    try {
      // Richtung, Grund und die Grenze bei 0 stehen im Dienst, nicht hier:
      // Was eine Entnahme am Regal ist, soll an einer Stelle festliegen.
      await _stock.bookShelfWithdrawal(
        itemId: posten.item.id,
        quantity: menge,
        place: widget.place,
      );
      await _laden();
      _snack('${StockBalance.formatQuantity(menge, posten.unit)} '
          '${posten.name} entnommen.');
    } on ArgumentError catch (e) {
      _snack('${e.message}', err: true);
    } catch (e) {
      _snack('Fehler: $e', err: true);
    }
  }

  /// Etwas entnehmen, das hier noch nicht geführt wird.
  ///
  /// Sonst wäre das Regal eine Sackgasse: Der Karton steht im Regal, die
  /// Liste kennt ihn nicht, und es gäbe keinen Weg, ihn abzubuchen.
  Future<void> _anderesEntnehmen() async {
    final gefuehrt = {for (final e in _materialHier) e.posten.item.id};
    final andere = [
      for (final b in _posten)
        if (!gefuehrt.contains(b.item.id)) b,
    ]..sort((a, b) => a.name.compareTo(b.name));
    if (andere.isEmpty) {
      _snack('Jeder Posten im Lager wird hier schon geführt.');
      return;
    }
    final gewaehlt = await showDialog<StockBalance>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Was wird entnommen?'),
        children: [
          for (final b in andere)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(b),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name, style: const TextStyle(fontSize: 15)),
                    Text('im Haus: ${b.quantityLabel}',
                        style:
                            const TextStyle(fontSize: 11, color: _muted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (gewaehlt == null || !mounted) return;
    await _entnehmen(gewaehlt);
  }

  Future<void> _lieferung() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const PurchaseEditScreen(),
    ));
    await _laden();
  }

  // ── Anzeige ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final hier = _hier;
    final material = _materialHier;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Regal'),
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
                  const Text(
                    'Hinstellen, wegnehmen, Material entnehmen — ohne den '
                    'Eimer erst zu suchen.',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 20),
                  _ueberschrift('Eimer', hier.length),
                  Text(
                    hier.isEmpty
                        ? 'Hier steht gerade kein Eimer.'
                        : 'Antippen nimmt den Eimer weg; der Pfeil öffnet '
                            'ihn.',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 8),
                  for (final s in hier) _eimerKarte(s),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: _hinstellen,
                    icon: const Icon(Icons.add, size: 16, color: _peach),
                    label: const Text('Eimer hierher stellen',
                        style: TextStyle(fontSize: 13, color: _peach)),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _peach)),
                  ),
                  const SizedBox(height: 24),
                  _ueberschrift('Material', material.length),
                  const Text(
                    'Antippen bucht eine Entnahme als Verbrauch — an diesem '
                    'Ort. Die Zahl ist der Bestand hier, nicht der im Haus; '
                    'gezählt wird je Ort, nicht je Fach.',
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 8),
                  if (_posten.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Es ist noch kein Posten im Lager angelegt.',
                        style: TextStyle(fontSize: 13, color: _muted),
                      ),
                    )
                  else if (material.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'Hier wird noch kein Material geführt. Trag den Ort '
                        'am Posten ein, oder entnimm gleich etwas — dann '
                        'kommt der Ort mit.',
                        style:
                            TextStyle(fontSize: 13, color: _muted, height: 1.4),
                      ),
                    ),
                  for (final e in material) _postenKarte(e.posten, e.ort),
                  const SizedBox(height: 4),
                  if (_posten.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _anderesEntnehmen,
                      icon: const Icon(Icons.remove_circle_outline,
                          size: 16, color: _peach),
                      label: const Text('Anderes Material entnehmen',
                          style: TextStyle(fontSize: 13, color: _peach)),
                      style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _peach)),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _lieferung,
                    icon: const Icon(Icons.local_shipping_outlined,
                        size: 16, color: _peach),
                    label: const Text('Lieferung eintragen',
                        style: TextStyle(fontSize: 13, color: _peach)),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _peach)),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Zugang läuft über die Lieferung, mit Beleg und Preis — '
                    'hier noch einmal gebucht, stünde die Ware doppelt im '
                    'Bestand.',
                    style: TextStyle(fontSize: 11, color: _muted),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _ueberschrift(String text, int anzahl) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text('$text ($anzahl)',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      );

  Widget _eimerKarte(HoneyBucketStatus stand) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          onTap: () => _wegnehmen(stand),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: const Icon(Icons.inventory_2_outlined, color: _peach),
          title: Text(
            '${stand.bucket.code} · ${stand.bucket.varietyLabel}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          subtitle: Text(stand.fillLabel,
              style: const TextStyle(fontSize: 12, color: _muted)),
          trailing: IconButton(
            onPressed: () => _oeffnen(stand.bucket),
            icon: const Icon(Icons.chevron_right, color: _muted),
            tooltip: 'Eimer öffnen',
          ),
        ),
      );

  /// Die Zeile in der Auswahl „Welcher Eimer kommt her?" — mit dem Platz,
  /// an dem er gerade steht, sonst wählt man blind.
  Widget _eimerZeile(HoneyBucketStatus stand) {
    final steht = stand.bucket.placeLabel;
    return Row(
      children: [
        const Icon(Icons.inventory_2_outlined, size: 18, color: _peach),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${stand.bucket.code} · ${stand.bucket.varietyLabel}',
                  style: const TextStyle(fontSize: 15)),
              Text(
                steht.isEmpty
                    ? '${stand.fillLabel} · steht nirgends'
                    : '${stand.fillLabel} · steht: $steht',
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Ein Posten, wie er hier liegt.
  ///
  /// Die große Zahl ist der Bestand **dieses Ortes**, darunter steht, was
  /// im Haus ist. Knapp heißt hier „nachlegen": Der Mindestbestand des
  /// Ortes ist gemeint, nicht der des Postens — der steht im Lager.
  Widget _postenKarte(StockBalance b, PlaceStock ort) {
    final knapp = ort.isBelowMinimum;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: () => _entnehmen(b, ort: ort),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Icon(Icons.widgets_outlined,
            color: knapp ? _peach : _peach.withAlpha(160)),
        title: Text(b.name,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        subtitle: Text(
          [
            ort.quantityLabel,
            if (knapp)
              'nachlegen: '
                  '${StockBalance.formatQuantity(ort.shortfall, ort.unit)}',
            // Nur, wenn woanders auch etwas liegt: Steht alles hier, wäre
            // „im Haus" dieselbe Zahl ein zweites Mal.
            if ((b.quantity - ort.quantity).abs() > 0.0001)
              'im Haus ${b.quantityLabel}',
          ].join(' · '),
          style: TextStyle(fontSize: 12, color: knapp ? _peach : _muted),
        ),
        trailing:
            const Icon(Icons.remove_circle_outline, size: 20, color: _muted),
      ),
    );
  }
}
