import 'package:flutter/material.dart';

/// Nachrichten der Fahrt. Passt in eine halbe Bildschirmhoehe bzw. -breite (Splitscreen).
class DriveView extends StatelessWidget {
  final bool testing;

  /// Neueste zuerst: `app`, `from`, `text`, `time`, `canReply`.
  final List<Map<String, dynamic>> messages;
  final VoidCallback onTest;
  final VoidCallback onEnd;
  final VoidCallback onShowParking;
  final VoidCallback onOpenMaps;
  final void Function(int index) onSpeak;
  final void Function(int index) onReply;

  const DriveView({
    super.key,
    required this.testing,
    required this.messages,
    required this.onTest,
    required this.onEnd,
    required this.onShowParking,
    required this.onOpenMaps,
    required this.onSpeak,
    required this.onReply,
  });

  static const _card = Color(0xFF1B222D);
  static const _soft = Color(0xFF9FB0C8);
  static const _blue = Color(0xFF2F4BD6);

  String _clock(Object? millis) {
    if (millis is! num) return '';
    final t = DateTime.fromMillisecondsSinceEpoch(millis.toInt());
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}';
  }

  Widget _message(int i) {
    final m = messages[i];
    final newest = i == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => onSpeak(i),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${m['from']} · ${m['app']}  ${_clock(m['time'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _soft, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  '${m['text']}',
                  maxLines: newest ? 3 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: newest ? 19 : 16,
                  ),
                ),
                if (newest && m['canReply'] == true) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _blue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(56),
                    ),
                    onPressed: () => onReply(i),
                    child: const Text('Antworten', style: TextStyle(fontSize: 20)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F141B),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      testing ? 'Fahrmodus-Test' : 'Fahrmodus',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _soft, fontSize: 16),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Google Maps',
                    color: Colors.white,
                    icon: const Icon(Icons.map_outlined),
                    onPressed: onOpenMaps,
                  ),
                  PopupMenuButton<VoidCallback>(
                    iconColor: Colors.white,
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: onShowParking, child: const Text('Parkplatz anzeigen')),
                      if (testing)
                        PopupMenuItem(value: onTest, child: const Text('Testnachricht')),
                      PopupMenuItem(
                        value: onEnd,
                        child: Text(testing ? 'Test beenden' : 'Für diese Fahrt aus'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                children: [
                  if (messages.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Noch keine Nachrichten auf dieser Fahrt.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _soft, fontSize: 16),
                      ),
                    ),
                  for (var i = 0; i < messages.length; i++) _message(i),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
