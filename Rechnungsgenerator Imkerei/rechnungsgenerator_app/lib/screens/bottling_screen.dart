import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/honey_service.dart';
import '../widgets/bottling_prompt.dart';
import 'honey_bucket_screen.dart';

/// Der Abfüllplatz, wie man ihn am Gerät braucht.
///
/// Hierher führt der Aufkleber am Abfüllplatz ([ScanRoles.bottling]): Der
/// Bildschirm zeigt die Eimer, aus denen abgefüllt werden kann, und ein
/// Antippen öffnet denselben Abfüll-Dialog wie am Eimer selbst
/// ([askForBottling]) – es gibt nur einen Abfüllweg.
///
/// **Gezeigt werden alle Eimer mit Inhalt, nicht nur die an diesem Platz.**
/// Der Honig wird zum Abfüllen hergetragen; er steht vorher im Keller und
/// ist dort auch eingetragen. Was hier steht, steht oben – und neben jedem
/// Eimer steht, wo er steht.
class BottlingScreen extends StatefulWidget {
  /// Der Ort des Abfüllplatzes – der Name, der am Aufkleber hängt.
  final String place;

  const BottlingScreen({super.key, required this.place});

  @override
  State<BottlingScreen> createState() => _BottlingScreenState();
}

class _BottlingScreenState extends State<BottlingScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  final HoneyService _honey = HoneyService();

  bool _laedt = true;

  /// Die Eimer, aus denen abgefüllt werden kann – die an diesem Platz
  /// zuerst.
  List<HoneyBucketStatus> _eimer = const [];

  @override
  void initState() {
    super.initState();
    _laden();
  }

  /// Steht dieser Eimer hier? Ort **oder** Platz zählt, wie überall: der
  /// Aufkleber kann am Raum hängen oder am Regal darin.
  bool _stehtHier(HoneyBucketModel bucket) =>
      PlaceName.sameAs(bucket.location, widget.place) ||
      PlaceName.sameAs(bucket.position, widget.place);

  Future<void> _laden() async {
    final alle = await _honey.loadBuckets();
    if (!mounted) return;

    // Dieselbe Regel wie am Eimer: aus einem leeren Eimer und aus Honig
    // neben der Kette wird nicht abgefüllt. Was gar nicht geht, soll hier
    // nicht erst dastehen – ein Antippen, das nur erklärt, warum nicht, ist
    // am Abfüllplatz kein Angebot.
    final offen = [
      for (final stand in alle)
        if (bottlingBlocked(stand) == null) stand,
    ];
    offen.sort((a, b) {
      final hierA = _stehtHier(a.bucket);
      final hierB = _stehtHier(b.bucket);
      if (hierA != hierB) return hierA ? -1 : 1;
      return a.bucket.code.compareTo(b.bucket.code);
    });

    setState(() {
      _eimer = offen;
      _laedt = false;
    });
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: err ? Colors.red.shade700 : null,
    ));
  }

  Future<void> _abfuellen(HoneyBucketStatus stand) async {
    try {
      // Zwischen Laden und Antippen kann etwas abgefüllt worden sein – am
      // Eimer selbst oder an einem zweiten Gerät. Dass aus dieser Zeile
      // nichts mehr zu holen ist, weist der Dialog selbst ab.
      final ergebnis = await askForBottling(context, stand: stand);
      // Auch ohne Buchung neu lesen: war die Zeile veraltet, stimmt die
      // Liste danach wieder.
      await _laden();
      if (ergebnis == null) return;
      _snack(ergebnis.sentence);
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

  // ── Anzeige ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Abfüllen'),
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
                  Text(
                    _eimer.isEmpty
                        ? 'Kein Eimer hat noch Honig drin, der in Gläser '
                            'gehört.'
                        : 'Antippen öffnet das Abfüllen. '
                            '${_eimer.length} '
                            '${_eimer.length == 1 ? 'Eimer hat' : 'Eimer '
                                'haben'} noch Inhalt.',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 16),
                  for (final stand in _eimer) _zeile(stand),
                ],
              ),
            ),
    );
  }

  Widget _zeile(HoneyBucketStatus stand) {
    final bucket = stand.bucket;
    final steht = PlaceName.join(bucket.location, bucket.position);
    final hier = _stehtHier(bucket);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: () => _abfuellen(stand),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Text(
          '${bucket.code} · ${bucket.varietyLabel}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            // „hier" steht nur da, wo es etwas sagt: beim Eimer, der an
            // diesem Aufkleber steht. Bei allen anderen steht der Platz.
            '${stand.fillLabel}'
            '${hier ? ' · hier' : (steht.isEmpty ? '' : ' · steht: $steht')}',
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
        ),
        trailing: IconButton(
          onPressed: () => _oeffnen(bucket),
          icon: const Icon(Icons.chevron_right, color: _muted),
          tooltip: 'Eimer öffnen',
        ),
      ),
    );
  }
}
