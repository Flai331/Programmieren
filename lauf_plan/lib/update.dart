import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

// Update direkt in der App (Android-Teil: Updater.kt). Beim Start und beim
// Zurückkehren in die App wird version.json aus dem GitHub-Release gelesen.
// Gibt es eine neuere Version, erscheint oben auf der Startseite eine Karte.

const updateChannel = MethodChannel('lauf_plan/update');
const apkUrl =
    'https://github.com/Flai331/Programmieren/releases/download/lauf-plan/Laufplan.apk';

class UpdateInfo {
  final int installed, latest;
  final String notes;
  const UpdateInfo(this.installed, this.latest, this.notes);
  bool get available => latest > installed;

  static UpdateInfo? parse(int? installed, String? json) {
    if (installed == null || json == null) return null;
    try {
      final j = jsonDecode(json);
      final code = j is Map ? j['code'] : null;
      if (code is! num) return null;
      final notes = j['notes'];
      return UpdateInfo(installed, code.toInt(), notes is String ? notes.trim() : '');
    } catch (_) {
      return null;
    }
  }
}

/// null = Prüfung nicht möglich (kein Netz oder keine Android-App).
Future<UpdateInfo?> checkForUpdate() async {
  try {
    final installed = await updateChannel.invokeMethod<int>('installed');
    return UpdateInfo.parse(installed, await updateChannel.invokeMethod<String>('check'));
  } catch (_) {
    return null;
  }
}

/// Von Hand suchen (Info-Fenster). Eine neue Version zeigt danach die Karte.
Future<UpdateInfo?> searchUpdate(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final info = await checkForUpdate();
  messenger?.showSnackBar(SnackBar(
      content: Text(info == null
          ? 'Prüfung nicht möglich. Bist du online?'
          : info.available
              ? 'Neue Version ${info.latest} gefunden.'
              : 'Du hast die neueste Version (${info.installed}).')));
  return info;
}

class UpdateCard extends StatefulWidget {
  final UpdateInfo info;
  const UpdateCard({super.key, required this.info});
  @override
  State<UpdateCard> createState() => _UpdateCardState();
}

class _UpdateCardState extends State<UpdateCard> {
  bool loading = false;
  int percent = 0;
  String? message;
  bool failed = false;
  Timer? poll;

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      loading = true;
      failed = false;
      percent = 0;
      message = null;
    });
    poll?.cancel();
    poll = Timer.periodic(const Duration(milliseconds: 500), (_) => _poll());
    String? error;
    try {
      error = await updateChannel.invokeMethod<String>('start');
    } catch (_) {
      error = 'Update nicht möglich';
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      if (error == null) {
        // Ab hier fragt Android nach; Fehler des Installers holt _poll ab.
        message = 'Heruntergeladen. Bestätige jetzt die Installation, falls Android fragt.';
        return;
      }
      poll?.cancel();
      if (error == 'permission') {
        message = 'Erlaube dem Laufplan einmalig, Apps zu installieren. '
            'Komm dann zurück und tippe noch einmal auf „Aktualisieren“.';
      } else {
        failed = true;
        message = 'Das hat nicht geklappt: $error';
      }
    });
    if (error == 'permission') {
      try {
        await updateChannel.invokeMethod<void>('permission');
      } catch (_) {}
    }
  }

  Future<void> _poll() async {
    try {
      final p = await updateChannel.invokeMethod<int>('progress') ?? -1;
      final err = loading ? null : await updateChannel.invokeMethod<String>('installError');
      if (!mounted) return;
      if (loading && p >= 0) setState(() => percent = p);
      if (err != null) {
        poll?.cancel();
        setState(() {
          failed = true;
          message = 'Nicht installiert: $err';
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.system_update, color: cs.onSecondaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text('Neue Version verfügbar',
                  style: tt.titleMedium?.copyWith(color: cs.onSecondaryContainer)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
              message ??
                  (widget.info.notes.isEmpty
                      ? 'Dein Verlauf bleibt erhalten.'
                      : '${widget.info.notes}\nDein Verlauf bleibt erhalten.'),
              style: tt.bodyMedium?.copyWith(color: cs.onSecondaryContainer)),
          const SizedBox(height: 10),
          if (loading) ...[
            LinearProgressIndicator(value: percent / 100, minHeight: 6),
            const SizedBox(height: 6),
            Text('Lädt … $percent %'),
          ] else
            Wrap(spacing: 8, children: [
              FilledButton(onPressed: _start, child: const Text('Aktualisieren')),
              if (failed)
                TextButton(
                    onPressed: () =>
                        launchUrl(Uri.parse(apkUrl), mode: LaunchMode.externalApplication),
                    child: const Text('Im Browser laden')),
            ]),
        ]),
      ),
    );
  }
}
