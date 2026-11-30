import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/honey_service.dart';

/// Die Herkunft eines Eimers als Eingabegruppe: Chips für die Herkunft, bei
/// „Sonstiges" der freie Name, dazu der Imker mit Vorschlägen.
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

  /// Alle Eimer, aus denen die Imker-Vorschläge gerechnet werden.
  final List<HoneyBucketModel> buckets;

  /// Die eigene Imkerei. Steht bei den Vorschlägen oben: beim selbst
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
    required this.buckets,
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
          TextField(
            controller: originName,
            textCapitalization: TextCapitalization.sentences,
            decoration: _deco('Was ist das für Honig?',
                hint: 'z.B. Reste vom Abfüllen, Methonig'),
          ),
        ],
        const SizedBox(height: 10),
        TextField(
          controller: beekeeper,
          textCapitalization: TextCapitalization.words,
          decoration: _deco(
            'Imker',
            hint: origin == HoneyOrigins.bought
                ? 'von wem gekauft?'
                : 'optional',
          ),
        ),
        // Die Vorschläge ziehen beim Tippen mit, ohne dass der ganze
        // Bildschirm sich neu baut.
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: beekeeper,
          builder: (bauplatz, wert, kind) {
            final passend =
                HoneyService.beekeeperSuggestions(buckets, wert.text,
                    own: ownName);
            // Steht der Name schon genau da, ist der Chip nur noch Lärm.
            final offen = [
              for (final name in passend)
                if (name.toLowerCase() != wert.text.trim().toLowerCase()) name,
            ];
            if (offen.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final name in offen.take(5))
                    ActionChip(
                      label: Text(name, style: const TextStyle(fontSize: 11)),
                      onPressed: () {
                        beekeeper.text = name;
                        beekeeper.selection = TextSelection.collapsed(
                            offset: name.length);
                      },
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(color: muted.withAlpha(60)),
                      backgroundColor: Colors.transparent,
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
