import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/nfc_service.dart';
import '../services/scan_service.dart';

/// „Chip beschreiben" – ein Knopf und der ganze Weg dahinter.
///
/// Steht am Eimer, am Volk und auf dem Ort-Blatt. Dass es **ein** Stück
/// ist, hat einen Grund: Die vier Antworten des Chips brauchen vier
/// verschiedene Sätze, und die sollen an allen drei Stellen gleich
/// lauten. Drei Abschriften wären drei Gelegenheiten, einen davon
/// falsch zu sagen.
///
/// Auf den Chip kommt [value] — derselbe Wert, den auch der gedruckte
/// QR-Code trägt. Ein Chip und ein Aufkleber am selben Eimer führen
/// darum zum selben Ergebnis.
///
/// Lässt sich ein Chip nicht beschreiben, endet das nicht mit einer
/// Fehlermeldung, sondern mit dem Weg, der sicher geht: seine **Nummer
/// merken**. Die steht fest im Chip und ist auch unbeschrieben lesbar.
class ChipWriteButton extends StatefulWidget {
  /// Was auf den Chip soll — erst gefragt, wenn der Knopf gedrückt wird.
  ///
  /// Beim Eimer und beim Volk ist das die Kennung, die es schon gibt
  /// (`() async => bucket.code`). Beim **Ort** gibt es sie noch nicht:
  /// Dort erzeugt [ScanService.placeValue] sie und legt eine Zeile an.
  /// Darum ist das eine Frage und kein Wert — ein Besuch auf dem
  /// Ort-Blatt soll noch nichts anlegen.
  final Future<String> Function() resolveValue;

  /// Wozu der Chip gehört — [ScanKinds].
  final String kind;

  /// Das Ziel: `hive.id`, `bucket.id` oder der Ortsname.
  final String target;

  /// Was dieses Ding in Worten ist („Eimer SO-26-042"). Steht in der
  /// Rückfrage, damit niemand den falschen Chip beschreibt.
  final String label;

  final Color accent;

  /// Wird gerufen, wenn eine Nummer gemerkt wurde — dann hat sich die
  /// Liste „Darauf zeigen" geändert.
  final VoidCallback? onChanged;

  const ChipWriteButton({
    super.key,
    required this.resolveValue,
    required this.kind,
    required this.target,
    required this.label,
    required this.accent,
    this.onChanged,
  });

  @override
  State<ChipWriteButton> createState() => _ChipWriteButtonState();
}

class _ChipWriteButtonState extends State<ChipWriteButton> {
  final ScanService _scan = ScanService();

  bool _laeuft = false;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: _laeuft ? null : _schreiben,
      icon: _laeuft
          ? SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: widget.accent),
            )
          : Icon(Icons.nfc, size: 15, color: widget.accent),
      label: Text(
        _laeuft ? 'Chip anlegen …' : 'Chip beschreiben',
        style: TextStyle(fontSize: 12, color: widget.accent),
      ),
      style: OutlinedButton.styleFrom(side: BorderSide(color: widget.accent)),
    );
  }

  Future<void> _schreiben() async {
    // Erst fragen, ob das Gerät überhaupt kann: Eine Rückfrage, auf die
    // nur „geht nicht" folgen kann, ist eine verlorene Handbewegung.
    final zustand = await NfcService.state();
    if (!mounted) return;
    switch (zustand) {
      case NfcState.fehlt:
        _sag('Dieses Gerät hat kein NFC. Der gedruckte QR-Code tut dasselbe.');
        return;
      case NfcState.aus:
        _sag('NFC ist aus. In den Android-Einstellungen anmachen, '
            'dann nochmal.');
        return;
      case NfcState.bereit:
        break;
    }

    // Beim Ort **entsteht** der Wert hier erst, und dafür wird in die
    // Datenbank geschrieben. Geht das schief, darf das nicht als „nichts
    // passiert" enden: Ein Knopf, der still zurückfällt, ist schlimmer
    // als einer, der sagt, was war.
    final String wert;
    try {
      wert = await widget.resolveValue();
    } catch (fehler) {
      if (mounted) _sag('Die Kennung ließ sich nicht anlegen: $fehler');
      return;
    }
    if (!mounted) return;
    if (wert.trim().isEmpty) {
      // Ohne Kennung gibt es nichts zu schreiben. [NfcService.writeOnce]
      // wirft hier — und das wäre ein stiller Fehlschlag, weil niemand
      // ihn fängt.
      _sag('Für ${widget.label} gibt es keine Kennung, die auf einen Chip '
          'könnte.');
      return;
    }
    // Der Wert kann gerade erst entstanden sein (beim Ort). Dann zeigt
    // auch die Liste „Darauf zeigen" schon etwas Neues.
    widget.onChanged?.call();

    if (!await _bestaetigen(wert)) return;

    setState(() => _laeuft = true);
    final NfcWriteResult ergebnis;
    try {
      ergebnis = await NfcService.writeOnce(wert);
    } catch (fehler) {
      // Dasselbe wie oben: lieber der Satz als ein Knopf, der aufhört zu
      // drehen und nichts gesagt hat.
      //
      // Dass dieser Fang heute zuschlägt, ist nicht zu erzwingen:
      // [NfcService.writeOnce] fängt Sitzung, Schreiben und Zeitablauf
      // selbst und gibt ein [NfcWriteResult] zurück; sein einziger Wurf
      // ist der leere Text, und der ist oben schon abgefangen. Ungefangen
      // bleibt allein das Bauen der NDEF-Nachricht im Paket. Der Fang
      // steht trotzdem hier und nicht als geprüfte Regel: Er ist die
      // letzte Lage, damit der Ring nie stumm stehen bleibt.
      if (mounted) _sag('Das Beschreiben ging nicht: $fehler');
      return;
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
    if (!mounted) return;

    switch (ergebnis) {
      case NfcWriteResult.geschrieben:
        _sag('✓ Chip beschrieben: $wert');
      case NfcWriteResult.zuKlein:
        _sag('Der Chip hat zu wenig Platz für „$wert". '
            'Ein größerer Chip geht.');
      case NfcWriteResult.keinChip:
        _sag('Kein Chip angelegt. Nochmal antippen und den Chip an die '
            'Rückseite des Handys halten.');
      case NfcWriteResult.nichtMoeglich:
        await _nummerMerken();
    }
  }

  Future<bool> _bestaetigen(String wert) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chip beschreiben?'),
        content: Text(
          'Darauf kommt „$wert" — für ${widget.label}.\n\n'
          'Halte den Chip nach dem Antippen an die Rückseite des Handys '
          'und lass ihn liegen, bis die Meldung kommt.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Beschreiben')),
        ],
      ),
    );
    return ja ?? false;
  }

  /// Der Weg, der auch mit einem Chip geht, der sich nicht beschreiben
  /// lässt: seine Nummer merken.
  ///
  /// Das ist kein Notnagel. Die Seriennummer steht fest im Chip, kann
  /// nicht überschrieben werden und ist damit haltbarer als alles, was
  /// darauf geschrieben wird.
  Future<void> _nummerMerken() async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dieser Chip lässt sich nicht beschreiben'),
        content: const Text(
          'Statt zu schreiben kann die App sich seine Nummer merken. Die '
          'steht fest im Chip, lässt sich nicht überschreiben und wird '
          'beim Scannen genauso erkannt.\n\n'
          'Dafür den Chip noch einmal anlegen.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Nummer merken')),
        ],
      ),
    );
    if (ja != true || !mounted) return;

    setState(() => _laeuft = true);
    NfcChipReading? chip;
    try {
      chip = await NfcService.readOnce();
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
    if (!mounted) return;

    if (chip == null) {
      _sag('Kein Chip angelegt.');
      return;
    }
    final nummer = chip.id.trim();
    if (nummer.isEmpty) {
      // Ohne Nummer gibt es nichts zu merken, und etwas zu erfinden
      // wäre schlimmer als nichts.
      _sag('Dieser Chip gibt keine Nummer her.');
      return;
    }

    await _scan.learn(
      value: nummer,
      source: ScanSources.nfc,
      kind: widget.kind,
      target: widget.target,
    );
    if (!mounted) return;
    widget.onChanged?.call();
    _sag('✓ Gemerkt: $nummer');
  }

  void _sag(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }
}
