import 'package:flutter/material.dart';

import '../models/models.dart';
import 'name_picker.dart';

/// Die Herkunft eines Eimers als Eingabegruppe: Chips für die Herkunft, bei
/// „Sonstiges" der freie Name, dazu der Imker aus der Auswahl.
///
/// Zweimal gebraucht – beim Anlegen und im Blatt „Stammdaten ändern" – und
/// darum einmal geschrieben: zwei Abschriften derselben Felder laufen
/// auseinander, und dann heißt dasselbe Feld an zwei Stellen anders.
class OriginFields extends StatelessWidget {
  /// Die gewählte Herkunft, ein Schlüssel aus [HoneyOrigins].
  final String origin;

  final ValueChanged<String> onOriginChanged;

  /// Der freie Name – nur bei „Sonstiges" sichtbar.
  final TextEditingController originName;

  final TextEditingController beekeeper;

  /// Die eigene Imkerei. Steht mit in der Auswahl: beim selbst
  /// geschleuderten Honig ist der Imker die eigene Imkerei, und die soll
  /// man nicht tippen müssen.
  final String? ownName;

  final Color accent;
  final Color muted;

  const OriginFields({
    super.key,
    required this.origin,
    required this.onOriginChanged,
    required this.originName,
    required this.beekeeper,
    this.ownName,
    required this.accent,
    required this.muted,
  });

  InputDecoration _deco(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      );

  /// Ein Feld, das seinen Wert im Regler hält: Der Bildschirm baut sich
  /// nicht neu, der Regler verständigt nur dieses eine Feld.
  Widget _auswahl(
    TextEditingController regler,
    NameField feld,
    InputDecoration deko,
  ) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: regler,
      builder: (_, wert, _) => NamePickerField(
        feld: feld,
        wert: wert.text,
        decoration: deko,
        onChanged: (gewaehlt) => regler.text = gewaehlt ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final h in HoneyOrigins.all)
              ChoiceChip(
                label: Text(HoneyOrigins.labelOf(h),
                    style: const TextStyle(fontSize: 11)),
                selected: origin == h,
                onSelected: (_) => onOriginChanged(h),
                selectedColor: accent,
                labelStyle: TextStyle(
                  color: origin == h ? Colors.white : null,
                  fontWeight: origin == h ? FontWeight.w600 : null,
                ),
              ),
          ],
        ),
        if (origin == HoneyOrigins.other) ...[
          const SizedBox(height: 10),
          _auswahl(
            originName,
            NameFields.originName,
            _deco('Was ist das für Honig?',
                hint: 'z.B. Reste vom Abfüllen, Methonig'),
          ),
        ],
        const SizedBox(height: 10),
        _auswahl(
          beekeeper,
          NameFields.beekeeper.withSuggestions([ownName]),
          _deco(
            'Imker',
            hint: origin == HoneyOrigins.bought
                ? 'von wem gekauft?'
                : 'optional',
          ),
        ),
      ],
    );
  }
}
