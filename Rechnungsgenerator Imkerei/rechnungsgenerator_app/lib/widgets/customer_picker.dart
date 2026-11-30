import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../utils/feedback_service.dart';

/// „Kunde auswählen" – der Dialog aus dem Adressbuch.
///
/// Stand bisher privat im Rechnungs-Editor. Der Merkzettel braucht genau
/// dieselbe Auswahl: ein zweiter Dialog mit derselben Aufgabe würde sich
/// anders verhalten, sobald einer von beiden angefasst wird.
///
/// Wer hier nicht dabei ist, lässt sich auf der Stelle anlegen – Name, PLZ,
/// Ort. Ohne das ist der Dialog für einen neuen Kunden eine Sackgasse: man
/// müsste die halb gefüllte Maske verlassen, den Kunden im Adressbuch
/// anlegen und von vorn anfangen. Die vollen Stammdaten (Straße, Telefon,
/// E-Mail) pflegt man weiter im Adressbuch.
///
/// Gibt den gewählten [CustomerModel] zurück, oder `null` bei Abbruch:
///
/// ```dart
/// final kunde = await showDialog<CustomerModel>(
///   context: context, builder: (_) => const CustomerPicker());
/// ```
class CustomerPicker extends StatefulWidget {
  const CustomerPicker({super.key});

  @override
  State<CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<CustomerPicker> {
  final _db = DatabaseService();
  List<CustomerModel> _kunden = const [];
  bool _laedt = true;

  /// `true` zeigt statt der Liste das kleine Formular für einen neuen Kunden.
  bool _neu = false;
  bool _speichert = false;

  final _name = TextEditingController();
  final _plz = TextEditingController();
  final _ort = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _plz.dispose();
    _ort.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final liste = await _db.getAllCustomers();
    if (mounted) {
      setState(() {
        _kunden = liste;
        _laedt = false;
      });
    }
  }

  /// Den neuen Kunden anlegen und gleich zurückgeben.
  ///
  /// Die Kundennummer vergibt [DatabaseService.insertCustomer] selbst, und
  /// die Straße bleibt leer: für eine Bestellung reicht, wer es ist und wo
  /// er sitzt.
  Future<void> _anlegen() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wie heißt der Kunde?')),
      );
      return;
    }
    setState(() => _speichert = true);
    final kunde = CustomerModel(
      id: const Uuid().v4(),
      name: name,
      street: '',
      zipcode: _plz.text.trim(),
      city: _ort.text.trim(),
      createdAt: DateTime.now(),
    );
    try {
      await _db.insertCustomer(kunde);
      FeedbackService.logUserAction('Kunde aus der Auswahl angelegt');
      if (mounted) Navigator.of(context).pop(kunde);
    } catch (e) {
      FeedbackService.logError(e.toString(), context: 'CustomerPicker._anlegen');
      if (!mounted) return;
      setState(() => _speichert = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_neu) return _formular(context);

    return AlertDialog(
      title: const Text('Kunde auswählen'),
      content: SizedBox(
        width: 320,
        child: _laedt
            ? const Center(child: CircularProgressIndicator())
            : _kunden.isEmpty
                ? const Text('Noch keine Kunden vorhanden.')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: _kunden.length,
                    itemBuilder: (_, i) {
                      final k = _kunden[i];
                      return ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: Text(k.name),
                        subtitle: Text('${k.zipcode} ${k.city}'),
                        onTap: () => Navigator.of(context).pop(k),
                      );
                    },
                  ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Abbrechen'),
        ),
        TextButton(
          onPressed: () => setState(() => _neu = true),
          child: const Text('Neuer Kunde'),
        ),
      ],
    );
  }

  Widget _formular(BuildContext context) {
    return AlertDialog(
      title: const Text('Neuer Kunde'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'z.B. Hofladen Meyer',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: _plz,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'PLZ'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _ort,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Ort'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Straße, Telefon und E-Mail trägst du später im Adressbuch '
              'nach – für die Bestellung braucht es sie nicht.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _speichert ? null : () => setState(() => _neu = false),
          child: const Text('Zurück'),
        ),
        ElevatedButton(
          onPressed: _speichert ? null : _anlegen,
          child: Text(_speichert ? 'Legt an …' : 'Anlegen'),
        ),
      ],
    );
  }
}
