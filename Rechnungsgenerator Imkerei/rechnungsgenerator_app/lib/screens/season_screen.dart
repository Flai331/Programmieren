import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/season_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/zeile_mit_anhang.dart';
import 'season_bundle_screen.dart';
import 'season_task_detail_screen.dart';

/// Saisonale Arbeitslisten: Was steht im Imkerjahr gerade an, und bei wie
/// vielen Völkern ist es schon erledigt?
class SeasonScreen extends StatefulWidget {
  const SeasonScreen({super.key});

  @override
  State<SeasonScreen> createState() => _SeasonScreenState();
}

class _SeasonScreenState extends State<SeasonScreen> {
  static const _peach = Color(0xFFfda085);
  static const _muted = Color(0xFF8a8a94);
  static const _green = Color(0xFF22c55e);

  final _service = SeasonService();
  late Future<SeasonOverview> _future;

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Saison');
    _future = _service.loadOverview();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _service.loadOverview();
    });
  }

  Future<void> _openTask(SeasonTaskStatus status) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SeasonTaskDetailScreen(status: status)),
    );
    if (changed == true) _reload();
  }

  Future<void> _openBundle(SeasonBundleStatus status) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SeasonBundleScreen(status: status)),
    );
    if (changed == true) _reload();
  }

  String _monthLabel(int month) => AppUtils.monthName(month);

  String _windowLabel(SeasonTask t) => t.startMonth == t.endMonth
      ? _monthLabel(t.startMonth)
      : '${_monthLabel(t.startMonth)} – ${_monthLabel(t.endMonth)}';

  @override
  Widget build(BuildContext context) {
    final heute = DateTime.now();

    return FutureBuilder<SeasonOverview>(
      future: _future,
      builder: (ctx, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 40, color: Colors.red),
                const SizedBox(height: 12),
                Text('${snap.error}'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _reload,
                  child: const Text('Neu laden'),
                ),
              ],
            ),
          );
        }

        final stand = snap.data;
        final alle = stand?.tasks ?? const <SeasonTaskStatus>[];
        final alleGruppen = stand?.bundles ?? const <SeasonBundleStatus>[];
        final gruppen = SeasonService.dueBundles(alleGruppen);
        final gruppenVorlauf = SeasonService.upcomingBundles(
          alleGruppen,
          heute,
        );

        // Was oben in einem Gang steht, kommt unten nicht noch einmal
        // einzeln: Seit Build 77 stecken die meisten Arbeiten in einem Gang,
        // und dreimal dieselbe Zeile macht den Bildschirm unlesbar. Welche
        // Arbeiten drin sind, sagt der Gang selbst.
        final obenGezeigt = [...gruppen, ...gruppenVorlauf];
        final einzeln = SeasonService.withoutBundled(alle, obenGezeigt);
        final anstehend = SeasonService.due(einzeln);
        final kommend = SeasonService.upcoming(einzeln, heute);
        final voelker = alle.isEmpty ? 0 : alle.first.total;

        if (voelker == 0) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.event_note_outlined, size: 64, color: _muted),
                  SizedBox(height: 16),
                  Text(
                    'Noch keine aktiven Völker',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Lege zuerst ein Volk an. Die Arbeitslisten richten sich '
                    'nach deinem Bestand.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text(
                '${_monthLabel(heute.month)} · $voelker Völker',
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
              const SizedBox(height: 12),

              // Gruppen zuerst: Wer zum Stand fährt, will eine Packliste für
              // den ganzen Gang und nicht vier einzelne.
              if (gruppen.isNotEmpty) ...[
                _header('In einem Gang', gruppen.length),
                for (final g in gruppen) _bundleCard(g),
                const SizedBox(height: 20),
              ],

              // Der Vorlauf: Mittelwände und Schiede bestellt man nicht in
              // der Woche, in der man sie einsetzt.
              if (gruppenVorlauf.isNotEmpty) ...[
                _header('Vorher besorgen', gruppenVorlauf.length),
                for (final g in gruppenVorlauf) _bundleCard(g),
                const SizedBox(height: 20),
              ],

              _header('Jetzt dran', anstehend.length),
              if (anstehend.isEmpty)
                _hint('In diesem Monat steht nichts an')
              else
                for (final s in anstehend) _taskCard(s, stand),

              const SizedBox(height: 20),
              _header('Als Nächstes', kommend.length),
              if (kommend.isEmpty)
                _hint('Nichts in den nächsten zwei Monaten')
              else
                for (final s in kommend) _taskCard(s, stand, dimmed: true),
            ],
          ),
        );
      },
    );
  }

  Widget _header(String title, int count) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(
      '$title ($count)',
      style: const TextStyle(
        color: _peach,
        fontSize: 14,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(
      child: Text(text, style: const TextStyle(fontSize: 12, color: _muted)),
    ),
  );

  /// Eine Gruppe: eine Packliste für mehrere Arbeiten.
  Widget _bundleCard(SeasonBundleStatus g) {
    final fertig = g.isComplete;
    final farbe = fertig ? _green : _peach;
    // Der Stichtag steht schon auf der Karte: Wer die Liste öffnet, will
    // meist nur wissen, ob es dringend ist.
    final tag = SeasonService.dayOf(g.bundle.id);
    final offeneVoelker = g.openHives.length;
    final offeneSchritte = g.openChores().length;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _openBundle(g),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.checklist_rtl, size: 18, color: farbe),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      g.bundle.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    g.isPreview
                        ? 'ab ${_monthLabel(g.previewMonth!)}'
                        : '${g.tasks.length} Arbeiten',
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
                ],
              ),
              if (tag != null) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.event, size: 12, color: _peach),
                    const SizedBox(width: 6),
                    Text(
                      '${tag.label} · ${SeasonService.dayDistanceLabel(tag)}',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ],
                ),
              ],
              // Im Vorlauf gibt es keinen Fortschritt: Der neue Durchgang
              // hat nicht begonnen, und der alte sagt nichts über ihn.
              if (!g.isPreview) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: g.progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF26262c),
                    valueColor: AlwaysStoppedAnimation(farbe),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      g.isPreview
                          ? (g.hiveCount == 1
                                ? 'Packliste für dein Volk'
                                : 'Packliste für alle ${g.hiveCount} Völker')
                          : fertig
                          ? 'Alles erledigt'
                          : '${g.doneCount} von ${g.total} Handgriffen',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                  // Steht nur noch ein eigener Schritt offen, wäre
                  // „0 Völker offen" eine falsche Auskunft – dann steht da,
                  // was wirklich fehlt.
                  if (!g.isPreview && offeneVoelker > 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      '$offeneVoelker Völker offen',
                      style: const TextStyle(
                        fontSize: 11,
                        color: _peach,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ] else if (!g.isPreview && offeneSchritte > 0) ...[
                    const SizedBox(width: 8),
                    Text(
                      offeneSchritte == 1
                          ? '1 Schritt offen'
                          : '$offeneSchritte Schritte offen',
                      style: const TextStyle(
                        fontSize: 11,
                        color: _peach,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Was an den Ständen der offenen Völker gerade blüht — aus dem
  /// Blühkalender.
  ///
  /// Nur, wenn dort etwas eingetragen ist: Ein Satz „nichts blüht" wäre an
  /// jedem Stand falsch, an dem er nur noch nichts eingetragen hat.
  List<Widget> _bloomLines(SeasonOverview stand, SeasonTaskStatus s) {
    final zeilen = stand.bloomingFor(s);
    if (zeilen.isEmpty) return const [];
    return [
      const SizedBox(height: 8),
      for (final (ort, fenster) in zeilen)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.local_florist, size: 12, color: _green),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$ort: ${_bloomText(stand.today, fenster)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: _green,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  /// „Raps blüht seit 4 Tagen · Löwenzahn blüht seit 11 Tagen"
  ///
  /// [heute] kommt aus der Übersicht und wird hier **nicht** selbst
  /// geholt: Sonst stünde über einer Karte ein anderer Tag als in der
  /// Rechnung, die sie füllt.
  String _bloomText(YearDay heute, List<BloomWindow> fenster) => [
    for (final f in fenster)
      '${f.plant} ${f.statusOn(heute)?.label ?? ''}'.trim(),
  ].join(' · ');

  Widget _taskCard(
    SeasonTaskStatus s,
    SeasonOverview? stand, {
    bool dimmed = false,
  }) {
    final fertig = s.isComplete;
    final farbe = fertig ? _green : _peach;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _openTask(s),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Der Zeitraum rechts wird nicht gekürzt — „Mai bis Juli"
              // halb dastehen zu lassen hilft niemandem. Bei großer
              // Schrift steht er unter dem Namen der Arbeit.
              ZeileMitAnhang(
                engerAls: 300,
                inhalt: Row(
                  children: <Widget>[
                    Icon(
                      fertig
                          ? Icons.check_circle_outline
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: dimmed ? _muted : farbe,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.task.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: dimmed ? _muted : null,
                        ),
                      ),
                    ),
                  ],
                ),
                anhang: Text(
                  _windowLabel(s.task),
                  style: const TextStyle(fontSize: 10, color: _muted),
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: s.progress,
                  minHeight: 6,
                  backgroundColor: const Color(0xFF26262c),
                  valueColor: AlwaysStoppedAnimation(dimmed ? _muted : farbe),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  // Der linke Text nimmt den Platz, der übrig bleibt, und
                  // bricht bei großer Schrift um. Ein Spacer stand hier
                  // nicht mehr: Er hätte sich als drittes dehnbares Kind
                  // selbst ein Drittel genommen, und der Text wäre
                  // umgebrochen, obwohl noch Platz da war.
                  Expanded(
                    child: Text(
                      fertig
                          ? 'Alle ${s.total} Völker erledigt'
                          : '${s.doneCount} von ${s.total} Völkern erledigt',
                      style: const TextStyle(fontSize: 11, color: _muted),
                    ),
                  ),
                  if (!fertig) ...[
                    const SizedBox(width: 8),
                    Text(
                      '${s.openCount} offen',
                      style: TextStyle(
                        fontSize: 11,
                        color: dimmed ? _muted : _peach,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              if (stand != null) ..._bloomLines(stand, s),
            ],
          ),
        ),
      ),
    );
  }
}
