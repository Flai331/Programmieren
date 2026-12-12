import 'package:uuid/uuid.dart';

import '../models/models.dart';
import 'database_service.dart';

/// Was am Blühkalender gerade gilt — in einem Zug geladen.
///
/// Ein Objekt und nicht drei Abfragen: Der Bildschirm braucht die Fenster,
/// die Pflanzen und die Stände zusammen, und zweimal zu laden heißt zwei
/// verschiedene Stände auf einem Bildschirm.
class BloomOverview {
  /// Die Fenster, nach Beginn im Jahr sortiert.
  final List<BloomWindow> windows;

  /// Alle Beobachtungen, die neueste zuerst.
  final List<BloomSighting> sightings;

  /// Die Stände, zu denen es etwas gibt — aufsteigend.
  final List<String> locations;

  /// Der Tag, auf den gerechnet wurde.
  final YearDay today;

  const BloomOverview({
    required this.windows,
    required this.sightings,
    required this.locations,
    required this.today,
  });

  static final BloomOverview empty = BloomOverview(
    windows: const [],
    sightings: const [],
    locations: const [],
    today: YearDay.of(DateTime.now()),
  );

  /// Die Fenster, die an [today] blühen.
  List<BloomWindow> get bloomingNow => [
        for (final f in windows)
          if (f.statusOn(today)?.isBlooming ?? false) f,
      ];

  /// Die Fenster eines Standes: die für diesen Stand und die, die für alle
  /// gelten (Stand null) und zu denen es keinen eigenen gibt.
  List<BloomWindow> forLocation(String stand) {
    final eigene = [for (final f in windows) if (f.location == stand) f];
    final namen = {for (final f in eigene) f.plant};
    return [
      ...eigene,
      for (final f in windows)
        if (f.location == null && !namen.contains(f.plant)) f,
    ];
  }
}

/// Der Blühkalender: wann welche Tracht an welchem Stand blüht.
///
/// Hier wird nichts über Pflanzen gewusst. Die App liefert **keine**
/// Blütezeiten mit: In Soltau blüht der Raps zwei Wochen nach dem am
/// Oberrhein, und eine mitgelieferte Zahl wäre an jedem zweiten Stand
/// falsch. Der Imker trägt den Zeitraum ein, und was er draußen sieht,
/// berichtigt ihn über die Jahre (siehe `BloomWindow`).
class BloomService {
  final DatabaseService _db;

  BloomService({DatabaseService? db}) : _db = db ?? DatabaseService();

  /// Fenster, Beobachtungen und Stände in einem Zug.
  Future<BloomOverview> loadOverview({DateTime? reference}) async {
    final zeitraeume = await _db.getBloomSpans();
    final beobachtungen = await _db.getBloomSightings();
    final staende = <String>{
      for (final z in zeitraeume)
        if (z.location != null) z.location!,
      for (final b in beobachtungen) b.location,
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return BloomOverview(
      windows:
          BloomWindow.build(spans: zeitraeume, sightings: beobachtungen),
      sightings: beobachtungen,
      locations: staende,
      today: YearDay.of(reference ?? DateTime.now()),
    );
  }

  /// Was an [location] gerade blüht — für den Hinweis im Saisonplan.
  ///
  /// Der Eintrag ohne Stand gilt mit, solange es für den Stand keinen
  /// eigenen gibt: Die Linde muss er nicht für jeden Stand neu eintragen.
  Future<List<BloomWindow>> bloomingAt(String location,
      {DateTime? reference}) async {
    final stand = await loadOverview(reference: reference);
    return [
      for (final f in stand.forLocation(location))
        if (f.statusOn(stand.today)?.isBlooming ?? false) f,
    ];
  }

  /// Legt einen Zeitraum an oder ändert ihn.
  ///
  /// Je Pflanze und Stand **einer**: Zwei Zeiträume für dasselbe Paar wären
  /// zwei Wahrheiten, und welche im Kalender steht, wäre Zufall. Darum wird
  /// ein vorhandener geändert statt ein zweiter angelegt.
  Future<BloomSpan> saveSpan({
    String? id,
    required String plant,
    String? location,
    required YearDay from,
    required YearDay to,
    String? note,
  }) async {
    final name = plant.trim();
    if (name.isEmpty) {
      throw ArgumentError('Eine Blütezeit braucht eine Pflanze.');
    }
    final ort = location?.trim();
    final stand = (ort == null || ort.isEmpty) ? null : ort;
    final notiz = note?.trim();

    // Mit Kennung gilt die Kennung, und zwar über alle Pflanzen: Ändert er
    // im selben Blatt auch den Pflanzennamen, soll die Zeile mitwandern und
    // nicht als Leiche unter dem alten Namen stehen bleiben.
    final alle = await _db.getBloomSpans();
    BloomSpan? vorhanden;
    for (final z in alle) {
      final trifft =
          id != null ? z.id == id : (z.plant == name && z.location == stand);
      if (trifft) {
        vorhanden = z;
        break;
      }
    }

    if (vorhanden != null) {
      // Je Pflanze und Stand einer: Wandert diese Zeile auf ein Paar, das
      // schon besetzt ist, weicht der alte Eintrag. Der geänderte ist der,
      // den er gerade in der Hand hatte.
      for (final z in alle) {
        if (z.id != vorhanden.id && z.plant == name && z.location == stand) {
          await _db.deleteBloomSpan(z.id);
        }
      }
      final neu = BloomSpan(
        id: vorhanden.id,
        plant: name,
        location: stand,
        from: from,
        to: to,
        note: (notiz == null || notiz.isEmpty) ? null : notiz,
        createdAt: vorhanden.createdAt,
        updatedAt: DateTime.now(),
      );
      await _db.updateBloomSpan(neu);
      return neu;
    }

    final angelegt = BloomSpan(
      id: const Uuid().v4(),
      plant: name,
      location: stand,
      from: from,
      to: to,
      note: (notiz == null || notiz.isEmpty) ? null : notiz,
      createdAt: DateTime.now(),
    );
    await _db.insertBloomSpan(angelegt);
    return angelegt;
  }

  Future<void> deleteSpan(String id) => _db.deleteBloomSpan(id);

  /// Nimmt eine Pflanze samt Beobachtungen aus dem Kalender.
  Future<void> deletePlant(String plant) => _db.deleteBloomPlant(plant);

  /// Hält fest, was draußen zu sehen war.
  Future<BloomSighting> saveSighting({
    required String plant,
    required String location,
    required String kind,
    required DateTime seenOn,
    String? note,
  }) async {
    final name = plant.trim();
    final ort = location.trim();
    if (name.isEmpty) {
      throw ArgumentError('Eine Beobachtung braucht eine Pflanze.');
    }
    if (ort.isEmpty) {
      throw ArgumentError('Eine Beobachtung braucht einen Stand.');
    }
    final notiz = note?.trim();
    final beobachtung = BloomSighting(
      id: const Uuid().v4(),
      plant: name,
      location: ort,
      kind: BloomSighting.normalizeKind(kind),
      // Nur der Tag, nicht die Uhrzeit: Wann am Tag er hingesehen hat,
      // sagt über die Blüte nichts.
      seenOn: DateTime(seenOn.year, seenOn.month, seenOn.day),
      note: (notiz == null || notiz.isEmpty) ? null : notiz,
      createdAt: DateTime.now(),
    );
    await _db.insertBloomSighting(beobachtung);
    return beobachtung;
  }

  Future<void> deleteSighting(String id) => _db.deleteBloomSighting(id);
}
