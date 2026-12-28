import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/personalization_service.dart';
import '../utils/app_utils.dart';
import '../utils/feedback_service.dart';
import '../widgets/dialog_fields.dart';

/// Wo was steht: die Bildschirme der App mit dem Finger an ihren Platz.
///
/// Eine einzige Liste, in der die Überschriften mitlaufen. Was unter einer
/// Überschrift liegt, gehört dorthin – verschieben heißt also nicht
/// „umsortieren" und „umhängen" in zwei Schritten, sondern einmal ziehen.
///
/// Gespeichert wird sofort. Die Leiste unten im Bild zeigt dabei mit, wie
/// sie danach aussieht: Eine Einstellung, deren Wirkung man erst nach dem
/// Verlassen sieht, probiert niemand aus.
class ScreenPlacesScreen extends StatefulWidget {
  const ScreenPlacesScreen({super.key});

  @override
  State<ScreenPlacesScreen> createState() => _ScreenPlacesScreenState();
}

/// Eine Zeile der Liste: entweder eine Überschrift oder ein Bildschirm.
class _Zeile {
  /// Die Gruppe, zu der die Zeile gehört.
  final String gruppe;

  /// Der Bildschirm – null heißt: Das ist die Überschrift der Gruppe.
  final String? bildschirm;

  const _Zeile.ueberschrift(this.gruppe) : bildschirm = null;
  const _Zeile.eintrag(this.gruppe, String this.bildschirm);

  bool get istUeberschrift => bildschirm == null;
}

class _ScreenPlacesScreenState extends State<ScreenPlacesScreen> {
  final PersonalizationService _einstellungen = PersonalizationService();

  List<_Zeile> _zeilen = const [];

  @override
  void initState() {
    super.initState();
    FeedbackService.logScreenLoad('Wo was steht');
    _ausLesen();
  }

  /// Die Liste aus dem Verzeichnis aufbauen.
  void _ausLesen() {
    final zeilen = <_Zeile>[];
    for (final gruppe in ScreenPlaces.groups) {
      zeilen.add(_Zeile.ueberschrift(gruppe));
      for (final bildschirm in ScreenPlaces.inGroup(gruppe)) {
        zeilen.add(_Zeile.eintrag(gruppe, bildschirm));
      }
    }
    setState(() => _zeilen = zeilen);
  }

  /// Nach dem Ziehen: Wer liegt jetzt unter welcher Überschrift?
  List<_Zeile> _neuEingeordnet(List<_Zeile> roh) {
    var gruppe = ScreenPlaces.groups.first;
    return [
      for (final zeile in roh)
        if (zeile.istUeberschrift)
          _Zeile.ueberschrift(gruppe = zeile.gruppe)
        else
          _Zeile.eintrag(gruppe, zeile.bildschirm!),
    ];
  }

  Future<void> _verschieben(int von, int nach) async {
    final roh = AppUtils.moveItem(_zeilen, von, nach);

    // Eine Überschrift lässt sich nicht ziehen – nur Einträge. Das stellt
    // schon die Liste sicher; hier bleibt der Fall, dass ein Eintrag ganz
    // nach oben über die erste Überschrift gezogen wird. Dort gehört er
    // niemandem, also kommt er wieder darunter.
    if (roh.first.istUeberschrift == false) {
      final erste = roh.removeAt(0);
      roh.insert(1, erste);
    }

    final neu = _neuEingeordnet(roh);

    final gezogen = _zeilen[von].bildschirm;
    final zielgruppe =
        neu.firstWhere((z) => z.bildschirm == gezogen).gruppe;

    final bildschirm = ScreenRegistry.of(gezogen ?? '');
    if (bildschirm != null &&
        bildschirm.fixedInBar &&
        zielgruppe != ScreenGroups.bar) {
      _sagen('„${ScreenPlaces.labelOf(bildschirm.key)}“ bleibt in der '
          'Leiste – sonst käme man von manchen Bildschirmen nicht mehr '
          'zurück.');
      return;
    }

    final inLeiste =
        neu.where((z) => !z.istUeberschrift && z.gruppe == ScreenGroups.bar);
    if (inLeiste.length > ScreenRegistry.maxInBar) {
      _sagen('In die Leiste passen ${ScreenRegistry.maxInBar} Reiter. Nimm '
          'erst einen heraus.');
      return;
    }

    setState(() => _zeilen = neu);
    await _einstellungen.saveScreenPlaces([
      for (final zeile in neu)
        if (!zeile.istUeberschrift)
          (key: zeile.bildschirm!, group: zeile.gruppe),
    ]);
    if (!mounted) return;
    setState(() {});
  }

  void _sagen(String satz) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(satz)));
  }

  /// Einen Bildschirm oder eine Gruppe umbenennen.
  Future<void> _umbenennen(String katalog, String schluessel) async {
    final alt = katalog == Catalogs.screen
        ? ScreenPlaces.labelOf(schluessel)
        : ScreenPlaces.labelOfGroup(schluessel);
    final neu = await _nameFragen('Wie soll es heißen?', alt);
    if (neu == null || neu.isEmpty || neu == alt) return;
    final eintrag = _einstellungen.entry(katalog, schluessel);
    if (eintrag == null) return;
    await _einstellungen.save(eintrag.copyWith(label: neu));
    if (!mounted) return;
    _ausLesen();
  }

  /// Eine eigene Gruppe anlegen.
  ///
  /// Sie kommt vor „Nicht anzeigen" zu stehen: Was ausgeblendet ist, bleibt
  /// ganz unten, sonst stünde die neue, leere Gruppe hinter einer Liste von
  /// Dingen, die gar nicht angezeigt werden.
  Future<void> _gruppeAnlegen() async {
    final name = await _nameFragen('Wie soll die Gruppe heißen?', '');
    if (name == null || name.isEmpty) return;
    await _einstellungen.add(Catalogs.screenGroup, label: name);
    final gruppen = _einstellungen
        .entries(Catalogs.screenGroup)
        .map((e) => e.key)
        .where((k) => k != ScreenGroups.hidden)
        .toList()
      ..add(ScreenGroups.hidden);
    await _einstellungen.reorder(Catalogs.screenGroup, gruppen);
    if (!mounted) return;
    _ausLesen();
  }

  /// Eine leere, selbst angelegte Gruppe wieder loswerden.
  Future<void> _gruppeLoeschen(String gruppe) async {
    await _einstellungen.remove(Catalogs.screenGroup, gruppe);
    if (!mounted) return;
    _ausLesen();
  }

  /// Alles hier wieder so, wie die App es ausliefert.
  ///
  /// Wer sich verzogen hat — die Leiste leer, ein Bildschirm in einer
  /// Gruppe, in der er nicht zu finden ist — kommt sonst nur zurück,
  /// indem er jeden Platz einzeln zurücksucht. Es wird vorher gefragt,
  /// weil eigene Gruppen und eigene Namen dabei verschwinden.
  Future<void> _abWerk() async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wieder wie ab Werk?'),
        content: const Text(
            'Die Leiste unten, die Gruppen und die Reihenfolge stehen '
            'danach so, wie die App sie ausliefert. Eigene Gruppen und '
            'eigene Namen für Bildschirme und Gruppen sind dann weg. '
            'Deine Daten — Völker, Rechnungen, Lager — rührt das nicht an.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Wieder wie ab Werk')),
        ],
      ),
    );
    if (ja != true) return;
    await _einstellungen.resetScreenPlaces();
    if (!mounted) return;
    _ausLesen();
    _sagen('Wieder wie ab Werk.');
  }

  Future<String?> _nameFragen(String frage, String vorgabe) async {
    final feld = TextEditingController(text: vorgabe);
    return await showFieldDialog<String>(
      context: context,
      fields: [feld],
      builder: (ctx) => AlertDialog(
        title: Text(frage),
        content: TextField(
          controller: feld,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, feld.text.trim()),
              child: const Text('Speichern')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wo was steht'),
        actions: [
          IconButton(
            tooltip: 'Wieder wie ab Werk',
            onPressed: _abWerk,
            icon: const Icon(Icons.settings_backup_restore),
          ),
          IconButton(
            tooltip: 'Gruppe anlegen',
            onPressed: _gruppeAnlegen,
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Zieh einen Bildschirm am Griff dorthin, wo du ihn suchst. '
              'Was unter „Leiste unten“ liegt, steht unten im Bild; alles '
              'andere findest du unter „Mehr“. Antippen benennt um – eine '
              'Überschrift auch. Eine eigene Gruppe legst du oben rechts '
              'an und ziehst dann hinein, was zusammengehört. Hast du dich '
              'verzogen, stellt der Pfeil daneben alles wieder so, wie die '
              'App es ausliefert.',
              style: TextStyle(fontSize: 12, color: Color(0xFF8a8a94)),
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              // Nur die Einträge bekommen einen Griff. Eine Überschrift,
              // die man wegziehen kann, nähme ihre Gruppe mit.
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: _zeilen.length,
              onReorderItem: _verschieben,
              itemBuilder: (context, i) => _zeile(i),
            ),
          ),
          const Divider(height: 1),
          _vorschau(),
        ],
      ),
    );
  }

  /// Darf diese Gruppe weg? Nur eine eigene, und nur wenn sie leer ist.
  bool _loeschbar(String gruppe) {
    final eintrag = _einstellungen.entry(Catalogs.screenGroup, gruppe);
    if (eintrag == null || eintrag.builtIn) return false;
    return ScreenPlaces.inGroup(gruppe).isEmpty;
  }

  Widget _zeile(int i) {
    final zeile = _zeilen[i];
    if (zeile.istUeberschrift) {
      return Padding(
        key: ValueKey('gruppe-${zeile.gruppe}'),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        child: InkWell(
          onTap: () => _umbenennen(Catalogs.screenGroup, zeile.gruppe),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  ScreenPlaces.labelOfGroup(zeile.gruppe).toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: Color(0xFFfda085),
                  ),
                ),
              ),
              if (zeile.gruppe == ScreenGroups.bar)
                Text(
                  '${ScreenPlaces.bar.length} von '
                  '${ScreenRegistry.maxInBar}',
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF8a8a94)),
                ),
              // Eine Gruppe, in der nichts steht und die der Imker selbst
              // angelegt hat, ist eine Überschrift über nichts.
              if (_loeschbar(zeile.gruppe))
                InkWell(
                  onTap: () => _gruppeLoeschen(zeile.gruppe),
                  child: const Padding(
                    padding: EdgeInsets.only(left: 12),
                    child: Icon(Icons.delete_outline,
                        size: 18, color: Color(0xFF8a8a94)),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final schluessel = zeile.bildschirm!;
    final bildschirm = ScreenRegistry.of(schluessel);
    final fest = bildschirm?.fixedInBar ?? false;
    final versteckt = zeile.gruppe == ScreenGroups.hidden;
    return ListTile(
      key: ValueKey('bildschirm-$schluessel'),
      dense: true,
      leading: Icon(
        bildschirm?.icon ?? Icons.circle_outlined,
        color: versteckt ? const Color(0xFF8a8a94) : null,
      ),
      title: Text(
        ScreenPlaces.labelOf(schluessel),
        style: TextStyle(
          color: versteckt ? const Color(0xFF8a8a94) : null,
          decoration: versteckt ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: fest
          ? const Text('bleibt in der Leiste',
              style: TextStyle(fontSize: 11, color: Color(0xFF8a8a94)))
          : (bildschirm != null && bildschirm.hint.isNotEmpty
              ? Text(bildschirm.hint,
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF8a8a94)))
              : null),
      onTap: () => _umbenennen(Catalogs.screen, schluessel),
      trailing: ReorderableDragStartListener(
        index: i,
        child: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.drag_handle, color: Color(0xFF8a8a94)),
        ),
      ),
    );
  }

  /// Wie die Leiste danach aussieht.
  Widget _vorschau() {
    final leiste = ScreenPlaces.bar;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (final schluessel in leiste)
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(ScreenRegistry.of(schluessel)?.icon ??
                      Icons.circle_outlined),
                  const SizedBox(height: 2),
                  Text(
                    ScreenPlaces.barLabelOf(schluessel),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
