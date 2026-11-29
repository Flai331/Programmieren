import 'package:flutter/material.dart';

import '../feeds.dart';
import '../katalog.dart';
import '../modelle.dart';
import '../stand.dart';

class QuellenSeite extends StatelessWidget {
  const QuellenSeite({super.key, required this.stand});

  final AppStand stand;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quellen')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.library_add),
        label: const Text('Quellensammlungen'),
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => KatalogSeite(stand: stand))),
      ),
      body: ListenableBuilder(
        listenable: stand,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
          children: [
            Text('Jede Rubrik wird ein Abschnitt in der Zeitung, in dieser Reihenfolge.',
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            for (var i = 0; i < stand.rubriken.length; i++) _RubrikKarte(stand: stand, index: i),
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Neue Rubrik'),
              onPressed: () async {
                final name = await _textDialog(context, 'Neue Rubrik', 'Name, z. B. „Aus der Region“');
                if (name == null) return;
                stand.rubriken.add(Rubrik(name: name));
                stand.speichern();
              },
            ),
            const SizedBox(height: 20),
            _ListenKarte(
              titel: 'Das interessiert mich besonders',
              hinweis: 'Diese Themen gewichtet die KI höher.',
              liste: stand.interessen,
              stand: stand,
            ),
            _ListenKarte(
              titel: 'Bitte weniger davon',
              hinweis: 'Diese Themen kommen nur kurz oder gar nicht vor.',
              liste: stand.wenigerDavon,
              stand: stand,
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _textDialog(BuildContext context, String titel, String hinweis, {String wert = ''}) {
  final c = TextEditingController(text: wert);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titel),
      content: TextField(controller: c, autofocus: true, decoration: InputDecoration(hintText: hinweis),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim().isEmpty ? null : v.trim())),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim().isEmpty ? null : c.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}

class _RubrikKarte extends StatelessWidget {
  const _RubrikKarte({required this.stand, required this.index});

  final AppStand stand;
  final int index;

  @override
  Widget build(BuildContext context) {
    final r = stand.rubriken[index];
    void verschiebe(int d) {
      final j = index + d;
      if (j < 0 || j >= stand.rubriken.length) return;
      final x = stand.rubriken.removeAt(index);
      stand.rubriken.insert(j, x);
      stand.speichern();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(r.name, style: Theme.of(context).textTheme.titleMedium)),
            IconButton(tooltip: 'Nach oben', icon: const Icon(Icons.arrow_upward), onPressed: index > 0 ? () => verschiebe(-1) : null),
            IconButton(
                tooltip: 'Nach unten',
                icon: const Icon(Icons.arrow_downward),
                onPressed: index < stand.rubriken.length - 1 ? () => verschiebe(1) : null),
            PopupMenuButton<String>(
              onSelected: (w) async {
                if (w == 'umbenennen') {
                  final n = await _textDialog(context, 'Rubrik umbenennen', 'Name', wert: r.name);
                  if (n != null) {
                    r.name = n;
                    stand.speichern();
                  }
                } else {
                  stand.rubriken.removeAt(index);
                  stand.speichern();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'umbenennen', child: Text('Umbenennen')),
                PopupMenuItem(value: 'loeschen', child: Text('Rubrik entfernen')),
              ],
            ),
          ]),
          if (r.feeds.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('Noch keine Quellen.', style: Theme.of(context).textTheme.bodySmall),
            ),
          for (var j = 0; j < r.feeds.length; j++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(r.feeds[j].istThema ? Icons.search : Icons.rss_feed, size: 20),
              title: Text(r.feeds[j].name + (r.feeds[j].sprache == 'en' ? ' (englisch)' : '')),
              subtitle: Text(r.feeds[j].beschreibung, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => _teste(context, r.feeds[j]),
              trailing: IconButton(
                tooltip: 'Quelle entfernen',
                icon: const Icon(Icons.close, size: 20),
                onPressed: () {
                  r.feeds.removeAt(j);
                  stand.speichern();
                },
              ),
            ),
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Quelle hinzufügen'),
            onPressed: () async {
              final f = await showDialog<Feed>(context: context, builder: (_) => const _NeueQuelleDialog());
              if (f == null) return;
              if (r.feeds.any((x) => x.schluessel == f.schluessel)) return;
              r.feeds.add(f);
              stand.speichern();
            },
          ),
        ]),
      ),
    );
  }
}

/// Lädt einen Feed probehalber und zeigt das Ergebnis.
Future<void> _teste(BuildContext context, Feed f) async {
  final ergebnis = ladeFeed(f);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(f.name),
      content: FutureBuilder<FeedErgebnis>(
        future: ergebnis,
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return Text('✗ Funktioniert nicht:\n${snap.error.toString().replaceFirst('Exception: ', '')}',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error));
          }
          final e = snap.data!;
          return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('✓ ${e.eintraege.length} Meldungen gefunden', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            for (final m in e.eintraege.take(4))
              Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• ${m.titel}')),
          ]);
        },
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Schließen'))],
    ),
  );
}

class _NeueQuelleDialog extends StatefulWidget {
  const _NeueQuelleDialog();

  @override
  State<_NeueQuelleDialog> createState() => _NeueQuelleDialogState();
}

class _NeueQuelleDialogState extends State<_NeueQuelleDialog> {
  bool _thema = true;
  final _eingabe = TextEditingController();
  final _name = TextEditingController();
  String? _fehler;

  Feed? _feed() {
    final w = _eingabe.text.trim();
    if (w.isEmpty) return null;
    if (_thema) return Feed(name: _name.text.trim().isEmpty ? 'Thema: $w' : _name.text.trim(), thema: w);
    final uri = Uri.tryParse(w);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) return null;
    return Feed(name: _name.text.trim().isEmpty ? uri.host.replaceFirst('www.', '') : _name.text.trim(), url: w);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Quelle hinzufügen'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Suchbegriff'), icon: Icon(Icons.search)),
              ButtonSegment(value: false, label: Text('RSS-Adresse'), icon: Icon(Icons.rss_feed)),
            ],
            selected: {_thema},
            onSelectionChanged: (v) => setState(() => _thema = v.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _eingabe,
            autofocus: true,
            keyboardType: _thema ? TextInputType.text : TextInputType.url,
            decoration: InputDecoration(
              labelText: _thema ? 'Suchbegriff' : 'Adresse des Feeds',
              hintText: _thema ? 'z. B. Rettungshundestaffel' : 'https://…',
              helperText: _thema
                  ? 'Sucht über Google News Artikel aus vielen Medien.\nMehrere Begriffe mit OR verbinden.'
                  : 'Viele Seiten haben einen RSS-Feed (Symbol 📶 oder „RSS“).',
              helperMaxLines: 3,
              errorText: _fehler,
            ),
          ),
          TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name (optional)')),
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.network_check),
            label: const Text('Testen'),
            onPressed: () {
              final f = _feed();
              if (f == null) return setState(() => _fehler = 'Bitte eine gültige Eingabe machen');
              setState(() => _fehler = null);
              _teste(context, f);
            },
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(
          onPressed: () {
            final f = _feed();
            if (f == null) return setState(() => _fehler = 'Bitte eine gültige Eingabe machen');
            Navigator.pop(context, f);
          },
          child: const Text('Hinzufügen'),
        ),
      ],
    );
  }
}

class _ListenKarte extends StatelessWidget {
  const _ListenKarte({required this.titel, required this.hinweis, required this.liste, required this.stand});

  final String titel;
  final String hinweis;
  final List<String> liste;
  final AppStand stand;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titel, style: Theme.of(context).textTheme.titleMedium),
          Text(hinweis, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 4, children: [
            for (final x in liste)
              InputChip(label: Text(x), onDeleted: () {
                liste.remove(x);
                stand.speichern();
              }),
            ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('Thema'),
              onPressed: () async {
                final t = await _textDialog(context, titel, 'z. B. Imkerei');
                if (t == null) return;
                liste.add(t);
                stand.speichern();
              },
            ),
          ]),
        ]),
      ),
    );
  }
}

class KatalogSeite extends StatelessWidget {
  const KatalogSeite({super.key, required this.stand});

  final AppStand stand;

  bool _enthalten(Paket p) {
    final da = {for (final r in stand.rubriken) for (final f in r.feeds) f.schluessel};
    return p.feedListe.every((f) => da.contains(f.schluessel));
  }

  void _hinzufuegen(BuildContext context, Paket p) {
    var r = stand.rubriken.where((x) => x.name.toLowerCase() == p.rubrik.toLowerCase()).firstOrNull;
    if (r == null) {
      r = Rubrik(name: p.rubrik);
      stand.rubriken.add(r);
    }
    for (final f in p.feedListe) {
      if (!r.feeds.any((x) => x.schluessel == f.schluessel)) r.feeds.add(f);
    }
    stand.speichern();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('„${p.name}“ in Rubrik „${r.name}“ übernommen.')));
  }

  @override
  Widget build(BuildContext context) {
    final themen = <String>[];
    for (final p in katalog) {
      if (!themen.contains(p.thema)) themen.add(p.thema);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Quellensammlungen')),
      body: ListenableBuilder(
        listenable: stand,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text('Fertige Pakete nach Themen. „Hinzufügen“ übernimmt ein Paket als Rubrik – '
                'einzelne Quellen kannst du danach wieder entfernen. Englische Quellen übersetzt die KI.',
                style: Theme.of(context).textTheme.bodySmall),
            for (final t in themen) ...[
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 4),
                child: Text(t.toUpperCase(),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.2)),
              ),
              for (final p in katalog.where((p) => p.thema == t))
                Card(
                  child: ListTile(
                    title: Text(p.name),
                    subtitle: Text('${p.beschreibung}\n${p.feedListe.map((f) => f.name).join(' · ')}\nwird Rubrik „${p.rubrik}“'),
                    isThreeLine: true,
                    trailing: _enthalten(p)
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : FilledButton.tonal(onPressed: () => _hinzufuegen(context, p), child: const Text('Hinzufügen')),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
