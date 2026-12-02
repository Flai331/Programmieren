import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../drucker.dart' as netz;
import '../modelle.dart';
import '../pdf_export.dart' as pdf;
import '../protokoll.dart';
import '../redaktion.dart';
import '../stand.dart';
import 'alte_zeitung.dart';
import 'boerse_ansicht.dart';
import 'foto.dart';
import 'raetsel_ansicht.dart';
import 'streichen_seite.dart';

class ZeitungSeite extends StatefulWidget {
  const ZeitungSeite({super.key, required this.stand, this.automatisch = true});

  final AppStand stand;

  /// Fällige Ausgabe beim Öffnen automatisch erstellen
  final bool automatisch;

  @override
  State<ZeitungSeite> createState() => _ZeitungSeiteState();
}

class _ZeitungSeiteState extends State<ZeitungSeite> {
  String? _schritt; // != null -> Ausgabe wird gerade erstellt
  Ausgabe? _gewaehlt; // aus dem Archiv gewählt

  AppStand get s => widget.stand;

  @override
  void initState() {
    super.initState();
    // Fehlt die Ausgabe für heute, gleich beim Öffnen erstellen
    if (widget.automatisch && s.istFaellig(DateTime.now())) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _erstellen());
    }
  }

  Future<void> _streichen(Ausgabe a) async {
    if (!s.einstellungen.mitKi) {
      _hinweis('Dafür braucht es eine KI – trag in den Einstellungen einen Gemini- oder Claude-Schlüssel ein.');
      return;
    }
    final neu = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => StreichenSeite(stand: s, ausgabe: a)));
    if (neu == true) await _erstellen(neuSetzen: true);
  }

  Future<void> _erstellen({bool neuSetzen = false}) async {
    if (_schritt != null) return;
    if (!await s.sperren()) {
      _hinweis('Die Ausgabe wird gerade im Hintergrund erstellt – gleich nochmal schauen.');
      return;
    }
    setState(() => _schritt = 'Starte …');
    // Bildschirm anlassen: Manche Handys (z. B. Samsung) kappen sonst die
    // Internetverbindung, sobald die App im Hintergrund ist.
    if (widget.automatisch) WakelockPlus.enable().catchError((_) {});
    try {
      await erstelleAusgabe(s, neuSetzen: neuSetzen, fortschritt: (t) {
        if (mounted) setState(() => _schritt = t);
      });
      _gewaehlt = null;
    } catch (e) {
      _hinweis('Fehler: $e');
      Protokoll.fehler('Ausgabe', e);
    } finally {
      if (widget.automatisch) WakelockPlus.disable().catchError((_) {});
      await s.entsperren();
      if (mounted) setState(() => _schritt = null);
    }
  }

  void _hinweis(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _archiv() async {
    final a = await showModalBottomSheet<Ausgabe>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        children: [
          const ListTile(title: Text('Frühere Ausgaben', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final a in s.ausgaben)
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: Text(langesDatum(a.erstellt)),
              subtitle: Text('${uhrzeit(a.erstellt)} Uhr · ${(a.inhalt['aufmacher'] as Map?)?['titel'] ?? ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(ctx, a),
            ),
        ],
      ),
    );
    if (a != null) setState(() => _gewaehlt = a);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final a = _gewaehlt ?? s.neueste;
        final naechste = s.naechsteAusgabe(DateTime.now());
        final fussnote = _gewaehlt != null
            ? 'Archiv-Ausgabe'
            : 'Nächste Ausgabe: ${kurzesDatum(naechste.druckzeit)} um ${naechste.regel.uhrzeit} Uhr '
                '(${schichtNamen[naechste.heute]})';
        return Scaffold(
          appBar: AppBar(
            title: Text(s.einstellungen.titel),
            actions: [
              if (s.ausgaben.isNotEmpty)
                IconButton(tooltip: 'Frühere Ausgaben', icon: const Icon(Icons.history), onPressed: _archiv),
              if (a != null && !a.vorschau)
                IconButton(
                  tooltip: 'Gestrichene Artikel fotografieren',
                  icon: const Icon(Icons.document_scanner_outlined),
                  onPressed: _schritt == null ? () => _streichen(a) : null,
                ),
              if (a != null)
                PopupMenuButton<String>(
                  tooltip: 'Drucken / Teilen',
                  icon: const Icon(Icons.print_outlined),
                  onSelected: (w) async {
                    final e = s.einstellungen;
                    try {
                      switch (w) {
                        case 'drucken':
                          await pdf.drucken(a, e);
                        case 'teilen':
                          await pdf.teilen(a, e);
                        case 'netz':
                          _hinweis('Schicke an den Drucker …');
                          final m = await netz.drucken(await pdf.ausgabeAlsPdf(a, e), e, jobName: 'Morgenpost ${a.datum}');
                          _hinweis(m);
                          Protokoll.info('Druck', m);
                          await s.speichern(); // ggf. neue Adresse / Name
                        case 'datei':
                          final f = await netz.alsDateiSpeichern(a, await pdf.ausgabeAlsPdf(a, e));
                          _hinweis('Gespeichert: ${f.path}');
                      }
                    } on netz.DruckFehler catch (f) {
                      _hinweis(f.meldung);
                      Protokoll.fehler('Druck', f.meldung);
                    } catch (err, st) {
                      _hinweis('PDF fehlgeschlagen: $err');
                      Protokoll.fehler('Druck', '$w: $err – ${st.toString().split('\n').take(3).join(' | ')}');
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'drucken', child: ListTile(leading: Icon(Icons.print), title: Text('Drucken'))),
                    if (s.einstellungen.drucker.trim().isNotEmpty)
                      const PopupMenuItem(
                          value: 'netz', child: ListTile(leading: Icon(Icons.print_outlined), title: Text('An Netzwerkdrucker'))),
                    const PopupMenuItem(value: 'teilen', child: ListTile(leading: Icon(Icons.share), title: Text('Als PDF teilen'))),
                    const PopupMenuItem(
                        value: 'datei', child: ListTile(leading: Icon(Icons.save_alt), title: Text('Als Datei speichern'))),
                  ],
                ),
              IconButton(
                tooltip: 'Jetzt neue Ausgabe erstellen',
                icon: const Icon(Icons.refresh),
                onPressed: _schritt == null ? () => _erstellen() : null,
              ),
            ],
          ),
          body: Column(
            children: [
              if (_schritt != null)
                Material(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      const SizedBox(width: 12),
                      Expanded(child: Text(_schritt!)),
                    ]),
                  ),
                ),
              Expanded(
                child: a == null
                    ? _Leer(naechste: naechste, onErstellen: _schritt == null ? () => _erstellen() : null, stand: s)
                    : s.einstellungen.stil == 'alt'
                        ? AlteZeitungAnsicht(
                            ausgabe: a,
                            einstellungen: s.einstellungen,
                            onQuellen: (art) => zeigeQuellen(context, a, art),
                            fussnote: fussnote,
                          )
                        : ZeitungAnsicht(ausgabe: a, einstellungen: s.einstellungen, fussnote: fussnote),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Leer extends StatelessWidget {
  const _Leer({required this.naechste, required this.onErstellen, required this.stand});

  final Tagesplan naechste;
  final VoidCallback? onErstellen;
  final AppStand stand;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.newspaper, size: 64),
          const SizedBox(height: 12),
          Text('Noch keine Ausgabe', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Die nächste Ausgabe kommt automatisch am ${kurzesDatum(naechste.druckzeit)} um '
            '${naechste.regel.uhrzeit} Uhr.\n\n'
            '${stand.einstellungen.mitKi ? '' : 'Tipp: Trag unter Einstellungen einen API-Schlüssel ein, dann fasst Claude die Nachrichten zusammen.\n\n'}'
            'Du kannst sie auch jetzt gleich erstellen:',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: onErstellen, icon: const Icon(Icons.auto_awesome), label: const Text('Ausgabe erstellen')),
        ]),
      ),
    );
  }
}

/// Zeigt eine Ausgabe im Zeitungsstil an.
class ZeitungAnsicht extends StatelessWidget {
  const ZeitungAnsicht({super.key, required this.ausgabe, required this.einstellungen, this.fussnote});

  final Ausgabe ausgabe;
  final Einstellungen einstellungen;
  final String? fussnote;

  static const _serif = 'serif';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final i = ausgabe.inhalt;
    final auf = (i['aufmacher'] as Map?) ?? {};
    final rubriken = ((i['rubriken'] as List?) ?? []).cast<Map>();
    final kurz = ((i['kurz_notiert'] as List?) ?? []).cast<Object?>();
    final gut = i['gute_nachricht'] as Map?;
    final linie = t.colorScheme.onSurface;

    Widget absaetze(Object? text, {TextStyle? stil}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final z in (text ?? '').toString().split('\n').where((z) => z.trim().isNotEmpty))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(z.trim(), style: stil ?? const TextStyle(fontFamily: _serif, fontSize: 16, height: 1.45)),
              ),
          ],
        );

    Widget quellen(Map art) {
      final namen = ((art['quellen'] as List?) ?? []).join(', ');
      final links = ausgabe.quellenZu(art['ids'] as List?);
      if (namen.isEmpty && links.isEmpty) return const SizedBox();
      return InkWell(
        onTap: links.isEmpty ? null : () => zeigeQuellen(context, ausgabe, art),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Flexible(child: Text(namen, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.outline))),
            if (links.isNotEmpty) ...[
              const SizedBox(width: 4),
              Icon(Icons.open_in_new, size: 14, color: t.colorScheme.outline),
            ],
          ]),
        ),
      );
    }

    Widget rubrikKopf(String name) => Container(
          margin: const EdgeInsets.only(top: 20, bottom: 10),
          padding: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: linie, width: 2), bottom: BorderSide(color: linie, width: .5)),
          ),
          child: Text(name.toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.4, fontSize: 13)),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Center(
          child: Text(einstellungen.titel,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: _serif, fontSize: 32, fontWeight: FontWeight.w900)),
        ),
        Container(
          margin: const EdgeInsets.only(top: 6, bottom: 10),
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: linie, width: 2.5), bottom: BorderSide(color: linie, width: .6)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Text(langesDatum(ausgabe.erstellt), style: t.textTheme.bodySmall),
              if (einstellungen.leser.isNotEmpty) Text('Ausgabe für ${einstellungen.leser}', style: t.textTheme.bodySmall),
              Text(ausgabe.info, style: t.textTheme.bodySmall),
            ],
          ),
        ),
        if (ausgabe.hinweis != null)
          Card(
            color: t.colorScheme.errorContainer,
            child: ListTile(leading: const Icon(Icons.info_outline), title: Text(ausgabe.hinweis!)),
          ),
        if ((i['gruss'] ?? '').toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(i['gruss'].toString(),
                style: const TextStyle(fontFamily: _serif, fontStyle: FontStyle.italic, fontSize: 15)),
          ),
        if (ausgabe.wetter != null) _WetterKarte(ausgabe.wetter!),
        const SizedBox(height: 8),
        ArtikelFoto(auf, rahmen: t.colorScheme.outline),
        Text((auf['titel'] ?? '').toString(),
            style: const TextStyle(fontFamily: _serif, fontSize: 26, fontWeight: FontWeight.w800, height: 1.15)),
        if ((auf['unterzeile'] ?? '').toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(auf['unterzeile'].toString(), style: t.textTheme.titleMedium),
          ),
        const SizedBox(height: 6),
        absaetze(auf['text']),
        quellen(auf),
        for (final r in rubriken) ...[
          rubrikKopf((r['name'] ?? '').toString()),
          for (final art in ((r['artikel'] as List?) ?? []).cast<Map>())
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((art['titel'] ?? '').toString(),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.2)),
                const SizedBox(height: 4),
                ArtikelFoto(art, rahmen: t.colorScheme.outline),
                absaetze(art['text']),
                quellen(art),
              ]),
            ),
        ],
        if (kurz.isNotEmpty) ...[
          rubrikKopf('Kurz notiert'),
          for (final k in kurz)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  '),
                Expanded(child: Text(k.toString(), style: const TextStyle(fontSize: 15))),
              ]),
            ),
        ],
        if (gut != null && (gut['titel'] ?? '').toString().isNotEmpty) ...[
          rubrikKopf('Die gute Nachricht'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(gut['titel'].toString(), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                absaetze(gut['text']),
                quellen(gut),
              ]),
            ),
          ),
        ],
        BoerseAnsicht(ausgabe: ausgabe, alt: false),
        RaetselVorschau(ausgabe: ausgabe, einstellungen: einstellungen),
        if (fussnote != null)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(fussnote!, textAlign: TextAlign.center, style: t.textTheme.bodySmall),
          ),
      ],
    );
  }

}

class _WetterKarte extends StatelessWidget {
  const _WetterKarte(this.w);

  final Map<String, dynamic> w;

  @override
  Widget build(BuildContext context) {
    final tage = ((w['tage'] as List?) ?? []).cast<Map>();
    if (tage.isEmpty) return const SizedBox();
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Wetter ${w['ort'] ?? ''}'.trim(), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Row(children: [
            for (final d in tage)
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${d['name']}', style: Theme.of(context).textTheme.bodySmall),
                  Text('${d['max']}° / ${d['min']}°', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  Text('${d['text']} · Regen ${d['regen']} %'),
                ]),
              ),
          ]),
          const SizedBox(height: 4),
          Text('Sonne ${tage.first['aufgang']} – ${tage.first['untergang']}', style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }
}

/// Zeigt die Originalartikel zu einem Artikel (Links aus den Rohmeldungen).
void zeigeQuellen(BuildContext context, Ausgabe ausgabe, Map art) {
  final links = ausgabe.quellenZu(art['ids'] as List?);
  if (links.isEmpty) return;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      children: [
        ListTile(title: Text('Originalartikel', style: Theme.of(ctx).textTheme.titleMedium)),
        for (final l in links)
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: Text((l['titel'] ?? '').toString()),
            subtitle: Text((l['quelle'] ?? '').toString()),
            onTap: () {
              final uri = Uri.tryParse((l['link'] ?? '').toString());
              if (uri != null && uri.hasScheme) launchUrl(uri, mode: LaunchMode.externalApplication);
            },
          ),
        const SizedBox(height: 16),
      ],
    ),
  );
}
