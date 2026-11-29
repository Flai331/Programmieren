import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../modelle.dart';
import '../protokoll.dart';
import '../stand.dart';
import '../update.dart';

/// Fehlerprotokoll ansehen und als Bericht teilen (z. B. an Claude im Chat).
class ProtokollSeite extends StatefulWidget {
  const ProtokollSeite({super.key, required this.stand});

  final AppStand stand;

  @override
  State<ProtokollSeite> createState() => _ProtokollSeiteState();
}

class _ProtokollSeiteState extends State<ProtokollSeite> {
  late Future<List<Eintrag>> _eintraege = Protokoll.lesen();
  bool _nurFehler = false;

  /// Überblick ohne private Daten: keine Schlüssel, keine Schichten, keine Texte.
  List<String> _ueberblick() {
    final s = widget.stand;
    final e = s.einstellungen;
    final n = s.naechsteAusgabe(DateTime.now());
    final a = s.neueste;
    return [
      'KI: ${e.istGemini ? 'Gemini (${e.geminiModell})' : e.modell}, Schlüssel ${e.mitKi ? 'eingetragen' : 'FEHLT'}',
      'Stil: ${e.stil}, Benachrichtigung: ${e.benachrichtigung ? 'an' : 'aus'}, Wetter: ${e.breite == null ? 'kein Ort' : 'eingestellt'}',
      'Quellen: ${s.rubriken.length} Rubriken, ${s.rubriken.fold<int>(0, (x, r) => x + r.feeds.length)} Feeds',
      'Regeln: ${s.regeln.length}, nächste Ausgabe: ${kurzesDatum(n.druckzeit)} ${n.regel.uhrzeit}',
      'Ausgaben gespeichert: ${s.ausgaben.length}'
          '${a == null ? '' : ', letzte: ${kurzesDatum(a.erstellt)} ${uhrzeit(a.erstellt)} (${a.meldungen.length} Meldungen, ${a.ohneKi ? 'ohne KI' : 'mit KI'})'}',
      if (a?.hinweis != null) 'Hinweis der letzten Ausgabe: ${a!.hinweis}',
    ];
  }

  Future<String> _bericht() async {
    String version;
    try {
      final v = await installierteVersion();
      version = '${v.name} (Build ${v.code})';
    } catch (_) {
      version = 'unbekannt';
    }
    return berichtText(appVersion: version, ueberblick: _ueberblick(), eintraege: await _eintraege);
  }

  Future<void> _teilen() async {
    final text = await _bericht();
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Morgenpost – Fehlerbericht'));
    } catch (_) {
      await _kopieren(text: text);
    }
  }

  Future<void> _kopieren({String? text}) async {
    await Clipboard.setData(ClipboardData(text: text ?? await _bericht()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bericht kopiert – du kannst ihn jetzt z. B. in den Chat mit Claude einfügen.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fehlerprotokoll'),
        actions: [
          IconButton(tooltip: 'Kopieren', icon: const Icon(Icons.copy), onPressed: _kopieren),
          IconButton(
            tooltip: 'Leeren',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () async {
              final ja = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Protokoll leeren?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Leeren')),
                  ],
                ),
              );
              if (ja != true) return;
              await Protokoll.leeren();
              setState(() => _eintraege = Protokoll.lesen());
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.share),
        label: const Text('Bericht teilen'),
        onPressed: _teilen,
      ),
      body: FutureBuilder<List<Eintrag>>(
        future: _eintraege,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final alle = snap.data!;
          final liste = _nurFehler ? alle.where((e) => e.fehler).toList() : alle;
          final fehler = alle.where((e) => e.fehler).length;
          return RefreshIndicator(
            onRefresh: () async => setState(() => _eintraege = Protokoll.lesen()),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        fehler == 0 ? '✓ Keine Fehler protokolliert' : '$fehler Fehler in ${alle.length} Einträgen',
                        style: t.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      const Text('Klappt etwas nicht? Tippe auf „Bericht teilen“ und schick ihn Claude – '
                          'oder kopiere ihn und füge ihn in den Chat ein. Der Bericht enthält keine '
                          'API-Schlüssel, keine Schichten und keine Zeitungstexte.'),
                    ]),
                  ),
                ),
                SwitchListTile(
                  title: const Text('Nur Fehler zeigen'),
                  value: _nurFehler,
                  onChanged: (v) => setState(() => _nurFehler = v),
                ),
                if (liste.isEmpty)
                  const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Noch keine Einträge.'))),
                for (final e in liste)
                  ListTile(
                    dense: true,
                    leading: Icon(e.fehler ? Icons.error_outline : Icons.check_circle_outline,
                        color: e.fehler ? t.colorScheme.error : Colors.green),
                    title: Text('${e.bereich}: ${e.text}'),
                    subtitle: Text('${kurzesDatum(e.zeit)} ${uhrzeit(e.zeit)}'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
