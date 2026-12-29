import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const channel = MethodChannel('vorleser');

void main() => runApp(const VorleserApp());

class VorleserApp extends StatelessWidget {
  const VorleserApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Vorleser',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0B6E5A),
        primary: const Color(0xFF0B6E5A),
      ),
    ),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Map<String, bool> status = {};
  String log = '';

  static const permissions = [
    (
      'notifications',
      'Benachrichtigungen erlauben',
      'Damit der Dienst sich mit seiner Benachrichtigung zeigen kann.',
    ),
    ('microphone', 'Mikrofon', 'Für deine Sprachbefehle nach dem Tipp.'),
    ('bluetooth', 'Bluetooth', 'Für das Mikrofon in den Buds.'),
    (
      'listener',
      'Benachrichtigungszugriff',
      'Damit eine neue Nachricht den Test auslösen kann. Ihr Inhalt wird nicht '
          'gelesen. Ist der Schalter grau: unten auf „App-Info“, dann oben rechts '
          'im Menü „Eingeschränkte Einstellungen zulassen“.',
    ),
    (
      'battery',
      'Akku-Optimierung aus',
      'Damit die App auch bei gesperrtem Handy starten darf.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final values = await channel.invokeMapMethod<String, bool>('status');
    final text = await channel.invokeMethod<String>('log');
    if (!mounted) return;
    setState(() {
      status = values ?? {};
      log = text ?? '';
    });
  }

  bool flag(String key) => status[key] ?? false;

  /// Führt eine Aktion aus und liest danach den Stand neu.
  Future<void> call(String method, [Object? arguments]) async {
    await channel.invokeMethod<void>(method, arguments);
    await refresh();
    // Der Dienst startet und endet erst kurz danach.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (mounted) await refresh();
  }

  void say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Widget title(String text) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );

  Widget toggle(String key, String label, String hint) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(hint),
    value: flag(key),
    onChanged: (value) => call('set', {'key': key, 'value': value}),
  );

  Widget testButton(String label, int seconds) => FilledButton(
    onPressed: () {
      if (flag('permanent') && !flag('service')) {
        say('Starte zuerst den Dauerdienst.');
        return;
      }
      call('testRun', seconds);
      say('Test läuft in $label. Sperr jetzt das Handy.');
    },
    child: Text('Testlauf in $label'),
  );

  @override
  Widget build(BuildContext context) {
    final permanent = flag('permanent');
    return Scaffold(
      appBar: AppBar(title: const Text('Vorleser – Prototyp')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title('1. Berechtigungen'),
            for (final (key, label, hint) in permissions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  flag(key) ? Icons.check_circle : Icons.circle_outlined,
                  color: flag(key)
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                title: Text(label),
                subtitle: Text(hint),
                trailing: flag(key)
                    ? null
                    : TextButton(
                        onPressed: () => call('request', key),
                        child: const Text('Erlauben'),
                      ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => call('request', 'appInfo'),
                child: const Text('App-Info öffnen'),
              ),
            ),
            title('2. Einstellungen'),
            toggle(
              'permanent',
              'Mit Dauerdienst',
              permanent
                  ? 'Ein Dienst läuft dauerhaft mit Benachrichtigung.'
                  : 'Der Dienst startet erst beim Auslöser.',
            ),
            toggle(
              'pauseMusic',
              'Musik pausieren',
              flag('pauseMusic')
                  ? 'Musik hält während des Tests an.'
                  : 'Musik wird nur leiser.',
            ),
            toggle(
              'budMic',
              'Mikrofon im Bud',
              flag('budMic')
                  ? 'Gesprochen wird in die Buds.'
                  : 'Gesprochen wird ins Handy.',
            ),
            if (permanent) ...[
              Text(
                flag('service')
                    ? 'Dauerdienst läuft.'
                    : 'Dauerdienst ist aus. Starte ihn vor dem Test.',
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () =>
                    call(flag('service') ? 'stopService' : 'startService'),
                child: Text(
                  flag('service')
                      ? 'Dauerdienst beenden'
                      : 'Dauerdienst starten',
                ),
              ),
            ],
            title('3. Testen'),
            testButton('20 s', 20),
            const SizedBox(height: 8),
            testButton('10 min', 600),
            toggle(
              'armed',
              'Bei nächster echter Nachricht testen',
              'Löst einmal aus, dann geht der Schalter aus.',
            ),
            title('So testest du'),
            const Text(
              'Buds einsetzen. Nach der Ansage tippst du einmal auf einen Bud, '
              'wartest auf den Piepton und sagst „antworten“, „nochmal“ oder '
              '„weiter“. Vor jedem weiteren Sprechen tippst du wieder. Es wird '
              'nie etwas verschickt.\n\n'
              '1) Dauerdienst an und starten, Testlauf 20 s, Handy sperren.\n'
              '2) Dasselbe mit laufendem Spotify.\n'
              '3) Ohne Dauerdienst.\n'
              '4) 10-Minuten-Test ohne Ladekabel.\n\n'
              'Danach unten „Protokoll kopieren“.',
            ),
            title('4. Protokoll'),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: () async {
                    await refresh();
                    await Clipboard.setData(ClipboardData(text: log));
                    if (mounted) say('Protokoll kopiert.');
                  },
                  child: const Text('Protokoll kopieren'),
                ),
                OutlinedButton(
                  onPressed: refresh,
                  child: const Text('Aktualisieren'),
                ),
                TextButton(
                  onPressed: () => call('clearLog'),
                  child: const Text('Leeren'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              log,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
