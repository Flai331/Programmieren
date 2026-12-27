import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart'
    show SharePlus, ShareParams, XFile;

import '../models/company_model.dart';
import '../models/hive_model.dart';
import '../models/move_log.dart';
import '../services/database_service.dart';
import '../services/pdf_travel_log_service.dart';
import '../services/personalization_service.dart';
import '../utils/app_utils.dart';
import '../widgets/dialog_fields.dart';
import 'hive_edit_screen.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);

/// Das Wanderbuch: welches Volk wann von wo nach wo gefahren ist.
///
/// **Nichts davon ist zusätzlich gespeichert.** Jeder Umzug steht als
/// Maßnahme am Volk, mit dem Platz, von dem er wegführte. Wohin er ging,
/// ist die Herkunft des nächsten Umzugs — beim letzten der Platz, an dem
/// das Volk heute steht. Siehe [MoveLog].
class TravelLogScreen extends StatefulWidget {
  const TravelLogScreen({super.key});

  @override
  State<TravelLogScreen> createState() => _TravelLogScreenState();
}

class _TravelLogScreenState extends State<TravelLogScreen> {
  final DatabaseService _db = DatabaseService();

  List<MoveEntry> _alle = const [];
  CompanyModel? _firma;
  String _kopfzeile = '';
  bool _laedt = true;
  bool _druckt = false;

  /// `null` heißt „alle Jahre" bzw. „alle Stände".
  int? _jahr;
  String? _stand;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final voelker = await _db.getAllHives();
    final massnahmen = await _db.getAllHiveActions();
    final firmen = await _db.getAllCompanies();
    // Die Einstellungen können noch nicht geladen sein, wenn dieser
    // Bildschirm aus einer Verknüpfung heraus der erste ist.
    final einstellungen = PersonalizationService();
    if (!einstellungen.isLoaded) await einstellungen.load();
    final kopf = einstellungen.text(AppTexts.travelLogHeader, '').trim();

    if (!mounted) return;
    setState(() {
      _alle = MoveLog.forAll(hives: voelker, actions: massnahmen);
      _firma = firmen.isEmpty ? null : firmen.first;
      _kopfzeile = kopf;
      _laedt = false;
    });
  }

  /// Die Umzüge, die nach den gewählten Filtern übrig bleiben.
  List<MoveEntry> get _gefiltert => [
        for (final e in _alle)
          if ((_jahr == null || e.date.year == _jahr) &&
              (_stand == null || e.touches(_stand!)))
            e,
      ];

  /// Wonach gefiltert wurde – für den Kopf des Ausdrucks.
  String get _filterText {
    final teile = <String>[];
    if (_jahr != null) teile.add('$_jahr');
    if (_stand != null) teile.add(_stand!);
    return teile.join(' · ');
  }

  Future<void> _drucken() async {
    if (_druckt) return;
    setState(() => _druckt = true);
    try {
      final doc = await PdfTravelLogService().build(
        entries: _gefiltert,
        company: _firma,
        header: _kopfzeile,
        filter: _filterText,
      );
      final bytes = await doc.save();
      final tmp = await getTemporaryDirectory();
      final datei = File('${tmp.path}/Wanderbuch.pdf');
      await datei.writeAsBytes(bytes);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(datei.path, mimeType: 'application/pdf')],
        subject: 'Wanderbuch',
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF-Fehler: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _druckt = false);
    }
  }

  /// Die Zeile, die im Kopf des Ausdrucks steht – vom Imker selbst getippt.
  Future<void> _kopfzeileAendern() async {
    final feld = TextEditingController(text: _kopfzeile);
    final neu = await showFieldDialog<String>(
      context: context,
      fields: [feld],
      builder: (ctx) => AlertDialog(
        backgroundColor: _card,
        title: const Text('Zeile im Kopf des Ausdrucks'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Was außer Name und Anschrift oben auf dem Blatt stehen soll '
              '– zum Beispiel eine Registriernummer. Die App denkt sich '
              'hier nichts aus.',
              style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: feld,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Zeile im Kopf',
                hintText: 'z. B. Registriernummer …',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, feld.text.trim()),
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
    if (neu == null) return;
    await PersonalizationService().setText(AppTexts.travelLogHeader, neu);
    if (!mounted) return;
    setState(() => _kopfzeile = neu);
  }

  @override
  Widget build(BuildContext context) {
    final zeilen = _gefiltert;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wanderbuch'),
        actions: [
          IconButton(
            tooltip: 'Zeile im Kopf des Ausdrucks',
            onPressed: _kopfzeileAendern,
            icon: const Icon(Icons.edit_note),
          ),
          IconButton(
            tooltip: 'Als PDF',
            onPressed: _druckt ? null : _drucken,
            icon: _druckt
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: _laedt
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _filterLeisten(),
                const SizedBox(height: 12),
                if (zeilen.isEmpty)
                  Text(
                    _alle.isEmpty
                        ? 'Noch kein Umzug eingetragen. Völker umsetzen geht '
                            'in der Völkerliste oder am Volk selbst – jeder '
                            'Umzug steht danach hier.'
                        : 'Kein Umzug, auf den die Auswahl passt.',
                    style: const TextStyle(
                        fontSize: 13, color: _muted, height: 1.45),
                  )
                else ...[
                  Text(
                    zeilen.length == 1
                        ? '1 Umzug'
                        : '${zeilen.length} Umzüge',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                  const SizedBox(height: 8),
                  for (final e in zeilen) _zeile(e),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Wohin ein Umzug ging, liest die App aus dem nächsten '
                  'Umzug desselben Volkes – beim letzten aus dem Platz, an '
                  'dem es heute steht. Umzüge aus der Zeit vor dem '
                  'Wanderbuch haben ihre Herkunft nur als Notiz am Volk; '
                  'bei ihnen steht dort ein Fragezeichen. Gelöschte Völker '
                  'stehen nicht mehr im Buch.',
                  style: TextStyle(
                      fontSize: 11, color: _muted, height: 1.35),
                ),
              ],
            ),
    );
  }

  Widget _filterLeisten() {
    final jahre = MoveLog.years(_alle);
    final staende = MoveLog.apiaries(_alle);
    if (jahre.isEmpty && staende.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (jahre.length > 1) ...[
          const Text('Jahr',
              style: TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              _chip('Alle', _jahr == null, () => setState(() => _jahr = null)),
              for (final j in jahre)
                _chip('$j', _jahr == j, () => setState(() => _jahr = j)),
            ],
          ),
        ],
        if (staende.length > 1) ...[
          const SizedBox(height: 10),
          const Text('Stand',
              style: TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip('Alle', _stand == null,
                  () => setState(() => _stand = null)),
              for (final s in staende)
                _chip(s, _stand == s, () => setState(() => _stand = s)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _chip(String text, bool aktiv, VoidCallback tippen) => ChoiceChip(
        label: Text(text, style: const TextStyle(fontSize: 12)),
        selected: aktiv,
        onSelected: (_) => tippen(),
      );

  Widget _zeile(MoveEntry e) => InkWell(
        onTap: () => _volkOeffnen(e.hive),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e.hive.displayLabel,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(AppUtils.formatDate(e.date),
                      style: const TextStyle(fontSize: 11, color: _muted)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.swap_horiz, size: 15, color: _peach),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(e.label,
                        style: const TextStyle(fontSize: 12, height: 1.35)),
                  ),
                ],
              ),
              if (e.note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(e.note,
                    style: const TextStyle(fontSize: 11, color: _muted)),
              ],
            ],
          ),
        ),
      );

  Future<void> _volkOeffnen(HiveModel volk) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HiveEditScreen(hiveId: volk.id)),
    );
    if (!mounted) return;
    setState(() => _laedt = true);
    await _laden();
  }
}
