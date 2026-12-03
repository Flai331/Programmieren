import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/scan_service.dart';

/// Welche Aufkleber und Chips auf dieses Ding zeigen — und wie man sie
/// wieder löst.
///
/// Dreimal gebraucht (am Eimer, am Volk, am Ort) und darum einmal
/// geschrieben. Steht **nur da, wenn es etwas zu zeigen gibt**: Eine Karte
/// „keine Codes" auf jedem Eimer wäre eine Zeile, die nie etwas sagt.
///
/// Gelöst wird hier, nicht beim Scannen: Wer einen Aufkleber abzieht, hat
/// das Ding vor sich, nicht den Scanner.
///
/// Am Ort steht zusätzlich, wohin der Code führt, und das lässt sich hier
/// ändern (siehe [ScanRoles]). Sonst käme ein Aufkleber, der schon am
/// Wärmeschrank klebt, nie an seine Rolle, ohne abgezogen zu werden.
class ScanCodesCard extends StatefulWidget {
  /// Eine Art aus [ScanKinds].
  final String kind;

  /// Die Kennung des Dings — beim Ort der Name.
  final String target;

  final Color accent;
  final Color muted;

  /// Wird gerufen, nachdem eine Verknüpfung gelöst wurde. Damit kann der
  /// Bildschirm darüber sich neu laden, wenn er den Code anderswo zeigt.
  final VoidCallback? onChanged;

  const ScanCodesCard({
    super.key,
    required this.kind,
    required this.target,
    required this.accent,
    required this.muted,
    this.onChanged,
  });

  @override
  State<ScanCodesCard> createState() => _ScanCodesCardState();
}

class _ScanCodesCardState extends State<ScanCodesCard> {
  final ScanService _scan = ScanService();

  List<ScanCodeModel>? _codes;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  @override
  void didUpdateWidget(ScanCodesCard alt) {
    super.didUpdateWidget(alt);
    if (alt.kind != widget.kind || alt.target != widget.target) _laden();
  }

  Future<void> _laden() async {
    final codes = await _scan.codesFor(widget.kind, widget.target);
    if (!mounted) return;
    setState(() => _codes = codes);
  }

  /// „Wohin führt dieser Code?" — nur am Ort.
  Future<void> _rolle(ScanCodeModel code) async {
    final wahl = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Wohin führt „${code.value}"?'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(''),
            child: Text(ScanRoles.label(null),
                style: const TextStyle(fontSize: 15)),
          ),
          for (final rolle in ScanRoles.all)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(rolle),
              child: Text(ScanRoles.label(rolle),
                  style: const TextStyle(fontSize: 15)),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );
    if (wahl == null) return;
    await _scan.setRole(code.value, wahl.isEmpty ? null : wahl);
    if (!mounted) return;
    await _laden();
    widget.onChanged?.call();
  }

  Future<void> _loesen(ScanCodeModel code) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Verknüpfung lösen?'),
        content: Text(
          '„${code.value}" zeigt dann auf nichts mehr. Der nächste Scan '
          'fragt wieder, wozu die Nummer gehört.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Lösen'),
          ),
        ],
      ),
    );
    if (ja != true) return;
    await _scan.forget(code.value);
    if (!mounted) return;
    await _laden();
    widget.onChanged?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('✓ Verknüpfung gelöst')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final codes = _codes;
    // Beim Laden und ohne Codes: nichts. Ein Platzhalter wäre an dieser
    // Stelle nur Unruhe.
    if (codes == null || codes.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.qr_code_2, size: 18, color: widget.accent),
                const SizedBox(width: 8),
                const Text('Darauf zeigen',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 10),
            for (final code in codes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      code.source == ScanSources.nfc
                          ? Icons.nfc
                          : Icons.qr_code_scanner,
                      size: 16,
                      color: widget.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            code.value,
                            style: const TextStyle(fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                          // Nur am Ort: Volk und Eimer sind, was sie sind.
                          if (widget.kind == ScanKinds.place)
                            Text(
                              'führt zu: ${ScanRoles.label(code.role)}',
                              style: TextStyle(
                                  fontSize: 11, color: widget.muted),
                            ),
                        ],
                      ),
                    ),
                    if (widget.kind == ScanKinds.place)
                      IconButton(
                        icon: const Icon(Icons.tune, size: 18),
                        color: widget.muted,
                        tooltip: 'Wohin dieser Code führt',
                        onPressed: () => _rolle(code),
                      ),
                    IconButton(
                      icon: const Icon(Icons.link_off, size: 18),
                      color: widget.muted,
                      tooltip: 'Verknüpfung lösen',
                      onPressed: () => _loesen(code),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
