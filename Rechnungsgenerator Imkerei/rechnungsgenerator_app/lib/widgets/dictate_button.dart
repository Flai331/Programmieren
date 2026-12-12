import 'package:flutter/material.dart';

import '../services/speech_service.dart';

/// „Diktieren" – ein Knopf unter einem Freitextfeld.
///
/// Der Grund steht in der Idee: *Eingeben, ohne das Handy allzu dreckig zu
/// machen.* An klebrigen Händen ist jeder Tastendruck einer zu viel.
///
/// Warum ein eigener Knopf **unter** dem Feld und kein Mikrofon **im** Feld:
/// Ein Symbol im Rahmen ist ein kleines Ziel, und wer es treffen will,
/// braucht genau das, was hier fehlt — einen sauberen Fingernagel. Der Knopf
/// trägt darum auch das Wort, nicht nur das Bild.
///
/// **Der Knopf ist nicht da, wenn er nichts tun kann.** Gibt es auf dem Handy
/// keine Spracheingabe, steht hier nichts — kein Knopf ist besser als einer,
/// der nicht geht.
///
/// Diktiertes wird **angehängt**, nicht ersetzt: Wer schon getippt hat und
/// dann weiterspricht, verliert sein Getipptes nicht. Siehe
/// [SpeechService.append].
class DictateButton extends StatefulWidget {
  const DictateButton({
    super.key,
    required this.controller,
    required this.prompt,
    this.accent = const Color(0xFFfda085),
    this.onChanged,
  });

  /// Das Feld, in das gesprochen wird.
  final TextEditingController controller;

  /// Wofür gesprochen wird („Notiz zur Maßnahme"). Steht im Diktat-Fenster,
  /// damit nicht ins falsche Feld gesprochen wird.
  final String prompt;

  final Color accent;

  /// Wird gerufen, nachdem Text angekommen ist — für Bildschirme, die auf
  /// Änderungen reagieren (Entwurf merken, Knopf freigeben).
  final VoidCallback? onChanged;

  @override
  State<DictateButton> createState() => _DictateButtonState();
}

class _DictateButtonState extends State<DictateButton> {
  late final Future<bool> _vorhanden = SpeechService.available();
  bool _laeuft = false;

  Future<void> _diktieren() async {
    if (_laeuft) return;
    setState(() => _laeuft = true);

    final ergebnis = await SpeechService.listen(prompt: widget.prompt);

    if (!mounted) return;
    setState(() => _laeuft = false);

    final gesprochen = ergebnis.spoken;
    if (gesprochen != null) {
      final neu = SpeechService.append(widget.controller.text, gesprochen);
      widget.controller.text = neu;
      // Der Zeiger ans Ende: Wer weiterdiktiert oder nachtippt, soll dort
      // weitermachen, wo der Satz aufhört.
      widget.controller.selection =
          TextSelection.collapsed(offset: neu.length);
      widget.onChanged?.call();
      return;
    }

    final satz = SpeechService.failureMessage(ergebnis.outcome);
    if (satz == null) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(satz)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _vorhanden,
      builder: (ctx, snap) {
        if (snap.data != true) return const SizedBox.shrink();

        return Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              onPressed: _laeuft ? null : _diktieren,
              icon: _laeuft
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.mic, size: 18),
              label: const Text('Diktieren'),
              style: OutlinedButton.styleFrom(
                foregroundColor: widget.accent,
                side: BorderSide(color: widget.accent.withValues(alpha: 0.6)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        );
      },
    );
  }
}
