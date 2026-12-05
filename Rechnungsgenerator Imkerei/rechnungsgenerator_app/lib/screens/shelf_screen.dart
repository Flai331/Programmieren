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
///   als Verbrauch.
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
  Future<void> _entnehmen(StockBalance posten) async {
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
            Text('Im Lager: ${posten.quantityLabel}',
                style: const TextStyle(fontSize: 12, color: _muted)),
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
                  _ueberschrift('Material', _posten.length),
                  const Text(
                    'Antippen bucht eine Entnahme als Verbrauch. Das Lager '
                    'zählt je Posten und nicht je Regal — die Entnahme '
                    'mindert den Gesamtbestand, nicht einen Bestand dieses '
                    'Regals.',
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
                    ),
                  for (final b in _posten) _postenKarte(b),
                  const SizedBox(height: 4),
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

  Widget _postenKarte(StockBalance b) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          onTap: () => _entnehmen(b),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Icon(Icons.widgets_outlined,
              color: b.isBelowMinimum ? Colors.red.shade400 : _peach),
          title: Text(b.name,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          subtitle: Text(
            b.isBelowMinimum
                ? '${b.quantityLabel} · unter dem Mindestbestand'
                : b.quantityLabel,
            style: TextStyle(
                fontSize: 12,
                color: b.isBelowMinimum ? Colors.red.shade400 : _muted),
          ),
          trailing: const Icon(Icons.remove_circle_outline,
              size: 20, color: _muted),
        ),
      );
}
