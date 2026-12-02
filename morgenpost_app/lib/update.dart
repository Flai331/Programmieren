import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'protokoll.dart';

/// Selbst-Update wie bei Suchgebiet-Karten: Der Workflow legt neben die APK eine
/// version.json ({"code": <Build-Nummer>, "name": "1.0.<n>"}). Ist sie neuer als die
/// installierte Version, lädt die App die APK und öffnet den Android-Installer
/// (ein Tipp auf „Installieren“, Daten bleiben erhalten).

const releaseBasis = 'https://github.com/Flai331/Programmieren/releases/download/morgenpost';
const apkUrl = '$releaseBasis/Morgenpost.apk';

class Version {
  Version(this.code, this.name);
  final int code;
  final String name;
}

Future<Version> installierteVersion() async {
  final p = await PackageInfo.fromPlatform();
  return Version(int.tryParse(p.buildNumber) ?? 0, p.version);
}

/// Liest version.json aus dem Release. null = nicht erreichbar.
Future<Version?> neuesteVersion({http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final r = await c
        .get(Uri.parse('$releaseBasis/version.json?t=${DateTime.now().millisecondsSinceEpoch}'))
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    final code = (j['code'] as num?)?.toInt();
    if (code == null) return null;
    return Version(code, (j['name'] as String?) ?? '1.0.$code');
  } catch (_) {
    return null;
  } finally {
    if (client == null) c.close();
  }
}

bool istNeuer(Version installiert, Version? neu) => neu != null && neu.code > installiert.code;

/// Fragt, ob aktualisiert werden soll, und führt das Update aus.
Future<void> frageNachUpdate(BuildContext context, Version installiert, Version neu) async {
  final ja = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.system_update),
      title: const Text('Neue Version verfügbar'),
      content: Text('Version ${neu.name} ist da (installiert: ${installiert.name}).\n\n'
          'Jetzt aktualisieren? Deine Schichten, Quellen und Ausgaben bleiben erhalten.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Später')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Jetzt aktualisieren')),
      ],
    ),
  );
  if (ja == true && context.mounted) {
    await showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const _UpdateDialog());
  }
}

/// Knopf „Nach Update suchen“ (Einstellungen).
Future<void> sucheUpdate(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(content: Text('Suche nach einer neuen Version …'), duration: Duration(seconds: 2)));
  Version installiert;
  try {
    installiert = await installierteVersion();
  } catch (_) {
    installiert = Version(0, '?');
  }
  final neu = await neuesteVersion();
  if (!context.mounted) return;
  messenger.hideCurrentSnackBar();
  if (neu == null) {
    messenger.showSnackBar(const SnackBar(content: Text('Konnte nicht nach Updates suchen – besteht eine Internetverbindung?')));
  } else if (istNeuer(installiert, neu)) {
    await frageNachUpdate(context, installiert, neu);
  } else {
    messenger.showSnackBar(SnackBar(content: Text('Du hast die neueste Version (${installiert.name}).')));
  }
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog();

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  StreamSubscription<OtaEvent>? _abo;
  String _text = 'Lade die neue Version …';
  double? _anteil;
  bool _fertig = false;
  bool _fehler = false;

  /// Der Download bricht nach 10 s ohne Daten ab (fest im Plugin). Im
  /// Mobilfunk passiert das öfter – dann automatisch neu ansetzen.
  int _versuch = 0;
  static const _versuche = 3;

  @override
  void initState() {
    super.initState();
    _starten();
  }

  void _starten() {
    _abo?.cancel();
    try {
      _abo = OtaUpdate().execute(apkUrl, destinationFilename: 'Morgenpost.apk').listen(_ereignis, onError: (Object e) {
        _zeigeFehler('Download fehlgeschlagen ($e).');
      });
    } catch (e) {
      _zeigeFehler('Update nicht möglich ($e).');
    }
  }

  void _ereignis(OtaEvent e) {
    if (!mounted) return;
    setState(() {
      switch (e.status) {
        case OtaStatus.DOWNLOADING:
          final p = double.tryParse(e.value ?? '');
          _anteil = p == null ? null : p / 100;
          _text = 'Lade die neue Version … ${p == null ? '' : '${p.round()} %'}';
        case OtaStatus.INSTALLING:
        case OtaStatus.INSTALLATION_DONE:
          _anteil = 1;
          _fertig = true;
          _text = 'Android fragt jetzt „Diese App aktualisieren?“ – bitte auf „Installieren“ tippen.\n\n'
              'Beim allerersten Mal fragt Android vorher, ob die Morgenpost Apps installieren darf. '
              'Bitte erlauben und dann zurückkommen.';
        case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
          _fehler = true;
          _text = 'Android erlaubt der Morgenpost noch nicht, Updates zu installieren.\n'
              'Bitte unter Einstellungen → Apps → Morgenpost → „Unbekannte Apps installieren“ erlauben '
              'und dann noch einmal „Nach Update suchen“.';
        case OtaStatus.ALREADY_RUNNING_ERROR:
          _text = 'Der Download läuft bereits …';
        case OtaStatus.DOWNLOAD_ERROR when _versuch + 1 < _versuche:
          _versuch++;
          Protokoll.fehler('Update', 'Download abgebrochen (${e.value ?? ''}) – Versuch ${_versuch + 1} von $_versuche');
          _anteil = null;
          _text = 'Verbindung abgebrochen – neuer Versuch (${_versuch + 1} von $_versuche) …';
          Future<void>.delayed(Duration(seconds: 3 * _versuch), () {
            if (mounted && !_fehler) _starten();
          });
        default:
          _fehler = true;
          final grund = '${e.value ?? e.status.name}';
          _text = 'Das Update hat nicht geklappt ($grund).';
          if (grund.contains('timeout') || grund.contains('failed to connect')) {
            _text += '\n\nGitHub war in diesem Netz nicht erreichbar. Am besten im WLAN (oder umgekehrt über '
                'mobile Daten) noch einmal probieren – oder unten „Im Browser herunterladen“.';
          }
          Protokoll.fehler('Update', 'Das Update hat nicht geklappt ($grund).');
      }
    });
  }

  void _zeigeFehler(String text) {
    Protokoll.fehler('Update', text);
    if (!mounted) return;
    setState(() {
      _fehler = true;
      _text = text;
    });
  }

  @override
  void dispose() {
    _abo?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Update'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!_fehler) LinearProgressIndicator(value: _anteil),
        const SizedBox(height: 12),
        Text(_text),
      ]),
      actions: [
        if (_fehler)
          TextButton(
            onPressed: () => launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication),
            child: const Text('Im Browser herunterladen'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(_fertig || _fehler ? 'Schließen' : 'Abbrechen'),
        ),
      ],
    );
  }
}
