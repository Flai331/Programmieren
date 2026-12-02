import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart' show PdfPreview;
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams, XFile;

import '../models/models.dart';
import '../services/file_picking.dart';
import '../services/file_service.dart';
import '../services/print_service.dart';
import '../utils/app_utils.dart';
import '../utils/file_storage.dart';

const _peach = Color(0xFFfda085);
const _muted = Color(0xFF8a8a94);

/// Die Ablage: Dateien, die der Imker selbst hinterlegt hat.
///
/// Seine Worte: „Ich will Dateien wie Druckvorlagen und sonstiges in der
/// App hinterlegen können und auch aus der App direkt drucken." Hier liegt
/// beides zusammen — die Mappen, die Dateien und der Weg zum Drucker.
///
/// Was nicht druckbar ist, bekommt **keinen** Drucken-Knopf, sondern den
/// Satz aus [PrintService.whyNot] und den Weg, der bleibt. Ein Knopf, der
/// bei jeder zweiten Datei nichts tut, ist schlimmer als keiner.
class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key});

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  final _ablage = FileService();
  final _auswahl = const FilePicking();

  List<StoredFileModel> _alle = const [];
  String? _mappe;
  bool _laden = true;

  @override
  void initState() {
    super.initState();
    _lade();
  }

  Future<void> _lade() async {
    final dateien = await _ablage.loadAll();
    if (!mounted) return;
    setState(() {
      _alle = dateien;
      // Eine Mappe, in der nichts mehr liegt, ist kein Filter mehr: Sonst
      // steht der Bildschirm nach dem Löschen leer da, ohne dass man
      // sieht, warum.
      if (_mappe != null && !FileService.folders(dateien).contains(_mappe)) {
        _mappe = null;
      }
      _laden = false;
    });
  }

  void _snack(String text, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: err ? Colors.red : null,
    ));
  }

  List<StoredFileModel> get _sichtbar => FileService.inFolder(_alle, _mappe);

  // ── Hinterlegen ───────────────────────────────────────────────

  Future<void> _hinterlegen() async {
    List<PickedFile> gewaehlt;
    try {
      gewaehlt = await _auswahl.pick();
    } on FileInputException catch (fehler) {
      _snack(fehler.message, err: true);
      return;
    }
    // Abbrechen ist kein Fehler und keine Meldung.
    if (gewaehlt.isEmpty || !mounted) return;

    final angaben = await showModalBottomSheet<_Angaben>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _MappenBlatt(
        titel: gewaehlt.length == 1
            ? gewaehlt.single.name
            : '${gewaehlt.length} Dateien',
        mappen: FileService.folderChoices(_alle),
        mitNotiz: true,
      ),
    );
    if (angaben == null || !mounted) return;

    var gelegt = 0;
    for (final datei in gewaehlt) {
      try {
        await _ablage.add(datei, folder: angaben.mappe, note: angaben.notiz);
        gelegt++;
      } on FileInputException catch (fehler) {
        _snack('${datei.name}: ${fehler.message}', err: true);
      } catch (fehler) {
        _snack('${datei.name}: $fehler', err: true);
      }
    }
    await _lade();
    if (gelegt > 0) {
      _snack(gelegt == 1
          ? '✓ In „${angaben.mappe}" hinterlegt'
          : '✓ $gelegt Dateien in „${angaben.mappe}" hinterlegt');
    }
  }

  // ── Drucken, teilen, ansehen ──────────────────────────────────

  Future<Uint8List?> _bytes(StoredFileModel datei) async {
    final inhalt = await FileStorage.read(datei.fileName);
    if (inhalt == null) {
      _snack(
          'Die Datei ist nicht mehr da. Kopien liegen nur in der App – eine '
          'Neuinstallation nimmt sie mit.',
          err: true);
    }
    return inhalt;
  }

  Future<void> _drucken(StoredFileModel datei) async {
    final inhalt = await _bytes(datei);
    if (inhalt == null) return;
    try {
      if (PrintService.kindOf(datei.name) == Printable.pdf) {
        await PrintService().printPdfBytes(inhalt, name: datei.name);
      } else {
        await PrintService().printImageBytes(inhalt, name: datei.name);
      }
    } catch (fehler) {
      _snack('Drucken ging nicht: $fehler', err: true);
    }
  }

  Future<void> _teilen(StoredFileModel datei) async {
    try {
      final pfad = await FileStorage.resolve(datei.fileName);
      if (!await File(pfad).exists()) {
        await _bytes(datei);
        return;
      }
      await SharePlus.instance.share(ShareParams(
        // Mit dem Anzeigenamen, nicht mit der UUID: Was in der anderen App
        // ankommt, soll heißen wie das, was hier steht.
        files: [XFile(pfad, name: datei.name, mimeType: datei.mime)],
        subject: datei.name,
      ));
    } catch (fehler) {
      _snack('Weitergeben ging nicht: $fehler', err: true);
    }
  }

  Future<void> _ansehen(StoredFileModel datei) async {
    switch (PrintService.kindOf(datei.name)) {
      case Printable.pdf:
        final inhalt = await _bytes(datei);
        if (inhalt == null || !mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => _PdfAnsicht(datei: datei, bytes: inhalt),
        ));
      case Printable.image:
        final pfad = await FileStorage.resolve(datei.fileName);
        if (!await File(pfad).exists()) {
          await _bytes(datei);
          return;
        }
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => _BildAnsicht(datei: datei, pfad: pfad),
        ));
      case Printable.none:
        // Anzeigen kann die App sie nicht. Statt eines leeren Blatts geht
        // sie an eine App, die mehr kann.
        await _teilen(datei);
    }
  }

  // ── Ändern ────────────────────────────────────────────────────

  Future<void> _umbenennen(StoredFileModel datei) async {
    final name = await _textFrage(
      titel: 'Datei umbenennen',
      hinweis: 'Name',
      wert: datei.name,
      satz: 'Die Endung bleibt dran: Nach ihr entscheidet sich, ob die '
          'Datei gedruckt werden kann.',
    );
    if (name == null) return;
    try {
      await _ablage.rename(datei, name);
      await _lade();
    } on FileInputException catch (fehler) {
      _snack(fehler.message, err: true);
    }
  }

  Future<void> _verschieben(StoredFileModel datei) async {
    final angaben = await showModalBottomSheet<_Angaben>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _MappenBlatt(
        titel: datei.name,
        mappen: FileService.folderChoices(_alle),
        mappe: datei.folder,
        mitNotiz: false,
      ),
    );
    if (angaben == null) return;
    await _ablage.move(datei, angaben.mappe);
    await _lade();
  }

  Future<void> _notiz(StoredFileModel datei) async {
    final notiz = await _textFrage(
      titel: 'Notiz',
      hinweis: 'Notiz',
      wert: datei.note ?? '',
      satz: 'Das, was in einem Jahr die Frage beantwortet, warum diese '
          'Datei hier liegt. Leer heißt: keine.',
      leerErlaubt: true,
    );
    if (notiz == null) return;
    await _ablage.setNote(datei, notiz);
    await _lade();
  }

  Future<void> _loeschen(StoredFileModel datei) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Datei löschen'),
        content: Text('„${datei.name}" ist danach weg. Das Original bei '
            'dir bleibt, wo es ist.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Löschen',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ja != true) return;
    await _ablage.delete(datei);
    await _lade();
    _snack('Datei gelöscht');
  }

  /// Eine Zeile Text abfragen. `null` heißt: abgebrochen.
  ///
  /// Das Eingabefeld gehört dem Dialog selbst (`_TextFrage`). Ein
  /// Controller, der hier gleich nach `showDialog` entsorgt wird, wird
  /// während des Ausblendens noch einmal gelesen – und das ist ein
  /// Fehler.
  Future<String?> _textFrage({
    required String titel,
    required String hinweis,
    required String wert,
    required String satz,
    bool leerErlaubt = false,
  }) {
    return showDialog<String>(
      context: context,
      builder: (dialog) => _TextFrage(
        titel: titel,
        hinweis: hinweis,
        wert: wert,
        satz: satz,
        leerErlaubt: leerErlaubt,
      ),
    );
  }

  // ── Bildschirm ────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dateien')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _hinterlegen,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Datei'),
      ),
      body: _laden
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _lade,
              child: _alle.isEmpty ? _leer() : _liste(),
            ),
    );
  }

  Widget _leer() => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 60),
          const Icon(Icons.folder_open_outlined, size: 56, color: _muted),
          const SizedBox(height: 16),
          const Text('Noch nichts hinterlegt.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          const Text(
            'Druckvorlagen, Bescheinigungen, was sonst aufbewahrt werden '
            'soll. Die Datei wird kopiert – das Original bleibt, wo es '
            'ist. Die Kopie liegt in der App: Kein anderes Programm kommt '
            'an sie, und eine Neuinstallation nimmt sie mit.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
          ),
          const SizedBox(height: 20),
          Center(
            child: ElevatedButton.icon(
              onPressed: _hinterlegen,
              icon: const Icon(Icons.add),
              label: const Text('Erste Datei hinterlegen'),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _peach, foregroundColor: Colors.white),
            ),
          ),
        ],
      );

  Widget _liste() {
    final mappen = FileService.folders(_alle);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
      children: [
        if (mappen.length > 1) _mappenZeile(mappen),
        for (final datei in _sichtbar) _karte(datei),
      ],
    );
  }

  Widget _mappenZeile(List<String> mappen) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            ChoiceChip(
              label: Text('Alle (${_alle.length})'),
              selected: _mappe == null,
              onSelected: (_) => setState(() => _mappe = null),
            ),
            for (final mappe in mappen)
              ChoiceChip(
                label: Text(mappe),
                selected: _mappe == mappe,
                onSelected: (_) => setState(() => _mappe = mappe),
              ),
          ],
        ),
      );

  Widget _karte(StoredFileModel datei) {
    final art = PrintService.kindOf(datei.name);
    final grund = PrintService.whyNot(datei.name);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _ansehen(datei),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_symbol(art), size: 20, color: _peach),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(datei.name,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(
                          '${datei.folder} · '
                          '${AppUtils.formatFileSize(datei.sizeBytes)} · '
                          '${AppUtils.formatDate(datei.createdAt)}',
                          style: const TextStyle(
                              fontSize: 11, color: _muted),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Mehr',
                    onSelected: (wahl) {
                      switch (wahl) {
                        case 'umbenennen':
                          _umbenennen(datei);
                        case 'mappe':
                          _verschieben(datei);
                        case 'notiz':
                          _notiz(datei);
                        case 'loeschen':
                          _loeschen(datei);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                          value: 'umbenennen', child: Text('Umbenennen')),
                      PopupMenuItem(
                          value: 'mappe', child: Text('Mappe wechseln')),
                      PopupMenuItem(value: 'notiz', child: Text('Notiz')),
                      PopupMenuItem(
                          value: 'loeschen', child: Text('Löschen')),
                    ],
                  ),
                ],
              ),
              if ((datei.note ?? '').trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 8),
                  child: Text(datei.note!.trim(),
                      style: const TextStyle(fontSize: 12, height: 1.3)),
                ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (art != Printable.none)
                      OutlinedButton.icon(
                        onPressed: () => _drucken(datei),
                        icon: const Icon(Icons.print_outlined,
                            size: 15, color: _peach),
                        label: const Text('Drucken',
                            style:
                                TextStyle(fontSize: 12, color: _peach)),
                        style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: _peach)),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _teilen(datei),
                      icon: const Icon(Icons.ios_share,
                          size: 15, color: _peach),
                      label: const Text('Öffnen / Teilen',
                          style: TextStyle(fontSize: 12, color: _peach)),
                      style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _peach)),
                    ),
                  ],
                ),
              ),
              if (grund.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8, right: 8),
                  child: Text(grund,
                      style: const TextStyle(
                          fontSize: 11, color: _muted, height: 1.35)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _symbol(Printable art) => switch (art) {
        Printable.pdf => Icons.picture_as_pdf_outlined,
        Printable.image => Icons.image_outlined,
        Printable.none => Icons.insert_drive_file_outlined,
      };
}

/// Mappe (und beim Hinterlegen auch eine Notiz) für eine Datei.
class _Angaben {
  final String mappe;
  final String? notiz;
  const _Angaben(this.mappe, this.notiz);
}

/// Das Blatt, auf dem die Mappe gewählt wird.
///
/// Die Mappen, die es gibt, stehen als Chips da; darunter ein Feld für
/// eine neue. Freier Text mit Absicht: So kostet „Preislisten" keine neue
/// Fassung der App.
class _MappenBlatt extends StatefulWidget {
  final String titel;
  final List<String> mappen;
  final String? mappe;
  final bool mitNotiz;

  const _MappenBlatt({
    required this.titel,
    required this.mappen,
    this.mappe,
    required this.mitNotiz,
  });

  @override
  State<_MappenBlatt> createState() => _MappenBlattState();
}

class _MappenBlattState extends State<_MappenBlatt> {
  late String _mappe;
  final _neue = TextEditingController();
  final _notiz = TextEditingController();

  @override
  void initState() {
    super.initState();
    _mappe = widget.mappe ??
        (widget.mappen.isEmpty ? FileFolders.other : widget.mappen.first);
  }

  @override
  void dispose() {
    _neue.dispose();
    _notiz.dispose();
    super.dispose();
  }

  String get _gewaehlt {
    final neue = _neue.text.trim();
    return neue.isEmpty ? _mappe : neue;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.titel,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('In welche Mappe?',
              style: TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final mappe in widget.mappen)
                ChoiceChip(
                  label: Text(mappe),
                  selected: _neue.text.trim().isEmpty && _mappe == mappe,
                  onSelected: (_) => setState(() {
                    _mappe = mappe;
                    _neue.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _neue,
            decoration: const InputDecoration(
              labelText: 'Neue Mappe',
              hintText: 'z. B. Preislisten',
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (widget.mitNotiz) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _notiz,
              decoration: const InputDecoration(
                labelText: 'Notiz (freiwillig)',
                hintText: 'z. B. von Etikettendruck Müller',
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Abbrechen'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_Angaben(
                      _gewaehlt,
                      widget.mitNotiz ? _notiz.text : null)),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: _peach,
                      foregroundColor: Colors.white),
                  child: Text(widget.mitNotiz ? 'Hinterlegen' : 'Übernehmen'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ein hinterlegtes PDF ansehen.
///
/// [PdfPreview] bringt Drucken und Teilen selbst mit — dieselbe Ansicht,
/// die die Rechnung zeigt.
class _PdfAnsicht extends StatelessWidget {
  final StoredFileModel datei;
  final Uint8List bytes;

  const _PdfAnsicht({required this.datei, required this.bytes});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(datei.name)),
        body: PdfPreview(
          build: (_) => bytes,
          // Die Seitengröße steckt im PDF. Sie hier ändern zu lassen
          // würde die Vorlage neu umbrechen, und genau das soll nicht
          // passieren: Gedruckt wird, wie sie ist.
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          pdfFileName: datei.name,
        ),
      );
}

/// Ein hinterlegtes Bild ansehen — zum Schieben und Zoomen.
class _BildAnsicht extends StatelessWidget {
  final StoredFileModel datei;
  final String pfad;

  const _BildAnsicht({required this.datei, required this.pfad});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(datei.name)),
        backgroundColor: Colors.black,
        body: Center(
          child: InteractiveViewer(
            maxScale: 6,
            child: Image.file(File(pfad)),
          ),
        ),
      );
}

/// Ein Dialog für eine Zeile Text – Name, Mappe, Notiz.
///
/// Eigener Zustand, damit das Feld erst weggeräumt wird, wenn der Dialog
/// wirklich fort ist.
class _TextFrage extends StatefulWidget {
  const _TextFrage({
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
  State<_TextFrage> createState() => _TextFrageState();
}

class _TextFrageState extends State<_TextFrage> {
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
