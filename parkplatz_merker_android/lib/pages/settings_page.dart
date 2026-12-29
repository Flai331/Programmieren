import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../controller.dart';
import '../native.dart';
import 'car_page.dart';
import 'common_widgets.dart';
import 'diagnostics_page.dart';
import 'drive_page.dart';
import 'headphones_page.dart';
import 'help_page.dart';
import 'search_page.dart';

/// Stand der Einrichtung (Berechtigungen + Akku).
class SetupState {
  final bool location;
  final bool locationAlways;
  final bool activity;
  final bool bluetooth;
  final bool notifications;
  final bool battery;
  final bool overlay;
  final bool notificationListener;
  final bool accessibility;

  const SetupState({
    required this.location,
    required this.locationAlways,
    required this.activity,
    required this.bluetooth,
    required this.notifications,
    required this.battery,
    required this.overlay,
    required this.notificationListener,
    required this.accessibility,
  });

  /// Das Nötigste für die automatische Erkennung.
  bool get essentialsOk =>
      location && locationAlways && activity && notifications;

  static Future<SetupState> load() async {
    final status = await NativeBridge.getNativeStatus();
    return SetupState(
      location: await Permission.locationWhenInUse.isGranted,
      locationAlways: await Permission.locationAlways.isGranted,
      activity: await Permission.activityRecognition.isGranted,
      bluetooth:
          await Permission.bluetoothScan.isGranted &&
          await Permission.bluetoothConnect.isGranted,
      notifications: await Permission.notification.isGranted,
      battery: status['ignoringBatteryOptimizations'] == true,
      overlay: status['overlayAllowed'] == true,
      notificationListener: status['notificationListener'] == true,
      accessibility: status['accessibility'] == true,
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  SetupState? _setup;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Zurück aus den System-Einstellungen → Stand neu prüfen.
    if (state == AppLifecycleState.resumed) _reload();
  }

  String _buildCarSubtitle(Map<String, dynamic> config) {
    final launchApps = ((config['launchApps'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .length;
    final volumeEnabled = (config['volumeEnabled'] as bool?) ?? false;
    final parts = <String>[];
    if (launchApps > 0) {
      parts.add('$launchApps ${launchApps == 1 ? 'App' : 'Apps'}');
    }
    if (volumeEnabled) {
      parts.add('Lautstärke-Profil an');
    }
    return parts.isEmpty ? 'Nicht konfiguriert' : parts.join(' · ');
  }

  Future<void> _reload() async {
    final setup = await SetupState.load();
    if (!mounted) return;
    setState(() => _setup = setup);
    await context.read<AppController>().reloadConfig();
  }

  Future<void> _request(List<Permission> permissions) async {
    for (final p in permissions) {
      var status = await p.status;
      if (!status.isGranted) status = await p.request();
      if (status.isPermanentlyDenied) {
        await openAppSettings();
        break;
      }
      if (!status.isGranted) break;
    }
    await NativeBridge.registerTransitions();
    await _reload();
  }

  late final Future<Map<String, dynamic>> _status = NativeBridge.getNativeStatus();

  static const _apkUrl =
      'https://github.com/Flai331/Programmieren/releases/download/parkplatz-merker-android/Parkplatz-Merker.apk';

  Future<void> _update() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _UpdateDialog(),
    );
    final result = await NativeBridge.startUpdate();
    if (!mounted) return;
    navigator.pop();

    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Installation gestartet – bestätige ggf. „Aktualisieren“. Die App startet danach neu.',
          ),
        ),
      );
    } else if (result == 'install_permission') {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Erlaubnis nötig'),
          content: const Text(
            'Damit sich die App selbst aktualisieren kann, erlaube einmal '
            '„Apps aus dieser Quelle installieren“. Danach nochmal „App aktualisieren“ tippen.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                NativeBridge.openInstallPermission();
              },
              child: const Text('Einstellung öffnen'),
            ),
          ],
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('App aktualisieren'),
          content: Text(result),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Schließen'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _openInBrowser();
              },
              child: const Text('Im Browser laden'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _openInBrowser() async {
    final ok = await NativeBridge.openUrl(_apkUrl);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Download startet – danach die Datei öffnen und „Aktualisieren“ tippen.'
              : 'Kein Browser gefunden.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final config = controller.config;
    final deviceMode = (config['deviceMode'] as String?) ?? 'none';
    final deviceAddress = config['deviceAddress'] as String?;
    final deviceName = config['deviceName'] as String?;
    final setup = _setup;
    final hasLaunchApps = ((config['launchApps'] as List?) ?? const []).isNotEmpty;
    final kind = deviceMode == 'beacon' ? 'Beacon' : 'Transmitter';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Einstellungen'),
        actions: [
          IconButton(
            tooltip: 'Anleitung',
            icon: const Icon(Icons.help_outline),
            onPressed: () => HelpPage.show(context),
          ),
        ],
      ),
      body: ListView(
        children: [
          SectionHeader('Erkennung', help: HelpTopic.transmitter),
          SwitchListTile(
            title: const Text('Aktivitätserkennung (Aussteigen)'),
            subtitle: const Text('Hauptweg: erkennt Fahrt und Aussteigen'),
            value: config['activityEnabled'] != false,
            onChanged: (v) => controller.updateConfig(activityEnabled: v),
          ),
          SwitchListTile(
            title: const Text('Ladekabel als Hinweis'),
            subtitle: const Text(
              'Kabel ab beim Aussteigen = genauer Zeitpunkt',
            ),
            value: config['chargerEnabled'] != false,
            onChanged: (v) => controller.updateConfig(chargerEnabled: v),
          ),
          const ListTile(title: Text('Gerät im Auto')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'none', label: Text('Keins')),
                ButtonSegment(value: 'transmitter', label: Text('Transmitter')),
                ButtonSegment(value: 'beacon', label: Text('Beacon')),
              ],
              selected: {deviceMode},
              onSelectionChanged: (sel) =>
                  controller.updateConfig(deviceMode: sel.first),
            ),
          ),
          if (deviceMode != 'none')
            ListTile(
              leading: const Icon(Icons.bluetooth_searching),
              title: Text(
                deviceAddress == null
                    ? 'Noch kein $kind gewählt'
                    : ((deviceName == null || deviceName.isEmpty)
                          ? '(ohne Namen)'
                          : deviceName),
              ),
              subtitle: deviceAddress == null ? null : Text(deviceAddress),
              trailing: FilledButton.tonal(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SearchPage(mode: deviceMode),
                  ),
                ),
                child: Text('$kind suchen'),
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Die App verbindet sich nie mit dem Gerät – sie schaut nur, ob es in der Nähe ist. '
              'Nur während einer Fahrt wird alle 2 Minuten kurz gesucht.',
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.directions_car),
            title: const Text('Im Auto: Apps & Lautstärke'),
            subtitle: Text(_buildCarSubtitle(config)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CarPage()),
            ),
          ),
          const Divider(),
          SectionHeader('Fahrmodus', help: HelpTopic.drive),
          ListTile(
            leading: const Icon(Icons.record_voice_over_outlined),
            title: const Text('Fahrmodus'),
            subtitle: const Text('Nachrichten im Auto vorlesen'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DrivePage()),
            ),
          ),
          const Divider(),
          SectionHeader('Kopfhörer', help: HelpTopic.headphones),
          ListTile(
            leading: const Icon(Icons.headphones),
            title: const Text('Kopfhörer wiederfinden'),
            subtitle: const Text('Ort beim Trennen speichern'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HeadphonesPage()),
            ),
          ),
          const Divider(),
          SectionHeader('Einrichtung', help: HelpTopic.start),
          if (setup == null)
            const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(),
            )
          else ...[
            PermTile(
              title: '1. Standort',
              ok: setup.location,
              onFix: () => _request([Permission.locationWhenInUse]),
            ),
            PermTile(
              title: '2. Standort „Immer zulassen”',
              hint: 'Im nächsten Fenster „Immer zulassen” wählen – sonst klappt es nicht bei geschlossener App.',
              ok: setup.locationAlways,
              onFix: setup.location
                  ? () => _request([Permission.locationAlways])
                  : null,
            ),
            PermTile(
              title: '3. Aktivitätserkennung',
              hint: 'Erkennt, ob du fährst oder gehst.',
              ok: setup.activity,
              onFix: () => _request([Permission.activityRecognition]),
            ),
            PermTile(
              title: '4. Bluetooth-Suche',
              hint: deviceMode == 'none'
                  ? 'Nur nötig mit Transmitter oder Beacon.'
                  : 'Zum „Sehen” des Geräts.',
              ok: setup.bluetooth,
              onFix: () => _request([
                Permission.bluetoothScan,
                Permission.bluetoothConnect,
              ]),
            ),
            PermTile(
              title: '5. Benachrichtigungen',
              hint: 'Für „Fahrt erkannt” und die Parkschein-Erinnerung.',
              ok: setup.notifications,
              onFix: () => _request([Permission.notification]),
            ),
            PermTile(
              title: '6. Akku „Nicht eingeschränkt”',
              hint: 'Sonst beendet Android die Erkennung im Hintergrund.',
              ok: setup.battery,
              onFix: () => NativeBridge.openBatterySettings(),
            ),
            // Nur nötig, wenn im Auto Apps geöffnet/beendet werden sollen.
            if (hasLaunchApps) ...[
              PermTile(
                title: '7. Über anderen Apps einblenden',
                hint: 'Damit sich deine Apps im Auto von selbst öffnen.',
                ok: setup.overlay,
                onFix: () => NativeBridge.openOverlaySettings(),
              ),
              if ((config['closeOnGone'] as bool?) ?? true)
                PermTile(
                  title: '8. Benachrichtigungszugriff',
                  hint: 'Damit die App deine Apps beim Aussteigen über ihren Ausschaltknopf beendet.',
                  ok: setup.notificationListener,
                  onFix: () => NativeBridge.openNotificationListenerSettings(),
                ),
            ],
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Schalter ausgegraut oder „Eingeschränkte Einstellung“? Android sperrt manche '
                      'Einstellungen für Apps, die nicht aus dem Play Store kommen. Freigeben: '
                      'App-Info öffnen → oben rechts ⋮ → „Eingeschränkte Einstellungen zulassen“.',
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => NativeBridge.openAppDetails(),
                      child: const Text('App-Info öffnen'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(),
          FutureBuilder<Map<String, dynamic>>(
            future: _status,
            builder: (context, snap) {
              final version = snap.data?['appVersion'] as String?;
              return ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: const Text('App aktualisieren'),
                subtitle: Text(
                  '${version != null ? 'Installiert: $version · ' : ''}'
                  'lädt und installiert die neueste Version',
                ),
                trailing: const Icon(Icons.download),
                onTap: _update,
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('Diagnose'),
            subtitle: const Text(
              'Ereignisse, Berechtigungen, Gerät – zum Kopieren',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DiagnosticsPage()),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Fortschrittsanzeige während des Updates; wird von außen geschlossen.
class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog();

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  Timer? _timer;
  int _progress = -1;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      final progress = await NativeBridge.updateProgress();
      if (!mounted) return;
      setState(() => _progress = progress);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final known = _progress > 0;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Text('App aktualisieren'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(value: known ? _progress / 100 : null),
            const SizedBox(height: 12),
            Text('Lädt neueste Version …${known ? ' $_progress %' : ''}'),
          ],
        ),
      ),
    );
  }
}
