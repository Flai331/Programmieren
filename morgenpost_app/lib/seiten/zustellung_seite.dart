import 'package:flutter/material.dart';

import '../drucker.dart';
import '../modelle.dart';
import '../pdf_export.dart' show ausgabeAlsPdf;
import '../stand.dart';

/// Einstellungen: Was passiert morgens mit der fertigen Zeitung?
class ZustellungSeite extends StatefulWidget {
  const ZustellungSeite({super.key, required this.stand});
  final AppStand stand;

  @override
  State<ZustellungSeite> createState() => _ZustellungSeiteState();
}

class _ZustellungSeiteState extends State<ZustellungSeite> {
  late final _adresse = TextEditingController(text: widget.stand.einstellungen.drucker);
  String? _ordner;
  String? _meldung;
  bool _fehler = false;
  bool _laeuft = false;

  Einstellungen get e => widget.stand.einstellungen;

  @override
  void initState() {
    super.initState();
    zeitungsOrdner().then((d) {
      if (mounted) setState(() => _ordner = d.path);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _adresse.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    e.drucker = _adresse.text.trim();
    await widget.stand.speichern();
    if (mounted) setState(() {});
  }

  Future<void> _los(Future<String> Function() was) async {
    await _speichern();
    setState(() {
      _laeuft = true;
      _meldung = null;
    });
    try {
      final m = await was();
      setState(() {
        _meldung = m;
        _fehler = false;
      });
    } catch (err) {
      setState(() {
        _meldung = err is DruckFehler ? err.meldung : 'Fehler: $err';
        _fehler = true;
      });
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<String> _pruefen() async => 'Gefunden: ${(await druckerPruefen(e.drucker)).beschreibung}';

  Future<String> _testseite() async {
    final a = widget.stand.neueste;
    if (a == null) throw const DruckFehler('Es gibt noch keine Ausgabe zum Drucken.');
    return drucken(await ausgabeAlsPdf(a, e), e, jobName: 'Morgenpost ${a.datum}');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Drucken & Speichern')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Was soll jeden Morgen mit der fertigen Zeitung passieren?'),
        const SizedBox(height: 8),
        RadioGroup<String>(
          groupValue: e.zustellung,
          onChanged: (v) async {
            e.zustellung = v ?? 'app';
            await _speichern();
          },
          child: const Column(children: [
            RadioListTile(value: 'app', title: Text('Nur in der App'), subtitle: Text('Drucken per Hand über 🖨')),
            RadioListTile(
              value: 'datei',
              title: Text('Als PDF-Datei speichern'),
              subtitle: Text('Jeden Morgen Morgenpost-JJJJ-MM-TT.pdf, die letzten 30 bleiben liegen'),
            ),
            RadioListTile(
              value: 'drucker',
              title: Text('Automatisch drucken'),
              subtitle: Text('Direkt an den Netzwerkdrucker, ohne Druckdialog – die Datei wird zusätzlich gespeichert'),
            ),
          ]),
        ),
        if (e.zustellung != 'app') ...[
          const SizedBox(height: 4),
          Text('Ordner: ${_ordner ?? '…'}', style: t.bodySmall),
        ],
        if (e.zustellung == 'drucker') ...[
          const Divider(height: 32),
          Text('Netzwerkdrucker', style: t.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _adresse,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Adresse des Druckers',
              hintText: '192.168.178.40',
              helperText: 'IP-Adresse oder Name (z. B. drucker.local). Steht im Drucker-Menü unter WLAN/Netzwerk '
                  'oder in der Geräteliste des Routers.',
              helperMaxLines: 3,
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _speichern(),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Beidseitig drucken'),
            subtitle: const Text('Wenn der Drucker das kann'),
            value: e.duplex,
            onChanged: (v) async {
              e.duplex = v;
              await _speichern();
            },
          ),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _laeuft ? null : () => _los(_pruefen),
              icon: const Icon(Icons.wifi_find),
              label: const Text('Drucker prüfen'),
            ),
            FilledButton.icon(
              onPressed: _laeuft ? null : () => _los(_testseite),
              icon: const Icon(Icons.print),
              label: const Text('Letzte Ausgabe drucken'),
            ),
          ]),
          if (_laeuft) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          if (_meldung != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_meldung!, style: TextStyle(color: _fehler ? Theme.of(context).colorScheme.error : null)),
            ),
          const SizedBox(height: 16),
          Text(
            'Der Drucker muss im selben WLAN sein wie das Handy und morgens eingeschaltet sein (oder aus dem '
            'Ruhezustand aufwachen – das tun fast alle). Die App spricht ihn über IPP an, das können praktisch '
            'alle WLAN-Drucker, die mit AirPrint oder Mopria werben. Gedruckt wird höchstens einmal am Tag '
            'automatisch; eine neu gesetzte Ausgabe druckst du per Hand. Klappt es nicht, steht der Grund im '
            'Fehlerprotokoll und die PDF-Datei liegt trotzdem im Ordner.',
            style: t.bodySmall,
          ),
        ],
      ]),
    );
  }
}
