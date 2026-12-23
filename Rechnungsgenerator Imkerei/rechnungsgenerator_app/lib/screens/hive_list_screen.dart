import 'package:beebrain/utils/fab_padding.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/database_service.dart';
import '../widgets/relocate_prompt.dart';
import 'hive_edit_screen.dart';

class HiveListScreen extends StatefulWidget {
  const HiveListScreen({super.key});

  @override
  State<HiveListScreen> createState() => _HiveListScreenState();
}

class _HiveListScreenState extends State<HiveListScreen> {
  final _db = DatabaseService();
  static const _peach = Color(0xFFfda085);
  static const _grau = Color(0xFF8a8a94);

  late Future<_HiveOverview> _future;
  String _filter = 'aktiv'; // aktiv | alle | abgegeben | eingegangen

  /// Die Völker, über denen eine Art-Zwischenzeile steht. Bei ihnen bleibt
  /// die Art in der Karte weg: Sie stünde ein zweites Mal da.
  final Set<String> _artImKopf = {};

  /// Blöcke je Stand statt einer durchgehenden Liste – so geht die Liste
  /// ab Werk auf: am Stand sucht man die Völker eines Standes beieinander,
  /// und darin noch einmal nach Art.
  bool _nachStand = true;

  /// Die angekreuzten Völker. Leer heißt: nichts ausgewählt, die Liste
  /// verhält sich wie immer. Es gibt keinen eigenen „Auswahlmodus" — das
  /// erste lange Tippen kreuzt an, und mit dem letzten Haken ist es vorbei.
  final Set<String> _auswahl = {};

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  /// Völker und die jeweils jüngste Maßnahme in einem Zug laden, damit
  /// Liste und Zusatzzeile immer denselben Stand zeigen.
  Future<_HiveOverview> _load() async {
    final hives = await _db.getAllHives();
    final latest = await _db.getLatestActionPerHive();
    return _HiveOverview(hives, latest);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  /// „heute", „gestern", „vor 5 Tagen" – Abstand zur letzten Maßnahme.
  String _relativeDays(DateTime date) {
    final heute = DateUtils.dateOnly(DateTime.now());
    final tage = heute.difference(DateUtils.dateOnly(date)).inDays;
    if (tage <= 0) return 'heute';
    if (tage == 1) return 'gestern';
    if (tage < 7) return 'vor $tage Tagen';
    if (tage < 14) return 'vor 1 Woche';
    if (tage < 70) return 'vor ${(tage / 7).round()} Wochen';
    return 'vor ${(tage / 30).round()} Monaten';
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'aktiv':       return const Color(0xFF22c55e);
      case 'abgegeben':   return const Color(0xFF8a8a94);
      case 'eingegangen': return const Color(0xFFff6b7a);
      default:            return const Color(0xFF8a8a94);
    }
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'aktiv':       return 'Aktiv';
      case 'abgegeben':   return 'Abgegeben';
      case 'eingegangen': return 'Eingegangen';
      default:            return s;
    }
  }

  void _umschalten(HiveModel h) {
    setState(() {
      if (!_auswahl.remove(h.id)) _auswahl.add(h.id);
    });
  }

  Future<void> _umsetzen(List<HiveModel> sichtbar) async {
    final gewaehlt =
        sichtbar.where((h) => _auswahl.contains(h.id)).toList(growable: false);
    if (gewaehlt.isEmpty) return;

    final bewegt = await askToRelocate(context, hives: gewaehlt);
    if (!mounted || bewegt == null) return;
    setState(_auswahl.clear);
    _reload();
    if (bewegt > 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(bewegt == 1
            ? 'Ein Volk umgesetzt'
            : '$bewegt Völker umgesetzt'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<_HiveOverview>(
        future: _future,
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final overview = snap.data ?? const _HiveOverview([], {});
          final all = overview.hives;

          if (all.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.hive_outlined,
                      size: 64, color: _grau),
                  const SizedBox(height: 16),
                  const Text('Noch keine Völker erfasst'),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const HiveEditScreen()),
                      );
                      _reload();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Erstes Volk anlegen'),
                  ),
                ],
              ),
            );
          }

          final gefiltert = _filter == 'alle'
              ? all
              : all.where((h) => h.status == _filter).toList();

          // Immer nach Stand geordnet, auch in der durchgehenden Liste:
          // Am Stand geht man die Plätze der Reihe nach ab, nicht die
          // Nummern quer über alle Stände.
          final sichtbar = HiveOrder.byApiary(gefiltert);

          return Column(
            children: [
              // Filter-Chips
              // Umbruch statt Seitwärtsscrollen: Ein Filter, der rechts aus dem
              // Bild läuft, sieht aus wie einer, den es nicht gibt.
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final f in ['aktiv', 'alle', 'abgegeben', 'eingegangen'])
                      ChoiceChip(
                        label: Text(f == 'alle'
                            ? 'Alle (${all.length})'
                            : '${_statusLabel(f)} (${all.where((h) => h.status == f).length})'),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                        selectedColor: f == 'alle'
                            ? _peach
                            : _statusColor(f).withAlpha(204),
                        labelStyle: TextStyle(
                          color: _filter == f ? Colors.white : null,
                          fontWeight:
                              _filter == f ? FontWeight.w600 : null,
                        ),
                      ),
                  ],
                ),
              ),
              _kopfzeile(sichtbar),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: sichtbar.isEmpty
                      ? Center(
                          child: Text(
                            'Keine ${_statusLabel(_filter)}',
                            style: const TextStyle(color: _grau),
                          ),
                        )
                      : _liste(sichtbar, overview),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _auswahl.isNotEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: _peach,
              foregroundColor: Colors.white,
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HiveEditScreen()),
                );
                _reload();
              },
              icon: const Icon(Icons.add),
              label: const Text('Neues Volk'),
            ),
    );
  }

  /// Die Zeile über der Liste: entweder der Umschalter oder, sobald etwas
  /// angekreuzt ist, was damit geschehen soll.
  Widget _kopfzeile(List<HiveModel> sichtbar) {
    if (_auswahl.isNotEmpty) {
      final anzahl =
          sichtbar.where((h) => _auswahl.contains(h.id)).length;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Auswahl aufheben',
              icon: const Icon(Icons.close),
              onPressed: () => setState(_auswahl.clear),
            ),
            Expanded(
              child: Text(
                anzahl == 1 ? '1 ausgewählt' : '$anzahl ausgewählt',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _peach),
              onPressed: anzahl == 0 ? null : () => _umsetzen(sichtbar),
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Umsetzen'),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                    value: false,
                    label: Text('Liste'),
                    icon: Icon(Icons.view_list, size: 16)),
                ButtonSegment(
                    value: true,
                    label: Text('Nach Stand'),
                    icon: Icon(Icons.location_on_outlined, size: 16)),
              ],
              selected: {_nachStand},
              showSelectedIcon: false,
              onSelectionChanged: (wahl) =>
                  setState(() => _nachStand = wahl.first),
            ),
          ),
        ],
      ),
    );
  }

  Widget _liste(List<HiveModel> sichtbar, _HiveOverview overview) {
    // Kopfzeilen und Völker in einer Liste: So bleibt der ListView.builder
    // erhalten, und bei zweihundert Völkern wird nur gebaut, was man sieht.
    final zeilen = <Object>[];
    _artImKopf.clear();
    if (_nachStand) {
      HiveOrder.groupByApiary(sichtbar).forEach((stand, voelker) {
        zeilen.add(_Kopf(stand, voelker.length));
        // Unter dem Stand noch einmal nach Art: Am Stand sucht man die
        // Wirtschaftsvölker beieinander, nicht Reihe für Reihe
        // durcheinander. Eine einzige Art bekommt keine Zwischenzeile —
        // sie stünde über allem, was darunter sowieso steht.
        final nachArt = HiveOrder.groupByKind(voelker);
        if (nachArt.length < 2) {
          zeilen.addAll(voelker);
          return;
        }
        nachArt.forEach((art, davon) {
          zeilen.add(_ArtKopf(art, davon.length));
          zeilen.addAll(davon);
          _artImKopf.addAll(davon.map((v) => v.id));
        });
      });
    } else {
      zeilen.addAll(sichtbar);
    }

    return ListView.builder(
      // Das Polster unten wächst mit der Schrift: Der Schwebeknopf
      // „Neues Volk" wird mit ihr größer und deckte sonst die letzte Zeile zu.
      padding: EdgeInsets.fromLTRB(16, 0, 16, fabPadding(context)),
      itemCount: zeilen.length,
      itemBuilder: (_, i) {
        final zeile = zeilen[i];
        if (zeile is _Kopf) return _standKopf(zeile);
        if (zeile is _ArtKopf) return _artKopf(zeile);
        return _volkKarte(zeile as HiveModel, overview);
      },
    );
  }

  Widget _standKopf(_Kopf kopf) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(
          children: [
            const Icon(Icons.location_on_outlined, size: 16, color: _peach),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                kopf.stand.isEmpty ? 'ohne Stand' : kopf.stand,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text('${kopf.anzahl}',
                style: const TextStyle(fontSize: 12, color: _grau)),
          ],
        ),
      );

  /// Die Zwischenzeile je Art unter einer Standüberschrift.
  Widget _artKopf(_ArtKopf kopf) => Padding(
        padding: const EdgeInsets.only(left: 22, top: 2, bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                kopf.art.isEmpty
                    ? 'ohne Art'
                    : HiveKinds.labelOf(kopf.art).toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: _grau,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text('${kopf.anzahl}',
                style: const TextStyle(fontSize: 11, color: _grau)),
          ],
        ),
      );

  Widget _volkKarte(HiveModel h, _HiveOverview overview) {
    final color = _statusColor(h.status);
    final angekreuzt = _auswahl.contains(h.id);
    final waehlt = _auswahl.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        // Beim Auswählen öffnet das Antippen kein Volk mehr, sondern setzt
        // den Haken: Sonst wäre man mit einem Fehlgriff aus der Auswahl
        // heraus und müsste von vorn anfangen.
        onTap: () async {
          if (waehlt) {
            _umschalten(h);
            return;
          }
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => HiveEditScreen(hiveId: h.id)),
          );
          _reload();
        },
        onLongPress: () => _umschalten(h),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              if (waehlt) ...[
                Checkbox(
                  value: angekreuzt,
                  activeColor: _peach,
                  onChanged: (_) => _umschalten(h),
                ),
                const SizedBox(width: 4),
              ],
              // Nummer-Badge
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _peach.withAlpha(38),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _peach),
                ),
                alignment: Alignment.center,
                // Bei großer Schrift schrumpft die Zahl, statt abgeschnitten zu werden.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    h.number?.toString() ?? '–',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _peach),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.effectiveName,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    // In den Blöcken steht der Stand schon in der
                    // Überschrift – ein zweites Mal wäre er nur Lärm.
                    if ((h.location ?? '').isNotEmpty &&
                        !h.usesDerivedName &&
                        !_nachStand)
                      Text(h.location!,
                          style: const TextStyle(
                              fontSize: 12, color: _grau)),
                    // Die Art steht hier, weil der Start-Bildschirm sie
                    // zählt – ohne sie sähe man nicht, welches Volk wo
                    // mitzählt. In einem Block mit Art-Überschrift bleibt
                    // sie weg: dort steht sie schon darüber.
                    if (h.kind case final art?
                        when !_artImKopf.contains(h.id))
                      Text(HiveKinds.labelOf(art),
                          style: const TextStyle(
                              fontSize: 11, color: _grau)),
                    if (h.queenYear != null)
                      Text(
                        'Königin ${h.queenYear}'
                        '${(h.queenOrigin ?? "").isNotEmpty ? " · ${h.queenOrigin}" : ""}',
                        style: const TextStyle(
                            fontSize: 11, color: _grau),
                      ),
                    if (overview.latestAction[h.id] case final letzte?)
                      Text(
                        '${letzte.typeLabel} · ${_relativeDays(letzte.date)}',
                        style: const TextStyle(
                            fontSize: 11, color: _peach),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withAlpha(38),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color, width: 1),
                ),
                child: Text(
                  _statusLabel(h.status),
                  style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Die Überschrift eines Stand-Blocks.
class _Kopf {
  final String stand;
  final int anzahl;
  const _Kopf(this.stand, this.anzahl);
}

/// Die Zwischenüberschrift je Art unter einem Stand.
class _ArtKopf {
  final String art;
  final int anzahl;
  const _ArtKopf(this.art, this.anzahl);
}

/// Völker samt jeweils jüngster Maßnahme – ein gemeinsamer Ladestand.
class _HiveOverview {
  final List<HiveModel> hives;
  final Map<String, HiveActionModel> latestAction;
  const _HiveOverview(this.hives, this.latestAction);
}
