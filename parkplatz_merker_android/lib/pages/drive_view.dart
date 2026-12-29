import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Fahransicht: ersetzt im Fahrmodus den Startbildschirm. Dunkel, große Schrift und Knöpfe.
class DriveView extends StatelessWidget {
  static const mapsPackage = 'com.google.android.apps.maps';

  /// Test ohne Auto: anderer Titel und „Test beenden“.
  final bool testing;

  /// Apps, die beim Einsteigen geöffnet werden.
  final List<({String package, String label})> apps;

  /// `app`, `from`, `text`, `time` – neueste zuerst.
  final List<Map<String, dynamic>> messages;

  final void Function(String package, String label) onOpenApp;
  final VoidCallback onTest;

  /// „Für diese Fahrt aus“ bzw. „Test beenden“.
  final VoidCallback onEnd;
  final VoidCallback onShowParking;
  final void Function(int index) onSpeak;
  final void Function(int index) onReply;

  const DriveView({
    super.key,
    required this.testing,
    required this.apps,
    required this.messages,
    required this.onOpenApp,
    required this.onTest,
    required this.onEnd,
    required this.onShowParking,
    required this.onSpeak,
    required this.onReply,
  });

  static String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: Brightness.dark,
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: theme,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: OrientationBuilder(
              builder: (context, orientation) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(),
                  Expanded(
                    child: orientation == Orientation.portrait
                        ? ListView(
                            padding: const EdgeInsets.all(12),
                            children: [
                              _buttons(),
                              const SizedBox(height: 16),
                              ..._messageList(theme),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: ListView(
                                  padding: const EdgeInsets.all(12),
                                  children: [_buttons()],
                                ),
                              ),
                              Expanded(
                                child: ListView(
                                  padding: const EdgeInsets.all(12),
                                  children: _messageList(theme),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    const style = TextStyle(
      color: Colors.white,
      fontSize: 26,
      fontWeight: FontWeight.bold,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              testing ? 'Fahrmodus (Test)' : 'Fahrmodus aktiv',
              style: style,
            ),
          ),
          const SizedBox(width: 12),
          Text(_time(DateTime.now()), style: style),
        ],
      ),
    );
  }

  /// Raster mit zwei Spalten.
  Widget _buttons() {
    final buttons = <(String, VoidCallback, bool)>[
      ('Google Maps', () => onOpenApp(mapsPackage, 'Google Maps'), true),
      for (final app in apps)
        (app.label, () => onOpenApp(app.package, app.label), true),
      ('Testnachricht', onTest, false),
      (testing ? 'Test beenden' : 'Für diese Fahrt aus', onEnd, false),
      ('Parkplatz anzeigen', onShowParking, false),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, onPressed, primary) in buttons)
            SizedBox(
              width: (constraints.maxWidth - 8) / 2,
              child: _button(label, onPressed, primary),
            ),
        ],
      ),
    );
  }

  Widget _button(String label, VoidCallback onPressed, bool primary) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(72),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
    final child = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    return primary
        ? FilledButton(style: style, onPressed: onPressed, child: child)
        : FilledButton.tonal(style: style, onPressed: onPressed, child: child);
  }

  List<Widget> _messageList(ThemeData theme) {
    return [
      const Text(
        'Letzte Nachrichten',
        style: TextStyle(color: Colors.white70, fontSize: 20),
      ),
      const SizedBox(height: 8),
      if (messages.isEmpty)
        const Text(
          'Noch keine Nachrichten auf dieser Fahrt.',
          style: TextStyle(color: Colors.white, fontSize: 22),
        ),
      for (var i = 0; i < messages.length; i++)
        _message(theme, i, messages[i]),
    ];
  }

  Widget _message(ThemeData theme, int index, Map<String, dynamic> message) {
    final millis = (message['time'] as num?)?.toInt() ?? 0;
    const head = TextStyle(
      color: Colors.white,
      fontSize: 20,
      fontWeight: FontWeight.bold,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSpeak(index),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${message['app']} · ${message['from']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: head,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _time(DateTime.fromMillisecondsSinceEpoch(millis)),
                        style: const TextStyle(color: Colors.white70, fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${message['text']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 20),
                  ),
                  if (message['canReply'] == true) ...[
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64),
                        textStyle: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => onReply(index),
                      icon: const Icon(Icons.mic),
                      label: const Text('Antworten'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
