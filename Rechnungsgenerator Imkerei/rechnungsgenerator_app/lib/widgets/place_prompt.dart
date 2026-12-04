import 'package:flutter/material.dart';

import '../models/place_name.dart';
import 'name_picker.dart';

/// Die Auswahl steckt im Dialog: wer den Lagerplatz fragt, braucht sonst
/// zwei Importe für eine Frage.
export 'name_picker.dart' show NameField, NameFields, NameListService;

const _peach = Color(0xFFfda085);

/// Ein Lagerplatz aus zwei Teilen – Ort „Keller", Platz „Regal 1".
///
/// Genauso steht es am Volk (Standort und Aufstellungsort), und beide
/// Teile kommen aus derselben Auswahl.
class PlaceChoice {
  final String? location;
  final String? position;

  const PlaceChoice({this.location, this.position});

  /// „Keller · Regal 1" – aus derselben Stelle wie der Name des Volkes.
  String get label => PlaceName.join(location, position);

  bool get isEmpty => label.isEmpty;
}

/// Nach Ort und Platz fragen.
///
/// `null` heißt abgebrochen. Ein Ergebnis ohne Ort **und** ohne Platz heißt
/// „nirgends mehr" – der Eimer steht dann nirgends. Einen Platz ohne Ort gibt
/// der Dialog nicht heraus: dafür ist „Übernehmen" gesperrt.
Future<PlaceChoice?> askForPlace(
  BuildContext context, {
  String? titel,
  String? location,
  String? position,
  NameListService? dienst,
}) {
  return showDialog<PlaceChoice>(
    context: context,
    builder: (_) => _PlacePrompt(
      titel: titel ?? 'Lagerplatz',
      location: location,
      position: position,
      dienst: dienst,
    ),
  );
}

class _PlacePrompt extends StatefulWidget {
  final String titel;
  final String? location;
  final String? position;
  final NameListService? dienst;

  const _PlacePrompt({
    required this.titel,
    required this.location,
    required this.position,
    required this.dienst,
  });

  @override
  State<_PlacePrompt> createState() => _PlacePromptState();
}

class _PlacePromptState extends State<_PlacePrompt> {
  String? _ort;
  String? _platz;

  @override
  void initState() {
    super.initState();
    _ort = widget.location;
    _platz = widget.position;
  }

  InputDecoration _deco(String label, String hinweis) => InputDecoration(
        labelText: label,
        hintText: hinweis,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        isDense: true,
      );

  /// Ein Platz steht da, ein Ort nicht.
  ///
  /// Der Platz geht mit dem Ort – das sagt schon das Feld selbst („Platz am
  /// Ort") und so hält es auch das Modell beim Eimer. Ein „Regal 1" ohne Ort
  /// ließe sich gar nicht speichern; es stillschweigend anzunehmen hieße, den
  /// Eimer am Ende nirgends stehen zu lassen.
  bool get _platzOhneOrt =>
      (_ort ?? '').trim().isEmpty && (_platz ?? '').trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NamePickerField(
            feld: NameFields.storageLocation,
            wert: _ort,
            decoration: _deco('Ort', 'z.B. Keller'),
            onChanged: (wert) => setState(() => _ort = wert),
            dienst: widget.dienst,
          ),
          const SizedBox(height: 10),
          NamePickerField(
            feld: NameFields.storageSpot,
            wert: _platz,
            decoration: _deco('Platz am Ort', 'z.B. Regal 1'),
            onChanged: (wert) => setState(() => _platz = wert),
            dienst: widget.dienst,
          ),
          if (_platzOhneOrt)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Zum Platz gehört ein Ort – sonst steht der Eimer nirgends.',
                style: TextStyle(fontSize: 12, color: Colors.redAccent),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        ElevatedButton(
          // Gesperrt, solange ein Platz ohne Ort dasteht: ein Knopf, der die
          // Eingabe stumm wegwirft, wäre schlimmer als ein gesperrter.
          onPressed: _platzOhneOrt
              ? null
              : () => Navigator.pop(
                    context,
                    PlaceChoice(location: _ort, position: _platz),
                  ),
          style: ElevatedButton.styleFrom(
              backgroundColor: _peach, foregroundColor: Colors.white),
          child: const Text('Übernehmen'),
        ),
      ],
    );
  }
}
