import 'dart:io';

import 'package:flutter/material.dart';

import '../services/backup_service.dart';
import '../services/database_service.dart';
import '../services/file_picking.dart';
import '../utils/backup_sharing.dart';
import '../utils/feedback_service.dart';

/// Alles wegsichern und wieder zurücklesen.
///
/// Der Grund für diesen Bildschirm: Die Daten liegen in **einer** Datei auf
/// **einem** Handy. Fällt es im Schleuderraum herunter, ist die Saison weg
/// — Völker, Maßnahmen, Eimer, Rechnungen. Eine Sicherung, die durch jedes
/// Mailfach geht, ist dagegen das Einfachste, was hilft.
///
/// **Was diese Sicherung nicht kann:** Fotos mitnehmen. Die Datei ist der
/// Text; die Bilder liegen weiter in der App. Das steht auch so auf dem
/// Bildschirm — ein Knopf, der mehr verspricht als er hält, ist schlimmer
/// als ein fehlender.
class BackupScreen extends StatefulWidget {
  /// Eine Sicherung, die der Imker außerhalb der App angetippt hat.
  ///
  /// Sie wird beim Aufbau gelesen und zur Rückfrage gebracht — aber
  /// **nicht** eingespielt. Das bleibt sein Ja, wie beim Aussuchen von
  /// Hand: Zurücklesen überschreibt alles.
  final String? startText;

  const BackupScreen({super.key, this.startText});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);
  static const _red = Color(0xFFff6b7a);

  static const _dienst = BackupService();

  Map<String, int>? _bestand;
  bool _sichernLaeuft = false;
  bool _lesenLaeuft = false;
  String? _fehler;
  String? _erfolg;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Sicherung');
    _bestandLaden();
    final mitgebracht = widget.startText;
    // Erst nach dem ersten Bild: Die Rückfrage braucht einen Navigator,
    // und der steht in initState noch nicht.
    if (mitgebracht != null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _ausText(mitgebracht));
    }
  }

  Future<void> _bestandLaden() async {
    try {
      final zahlen = await _dienst.currentRowCounts();
      if (!mounted) return;
      setState(() => _bestand = zahlen);
    } catch (e) {
      if (!mounted) return;
      // Kein stiller Nullwert: Steht hier nichts, weiß der Imker nicht, ob
      // die App leer ist oder das Zählen nicht ging.
      setState(() => _fehler = 'Der Bestand ließ sich nicht zählen: $e');
    }
  }

  // ── Sichern ────────────────────────────────────────────────────

  Future<void> _sichern() async {
    setState(() {
      _sichernLaeuft = true;
      _fehler = null;
      _erfolg = null;
    });
    try {
      final bytes = await shareBackup();
      if (!mounted) return;
      setState(() {
        _sichernLaeuft = false;
        _erfolg = 'Sicherung geschrieben · ${readableBytes(bytes)}. Leg sie '
            'an einen Ort, der nicht dieses Handy ist.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sichernLaeuft = false;
        _fehler = 'Die Sicherung ging nicht: $e';
      });
    }
  }

  // ── Zurücklesen ────────────────────────────────────────────────

  Future<void> _zuruecklesen() async {
    setState(() {
      _fehler = null;
      _erfolg = null;
    });

    final String text;
    try {
      final dateien = await const FilePicking().pick();
      // Abbrechen liefert eine leere Liste. Das ist keine Meldung wert.
      if (dateien.isEmpty) return;
      text = await File(dateien.first.path).readAsString();
    } on FileInputException catch (e) {
      setState(() => _fehler = e.message);
      return;
    } catch (e) {
      setState(() => _fehler = 'Die Datei war nicht lesbar: $e');
      return;
    }
    if (!mounted) return;
    await _ausText(text);
  }

  /// Von hier an ist der Weg derselbe, egal woher der Text kam: aus dem
  /// Wähler oder aus einer Datei, die der Imker außerhalb angetippt hat.
  Future<void> _ausText(String text) async {
    final BackupInfo sicherung;
    try {
      sicherung = _dienst.read(text);
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() => _fehler = e.message);
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _fehler = 'Die Datei war nicht lesbar: $e');
      return;
    }
    if (!mounted) return;

    final ok = await _rueckfrage(sicherung);
    if (ok != true || !mounted) return;

    setState(() => _lesenLaeuft = true);
    try {
      final ergebnis = await _dienst.restore(sicherung);
      await _bestandLaden();
      if (!mounted) return;
      setState(() {
        _lesenLaeuft = false;
        _erfolg = _satzNachDemLesen(ergebnis);
      });
    } on BackupException catch (e) {
      if (!mounted) return;
      setState(() {
        _lesenLaeuft = false;
        _fehler = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lesenLaeuft = false;
        _fehler = 'Das Zurücklesen ging nicht: $e';
      });
    }
  }

  /// Der Satz nach dem Einspielen — mit allem, was dabei aufgefallen ist.
  String _satzNachDemLesen(RestoreResult ergebnis) {
    final satz = StringBuffer('${ergebnis.rows} Zeilen eingespielt. ');
    if (ergebnis.unknownTables.isNotEmpty) {
      satz.write('Übergangen, weil es sie nicht mehr gibt: '
          '${ergebnis.unknownTables.join(', ')}. ');
    }
    if (ergebnis.droppedColumns.isNotEmpty) {
      satz.write('Entfallene Felder: '
          '${ergebnis.droppedColumns.join(', ')}. ');
    }
    satz.write('Fotos sind in dieser Sicherung nicht enthalten — Bilder zu '
        'eingespielten Zeilen können fehlen.');
    return satz.toString();
  }

  /// Die Rückfrage, die **beide** Seiten nennt.
  ///
  /// Ohne die Zahl des eigenen Bestands wäre es ein Knopf, hinter dem man
  /// nicht weiß, was man weggibt.
  Future<bool?> _rueckfrage(BackupInfo sicherung) {
    final jetzt = BackupService.summarize(_bestand ?? const {});
    final dann = BackupService.summarize(sicherung.rowCounts);
    final datum = sicherung.createdAt;
    final wann = datum == null
        ? 'ohne Datum'
        : 'vom ${datum.day}.${datum.month}.${datum.year}';

    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bestand ersetzen?'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jetzt in der App:',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              Text(jetzt),
              const SizedBox(height: 12),
              Text('In der Sicherung ($wann, Build '
                  '#${sicherung.buildNumber}):',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(dann),
              const SizedBox(height: 12),
              const Text(
                'Was jetzt in der App steht, wird gelöscht und durch die '
                'Sicherung ersetzt. Zusammengeführt wird nicht.',
              ),
              if (sicherung.isOlder) ...[
                const SizedBox(height: 12),
                Text(
                  'Die Sicherung kommt aus einer älteren Fassung '
                  '(Datenbank ${sicherung.schemaVersion}, hier '
                  '${DatabaseService.schemaVersion}). Felder, die es '
                  'damals noch nicht gab, bleiben leer.',
                  style: const TextStyle(fontSize: 12, color: _muted),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Der Zugang zum Stecker am Wärmeschrank bleibt stehen: Er '
                'ist in keiner Sicherung enthalten.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ersetzen',
                style: TextStyle(color: _red, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  // ── Aufbau ─────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final laeuft = _sichernLaeuft || _lesenLaeuft;

    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text('Sicherung'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_fehler case final satz?) _meldung(satz, _red, Icons.error),
          if (_erfolg case final satz?)
            _meldung(satz, _green, Icons.check_circle),
          _sichernKarte(laeuft),
          const SizedBox(height: 12),
          _lesenKarte(laeuft),
        ],
      ),
    );
  }

  Widget _meldung(String satz, Color farbe, IconData zeichen) => Card(
        color: farbe.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(zeichen, color: farbe, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(satz)),
            ],
          ),
        ),
      );

  Widget _sichernKarte(bool laeuft) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Daten sichern',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'Eine Datei mit allem, was in der App steht: Völker, '
                'Maßnahmen, Eimer, Lager, Bestellungen, Rechnungen, Kunden, '
                'Einkäufe, Einstellungen. Wenige hundert Kilobyte — sie geht '
                'durch jedes Mailfach.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Fotos und hinterlegte Dateien sind nicht dabei. Der Zugang '
                'zum Stecker am Wärmeschrank auch nicht: Eine Sicherung '
                'geht per Mail oder in eine Wolke, und dorthin gehört er '
                'nicht.',
                style: TextStyle(fontSize: 12, color: _muted),
              ),
              if (_bestand case final zahlen?) ...[
                const SizedBox(height: 12),
                Text('Jetzt in der App: ${BackupService.summarize(zahlen)}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: laeuft ? null : _sichern,
                  icon: _sichernLaeuft
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_alt),
                  label: Text(_sichernLaeuft
                      ? 'Wird geschrieben …'
                      : 'Daten sichern und weitergeben'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _lesenKarte(bool laeuft) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Sicherung zurücklesen',
                  style:
                      TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'Eine Sicherungsdatei aussuchen. Was jetzt in der App '
                'steht, wird dadurch ersetzt — nicht ergänzt. Vorher steht '
                'beides nebeneinander da, damit du siehst, was du weggibst.',
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: laeuft ? null : _zuruecklesen,
                  icon: _lesenLaeuft
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.folder_open),
                  label: Text(_lesenLaeuft
                      ? 'Wird eingespielt …'
                      : 'Datei aussuchen'),
                ),
              ),
            ],
          ),
        ),
      );
}
