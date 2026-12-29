import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../native.dart';
import 'app_picker_page.dart';
import 'common_widgets.dart';
import 'help_page.dart';

const _levels = <String, String>{
  'full': 'komplett vorlesen',
  'sender': 'nur Absender',
  'sound': 'nur Ton',
  'mute': 'stumm',
};

/// Einstellungen des Fahrmodus. Jede Änderung wird sofort gespeichert.
class DrivePage extends StatefulWidget {
  const DrivePage({super.key});

  @override
  State<DrivePage> createState() => _DrivePageState();
}

class _DrivePageState extends State<DrivePage> with WidgetsBindingObserver {
  Map<String, dynamic>? _config;
  List<Map<String, String>> _apps = [];

  /// Paket → Name aller installierten Apps (für „Diese Apps pausieren“).
  Map<String, String> _labels = {};
  Map<String, dynamic> _status = {};
  double? _seconds;
  double? _listen;
  bool _microphone = false;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Zurück aus den System-Einstellungen → Berechtigungen neu prüfen.
    if (state == AppLifecycleState.resumed) {
      _loadStatus();
      _loadTesting();
    }
  }

  Future<void> _loadTesting() async {
    final drive = await NativeBridge.driveState();
    if (!mounted) return;
    setState(() => _testing = drive['testing'] == true);
  }

  Future<void> _toggleTesting() async {
    final start = !_testing;
    await NativeBridge.driveTestMode(start);
    await _loadTesting();
    if (!mounted || !start || !_testing) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Test läuft. Google Maps öffnet sich, gleich kommt eine Testnachricht.'),
    ));
  }

  Future<void> _load() async {
    final config = await NativeBridge.getDriveConfig();
    final apps = await NativeBridge.driveApps();
    if (!mounted) return;
    setState(() {
      _config = config;
      _apps = apps;
    });
    await _loadStatus();
    await _loadTesting();
    final all = await NativeBridge.listApps();
    if (!mounted) return;
    setState(() {
      _labels = {for (final a in all) a['package'] ?? '': a['label'] ?? ''};
    });
  }

  Future<void> _loadStatus() async {
    final status = await NativeBridge.getNativeStatus();
    if (!mounted) return;
    setState(() => _status = status);
    await _loadMicrophone();
  }

  Future<void> _loadMicrophone() async {
    var granted = false;
    try {
      granted = await Permission.microphone.isGranted;
    } on MissingPluginException {
      // Ohne Plattform (Tests) gilt: nicht erlaubt.
    }
    if (!mounted) return;
    setState(() => _microphone = granted);
  }

  Future<void> _requestMicrophone() async {
    var status = await Permission.microphone.status;
    if (!status.isGranted) status = await Permission.microphone.request();
    if (status.isPermanentlyDenied) await openAppSettings();
    await _loadMicrophone();
  }

  void _change(void Function(Map<String, dynamic> config) edit) {
    final config = _config;
    if (config == null) return;
    setState(() => edit(config));
    NativeBridge.setDriveConfig(config);
  }

  Map<String, dynamic> _section(Map<String, dynamic> config, String key) {
    final value = config[key];
    if (value is Map<String, dynamic>) return value;
    final created = <String, dynamic>{};
    config[key] = created;
    return created;
  }

  List<dynamic> _list(Map<String, dynamic> config, String key) {
    final value = config[key];
    if (value is List) return value;
    final created = <dynamic>[];
    config[key] = created;
    return created;
  }

  Map<String, dynamic> _appRule(String pkg) {
    final apps = _config?['apps'];
    final rule = apps is Map ? apps[pkg] : null;
    return {
      'on': true,
      'level': 'full',
      'group': 'full',
      if (rule is Map) ...rule.cast<String, dynamic>(),
    };
  }

  void _setAppRule(String pkg, String key, Object value) {
    final rule = _appRule(pkg)..[key] = value;
    _change((c) => _section(c, 'apps')[pkg] = rule);
  }

  Future<void> _test() async {
    final result = await NativeBridge.driveTest();
    if (!mounted) return;
    final message = switch (result) {
      'off' => 'WhatsApp ist ausgeschaltet – deshalb passiert nichts.',
      'mute' => 'Die Testnachricht ist stumm gestellt – deshalb passiert nichts.',
      null => 'Testnachricht nicht möglich.',
      _ => 'Testnachricht gesendet.',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fahrmodus'),
        actions: [
          IconButton(
            tooltip: 'Anleitung',
            icon: const Icon(Icons.help_outline),
            onPressed: () => HelpPage.show(context, HelpTopic.drive),
          ),
        ],
      ),
      body: config == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(children: _items(config)),
    );
  }

  List<Widget> _items(Map<String, dynamic> config) {
    final audio = _section(config, 'audio');
    final overlay = _section(config, 'overlay');
    final media = (config['media'] as String?) ?? 'auto';
    final senders = _list(config, 'senders');
    final reply = _section(config, 'reply');
    final listen = _listen ??
        ((reply['listenSeconds'] as num?)?.toDouble() ?? 5).clamp(3.0, 10.0);
    final seconds =
        _seconds ?? ((overlay['seconds'] as num?)?.toDouble() ?? 10).clamp(5.0, 30.0);

    return [
      SwitchListTile(
        title: const Text('Fahrmodus'),
        subtitle: const Text('Startet, wenn dein Transmitter erkannt ist'),
        value: config['enabled'] == true,
        onChanged: (v) => _change((c) => c['enabled'] = v),
      ),
      SwitchListTile(
        title: const Text('Google Maps beim Start öffnen'),
        subtitle: const Text('Nachrichten liegen als Karte darüber'),
        value: config['openMaps'] != false,
        onChanged: (v) => _change((c) => c['openMaps'] = v),
      ),
      SwitchListTile(
        title: const Text('Bildschirm teilen'),
        subtitle: const Text(
          'Oben Maps, unten deine Nachrichten. Braucht die Bedienungshilfe.',
        ),
        value: config['split'] != false,
        onChanged: config['openMaps'] == false
            ? null
            : (v) => _change((c) => c['split'] = v),
      ),
      PermTile(
        title: 'Bedienungshilfe',
        hint: 'Einstellungen → Bedienungshilfen → „Parkplatz-Merker: App beenden“ einschalten.',
        ok: _status['accessibility'] == true,
        onFix: () => NativeBridge.openAccessibilitySettings(),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
          onPressed: _toggleTesting,
          icon: Icon(_testing ? Icons.stop : Icons.play_arrow),
          label: Text(_testing ? 'Test beenden' : 'Fahrmodus testen'),
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text(
          'Echte Nachrichten werden dann auch ohne Auto vorgelesen. '
          'Endet spätestens nach 2 Stunden.',
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: FilledButton.tonal(
          onPressed: _test,
          child: const Text('Testnachricht'),
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Text('Am besten mit geöffnetem Google Maps testen.'),
      ),
      PermTile(
        title: 'Benachrichtigungszugriff',
        hint: 'Damit die App neue Nachrichten erkennt.',
        ok: _status['notificationListener'] == true,
        onFix: () => NativeBridge.openNotificationListenerSettings(),
      ),
      PermTile(
        title: 'Über anderen Apps einblenden',
        hint: 'Damit die Karte über der Navigation erscheint.',
        ok: _status['overlayAllowed'] == true,
        onFix: () => NativeBridge.openOverlaySettings(),
      ),
      const Divider(),
      const SectionHeader('Antworten'),
      SwitchListTile(
        title: const Text('Freihändig fragen'),
        subtitle: const Text(
          'Nach dem Vorlesen „Antworten?“ fragen. Aus: nur über den Knopf „Antworten“.',
        ),
        value: reply['handsFree'] != false,
        onChanged: (v) => _change((c) => _section(c, 'reply')['handsFree'] = v),
      ),
      _DropTile(
        label: 'Senden',
        value: (reply['send'] as String?) ?? 'confirm',
        options: const {
          'confirm': 'Bestätigen',
          'countdown': '5 s zum Abbrechen',
          'direct': 'sofort',
        },
        onChanged: (v) => _change((c) => _section(c, 'reply')['send'] = v),
      ),
      ListTile(
        title: Text('Zuhörzeit für Ja/Nein: ${listen.round()} s'),
        subtitle: Slider(
          value: listen,
          min: 3,
          max: 10,
          divisions: 7,
          label: '${listen.round()} s',
          onChanged: (v) => setState(() => _listen = v),
          onChangeEnd: (v) {
            _listen = null;
            _change((c) => _section(c, 'reply')['listenSeconds'] = v.round());
          },
        ),
      ),
      PermTile(
        title: 'Mikrofon',
        hint: 'Damit du per Sprache antworten kannst.',
        ok: _microphone,
        onFix: _requestMicrophone,
      ),
      const Divider(),
      const SectionHeader('Apps'),
      if (_apps.isEmpty)
        const ListTile(title: Text('Keine bekannte Messenger-App gefunden')),
      for (final app in _apps) ..._appTiles(app['package'] ?? '', app['label'] ?? ''),
      const Divider(),
      const SectionHeader('Absender'),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text('Eine Regel für einen Absender geht vor der Regel der App.'),
      ),
      for (var i = 0; i < senders.length; i++)
        if (senders[i] is Map)
          ListTile(
            title: Text('${(senders[i] as Map)['name']}'),
            subtitle: Text(_levels[(senders[i] as Map)['level']] ?? _levels['full']!),
            trailing: IconButton(
              tooltip: 'Löschen',
              icon: const Icon(Icons.delete),
              onPressed: () => _change((c) => _list(c, 'senders').removeAt(i)),
            ),
          ),
      ListTile(
        title: const Text('Absender hinzufügen'),
        trailing: const Icon(Icons.add),
        onTap: _addSender,
      ),
      const Divider(),
      const SectionHeader('Audio-Ausgabe'),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text('Höchststufe je Ausgabe – „wie App“ begrenzt nichts.'),
      ),
      for (final (key, label) in const [
        ('headphones', 'Kopfhörer'),
        ('bluetooth', 'Bluetooth im Auto'),
        ('speaker', 'Lautsprecher'),
      ])
        _DropTile(
          label: label,
          value: (audio[key] as String?) ?? '',
          options: const {'': 'wie App', ..._levels},
          onChanged: (v) => _change((c) => _section(c, 'audio')[key] = v),
        ),
      const Divider(),
      const SectionHeader('Musik und Hörbücher'),
      _DropTile(
        label: 'Beim Vorlesen',
        value: media,
        options: const {
          'auto': 'automatisch',
          'pause': 'immer pausieren',
          'duck': 'immer leiser',
          'none': 'nichts ändern',
        },
        onChanged: (v) => _change((c) => c['media'] = v),
      ),
      if (media == 'auto') ..._pauseTiles(config),
      const Divider(),
      const SectionHeader('Karte'),
      _DropTile(
        label: 'Hochkant',
        value: (overlay['portrait'] as String?) ?? 'top',
        options: const {'top': 'oben', 'bottom': 'unten', 'bubble': 'Blase'},
        onChanged: (v) => _change((c) => _section(c, 'overlay')['portrait'] = v),
      ),
      _DropTile(
        label: 'Quer',
        value: (overlay['landscape'] as String?) ?? 'right',
        options: const {
          'left': 'links',
          'right': 'rechts',
          'top': 'oben',
          'bubble': 'Blase',
        },
        onChanged: (v) => _change((c) => _section(c, 'overlay')['landscape'] = v),
      ),
      ListTile(
        title: Text('Anzeigedauer: ${seconds.round()} s'),
        subtitle: Slider(
          value: seconds,
          min: 5,
          max: 30,
          divisions: 25,
          label: '${seconds.round()} s',
          onChanged: (v) => setState(() => _seconds = v),
          onChangeEnd: (v) {
            _seconds = null;
            _change((c) => _section(c, 'overlay')['seconds'] = v.round());
          },
        ),
      ),
      SwitchListTile(
        title: const Text('Große Schrift'),
        value: overlay['large'] == true,
        onChanged: (v) => _change((c) => _section(c, 'overlay')['large'] = v),
      ),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _appTiles(String pkg, String label) {
    final rule = _appRule(pkg);
    final on = rule['on'] == true;
    return [
      SwitchListTile(
        title: Text(label),
        value: on,
        onChanged: (v) => _setAppRule(pkg, 'on', v),
      ),
      if (on) ...[
        _DropTile(
          label: 'Einzelchats',
          value: rule['level'] as String,
          options: _levels,
          onChanged: (v) => _setAppRule(pkg, 'level', v),
        ),
        _DropTile(
          label: 'Gruppen',
          value: rule['group'] as String,
          options: _levels,
          onChanged: (v) => _setAppRule(pkg, 'group', v),
        ),
      ],
    ];
  }

  List<Widget> _pauseTiles(Map<String, dynamic> config) {
    final pause = _list(config, 'pauseApps');
    // Nicht installierte Apps bleiben gespeichert, werden aber nicht gezeigt.
    final shown = pause
        .whereType<String>()
        .where((p) => _labels.isEmpty || _labels.containsKey(p))
        .toList();
    return [
      const ListTile(
        title: Text('Diese Apps pausieren'),
        subtitle: Text('Alle anderen werden nur leiser.'),
      ),
      for (final pkg in shown)
        ListTile(
          dense: true,
          title: Text(_labels[pkg] ?? pkg),
          trailing: IconButton(
            tooltip: 'Entfernen',
            icon: const Icon(Icons.delete),
            onPressed: () => _change((c) => _list(c, 'pauseApps').remove(pkg)),
          ),
        ),
      ListTile(
        title: const Text('App hinzufügen'),
        trailing: const Icon(Icons.add),
        onTap: _addPauseApp,
      ),
    ];
  }

  Future<void> _addPauseApp() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => const AppPickerPage(returnSelection: true),
      ),
    );
    final pkg = result?['package'] as String?;
    if (pkg == null || !mounted) return;
    _change((c) {
      final list = _list(c, 'pauseApps');
      if (!list.contains(pkg)) list.add(pkg);
    });
  }

  Future<void> _addSender() async {
    final sender = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _SenderDialog(),
    );
    if (sender == null || !mounted) return;
    final name = (sender['name'] as String).toLowerCase();
    _change((c) {
      final list = _list(c, 'senders');
      list.removeWhere((s) => s is Map && '${s['name']}'.toLowerCase() == name);
      list.add(sender);
    });
  }
}

/// Zeile mit Beschriftung und Auswahlliste.
class _DropTile extends StatelessWidget {
  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  const _DropTile({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          DropdownButton<String>(
            value: options.containsKey(value) ? value : options.keys.first,
            items: [
              for (final e in options.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}

class _SenderDialog extends StatefulWidget {
  const _SenderDialog();

  @override
  State<_SenderDialog> createState() => _SenderDialogState();
}

class _SenderDialogState extends State<_SenderDialog> {
  final _name = TextEditingController();
  String _level = 'full';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Absender hinzufügen'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Name (wie in der Nachricht)',
            ),
          ),
          DropdownButton<String>(
            isExpanded: true,
            value: _level,
            items: [
              for (final e in _levels.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _level = v ?? _level),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, {'name': name, 'level': _level});
          },
          child: const Text('Hinzufügen'),
        ),
      ],
    );
  }
}
