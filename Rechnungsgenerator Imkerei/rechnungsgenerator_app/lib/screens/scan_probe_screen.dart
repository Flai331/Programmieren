import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/code_scan_service.dart';
import '../services/nfc_service.dart';

/// Zwei Knöpfe, die beweisen, dass die Teile da sind.
///
/// **Was das soll.** Hinter dem Scannen stehen zwei native Pakete:
/// `google_mlkit_barcode_scanning` für den QR-Code und `nfc_manager`
/// für den Chip. Dieses Projekt hat schon zwei native Pakete verloren –
/// `flutter_local_notifications` an der core library desugaring,
/// `file_picker` an AGP 9.1.0. Ein Bau, der durchläuft, ist kein
/// Beweis: Die Pakete fallen erst auf dem Gerät um.
///
/// Darum zuerst dieser Bildschirm und erst danach alles, was darauf
/// stehen soll – Plätze, Abläufe, Wärmeschrank, Abfüllen. Was hier
/// nicht antwortet, wird nicht gebaut.
///
/// Er zeigt absichtlich **den rohen Inhalt**: den gelesenen Text, die
/// Chip-Nummer, die Techniken, die Fehlermeldung im Wortlaut. Eine
/// freundliche Zusammenfassung würde genau das verschweigen, was hier
/// zu sehen ist.
class ScanProbeScreen extends StatefulWidget {
  const ScanProbeScreen({super.key});

  @override
  State<ScanProbeScreen> createState() => _ScanProbeScreenState();
}

class _ScanProbeScreenState extends State<ScanProbeScreen> {
  static const Color _peach = Color(0xFFfda085);
  static const Color _ok = Color(0xFF10b981);
  static const Color _warn = Color(0xFFef4444);
  static const Color _grau = Color(0xFF8a8a94);

  final CodeScanService _codes = CodeScanService();

  /// Was beim QR-Lesen herauskam, Zeile für Zeile. Leer heißt: noch
  /// nicht versucht.
  final List<String> _qrZeilen = [];
  bool _qrLaeuft = false;

  final List<String> _nfcZeilen = [];
  bool _nfcLaeuft = false;

  @override
  void dispose() {
    _codes.dispose();
    NfcService.cancel();
    super.dispose();
  }

  // ── QR ─────────────────────────────────────────────────────────

  Future<void> _leseQr() async {
    setState(() {
      _qrLaeuft = true;
      _qrZeilen.clear();
    });
    final zeilen = <String>[];
    try {
      final bild = await ImagePicker().pickImage(
        source: ImageSource.camera,
        // Ein QR-Code lebt von Kanten wie Handschrift. Das Bild wird
        // nicht aufbewahrt, es ist nur Zwischenstand der Lesung.
        maxWidth: 2400,
        imageQuality: 95,
      );
      if (bild == null) {
        zeilen.add('Abgebrochen – kein Foto gemacht.');
      } else {
        final lesung = await _codes.read(bild.path);
        if (lesung.error != null) {
          zeilen.add('Die Erkennung lief nicht: ${lesung.error}');
        } else if (lesung.isEmpty) {
          zeilen.add('Erkennung lief, aber kein QR-Code im Bild.');
        } else {
          zeilen.add('${lesung.codes.length} Code(s) gelesen:');
          zeilen.addAll(lesung.codes);
        }
      }
    } catch (e) {
      zeilen.add('Kamera nicht verfügbar: $e');
    }
    if (!mounted) return;
    setState(() {
      _qrLaeuft = false;
      _qrZeilen.addAll(zeilen);
    });
  }

  // ── NFC ────────────────────────────────────────────────────────

  Future<void> _leseNfc() async {
    setState(() {
      _nfcLaeuft = true;
      _nfcZeilen.clear();
    });
    final zeilen = <String>[];
    final stand = await NfcService.state();
    zeilen.add('Gerät: ${_standText(stand)}');

    if (stand == NfcState.bereit) {
      final chip = await NfcService.readOnce();
      if (chip == null) {
        zeilen.add('Kein Chip angelegt (oder nicht gelesen).');
      } else {
        zeilen.add('Nummer: ${chip.id}');
        zeilen.add('Techniken: ${chip.techniken.join(', ')}');
        zeilen.add('Inhalt: ${chip.text ?? '— leer —'}');
        zeilen.add(
          'Platz: ${chip.platzBytes == null ? 'kein NDEF' : '${chip.platzBytes} Bytes'}'
          '${chip.beschreibbar == true ? ' · beschreibbar' : ''}'
          '${chip.beschreibbar == false ? ' · nur lesbar' : ''}',
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _nfcLaeuft = false;
      _nfcZeilen.addAll(zeilen);
    });
  }

  static String _standText(NfcState s) => switch (s) {
    NfcState.bereit => 'NFC ist da und an',
    NfcState.aus => 'NFC ist da, aber abgeschaltet – '
        'in den Android-Einstellungen anmachen',
    NfcState.fehlt => 'kein NFC auf diesem Gerät',
  };

  // ── Oberfläche ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scannen (Probe)'),
        backgroundColor: _peach,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Nur ein Test, bevor darauf gebaut wird',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Hinter dem Scannen stehen zwei Pakete, die erst auf dem '
            'Gerät beweisen, dass sie da sind. Was hier nicht antwortet, '
            'wird nicht gebaut. Beide Knöpfe speichern nichts.',
            style: TextStyle(fontSize: 12, color: _grau),
          ),
          const SizedBox(height: 24),
          _karte(
            titel: 'QR-Code vom Foto',
            hinweis: 'Fotografiere einen QR-Code – zum Beispiel den auf '
                'einer Stockkarte. Gelesen wird vom Bild, nicht aus '
                'einem laufenden Kamerabild.',
            knopf: 'QR lesen',
            symbol: Icons.qr_code_scanner,
            laeuft: _qrLaeuft,
            laufText: 'Lese das Foto …',
            zeilen: _qrZeilen,
            druck: _leseQr,
          ),
          const SizedBox(height: 20),
          _karte(
            titel: 'NFC-Chip',
            hinweis: 'Antippen und dann einen Chip oder eine Karte an die '
                'Rückseite des Handys halten. Nach 25 Sekunden gibt es '
                'auf. Geschrieben wird hier nichts.',
            knopf: 'NFC lesen',
            symbol: Icons.nfc,
            laeuft: _nfcLaeuft,
            laufText: 'Warte auf einen Chip …',
            zeilen: _nfcZeilen,
            druck: _leseNfc,
          ),
        ],
      ),
    );
  }

  Widget _karte({
    required String titel,
    required String hinweis,
    required String knopf,
    required IconData symbol,
    required bool laeuft,
    required String laufText,
    required List<String> zeilen,
    required Future<void> Function() druck,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titel,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(hinweis, style: const TextStyle(fontSize: 12, color: _grau)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: laeuft ? null : druck,
                icon: Icon(symbol),
                label: Text(knopf),
              ),
            ),
            if (laeuft) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      laufText,
                      style: const TextStyle(fontSize: 12, color: _grau),
                    ),
                  ),
                ],
              ),
            ],
            if (zeilen.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFf5f5f7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final z in zeilen)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: SelectableText(
                          z,
                          style: TextStyle(
                            fontSize: 12,
                            // Rot nur für das, was wirklich schiefging –
                            // „kein Code im Bild" ist kein Fehlschlag
                            // des Pakets, sondern ein Zielfehler.
                            color: _zeilenFarbe(z),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Color _zeilenFarbe(String zeile) {
    if (zeile.startsWith('Die Erkennung lief nicht') ||
        zeile.startsWith('Kamera nicht verfügbar') ||
        zeile.contains('kein NFC auf diesem Gerät')) {
      return _warn;
    }
    if (zeile.startsWith('Nummer:') || zeile.endsWith('gelesen:')) return _ok;
    return const Color(0xFF2d2d35);
  }
}
