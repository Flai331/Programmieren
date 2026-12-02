import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../gemini.dart';
import '../hintergrund.dart';
import '../modelle.dart';
import 'protokoll_seite.dart';
import '../stand.dart';
import '../update.dart';
import '../wetter.dart';
import 'zustellung_seite.dart';

class EinstellungenSeite extends StatelessWidget {
  const EinstellungenSeite({super.key, required this.stand});

  final AppStand stand;

  Future<String?> _text(BuildContext context, String titel, String wert, {bool geheim = false, String? hilfe}) {
    final c = TextEditingController(text: wert);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titel),
        content: TextField(
          controller: c,
          autofocus: true,
          obscureText: geheim,
          decoration: InputDecoration(helperText: hilfe, helperMaxLines: 4),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Speichern')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListenableBuilder(
        listenable: stand,
        builder: (context, _) {
          final e = stand.einstellungen;
          return ListView(children: [
            const _Ueberschrift('Zeitung'),
            ListTile(
              leading: const Icon(Icons.title),
              title: const Text('Name der Zeitung'),
              subtitle: Text(e.titel),
              onTap: () async {
                final t = await _text(context, 'Name der Zeitung', e.titel);
                if (t != null && t.isNotEmpty) {
                  e.titel = t;
                  stand.speichern();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Dein Name'),
              subtitle: Text(e.leser.isEmpty ? 'erscheint als „Ausgabe für …“' : e.leser),
              onTap: () async {
                final t = await _text(context, 'Dein Name', e.leser);
                if (t != null) {
                  e.leser = t;
                  stand.speichern();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.style_outlined),
              title: const Text('Aussehen'),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'alt', label: Text('Altes Zeitungsblatt')),
                    ButtonSegment(value: 'modern', label: Text('Modern')),
                  ],
                  selected: {e.stil},
                  onSelectionChanged: (v) {
                    e.stil = v.first;
                    stand.speichern();
                  },
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Zeiten & Umfang'),
              subtitle: const Text('Wann die Zeitung kommt – je nach Schicht'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => RegelnSeite(stand: stand))),
            ),
            ListTile(
              leading: const Icon(Icons.print_outlined),
              title: const Text('Drucken & Speichern'),
              subtitle: Text(switch (e.zustellung) {
                'datei' => 'Jeden Morgen als PDF-Datei speichern',
                'drucker' => e.drucker.isEmpty ? 'Automatisch drucken – Drucker fehlt noch' : 'Automatisch drucken auf ${e.drucker}',
                _ => 'Nur in der App',
              }),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ZustellungSeite(stand: stand))),
            ),
            ListTile(
              leading: const Icon(Icons.wb_sunny_outlined),
              title: const Text('Wetter-Ort'),
              subtitle: Text(e.wetterOrt.isEmpty ? 'nicht eingestellt' : e.wetterOrt),
              onTap: () async {
                final o = await showDialog<Ort>(context: context, builder: (_) => const _OrtDialog());
                if (o == null) return;
                e
                  ..wetterOrt = o.name
                  ..breite = o.breite
                  ..laenge = o.laenge;
                stand.speichern();
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
              title: const Text('Benachrichtigung'),
              subtitle: const Text('„Deine Zeitung ist da“, sobald die Ausgabe fertig ist'),
              value: e.benachrichtigung,
              onChanged: (v) async {
                if (v) await erlaubnisFuerBenachrichtigungen();
                e.benachrichtigung = v;
                stand.speichern();
              },
            ),
            const _Ueberschrift('KI-Zusammenfassung'),
            if (!e.istGemini) ListTile(
              leading: const Icon(Icons.key),
              title: const Text('Claude-API-Schlüssel'),
              subtitle: Text(e.apiKey.isEmpty
                  ? 'nicht eingetragen – ohne Schlüssel gibt es nur Schlagzeilen'
                  : 'eingetragen (…${e.apiKey.substring(e.apiKey.length > 4 ? e.apiKey.length - 4 : 0)})'),
              onTap: () async {
                final t = await _text(context, 'API-Schlüssel', e.apiKey,
                    geheim: true,
                    hilfe: 'Beginnt mit „sk-ant-“. Bekommst du auf platform.claude.com unter „API Keys“. '
                        'Der Schlüssel bleibt nur auf diesem Handy.');
                if (t != null) {
                  e.apiKey = t;
                  stand.speichern();
                }
              },
            ),
            if (!e.istGemini) ListTile(
              leading: const Icon(Icons.open_in_new),
              title: const Text('Claude-Schlüssel besorgen'),
              subtitle: const Text('platform.claude.com öffnen'),
              onTap: () => launchUrl(Uri.parse('https://platform.claude.com/settings/keys'),
                  mode: LaunchMode.externalApplication),
            ),
            for (final m in kiModelle.entries)
              RadioListTile<String>(
                value: m.key,
                groupValue: e.modell,
                title: Text(m.value.split(' – ').first),
                subtitle: Text(m.value.split(' – ').last),
                onChanged: (v) {
                  e.modell = v!;
                  stand.speichern();
                },
              ),
            if (e.istGemini) ...[
              ListTile(
                leading: const Icon(Icons.key),
                title: const Text('Gemini-Schlüssel'),
                subtitle: Text(e.geminiKey.isEmpty
                    ? 'nicht eingetragen – ohne Schlüssel gibt es nur Schlagzeilen'
                    : 'eingetragen (…${e.geminiKey.substring(e.geminiKey.length > 4 ? e.geminiKey.length - 4 : 0)})'),
                onTap: () async {
                  final t = await _text(context, 'Gemini-Schlüssel', e.geminiKey,
                      geheim: true,
                      hilfe: 'Kostenlos in Google AI Studio unter „API-Schlüssel erstellen“. '
                          'Der Schlüssel bleibt nur auf diesem Handy.');
                  if (t != null) {
                    e.geminiKey = t;
                    stand.speichern();
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new),
                title: const Text('Gemini-Schlüssel besorgen'),
                subtitle: const Text('aistudio.google.com öffnen (mit Google-Konto anmelden)'),
                onTap: () => launchUrl(Uri.parse(geminiSchluesselSeite), mode: LaunchMode.externalApplication),
              ),
              ListTile(
                leading: const Icon(Icons.memory),
                title: const Text('Gemini-Modell'),
                subtitle: Text('${e.geminiModell}\nNur ändern, wenn Google meldet, dass es das Modell nicht gibt '
                    'oder das kostenlose Kontingent erschöpft ist.'),
                isThreeLine: true,
                onTap: () async {
                  final t = await _text(context, 'Gemini-Modell', e.geminiModell,
                      hilfe: 'Standard: $geminiStandardModell. Die kostenlosen Modelle stehen in Google AI Studio.');
                  if (t != null) {
                    e.geminiModell = t.isEmpty ? geminiStandardModell : t;
                    stand.speichern();
                  }
                },
              ),
            ],
            const _Ueberschrift('App'),
            FutureBuilder<Version>(
              future: installierteVersion(),
              builder: (context, snap) => ListTile(
                leading: const Icon(Icons.system_update),
                title: const Text('Nach Update suchen'),
                subtitle: Text(snap.hasData ? 'Installiert: Version ${snap.data!.name}' : 'Installierte Version wird ermittelt …'),
                onTap: () => sucheUpdate(context),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Fehlerprotokoll'),
              subtitle: const Text('Was geklappt hat und was nicht – als Bericht teilen'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ProtokollSeite(stand: stand))),
            ),
            const _Ueberschrift('Hilfe'),
            const ListTile(
              leading: Icon(Icons.help_outline),
              title: Text('So funktioniert die Morgenpost'),
              subtitle: Text(
                '1. Unter „Schichten“ trägst du deine Schichten ein.\n'
                '2. Unter „Zeiten & Umfang“ legst du fest, wann die Zeitung nach welcher Schicht kommt.\n'
                '3. Unter „Quellen“ wählst du, woher die Nachrichten kommen.\n'
                '4. Kurz vor der Druckzeit holt das Handy im Hintergrund die Nachrichten, Claude fasst sie '
                'zusammen und du bekommst eine Benachrichtigung.\n\n'
                'Android verschiebt Hintergrundaufgaben im Energiesparmodus manchmal etwas. Dann wird die '
                'Ausgabe erstellt, sobald du die App öffnest. Zuverlässiger wird es, wenn du in den '
                'Android-Einstellungen bei der App unter „Akku“ die Option „Nicht eingeschränkt“ wählst.\n\n'
                'Umfang: mindestens 3 Seiten Nachrichten (bis 5, je Regel einstellbar). Dazu kommt immer '
                'die Rätselseite mit Schachaufgabe (Puzzle des Tages von lichess.org), einem Comic mit '
                'Inspektor Grübel und Wachtmeister Plump und einem Kriminalrätsel. Comic und Krimi schreibt '
                'die KI jeden Tag neu. Die Auflösungen stehen kopfüber unten auf der Seite.\n\n'
                'Fotos: Liefert eine Quelle ein Foto zum Artikel mit, kommt es in Farbe in die Zeitung (Aufmacher '
                'groß über zwei Spalten, dazu bis zu drei kleinere). Fotos kommen zusätzlich zum Text, die '
                'Zeitung wird dafür eher eine Seite länger.\n\n'
                'Börsenschule: Vor der Rätselseite erklärt jede Ausgabe ein Stück Börsenwissen, angefangen '
                'bei „Was ist eine Aktie?“ über ETF, Sparplan und Ordertypen bis zu Strategien und Steuern '
                '(45 Lektionen, eine pro Ausgabe). Keine Anlageberatung.\n\n'
                'Artikel wegstreichen: Streich auf dem Ausdruck durch, was dich nicht interessiert, und tippe '
                'oben in der Zeitung auf das Scan-Symbol. Fotografier die Seiten, dann erkennt die KI die '
                'gestrichenen Artikel. Solche Themen kommen künftig nicht mehr (Quellen → „Bitte weniger '
                'davon“). Auf Wunsch setzt sie die heutige Zeitung gleich mit neuen Artikeln neu.\n\n'
                'Drucken: Symbol 🖨 oben in der Zeitung → Android-Druckdialog (WLAN-Drucker).\n'
                'Jeden Morgen automatisch: Einstellungen → „Drucken & Speichern“. Entweder legt die App die '
                'Zeitung als PDF in Download/Morgenpost ab, oder sie schickt sie direkt an deinen '
                'Netzwerkdrucker („Drucker im WLAN suchen“ findet ihn, oder IP-Adresse eintragen). Das Handy muss dafür im selben WLAN '
                'sein. Klappt der Druck nicht (Handy noch nicht im WLAN, Drucker aus), versucht die App es '
                'alle 20 Minuten noch einmal, sobald das Handy im WLAN ist (bis zu 4-mal). Hat der Drucker eine neue '
                'IP-Adresse bekommen, sucht sie ihn über seinen Namen. Die Datei liegt trotzdem im Ordner.\n\n'
                'KI überlastet: Ist Gemini/Claude gerade überlastet oder die Verbindung weg, erscheint die '
                'Zeitung erst ohne KI. Nach etwa 12 Minuten versucht die App es noch einmal (bis zu 2-mal) und '
                'ersetzt die Ausgabe. Beim automatischen Drucken wird so lange gewartet.\n\n'
                'Neue Nachrichten sofort: Symbol ⟳ oben in der Zeitung.\n'
                'Neue App-Version: Die App schaut bei jedem Start nach und fragt dich. Von Hand: '
                'Einstellungen → „Nach Update suchen“. Android fragt dann einmal „Installieren?“, '
                'deine Daten bleiben erhalten. Bricht der Download ab, setzt die App bis zu 3-mal neu an.\n\n'
                'Klappt etwas nicht? Einstellungen → Fehlerprotokoll → „Bericht teilen“ und Claude schicken. '
                'Auch Abstürze stehen dort – beim nächsten Start trägt die App nach, was gerade lief.',
              ),
            ),
            const SizedBox(height: 24),
          ]);
        },
      ),
    );
  }
}

class _Ueberschrift extends StatelessWidget {
  const _Ueberschrift(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class _OrtDialog extends StatefulWidget {
  const _OrtDialog();

  @override
  State<_OrtDialog> createState() => _OrtDialogState();
}

class _OrtDialogState extends State<_OrtDialog> {
  final _c = TextEditingController();
  List<Ort> _treffer = [];
  bool _sucht = false;
  String? _fehler;

  Future<void> _suche() async {
    if (_c.text.trim().isEmpty) return;
    setState(() {
      _sucht = true;
      _fehler = null;
    });
    try {
      final t = await sucheOrt(_c.text.trim());
      setState(() => _treffer = t);
      if (t.isEmpty) setState(() => _fehler = 'Nichts gefunden');
    } catch (e) {
      setState(() => _fehler = 'Suche fehlgeschlagen – Internet?');
    } finally {
      if (mounted) setState(() => _sucht = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Wetter-Ort'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _c,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Ort, z. B. Hannover',
              errorText: _fehler,
              suffixIcon: _sucht
                  ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(icon: const Icon(Icons.search), onPressed: _suche),
            ),
            onSubmitted: (_) => _suche(),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final o in _treffer) ListTile(title: Text(o.name), onTap: () => Navigator.pop(context, o)),
            ]),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen'))],
    );
  }
}

/// Bearbeitet die Druckregeln (erste passende Regel gewinnt).
class RegelnSeite extends StatelessWidget {
  const RegelnSeite({super.key, required this.stand});

  final AppStand stand;

  String _bedingung(Regel r) {
    final teile = [
      if (r.vorher != null) 'nach ${schichtNamen[r.vorher]}',
      if (r.heute != null) 'heute ${schichtNamen[r.heute]}',
    ];
    return teile.isEmpty ? 'Sonst (alle anderen Tage)' : teile.join(' und ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Zeiten & Umfang'),
        actions: [
          IconButton(
            tooltip: 'Auf Standard zurücksetzen',
            icon: const Icon(Icons.restore),
            onPressed: () {
              stand.regeln = standardRegeln();
              stand.speichern();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Regel hinzufügen',
        child: const Icon(Icons.add),
        onPressed: () async {
          final r = await _bearbeiten(context, Regel(stunde: 7, minute: 0, seiten: mindestSeiten));
          if (r == null) return;
          stand.regeln.insert(0, r);
          stand.speichern();
        },
      ),
      body: ListenableBuilder(
        listenable: stand,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
          children: [
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('Die erste passende Regel von oben gilt. „Nach …“ meint die Schicht vom Vortag, '
                  '„heute …“ die Schicht des Tages. Stell die Uhrzeit ein paar Minuten vor deinen Wecker.'),
            ),
            for (var i = 0; i < stand.regeln.length; i++)
              Card(
                child: ListTile(
                  title: Text(_bedingung(stand.regeln[i])),
                  subtitle: Text('${stand.regeln[i].uhrzeit} Uhr · '
                      '${stand.regeln[i].seiten} Seiten Nachrichten + Rätselseite'),
                  onTap: () async {
                    final r = await _bearbeiten(context, stand.regeln[i]);
                    if (r == null) return;
                    stand.regeln[i] = r;
                    stand.speichern();
                  },
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: i == 0
                          ? null
                          : () {
                              final r = stand.regeln.removeAt(i);
                              stand.regeln.insert(i - 1, r);
                              stand.speichern();
                            },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: stand.regeln.length == 1
                          ? null
                          : () {
                              stand.regeln.removeAt(i);
                              stand.speichern();
                            },
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<Regel?> _bearbeiten(BuildContext context, Regel alt) =>
      showDialog<Regel>(context: context, builder: (_) => _RegelDialog(alt));
}

class _RegelDialog extends StatefulWidget {
  const _RegelDialog(this.alt);
  final Regel alt;

  @override
  State<_RegelDialog> createState() => _RegelDialogState();
}

class _RegelDialogState extends State<_RegelDialog> {
  late String? _vorher = widget.alt.vorher;
  late String? _heute = widget.alt.heute;
  late TimeOfDay _zeit = TimeOfDay(hour: widget.alt.stunde, minute: widget.alt.minute);
  late int _seiten = widget.alt.seiten;

  Widget _auswahl(String titel, String? wert, ValueChanged<String?> neu) => Row(children: [
        Expanded(child: Text(titel)),
        DropdownButton<String?>(
          value: wert,
          items: [
            const DropdownMenuItem(value: null, child: Text('egal')),
            for (final c in schichtCodes) DropdownMenuItem(value: c, child: Text(schichtNamen[c]!)),
          ],
          onChanged: neu,
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Regel'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        _auswahl('Schicht am Vortag', _vorher, (v) => setState(() => _vorher = v)),
        _auswahl('Schicht heute', _heute, (v) => setState(() => _heute = v)),
        const Divider(),
        Row(children: [
          const Expanded(child: Text('Zeitung um')),
          TextButton(
            onPressed: () async {
              final z = await showTimePicker(context: context, initialTime: _zeit);
              if (z != null) setState(() => _zeit = z);
            },
            child: Text('${_zeit.hour.toString().padLeft(2, '0')}:${_zeit.minute.toString().padLeft(2, '0')} Uhr',
                style: const TextStyle(fontSize: 18)),
          ),
        ]),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 3, label: Text('3 Seiten')),
            ButtonSegment(value: 4, label: Text('4')),
            ButtonSegment(value: 5, label: Text('5')),
          ],
          selected: {_seiten.clamp(mindestSeiten, hoechstSeiten)},
          onSelectionChanged: (v) => setState(() => _seiten = v.first),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(
          onPressed: () => Navigator.pop(
              context, Regel(vorher: _vorher, heute: _heute, stunde: _zeit.hour, minute: _zeit.minute, seiten: _seiten)),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
