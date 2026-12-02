import 'dart:async';

import 'package:flutter/material.dart';

import '../drucker.dart';
import '../modelle.dart';
import '../pdf_export.dart' show ausgabeAlsPdf;
import '../protokoll.dart';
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
      await Protokoll.info('Druck', m);
      if (!mounted) return;
      setState(() {
        _meldung = m;
        _fehler = false;
      });
    } catch (err, st) {
      final text = err is DruckFehler ? err.meldung : 'Fehler: $err';
      await Protokoll.fehler(
          'Druck', err is DruckFehler ? text : '$text – ${st.toString().split('\n').take(3).join(' | ')}');
      if (!mounted) return;
      setState(() {
        _meldung = text;
        _fehler = true;
      });
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _suchen() async {
    final gewaehlt = await showModalBottomSheet<GefundenerDrucker>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _SuchBlatt(),
    );
    if (gewaehlt == null) return;
    _adresse.text = gewaehlt.adresse;
    e.druckerName = gewaehlt.info?.name ?? '';
    await _speichern();
    setState(() {
      _meldung = 'Gewählt: ${gewaehlt.info?.beschreibung ?? gewaehlt.name} (${gewaehlt.adresse})';
      _fehler = false;
    });
  }

  Future<String> _pruefen() async {
    final info = await druckerPruefen(e.drucker);
    e.druckerName = info.name;
    // Verlangt der Drucker Verschlüsselung, gleich die ipps-Adresse merken
    if (info.adresse.startsWith('ipps:') && !e.drucker.startsWith('ipps:')) {
      e.drucker = info.adresse;
      _adresse.text = info.adresse;
    }
    await widget.stand.speichern();
    return 'Gefunden: ${info.beschreibung}';
  }

  Future<String> _testseite() async {
    final a = widget.stand.neueste;
    if (a == null) throw const DruckFehler('Es gibt noch keine Ausgabe zum Drucken.');
    final m = await drucken(await ausgabeAlsPdf(a, e), e, jobName: 'Morgenpost ${a.datum}');
    if (_adresse.text != e.drucker) {
      _adresse.text = e.drucker; // wurde unter neuer Adresse wiedergefunden
      await widget.stand.speichern();
    }
    return m;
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
              helperText: 'Am einfachsten „Drucker im WLAN suchen“. Sonst IP-Adresse oder Name (z. B. drucker.local) '
                  'aus dem Drucker-Menü (WLAN/Netzwerk) oder der Geräteliste des Routers.',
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
            FilledButton.tonalIcon(
              onPressed: _laeuft ? null : _suchen,
              icon: const Icon(Icons.search),
              label: const Text('Drucker im WLAN suchen'),
            ),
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

/// Liste der gefundenen Drucker, füllt sich während der Suche.
class _SuchBlatt extends StatefulWidget {
  const _SuchBlatt();

  @override
  State<_SuchBlatt> createState() => _SuchBlattState();
}

class _SuchBlattState extends State<_SuchBlatt> {
  final _gefunden = <GefundenerDrucker>[];
  bool _fertig = false;
  String? _fehler;
  StreamSubscription<GefundenerDrucker>? _abo;

  @override
  void initState() {
    super.initState();
    _abo = druckerSuchen().listen(
      (d) => setState(() => _gefunden.add(d)),
      onError: (Object f) => setState(() {
        _fehler = f is DruckFehler ? f.meldung : '$f';
        _fertig = true;
      }),
      onDone: () => setState(() => _fertig = true),
    );
  }

  @override
  void dispose() {
    _abo?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_fertig ? 'Suche beendet' : 'Suche Drucker im WLAN …', style: Theme.of(context).textTheme.titleMedium),
            if (!_fertig) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator()),
            for (final d in _gefunden)
              ListTile(
                leading: const Icon(Icons.print),
                title: Text(d.name),
                subtitle: Text('${d.adresse}${d.info == null ? '' : ' · ${d.info!.kannPdf ? 'PDF' : 'Raster'}'}'
                    '${d.info?.kannDuplex == true ? ' · beidseitig' : ''}'),
                onTap: () => Navigator.pop(context, d),
              ),
            if (_fertig && _gefunden.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_fehler ??
                    'Kein Drucker gefunden. Ist er eingeschaltet und im selben WLAN? Manche Drucker schlafen '
                        'tief – einmal eine Taste drücken und noch mal suchen. Sonst die IP-Adresse von Hand eintragen.'),
              ),
          ]),
        ),
      );
}
