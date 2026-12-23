import 'bloom_sighting.dart';
import 'bloom_span.dart';
import 'year_day.dart';

/// In welchem Teil des Jahres eine Blüte gerade steht.
enum BloomPhase {
  /// Sie kommt noch.
  coming,

  /// Sie blüht jetzt.
  blooming,

  /// Sie ist für dieses Jahr vorbei.
  over,
}

/// Wo eine Blüte heute steht, mit der Zahl dazu.
class BloomStatus {
  final BloomPhase phase;

  /// Tage: bei [BloomPhase.coming] bis zum Beginn, sonst seit dem Beginn
  /// bzw. seit dem Ende. Immer 0 oder mehr.
  final int days;

  const BloomStatus(this.phase, this.days);

  bool get isBlooming => phase == BloomPhase.blooming;

  /// „blüht seit 4 Tagen", „blüht in 11 Tagen", „verblüht seit 20 Tagen".
  ///
  /// Null Tage gibt es nur in der Blüte: Am ersten und am letzten Tag blüht
  /// es noch, also sind „kommt noch" und „vorbei" immer mindestens ein Tag
  /// entfernt.
  String get label => switch (phase) {
        BloomPhase.coming => 'blüht in ${_tage(days)}',
        BloomPhase.blooming =>
          days == 0 ? 'blüht seit heute' : 'blüht seit ${_tage(days)}',
        BloomPhase.over => 'verblüht seit ${_tage(days)}',
      };

  static String _tage(int n) => n == 1 ? '1 Tag' : '$n Tagen';
}

/// Die Blütezeit einer Pflanze an einem Stand, **zusammengerechnet** aus dem
/// selbst eingetragenen Zeitraum und den Beobachtungen.
///
/// Nichts davon ist gespeichert. Der Imker trägt zwei Dinge ein — einen
/// Zeitraum von Hand ([own]) und einzelne Beobachtungen — und diese Klasse
/// sagt, was daraus im Kalender steht. Beides bleibt sichtbar: Wer wissen
/// will, woher der Zeitraum kommt, sieht es an [source].
///
/// **Die Beobachtung schlägt die Handeingabe**, sobald es eine gibt: Was er
/// draußen gesehen hat, ist näher an der Wahrheit als die Zahl, die er im
/// Winter getippt hat. Fehlt eine Seite, gilt die andere — ein beobachteter
/// Beginn und ein eingetragenes Ende sind ein brauchbarer Zeitraum.
class BloomWindow {
  final String plant;

  /// Der Stand. Null beim Eintrag, der für alle Stände gilt.
  final String? location;

  /// Der von Hand eingetragene Zeitraum, falls es einen gibt.
  final BloomSpan? own;

  /// Aus den Beobachtungen gemittelter Beginn — null, wenn keine da sind
  /// oder sie zu weit auseinander liegen.
  final YearDay? seenFrom;

  /// Dasselbe für das Ende.
  final YearDay? seenTo;

  /// Wie viele Beobachtungen in den Beginn eingegangen sind.
  final int beginCount;

  /// Wie viele in das Ende.
  final int endCount;

  /// Wie weit die Beginn-Beobachtungen auseinander liegen, in Tagen.
  final int? beginSpread;

  /// Dasselbe für das Ende.
  final int? endSpread;

  /// Lagen Beobachtungen so weit auseinander, dass nicht gemittelt wurde.
  final bool scattered;

  const BloomWindow({
    required this.plant,
    this.location,
    this.own,
    this.seenFrom,
    this.seenTo,
    this.beginCount = 0,
    this.endCount = 0,
    this.beginSpread,
    this.endSpread,
    this.scattered = false,
  });

  /// Mehr als zwei Monate zwischen zwei Beobachtungen desselben Ereignisses
  /// heißt: Das war nicht dieselbe Blüte, oder eine Zahl ist verrutscht.
  /// Eine Blüte dauert keine zwei Monate, also wird dann **nicht** gemittelt
  /// — ein Tag genau dazwischen wäre erfunden.
  static const int maxSpreadDays = 60;

  /// Der eingetragene Zeitraum, der **zu dieser Zeile** gehört.
  ///
  /// [own] fällt auf den Eintrag für alle Stände zurück, damit im Kalender
  /// an jedem Stand etwas steht. Zum Wegnehmen taugt der nicht: Er hängt
  /// nicht an diesem Stand, und ihn hier zu löschen nähme ihn allen
  /// Ständen weg.
  BloomSpan? get ownHere {
    final eigener = own;
    if (eigener == null) return null;
    return eigener.location == location ? eigener : null;
  }

  /// Der Beginn, der im Kalender steht.
  YearDay? get from => seenFrom ?? own?.from;

  /// Das Ende, das im Kalender steht.
  YearDay? get to => seenTo ?? own?.to;

  /// Steht überhaupt etwas da? Eine Pflanze ohne beides gehört nicht in den
  /// Kalender.
  bool get hasSpan => from != null && to != null;

  /// Woher die beiden Tage kommen — damit keine Zahl ohne Herkunft dasteht.
  String get source {
    if (scattered) {
      return 'Beobachtungen liegen zu weit auseinander — es gilt dein '
          'eingetragener Zeitraum';
    }
    final beob = seenFrom != null || seenTo != null;
    if (beob && own != null) return 'beobachtet, Eintrag als Grundlage';
    if (beob) return 'aus deinen Beobachtungen';
    return 'von dir eingetragen';
  }

  /// Wie viele Beobachtungen insgesamt dahinterstehen.
  int get sightingCount => beginCount + endCount;

  /// Wo die Blüte an [heute] steht — null, wenn kein Zeitraum dasteht.
  BloomStatus? statusOn(YearDay heute) {
    final von = from;
    final bis = to;
    if (von == null || bis == null) return null;
    if (heute.isIn(von, bis)) {
      return BloomStatus(BloomPhase.blooming, von.daysUntil(heute));
    }
    // Vorwärts zum Beginn oder rückwärts zum Ende: Was näher liegt,
    // beschreibt das Jahr besser. Bei Gleichstand gilt „kommt noch" — das
    // ist die Auskunft, die der Imker braucht.
    final bisBeginn = heute.daysUntil(von);
    final seitEnde = bis.daysUntil(heute);
    if (bisBeginn <= seitEnde) {
      return BloomStatus(BloomPhase.coming, bisBeginn);
    }
    return BloomStatus(BloomPhase.over, seitEnde);
  }

  /// Rechnet die Fenster aus allen Zeiträumen und Beobachtungen.
  ///
  /// Je Pflanze und Stand ein Fenster — und zwar für jedes Paar, zu dem es
  /// einen Zeitraum **oder** eine Beobachtung gibt. Ein Zeitraum ohne Stand
  /// ist dabei die Grundlage für jeden Stand, an dem etwas beobachtet wurde,
  /// und steht zusätzlich für sich: So verschwindet er nicht, solange noch
  /// nichts beobachtet ist.
  ///
  /// Dass er auch an einem Stand *ohne* Beobachtung gilt, entscheidet nicht
  /// diese Liste, sondern `BloomOverview.forLocation` — die Linde muss er
  /// nicht für jeden Stand neu eintragen.
  static List<BloomWindow> build({
    required List<BloomSpan> spans,
    required List<BloomSighting> sightings,
  }) {
    // Welche Paare es gibt: alles, wozu es einen Zeitraum oder eine
    // Beobachtung gibt.
    final paare = <String, (String, String?)>{};
    String schluessel(String pflanze, String? ort) => '$pflanze\u0000$ort';
    for (final s in spans) {
      paare[schluessel(s.plant, s.location)] = (s.plant, s.location);
    }
    for (final b in sightings) {
      paare[schluessel(b.plant, b.location)] = (b.plant, b.location);
    }

    final fenster = <BloomWindow>[];
    for (final (pflanze, ort) in paare.values) {
      // Der Zeitraum für genau diesen Stand, sonst der für alle Stände.
      final eigen = spans.firstWhere(
        (s) => s.plant == pflanze && s.location == ort,
        orElse: () => spans.firstWhere(
          (s) => s.plant == pflanze && s.location == null,
          orElse: () => _keiner,
        ),
      );
      final beobachtet = sightings
          .where((b) => b.plant == pflanze && b.location == ort)
          .toList(growable: false);

      final beginn = _mittel(
          [for (final b in beobachtet) if (b.isBegin) b.day.dayOfYear]);
      final ende = _mittel(
          [for (final b in beobachtet) if (!b.isBegin) b.day.dayOfYear]);

      final weit = (beginn?.scattered ?? false) || (ende?.scattered ?? false);
      fenster.add(BloomWindow(
        plant: pflanze,
        location: ort,
        own: identical(eigen, _keiner) ? null : eigen,
        seenFrom: beginn?.day,
        seenTo: ende?.day,
        beginCount: beginn?.count ?? 0,
        endCount: ende?.count ?? 0,
        beginSpread: beginn?.spread,
        endSpread: ende?.spread,
        scattered: weit,
      ));
    }

    // Nach dem Beginn im Jahr, dann nach Pflanze: So liest sich der
    // Kalender von Januar nach Dezember.
    fenster.sort((a, b) {
      final x = a.from?.dayOfYear ?? 999;
      final y = b.from?.dayOfYear ?? 999;
      if (x != y) return x.compareTo(y);
      return a.plant.toLowerCase().compareTo(b.plant.toLowerCase());
    });
    return fenster;
  }

  /// Steht für „es gibt keinen eingetragenen Zeitraum". Eine eigene Zeile
  /// statt null, weil `firstWhere` einen Rückfallwert braucht.
  static final BloomSpan _keiner = BloomSpan(
    id: '',
    plant: '',
    from: const YearDay(month: 1, day: 1),
    to: const YearDay(month: 1, day: 1),
    createdAt: DateTime.utc(2000),
  );

  /// Der gemittelte Tag aus mehreren Beobachtungen.
  ///
  /// Gemittelt wird **auf dem Kreis**: Der erste Wert ist der Anker, alle
  /// anderen zählen als Abstand von höchstens einem halben Jahr nach vorn
  /// oder hinten. Ohne das wäre der Mittelwert aus dem 20. Dezember und dem
  /// 5. Januar der Juni — rechnerisch richtig und draußen Unsinn.
  static _Mittel? _mittel(List<int> tage) {
    if (tage.isEmpty) return null;
    final anker = tage.first;
    var summe = 0;
    var kleinster = 0;
    var groesster = 0;
    for (final t in tage) {
      var d = t - anker;
      if (d > 182) d -= 365;
      if (d < -182) d += 365;
      summe += d;
      if (d < kleinster) kleinster = d;
      if (d > groesster) groesster = d;
    }
    final spanne = groesster - kleinster;
    if (spanne > maxSpreadDays) {
      return _Mittel(null, tage.length, spanne, scattered: true);
    }
    final mittel = anker + (summe / tage.length).round();
    return _Mittel(
      YearDay.fromDayOfYear(mittel),
      tage.length,
      spanne,
      scattered: false,
    );
  }
}

/// Zwischenergebnis der Mittelung.
class _Mittel {
  final YearDay? day;
  final int count;
  final int spread;
  final bool scattered;

  const _Mittel(this.day, this.count, this.spread, {required this.scattered});
}
