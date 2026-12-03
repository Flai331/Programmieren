import 'package:flutter/material.dart';

const _muted = Color(0xFF8a8a94);

/// Eine Zeile Text abfragen. `null` heißt: abgebrochen.
///
/// [satz] steht klein unter dem Feld und sagt, was mit der Eingabe
/// passiert. [leerErlaubt] lässt ein leeres Feld als Antwort zu – dann
/// kommt ein leerer Text zurück und nicht `null`.
Future<String?> askForText(
  BuildContext context, {
  required String titel,
  required String hinweis,
  required String wert,
  required String satz,
  bool leerErlaubt = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextPrompt(
      titel: titel,
      hinweis: hinweis,
      wert: wert,
      satz: satz,
      leerErlaubt: leerErlaubt,
    ),
  );
}

/// Eigener Zustand, damit das Eingabefeld erst weggeräumt wird, wenn der
/// Dialog wirklich fort ist. Ein Controller, der gleich nach `showDialog`
/// entsorgt wird, wird während des Ausblendens noch einmal gelesen – und
/// das ist ein Fehler.
class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.titel,
    required this.hinweis,
    required this.wert,
    required this.satz,
    required this.leerErlaubt,
  });

  final String titel;
  final String hinweis;
  final String wert;
  final String satz;
  final bool leerErlaubt;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final TextEditingController _feld =
      TextEditingController(text: widget.wert);

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  void _uebernehmen() {
    final text = _feld.text.trim();
    if (text.isEmpty && !widget.leerErlaubt) return;
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titel),
      // Rollbar, weil bei großer Systemschrift sonst der erklärende Satz
      // unten abgeschnitten wird.
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _feld,
              autofocus: true,
              decoration: InputDecoration(labelText: widget.hinweis),
              onSubmitted: (_) => _uebernehmen(),
            ),
            const SizedBox(height: 10),
            Text(widget.satz,
                style: const TextStyle(fontSize: 11, color: _muted)),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Abbrechen')),
        TextButton(onPressed: _uebernehmen, child: const Text('Übernehmen')),
      ],
    );
  }
}
