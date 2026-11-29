import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../claude.dart' show KiFehler;
import '../modelle.dart';
import '../protokoll.dart';
import '../stand.dart';
import '../streichen.dart';

/// Ausdruck fotografieren → KI erkennt durchgestrichene Artikel → Themen
/// merken und auf Wunsch die Zeitung mit neuen Artikeln neu setzen.
/// Gibt `true` zurück, wenn neu gesetzt werden soll.
class StreichenSeite extends StatefulWidget {
  const StreichenSeite({super.key, required this.stand, required this.ausgabe});
  final AppStand stand;
  final Ausgabe ausgabe;

  @override
  State<StreichenSeite> createState() => _StreichenSeiteState();
}

class _StreichenSeiteState extends State<StreichenSeite> {
  final _fotos = <Uint8List>[];
  List<Gestrichen>? _ergebnis;
  final _gewaehlt = <int>{};
  bool _laeuft = false;
  String? _fehler;

  Future<void> _foto(ImageSource quelle) async {
    try {
      final picker = ImagePicker();
      final bilder = quelle == ImageSource.camera
          ? [await picker.pickImage(source: quelle, maxWidth: 2000, maxHeight: 2000, imageQuality: 75)].whereType<XFile>()
          : await picker.pickMultiImage(maxWidth: 2000, maxHeight: 2000, imageQuality: 75, limit: 8);
      for (final b in bilder) {
        _fotos.add(await b.readAsBytes());
      }
      setState(() => _ergebnis = null);
    } catch (e) {
      setState(() => _fehler = 'Kamera/Galerie nicht verfügbar: $e');
      Protokoll.fehler('Streichen', 'Foto: $e');
    }
  }

  Future<void> _auswerten() async {
    setState(() {
      _laeuft = true;
      _fehler = null;
    });
    try {
      final r = await erkenneGestrichene(e: widget.stand.einstellungen, ausgabe: widget.ausgabe, fotos: _fotos);
      setState(() {
        _ergebnis = r;
        _gewaehlt
          ..clear()
          ..addAll(List.generate(r.length, (i) => i));
      });
    } on KiFehler catch (f) {
      setState(() => _fehler = f.meldung);
    } catch (e) {
      setState(() => _fehler = 'Fehler: $e');
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _uebernehmen({required bool neuSetzen}) async {
    final r = _ergebnis ?? [];
    final wahl = [for (final i in _gewaehlt) r[i]];
    await widget.stand.streichungenMerken(
      wahl.map((g) => g.titel).toList(),
      wahl.map((g) => g.thema).where((t) => t.isNotEmpty).toList(),
    );
    if (mounted) Navigator.pop(context, neuSetzen);
  }

  @override
  Widget build(BuildContext context) {
    final r = _ergebnis;
    return Scaffold(
      appBar: AppBar(title: const Text('Artikel wegstreichen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Streich auf dem Ausdruck alles durch, was du nicht lesen willst (ein dickes Kreuz reicht). '
            'Dann fotografier die Seiten. Die KI erkennt die gestrichenen Artikel, merkt sich, welche Art '
            'von Thema das war, und lässt so etwas künftig weg. Auf Wunsch setzt sie die heutige Zeitung '
            'gleich neu, mit anderen Artikeln an dieser Stelle.',
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: _laeuft ? null : () => _foto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera),
              label: const Text('Seite fotografieren'),
            ),
            OutlinedButton.icon(
              onPressed: _laeuft ? null : () => _foto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Aus der Galerie'),
            ),
          ]),
          if (_fotos.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _fotos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Stack(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(_fotos[i], height: 120)),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton.filledTonal(
                      tooltip: 'Foto entfernen',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: _laeuft ? null : () => setState(() => _fotos.removeAt(i)),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _laeuft ? null : _auswerten,
              icon: _laeuft
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome),
              label: Text(_laeuft ? 'KI liest die Fotos …' : '${_fotos.length} Foto(s) auswerten'),
            ),
          ],
          if (_fehler != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_fehler!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (r != null) ...[
            const Divider(height: 32),
            if (r.isEmpty)
              const Text('Auf den Fotos ist nichts durchgestrichen. Tipp: Streich kräftig mit einem dunklen Stift '
                  'durch und fotografier die ganze Seite bei gutem Licht.')
            else ...[
              Text('Durchgestrichen (${r.length}):', style: Theme.of(context).textTheme.titleMedium),
              for (var i = 0; i < r.length; i++)
                CheckboxListTile(
                  value: _gewaehlt.contains(i),
                  onChanged: (v) => setState(() => v == true ? _gewaehlt.add(i) : _gewaehlt.remove(i)),
                  title: Text(r[i].titel),
                  subtitle: r[i].thema.isEmpty ? null : Text('Künftig weniger: ${r[i].thema}'),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _gewaehlt.isEmpty ? null : () => _uebernehmen(neuSetzen: true),
                icon: const Icon(Icons.autorenew),
                label: const Text('Merken und Zeitung neu setzen'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _gewaehlt.isEmpty ? null : () => _uebernehmen(neuSetzen: false),
                child: const Text('Nur merken (ab der nächsten Ausgabe)'),
              ),
              const SizedBox(height: 8),
              Text('Die Themen findest du unter Quellen → „Bitte weniger davon“ und kannst sie dort wieder löschen.',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ],
      ),
    );
  }
}
