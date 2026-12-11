import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../services/database_service.dart';
import '../services/quick_invoice_service.dart';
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
/// Oben stehen die Kunden, bei denen zuletzt etwas abgerechnet wurde – das
/// ist abgelesen und nicht gepflegt. Darunter alle, alphabetisch. Wer viele
/// Kunden hat, sucht über das Feld darüber.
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

  /// Die Kunden der letzten Rechnungen, der jüngste zuerst.
  List<CustomerModel> _zuletzt = const [];

  final _suche = TextEditingController();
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
    _suche.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final liste = await _db.getAllCustomers()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final belege = await _db.getAllInvoices();
    if (mounted) {
      setState(() {
        _kunden = liste;
        _zuletzt = QuickInvoiceService.recentCustomers(
          invoices: belege,
          customers: liste,
        );
        _laedt = false;
      });
    }
  }

  /// Die Treffer zur Suche – Name, Postleitzahl und Ort.
  List<CustomerModel> _treffer(List<CustomerModel> aus) {
    final q = _suche.text.trim().toLowerCase();
    if (q.isEmpty) return aus;
    return aus
        .where((k) =>
            k.name.toLowerCase().contains(q) ||
            k.city.toLowerCase().contains(q) ||
            k.zipcode.contains(q))
        .toList(growable: false);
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

    // Zuletzt abgerechnet steht oben – aber nur, solange nicht gesucht wird:
    // wer tippt, sucht einen bestimmten Kunden und will eine Liste, nicht
    // zwei.
    final sucht = _suche.text.trim().isNotEmpty;
    final oben = sucht ? const <CustomerModel>[] : _zuletzt;
    final unten = _treffer(
      sucht ? _kunden : _kunden.where((k) => !oben.contains(k)).toList(),
    );

    return AlertDialog(
      title: const Text('Kunde auswählen'),
      content: SizedBox(
        width: 320,
        child: _laedt
            ? const Center(child: CircularProgressIndicator())
            : _kunden.isEmpty
                ? const Text('Noch keine Kunden vorhanden.')
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: _suche,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Suchen …',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: sucht
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () =>
                                      setState(() => _suche.clear()),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Flexible(
                        child: unten.isEmpty && oben.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Text('Kein Kunde passt dazu.'),
                              )
                            : ListView(
                                shrinkWrap: true,
                                children: [
                                  if (oben.isNotEmpty) ...[
                                    _ueberschrift('Zuletzt abgerechnet'),
                                    for (final k in oben) _zeile(k),
                                    if (unten.isNotEmpty)
                                      _ueberschrift('Alle Kunden'),
                                  ],
                                  for (final k in unten) _zeile(k),
                                ],
                              ),
                      ),
                    ],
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

  Widget _ueberschrift(String text) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Text(
          text.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w700,
            color: Color(0xFF8a8a94),
          ),
        ),
      );

  Widget _zeile(CustomerModel k) => ListTile(
        leading: const Icon(Icons.person_outline),
        title: Text(k.name),
        subtitle: Text('${k.zipcode} ${k.city}'),
        onTap: () => Navigator.of(context).pop(k),
      );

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
