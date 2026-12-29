import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controller.dart';
import '../native.dart';
import 'drive_view.dart';
import 'enter_spot_page.dart';
import 'headphones_page.dart';
import 'help_page.dart';
import 'history_page.dart';
import 'settings_page.dart';
import 'spot_view.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  bool _locating = false;
  SetupState? _setup;

  /// Zustand des Fahrmodus (siehe [NativeBridge.driveState]).
  Map<String, dynamic> _drive = {};
  Timer? _driveTimer;

  /// „Parkplatz anzeigen“ in der Fahransicht gewählt.
  bool _showParking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkSetup();
    _startDrivePolling();
  }

  @override
  void dispose() {
    _driveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = context.read<AppController>();
    if (state == AppLifecycleState.resumed) {
      controller.resumedRefresh();
      _checkSetup();
      setState(() => _showParking = false);
      _startDrivePolling();
    } else if (state == AppLifecycleState.paused) {
      _driveTimer?.cancel();
      controller.pausedRefresh();
    }
  }

  void _startDrivePolling() {
    _driveTimer?.cancel();
    _loadDrive();
    _driveTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      // Nicht abfragen, solange eine andere Seite darüber liegt.
      if (ModalRoute.of(context)?.isCurrent ?? true) _loadDrive();
    });
  }

  Future<void> _loadDrive() async {
    final drive = await NativeBridge.driveState();
    if (!mounted) return;
    final active = drive['active'] == true;
    // Ohne Fahrmodus nur bei Änderungen neu zeichnen; mit ihm läuft die Uhr mit.
    final changed = active != (_drive['active'] == true) ||
        drive['paused'] != _drive['paused'] ||
        drive['session'] != _drive['session'];
    if (!active && !changed) return;
    setState(() {
      _drive = drive;
      if (!active) _showParking = false;
    });
  }

  Future<void> _setPaused(bool paused) async {
    await NativeBridge.drivePause(paused);
    await _loadDrive();
  }

  Future<void> _stopTest() async {
    await NativeBridge.driveTestMode(false);
    await _loadDrive();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _driveTest() async {
    final result = await NativeBridge.driveTest();
    await _loadDrive();
    if (!mounted) return;
    if (result == 'off') {
      _snack('WhatsApp ist ausgeschaltet – deshalb passiert nichts.');
    } else if (result == 'mute') {
      _snack('Die Testnachricht ist stumm gestellt – deshalb passiert nichts.');
    }
  }

  Future<void> _openApp(String package, String label) async {
    if (await NativeBridge.openApp(package)) return;
    if (mounted) _snack('$label lässt sich nicht öffnen.');
  }

  Widget _driveView(AppController controller) {
    final apps = ((controller.config['launchApps'] as List?) ?? const [])
        .whereType<Map>()
        .map((a) => (package: '${a['package']}', label: '${a['label']}'))
        .where((a) => a.package != DriveView.mapsPackage)
        .toList();
    final messages = ((_drive['messages'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
    return DriveView(
      testing: _drive['testing'] == true,
      apps: apps,
      messages: messages,
      onOpenApp: _openApp,
      onTest: _driveTest,
      onEnd: _drive['testing'] == true ? _stopTest : () => _setPaused(true),
      onShowParking: () => setState(() => _showParking = true),
      onSpeak: (index) => NativeBridge.driveSpeak(
        index,
        time: (messages[index]['time'] as num?)?.toInt(),
      ),
      onReply: (index) {
        final time = (messages[index]['time'] as num?)?.toInt();
        if (time != null) NativeBridge.driveReply(time);
      },
    );
  }

  Future<void> _checkSetup() async {
    final setup = await SetupState.load();
    if (mounted) setState(() => _setup = setup);
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));
    _checkSetup();
    _loadDrive();
  }

  Future<void> _parkHere() async {
    final controller = context.read<AppController>();
    setState(() => _locating = true);
    final error = await controller.parkHere();
    if (!mounted) return;
    setState(() => _locating = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? 'Parkplatz gemerkt')));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final latest = controller.latest;
    final setup = _setup;
    final theme = Theme.of(context);
    final driveActive = _drive['active'] == true;

    if (driveActive && !_showParking) return _driveView(controller);

    final page = Scaffold(
      appBar: AppBar(
        title: const Text('Parkplatz-Merker'),
        actions: [
          IconButton(
            tooltip: 'Kopfhörer',
            icon: const Icon(Icons.headphones),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HeadphonesPage()),
            ),
          ),
          IconButton(
            tooltip: 'Anleitung',
            icon: const Icon(Icons.help_outline),
            onPressed: () => HelpPage.show(context),
          ),
          IconButton(
            tooltip: 'Verlauf',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HistoryPage()),
            ),
          ),
          IconButton(
            tooltip: 'Einstellungen',
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: controller.refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (driveActive && _showParking)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(64),
                  ),
                  onPressed: () => setState(() => _showParking = false),
                  icon: const Icon(Icons.directions_car),
                  label: const Text('Zurück zur Fahransicht'),
                ),
              ),
            if (_drive['paused'] == true && _drive['session'] == true)
              Card(
                color: theme.colorScheme.secondaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Fahrmodus für diese Fahrt aus'),
                  trailing: TextButton(
                    onPressed: () => _setPaused(false),
                    child: const Text('Wieder an'),
                  ),
                ),
              ),
            if (setup != null && !setup.essentialsOk)
              Card(
                color: theme.colorScheme.errorContainer,
                child: ListTile(
                  leading: const Icon(Icons.warning_amber),
                  title: const Text('Einrichtung unvollständig – tippe hier'),
                  subtitle: const Text(
                    'Ohne diese Berechtigungen merkt sich die App den Parkplatz nicht automatisch.',
                  ),
                  onTap: _openSettings,
                ),
              ),
            if (controller.tripRunning)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.directions_car),
                  title: Text(
                    'Fahrt läuft – der Parkplatz wird beim Aussteigen gemerkt.',
                  ),
                ),
              ),
            if (!controller.ready)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (latest == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    Icon(
                      Icons.local_parking,
                      size: 80,
                      color: theme.colorScheme.outlineVariant,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Noch kein Parkplatz gemerkt.',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Fahr einfach los – oder tippe auf „Hier geparkt“.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => HelpPage.show(context, HelpTopic.start),
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('Anleitung lesen'),
                    ),
                  ],
                ),
              )
            else
              SpotView(spot: latest, myLocation: controller.myLocation),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _locating ? null : _parkHere,
                  icon: _locating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.local_parking),
                  label: Text(
                    _locating ? 'Standort wird bestimmt …' : 'Hier geparkt',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                tooltip: 'Parkplatz eingeben',
                icon: const Icon(Icons.edit_location_alt_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const EnterSpotPage()),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // „Zurück“ führt aus der Parkplatz-Ansicht wieder in die Fahransicht.
    return PopScope(
      canPop: !(driveActive && _showParking),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _showParking = false);
      },
      child: page,
    );
  }
}
