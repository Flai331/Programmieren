import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/bloom_service.dart';
import '../widgets/apiary_picker.dart';
import '../widgets/dictate_button.dart';
import '../widgets/name_picker.dart';

const _muted = Color(0xFF8a8a94);
const _peach = Color(0xFFfda085);
const _red = Color(0xFFff6b7a);
const _card = Color(0xFF18181c);
const _line = Color(0x14ffffff);
const _green = Color(0xFF7bd389);

/// Der Blühkalender: wann welche Tracht an welchem Stand blüht.
///
/// **Die App bringt keine Blütezeiten mit.** In Soltau blüht der Raps
/// Wochen nach dem am Oberrhein, und eine mitgelieferte Zahl wäre an jedem
/// zweiten Stand falsch. Darum ist der Kalender am ersten Tag leer: Der
/// Imker trägt einen Zeitraum ein, und was er draußen sieht, berichtigt ihn
/// über die Jahre.
///
/// Zwei Eingaben, ein Ergebnis: der **eingetragene Zeitraum** als Grundlage
/// und einzelne **Beobachtungen** („Raps blüht an — 28.4."). Was im Balken
/// steht, rechnet `BloomWindow` daraus; gespeichert wird es nicht, und
/// beides bleibt sichtbar, damit keine Zahl ohne Herkunft dasteht.
class BloomCalendarScreen extends StatefulWidget {
  const BloomCalendarScreen({super.key});

  @override
  State<BloomCalendarScreen> createState() => _BloomCalendarScreenState();
}

class _BloomCalendarScreenState extends State<BloomCalendarScreen> {
  final BloomService _dienst = BloomService();

  BloomOverview? _stand;

  /// Der gewählte Stand oder null für „alle".
  String? _filter;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final stand = await _dienst.loadOverview();
    if (!mounted) return;
    setState(() {
      _stand = stand;
      // Ein Stand, den es nicht mehr gibt, darf den Kalender nicht leer
      // aussehen lassen.
      if (_filter != null && !stand.locations.contains(_filter)) {
        _filter = null;
      }
    });
  }

  /// Die Zeilen, die der Filter übrig lässt.
  List<BloomWindow> get _zeilen {
    final stand = _stand;
    if (stand == null) return const [];
    final gewaehlt = _filter;
    if (gewaehlt == null) return stand.windows;
    return stand.forLocation(gewaehlt);
  }

  @override
  Widget build(BuildContext context) {
    final stand = _stand;
    return Scaffold(
      appBar: AppBar(title: const Text('Blühkalender')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _neuePflanze,
        backgroundColor: _peach,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Pflanze'),
      ),
      body: stand == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, fabPadding(context)),
              children: [
                const Text(
                  'Wann welche Tracht an welchem Stand blüht. Die App bringt '
                  'keine Blütezeiten mit – in deiner Lage blüht es anders '
                  'als im Lehrbuch. Trag einen Zeitraum ein; was du draußen '
                  'siehst, berichtigt ihn über die Jahre.',
                  style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
                ),
                const SizedBox(height: 14),
                if (stand.locations.length > 1) ...[
                  _filterLeiste(stand),
                  const SizedBox(height: 12),
                ],
                _jetztKarte(stand),
                const SizedBox(height: 14),
                if (_zeilen.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 20),
                    child: Text(
                      'Noch keine Pflanze. Leg eine an – dann steht sie hier '
                      'mit ihrem Balken im Jahr.',
                      style: TextStyle(fontSize: 13, color: _muted),
                    ),
                  )
                else ...[
                  _monatsKopf(),
                  const SizedBox(height: 4),
                  for (final fenster in _zeilen) _zeile(stand, fenster),
                ],
                const SizedBox(height: 18),
                const Text(
                  'Eine Meldung aufs Handy schickt der Kalender nicht. Was '
                  'gerade blüht, steht im Saisonplan bei den Arbeiten an dem '
                  'Stand.',
                  style: TextStyle(fontSize: 10, color: _muted, height: 1.35),
                ),
              ],
            ),
    );
  }

  /// Die Standfilter. `Wrap` und keine seitwärts geschobene Leiste: Bei
  /// großer Systemschrift läge ihr Ende sonst außerhalb des Bildes.
  Widget _filterLeiste(BloomOverview stand) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _chip('alle Stände', _filter == null, () {
        setState(() => _filter = null);
      }),
      for (final ort in stand.locations)
        _chip(ort, _filter == ort, () {
          setState(() => _filter = ort);
        }),
    ],
  );

  Widget _chip(String text, bool aktiv, VoidCallback onTap) => ChoiceChip(
    label: Text(text),
    selected: aktiv,
    onSelected: (_) => onTap(),
    selectedColor: _peach.withValues(alpha: 0.25),
  );

  /// Was heute blüht — die Auskunft, für die er den Kalender aufmacht.
  Widget _jetztKarte(BloomOverview stand) {
    final jetzt = [
      for (final f in _zeilen)
        if (f.statusOn(stand.today)?.isBlooming ?? false) f,
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: jetzt.isEmpty ? _line : _green),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_florist,
                size: 16,
                color: jetzt.isEmpty ? _muted : _green,
              ),
              const SizedBox(width: 8),
              // Das Datum steht ganz da: Bei großer Schrift bricht die
              // Zeile um, statt über den Rand hinauszulaufen.
              Expanded(
                child: Text(
                  'Heute, ${stand.today.label}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (jetzt.isEmpty)
            const Text(
              'Nach deinen Einträgen blüht heute nichts.',
              style: TextStyle(fontSize: 12, color: _muted, height: 1.4),
            )
          else
            for (final f in jetzt)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${f.plant}${f.location == null ? '' : ' · ${f.location}'}'
                  ' — ${f.statusOn(stand.today)!.label}',
                  style: const TextStyle(fontSize: 12, height: 1.4),
                ),
              ),
        ],
      ),
    );
  }

  /// Die Monatsbuchstaben über den Balken.
  Widget _monatsKopf() => Row(
    children: [
      const SizedBox(width: 86),
      for (final m in const [
        'J',
        'F',
        'M',
        'A',
        'M',
        'J',
        'J',
        'A',
        'S',
        'O',
        'N',
        'D',
      ])
        Expanded(
          child: Text(
            m,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9, color: _muted),
          ),
        ),
    ],
  );

  Widget _zeile(BloomOverview stand, BloomWindow fenster) {
    final status = fenster.statusOn(stand.today);
    final beschriftung = fenster.location == null
        ? fenster.plant
        : '${fenster.plant}\n${fenster.location}';
    return InkWell(
      onTap: () => _oeffnen(fenster),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 86,
              child: Text(
                beschriftung,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: (status?.isBlooming ?? false) ? _green : Colors.white,
                ),
              ),
            ),
            Expanded(child: _balken(stand, fenster)),
            const SizedBox(width: 8),
            SizedBox(
              width: 92,
              child: Text(
                status?.label ?? 'kein Zeitraum',
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 10, color: _muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Der Balken über das Jahr, mit einer Linie auf heute.
  ///
  /// Läuft die Blüte über den Jahreswechsel, sind es **zwei** Stücke: von
  /// ihrem Beginn bis zum Jahresende und vom Jahresanfang bis zu ihrem
  /// Ende. Ein Stück wäre bei der Hasel die halbe falsche Jahreshälfte.
  Widget _balken(BloomOverview stand, BloomWindow fenster) {
    final von = fenster.from;
    final bis = fenster.to;
    return LayoutBuilder(
      builder: (ctx, mass) {
        final breite = mass.maxWidth;
        double x(int tag) => (tag - 1) / 365 * breite;
        final stuecke = <(double, double)>[];
        if (von != null && bis != null) {
          if (von.dayOfYear <= bis.dayOfYear) {
            stuecke.add((x(von.dayOfYear), x(bis.dayOfYear + 1)));
          } else {
            stuecke.add((x(von.dayOfYear), breite));
            stuecke.add((0, x(bis.dayOfYear + 1)));
          }
        }
        return SizedBox(
          height: 16,
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: _line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              for (final (links, rechts) in stuecke)
                Positioned(
                  left: links,
                  width: (rechts - links).clamp(2.0, breite),
                  top: 3,
                  bottom: 3,
                  child: Container(
                    decoration: BoxDecoration(
                      color: _peach,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              Positioned(
                left: x(stand.today.dayOfYear),
                top: 0,
                bottom: 0,
                child: Container(width: 1.5, color: Colors.white70),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Der Eintrag derselben Pflanze, der für **alle** Stände gilt.
  ///
  /// Nur für ein Fenster mit Stand: Nimmt der Imker dessen eigenen Zeitraum
  /// weg, gilt an diesem Stand wieder der allgemeine – das muss in der
  /// Rückfrage stehen, sonst weiß er nicht, was danach dasteht.
  BloomWindow? _allgemeinerEintrag(BloomOverview stand, BloomWindow fenster) {
    if (fenster.location == null) return null;
    for (final f in stand.windows) {
      if (f.plant == fenster.plant && f.location == null) return f;
    }
    return null;
  }

  Future<void> _neuePflanze() async {
    final fertig = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      builder: (_) => _SpanSheet(dienst: _dienst),
    );
    if (fertig == true) await _laden();
  }

  Future<void> _oeffnen(BloomWindow fenster) async {
    final stand = _stand;
    if (stand == null) return;
    final fertig = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      builder: (_) => _PlantSheet(
        dienst: _dienst,
        fenster: fenster,
        heute: stand.today,
        // Der Eintrag derselben Pflanze ohne Stand – auf den fällt dieser
        // Stand zurück, wenn sein eigener Zeitraum weggenommen wird.
        allgemein: _allgemeinerEintrag(stand, fenster),
        beobachtungen: [
          for (final b in stand.sightings)
            if (b.plant == fenster.plant &&
                (fenster.location == null || b.location == fenster.location))
              b,
        ],
      ),
    );
    if (fertig == true) await _laden();
  }
}

/// Zeitraum anlegen oder ändern.
class _SpanSheet extends StatefulWidget {
  final BloomService dienst;

  /// Die Pflanze, wenn sie schon dasteht — dann ist der Name festgelegt.
  final BloomWindow? fenster;

  const _SpanSheet({required this.dienst, this.fenster});

  @override
  State<_SpanSheet> createState() => _SpanSheetState();
}

class _SpanSheetState extends State<_SpanSheet> {
  final TextEditingController _notiz = TextEditingController();

  String? _pflanze;
  String? _stand;
  YearDay? _von;
  YearDay? _bis;
  bool _speichert = false;

  @override
  void initState() {
    super.initState();
    final f = widget.fenster;
    if (f != null) {
      _pflanze = f.plant;
      _stand = f.location;
      _von = f.own?.from ?? f.from;
      _bis = f.own?.to ?? f.to;
      _notiz.text = f.own?.note ?? '';
    }
  }

  @override
  void dispose() {
    _notiz.dispose();
    super.dispose();
  }

  Future<void> _tagWaehlen({required bool anfang}) async {
    final jetzt = DateTime.now();
    final vorhanden = anfang ? _von : _bis;
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: (vorhanden ?? YearDay.of(jetzt)).inYear(jetzt.year),
      firstDate: DateTime(jetzt.year, 1, 1),
      lastDate: DateTime(jetzt.year, 12, 31),
      helpText: anfang
          ? 'Erster Blühtag – das Jahr zählt nicht'
          : 'Letzter Blühtag – das Jahr zählt nicht',
    );
    if (gewaehlt == null) return;
    setState(() {
      final tag = YearDay.of(gewaehlt);
      if (anfang) {
        _von = tag;
      } else {
        _bis = tag;
      }
    });
  }

  Future<void> _speichern() async {
    final name = (_pflanze ?? '').trim();
    final von = _von;
    final bis = _bis;
    if (name.isEmpty || von == null || bis == null) return;
    setState(() => _speichert = true);
    await widget.dienst.saveSpan(
      id: widget.fenster?.own?.id,
      plant: name,
      location: _stand,
      from: von,
      to: bis,
      note: _notiz.text,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final fest = widget.fenster != null;
    final bereit =
        (_pflanze ?? '').trim().isNotEmpty && _von != null && _bis != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              fest ? 'Zeitraum ändern' : 'Pflanze aufnehmen',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Was du hier einträgst, ist die Grundlage. Beobachtungen '
              'berichtigen sie später, ohne sie zu überschreiben.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            if (fest)
              Text(
                _pflanze ?? '',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              NamePickerField(
                feld: NameFields.plant,
                wert: _pflanze,
                decoration: const InputDecoration(
                  labelText: 'Trachtpflanze',
                  border: OutlineInputBorder(),
                ),
                onChanged: (w) => setState(() => _pflanze = w),
              ),
            const SizedBox(height: 12),
            ApiaryPickerField(
              wert: _stand,
              leerText: 'alle Stände',
              decoration: const InputDecoration(
                labelText: 'Stand (darf leer bleiben)',
                border: OutlineInputBorder(),
                helperText:
                    'Leer heißt: gilt überall, wo nichts anderes '
                    'eingetragen ist.',
                helperMaxLines: 2,
              ),
              onChanged: (w) => setState(() => _stand = w),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _tagWaehlen(anfang: true),
                    child: Text(_von == null ? 'blüht ab …' : _von!.label),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _tagWaehlen(anfang: false),
                    child: Text(_bis == null ? 'blüht bis …' : _bis!.label),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notiz,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notiz',
                border: OutlineInputBorder(),
              ),
            ),
            DictateButton(
              controller: _notiz,
              prompt: 'Notiz zur Blütezeit',
              accent: _peach,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Abbrechen'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: bereit && !_speichert ? _speichern : null,
                  style: FilledButton.styleFrom(backgroundColor: _peach),
                  child: const Text('Speichern'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Eine Pflanze in der Hand: Zeitraum, Herkunft, Beobachtungen.
class _PlantSheet extends StatefulWidget {
  final BloomService dienst;
  final BloomWindow fenster;
  final YearDay heute;
  final List<BloomSighting> beobachtungen;

  /// Der Eintrag derselben Pflanze für alle Stände, falls dieses Fenster an
  /// einem Stand hängt – siehe `_allgemeinerEintrag`.
  final BloomWindow? allgemein;

  const _PlantSheet({
    required this.dienst,
    required this.fenster,
    required this.heute,
    required this.beobachtungen,
    this.allgemein,
  });

  @override
  State<_PlantSheet> createState() => _PlantSheetState();
}

class _PlantSheetState extends State<_PlantSheet> {
  @override
  Widget build(BuildContext context) {
    final f = widget.fenster;
    final status = f.statusOn(widget.heute);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              f.plant,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (f.location != null)
              Text(
                f.location!,
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
            const SizedBox(height: 10),
            if (f.hasSpan)
              Text(
                '${f.from!.label} bis ${f.to!.label}'
                '${status == null ? '' : ' · ${status.label}'}',
                style: const TextStyle(fontSize: 13, height: 1.4),
              )
            else
              const Text(
                'Noch kein Zeitraum.',
                style: TextStyle(fontSize: 13, color: _muted),
              ),
            const SizedBox(height: 4),
            Text(f.source, style: const TextStyle(fontSize: 11, color: _muted)),
            if (f.sightingCount > 0) ...[
              const SizedBox(height: 4),
              Text(
                _streuungSatz(f),
                style: const TextStyle(
                  fontSize: 11,
                  color: _muted,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _zeitraum,
                    icon: const Icon(Icons.edit_calendar, size: 16),
                    label: const Text('Zeitraum'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _beobachten,
                    style: FilledButton.styleFrom(backgroundColor: _peach),
                    icon: const Icon(Icons.visibility, size: 16),
                    label: const Text('Gesehen'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Beobachtungen',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            if (widget.beobachtungen.isEmpty)
              const Text(
                'Noch keine. Trag beim nächsten Gang ein, wann es anfängt – '
                'nach zwei Jahren rechnet der Kalender damit.',
                style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
              )
            else
              for (final b in widget.beobachtungen) _beobachtungsZeile(b),
            const SizedBox(height: 16),
            // Nur, wenn an dieser Zeile ein eigener Zeitraum hängt: Was
            // nicht eingetragen ist, kann man nicht wegnehmen, und der
            // Eintrag für alle Stände gehört nicht hierher (`ownHere`).
            if (f.ownHere != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _zeitraumWegnehmen,
                  style: TextButton.styleFrom(foregroundColor: _muted),
                  icon: const Icon(Icons.event_busy, size: 16),
                  label: const Text('Eingetragenen Zeitraum wegnehmen'),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _loeschen,
                style: TextButton.styleFrom(foregroundColor: _red),
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Pflanze aus dem Kalender nehmen'),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                // false: Jeder Weg, der etwas ändert, schließt dieses Blatt
                // selbst mit true. „Fertig" hat nichts geändert, also muss
                // die Liste auch nicht neu laden.
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Fertig'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Woher der gerechnete Zeitraum kommt, mit Zahlen statt Behauptungen.
  String _streuungSatz(BloomWindow f) {
    final teile = <String>[];
    if (f.beginCount > 0) {
      teile.add(
        'Beginn aus ${f.beginCount} '
        '${f.beginCount == 1 ? 'Beobachtung' : 'Beobachtungen'}'
        '${(f.beginSpread ?? 0) > 0 ? ', ${f.beginSpread} Tage Streuung' : ''}',
      );
    }
    if (f.endCount > 0) {
      teile.add(
        'Ende aus ${f.endCount} '
        '${f.endCount == 1 ? 'Beobachtung' : 'Beobachtungen'}'
        '${(f.endSpread ?? 0) > 0 ? ', ${f.endSpread} Tage Streuung' : ''}',
      );
    }
    return teile.join(' · ');
  }

  Widget _beobachtungsZeile(BloomSighting b) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(
          b.isBegin ? Icons.play_arrow : Icons.stop,
          size: 14,
          color: b.isBegin ? _green : _muted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${BloomSighting.kindLabel(b.kind)} am '
            '${b.seenOn.day}.${b.seenOn.month}.${b.seenOn.year}'
            ' · ${b.location}'
            '${b.note == null ? '' : ' — ${b.note}'}',
            style: const TextStyle(fontSize: 11, height: 1.35),
          ),
        ),
        IconButton(
          onPressed: () => _beobachtungLoeschen(b),
          icon: const Icon(Icons.close, size: 14, color: _muted),
          visualDensity: VisualDensity.compact,
          tooltip: 'Beobachtung löschen',
        ),
      ],
    ),
  );

  Future<void> _zeitraum() async {
    final fertig = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      builder: (_) =>
          _SpanSheet(dienst: widget.dienst, fenster: widget.fenster),
    );
    if (fertig == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _beobachten() async {
    final fertig = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _card,
      builder: (_) => _SightingSheet(
        dienst: widget.dienst,
        plant: widget.fenster.plant,
        location: widget.fenster.location,
      ),
    );
    if (fertig == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _beobachtungLoeschen(BloomSighting b) async {
    await widget.dienst.deleteSighting(b.id);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  /// Den von Hand eingetragenen Zeitraum wegnehmen – die Beobachtungen
  /// bleiben.
  ///
  /// Das ist der Weg zurück, wenn die im Winter getippte Zahl nicht stimmt:
  /// Was draußen gesehen wurde, trägt den Kalender dann allein. Darum sagt
  /// die Rückfrage, was danach dasteht — ohne diesen Satz wüsste er nicht,
  /// ob die Pflanze verschwindet oder bleibt.
  Future<void> _zeitraumWegnehmen() async {
    final f = widget.fenster;
    final eigener = f.ownHere;
    if (eigener == null) return;

    // Was danach dasteht, wird nicht noch einmal ausgerechnet: Hier steht
    // dieselbe Zeile, wie sie ohne den eigenen Zeitraum aussähe – der
    // Eintrag für alle Stände als Grundlage, die Beobachtungen unverändert.
    // Welcher Tag daraus im Kalender erscheint, weiß [BloomWindow].
    final nachher = BloomWindow(
      plant: f.plant,
      location: f.location,
      own: widget.allgemein?.ownHere,
      seenFrom: f.seenFrom,
      seenTo: f.seenTo,
      beginCount: f.beginCount,
      endCount: f.endCount,
      beginSpread: f.beginSpread,
      endSpread: f.endSpread,
      scattered: f.scattered,
    );

    final String danach;
    if (!nachher.hasSpan) {
      danach =
          'Danach steht zu dieser Pflanze kein Zeitraum mehr im Kalender – '
          'erst die nächste Beobachtung bringt sie zurück.';
    } else {
      // Steht danach der Eintrag für alle Stände dahinter, sagt „von dir
      // eingetragen" zu wenig – er gilt dann nicht mehr nur hier.
      final woher = nachher.ownHere == null && nachher.own != null
          ? 'aus dem Eintrag für alle Stände'
          : nachher.source;
      danach =
          'Danach steht im Kalender: ${nachher.from!.label} bis '
          '${nachher.to!.label} ($woher).';
    }

    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zeitraum wegnehmen?'),
        content: Text(
          '${eigener.from.label} bis ${eigener.to.label} wird gelöscht. '
          'Die Beobachtungen bleiben. $danach',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Wegnehmen'),
          ),
        ],
      ),
    );
    if (sicher != true) return;
    await widget.dienst.deleteSpan(eigener.id);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _loeschen() async {
    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${widget.fenster.plant} löschen?'),
        content: Text(
          'Der Zeitraum und ${widget.beobachtungen.length} '
          '${widget.beobachtungen.length == 1 ? 'Beobachtung' : 'Beobachtungen'}'
          ' gehen mit. Das lässt sich nicht zurücknehmen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Nein'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: _red),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (sicher != true) return;
    await widget.dienst.deletePlant(widget.fenster.plant);
    if (!mounted) return;
    Navigator.pop(context, true);
  }
}

/// Eine Beobachtung eintragen.
class _SightingSheet extends StatefulWidget {
  final BloomService dienst;
  final String plant;

  /// Der Stand aus der Zeile — darf geändert werden, denn gesehen wird an
  /// einem bestimmten Stand.
  final String? location;

  const _SightingSheet({
    required this.dienst,
    required this.plant,
    this.location,
  });

  @override
  State<_SightingSheet> createState() => _SightingSheetState();
}

class _SightingSheetState extends State<_SightingSheet> {
  final TextEditingController _notiz = TextEditingController();

  String _art = BloomSighting.begins;
  String? _stand;
  late DateTime _tag;
  bool _speichert = false;

  @override
  void initState() {
    super.initState();
    _stand = widget.location;
    _tag = DateTime.now();
  }

  @override
  void dispose() {
    _notiz.dispose();
    super.dispose();
  }

  Future<void> _tagWaehlen() async {
    final jetzt = DateTime.now();
    final gewaehlt = await showDatePicker(
      context: context,
      initialDate: _tag,
      // Nach vorn nicht: Was noch nicht war, hat er nicht gesehen.
      firstDate: DateTime(jetzt.year - 10, 1, 1),
      lastDate: jetzt,
      helpText: 'Wann hast du es gesehen?',
    );
    if (gewaehlt == null) return;
    setState(() => _tag = gewaehlt);
  }

  Future<void> _speichern() async {
    final ort = (_stand ?? '').trim();
    if (ort.isEmpty) return;
    setState(() => _speichert = true);
    await widget.dienst.saveSighting(
      plant: widget.plant,
      location: ort,
      kind: _art,
      seenOn: _tag,
      note: _notiz.text,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final bereit = (_stand ?? '').trim().isNotEmpty && !_speichert;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${widget.plant} – gesehen',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Zwei Jahre reichen schon, damit der Kalender mit deinen Tagen '
              'rechnet statt mit dem eingetragenen Zeitraum.',
              style: TextStyle(fontSize: 11, color: _muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final art in BloomSighting.kinds)
                  ChoiceChip(
                    label: Text(BloomSighting.kindLabel(art)),
                    selected: _art == art,
                    onSelected: (_) => setState(() => _art = art),
                    selectedColor: _peach.withValues(alpha: 0.25),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ApiaryPickerField(
              wert: _stand,
              decoration: const InputDecoration(
                labelText: 'Stand',
                border: OutlineInputBorder(),
              ),
              onChanged: (w) => setState(() => _stand = w),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _tagWaehlen,
              icon: const Icon(Icons.event, size: 16),
              label: Text('${_tag.day}.${_tag.month}.${_tag.year}'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notiz,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notiz',
                border: OutlineInputBorder(),
              ),
            ),
            DictateButton(
              controller: _notiz,
              prompt: 'Notiz zur Beobachtung',
              accent: _peach,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Abbrechen'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: bereit ? _speichern : null,
                  style: FilledButton.styleFrom(backgroundColor: _peach),
                  child: const Text('Eintragen'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
