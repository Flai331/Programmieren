import 'package:flutter/material.dart';

import '../models/models.dart';

const Color _peach = Color(0xFFfda085);
const Color _grau = Color(0xFF8a8a94);

/// „Was passiert an diesem Platz?" — die Rollenwahl eines Ort-Codes.
///
/// Dreimal gebraucht und darum einmal geschrieben: beim ersten Scan eines
/// unbekannten Codes, nachträglich in der Karte „Aufkleber und Chips" und
/// beim Anlegen eines Aufklebers auf der Aufkleber-Seite. Vorher stand die
/// Wahl zweimal da — einmal mit den erklärenden Sätzen und einmal ohne.
/// Zwei Abschriften sind zwei Gelegenheiten, eine Rolle zu vergessen, wenn
/// eine neue dazukommt.
///
/// [titel] steht über der Wahl: beim Anlegen „Was passiert an ‚Keller'?",
/// an einem Aufkleber, der schon klebt, „Wohin führt ‚ort-1a2b'?".
///
/// Die Rückgabe unterscheidet drei Dinge: ein Wert aus [ScanRoles] ist die
/// Rolle, ein **leerer Text** heißt „gewöhnlicher Ort", und **null** heißt
/// abgebrochen. Das eine ist eine Antwort, das andere keine — wer beides
/// zusammenwirft, macht aus einem Abbruch ein stilles Zurücksetzen.
Future<String?> askForRole(BuildContext context, {required String titel}) =>
    showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(titel),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'Unter jeder Wahl steht, was der Aufkleber dann tut. Ändern '
              'lässt es sich später in der Karte „Aufkleber und Chips".',
              style: TextStyle(fontSize: 12, color: _grau),
            ),
          ),
          _rollenWahl(dialog, null),
          for (final rolle in ScanRoles.all) _rollenWahl(dialog, rolle),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      ),
    );

/// Eine Zeile der Rollenwahl. `null` ist der gewöhnliche Ort; der gibt
/// einen leeren Text zurück, weil null schon „abgebrochen" heißt.
Widget _rollenWahl(BuildContext dialog, String? rolle) => SimpleDialogOption(
      onPressed: () => Navigator.of(dialog).pop(rolle ?? ''),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(iconForRole(rolle), size: 18, color: _peach),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ScanRoles.label(rolle),
                    style: const TextStyle(fontSize: 15)),
                Text(ScanRoles.hint(rolle),
                    style: const TextStyle(fontSize: 11, color: _grau)),
              ],
            ),
          ),
        ],
      ),
    );

/// Jede Rolle ihr eigenes Sinnbild. Vorher trugen alle den Thermostat —
/// am Regal wäre das schlicht falsch.
IconData iconForRole(String? rolle) => switch (rolle) {
      ScanRoles.warmer => Icons.thermostat,
      ScanRoles.melitherm => Icons.sync,
      ScanRoles.bottling => Icons.local_drink_outlined,
      ScanRoles.shelf => Icons.shelves,
      _ => Icons.place_outlined,
    };
