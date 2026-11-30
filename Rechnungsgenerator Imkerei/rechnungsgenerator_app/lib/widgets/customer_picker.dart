import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/database_service.dart';

/// „Kunde auswählen" – der Dialog aus dem Adressbuch.
///
/// Stand bisher privat im Rechnungs-Editor. Der Merkzettel braucht genau
/// dieselbe Auswahl: ein zweiter Dialog mit derselben Aufgabe würde sich
/// anders verhalten, sobald einer von beiden angefasst wird.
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final liste = await _db.getAllCustomers();
    if (mounted) setState(() {
      _kunden = liste;
      _laedt = false;
    });
  }

  @override
  Widget build(BuildContext context) {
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
      ],
    );
  }
}
