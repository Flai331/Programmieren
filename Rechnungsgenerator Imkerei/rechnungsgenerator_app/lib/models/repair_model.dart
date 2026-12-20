import 'place_name.dart';
import '../utils/app_utils.dart';

/// Material, das da ist, aber nicht benutzt werden kann: eine Beute mit
/// Loch, ein verzogener Deckel, ein Absperrgitter mit Riss.
///
/// **Eine eigene Zeile und keine Spalte am Posten.** Ein Posten kann
/// mehrere Schäden gleichzeitig haben, jeder mit eigener Menge und eigenem
/// Datum, und wann was wieder in Ordnung war, ist die Frage, die später
/// zählt. Eine Spalte „reparaturbedürftig: 2" könnte nichts davon sagen.
///
/// **Der Bestand bleibt unberührt.** Die kaputte Beute steht noch im
/// Schuppen, sie ist nur nicht einsatzbereit. Darum wird hier nichts
/// abgebucht – was einsatzbereit ist, ergibt sich als Bestand minus den
/// offenen Schäden. Erst wenn ein Teil wirklich weggeworfen wird, geht es
/// als Schwund aus dem Lager.
class RepairModel {
  final String id;

  /// Der Lagerposten, der betroffen ist.
  final String itemId;

  /// Wieviel davon, in der Einheit des Postens. Immer positiv – „minus zwei
  /// kaputte Beuten" ist kein Satz.
  final double quantity;

  /// Wo das Teil liegt – ein Ortsname aus der Ortsliste. `null` heißt „ohne
  /// Ort", wie bei den Lagerbuchungen: Der Ort wird nicht geraten.
  final String? place;

  /// Was kaputt ist. Pflicht, denn eine Reparaturzeile ohne Schaden sagt
  /// nur, dass irgendetwas war.
  final String problem;

  /// Wann der Schaden aufgefallen ist.
  final DateTime reportedAt;

  /// Der Tag, an dem der Schaden behoben sein soll – `null`, wenn keiner
  /// gesetzt ist.
  ///
  /// **Ein Tag und keine Uhrzeit.** Repariert wird, wenn Zeit ist, nicht um
  /// halb drei. Die Meldung kommt darum morgens, wie beim Stichtag der
  /// Saisongänge; die Uhrzeit steht an einer Stelle und nicht an jeder
  /// Zeile.
  final DateTime? dueAt;

  /// Wann er behoben war – `null`, solange er offen ist. Das ist die ganze
  /// Unterscheidung zwischen offen und erledigt; ein eigenes Statusfeld
  /// wäre eine zweite Wahrheit darüber.
  final DateTime? fixedAt;

  final String? note;
  final DateTime createdAt;

  const RepairModel({
    required this.id,
    required this.itemId,
    required this.quantity,
    this.place,
    required this.problem,
    required this.reportedAt,
    this.dueAt,
    this.fixedAt,
    this.note,
    required this.createdAt,
  });

  /// Noch offen?
  bool get isOpen => fixedAt == null;

  /// Steht ein Termin an einem noch offenen Schaden?
  ///
  /// Ein Termin an einem erledigten Schaden zählt nicht mehr: Was geflickt
  /// ist, ist nicht mehr fällig, auch wenn der Tag erst nächste Woche
  /// gewesen wäre.
  bool get hasDue => isOpen && dueAt != null;

  /// Ist der Termin verstrichen? Gerechnet auf ganze Tage, wie überall:
  /// Am Termin selbst ist noch nichts überfällig.
  bool isOverdue(DateTime heute) {
    if (!hasDue) return false;
    return AppUtils.dayStart(heute).isAfter(AppUtils.dayStart(dueAt!));
  }

  /// Wie viele Tage der Termin schon verstrichen ist – `null`, wenn er
  /// nicht verstrichen ist oder keiner steht.
  int? overdueDays(DateTime heute) {
    if (!isOverdue(heute)) return null;
    return AppUtils.dayStart(heute)
        .difference(AppUtils.dayStart(dueAt!))
        .inDays;
  }

  /// „Termin 03.04.2026", „Termin heute" oder „Termin seit 4 Tagen
  /// verstrichen" – `null`, wenn keiner steht oder der Schaden erledigt ist.
  String? dueLine(DateTime heute) {
    if (!hasDue) return null;
    final tage = overdueDays(heute);
    if (tage != null) {
      return 'Termin seit $tage ${tage == 1 ? 'Tag' : 'Tagen'} verstrichen';
    }
    if (AppUtils.dayStart(dueAt!) == AppUtils.dayStart(heute)) {
      return 'Termin heute';
    }
    return 'Termin ${AppUtils.formatDate(dueAt!)}';
  }

  /// Wie lange der Schaden schon offen ist, in Tagen – `null`, wenn er
  /// erledigt ist. Gerechnet gegen [heute], damit der Satz ohne Uhr
  /// prüfbar bleibt.
  int? openDays(DateTime heute) {
    if (!isOpen) return null;
    final tage = AppUtils.dayStart(heute)
        .difference(AppUtils.dayStart(reportedAt))
        .inDays;
    return tage < 0 ? 0 : tage;
  }

  /// „Seit 12 Tagen offen" – oder „Erledigt am 03.04.2026".
  String statusLine(DateTime heute) {
    if (!isOpen) return 'Erledigt am ${AppUtils.formatDate(fixedAt!)}';
    final tage = openDays(heute)!;
    if (tage == 0) return 'Heute gemeldet';
    return 'Seit $tage ${tage == 1 ? 'Tag' : 'Tagen'} offen';
  }

  /// Derselbe Schaden, als erledigt abgehakt.
  ///
  /// **Kein allgemeines `copyWith`:** An einer Meldung ändert sich nichts
  /// als das. Was kaputt war und wieviel, bleibt stehen, wie es gemeldet
  /// wurde – wer sich vertippt hat, löscht die Zeile und meldet neu. Ein
  /// Bauteil, das jedes Feld ändern kann, wäre Code für Wege, die es nicht
  /// gibt.
  RepairModel fixedOn(DateTime wann) => RepairModel(
        id: id,
        itemId: itemId,
        quantity: quantity,
        place: place,
        problem: problem,
        reportedAt: reportedAt,
        dueAt: dueAt,
        fixedAt: wann,
        note: note,
        createdAt: createdAt,
      );

  /// Derselbe Schaden mit einem anderen Termin – [wann] null nimmt ihn weg.
  ///
  /// Auch das eine eigene Stelle und kein allgemeines `copyWith`: Der
  /// Termin ist das Zweite, was sich an einer Meldung ändern darf. Was
  /// kaputt war und wieviel, bleibt stehen, wie es gemeldet wurde.
  RepairModel withDue(DateTime? wann) => RepairModel(
        id: id,
        itemId: itemId,
        quantity: quantity,
        place: place,
        problem: problem,
        reportedAt: reportedAt,
        dueAt: wann == null ? null : AppUtils.dayStart(wann),
        fixedAt: fixedAt,
        note: note,
        createdAt: createdAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'item_id': itemId,
        'quantity': quantity,
        'place': place,
        'problem': problem,
        'reported_at': reportedAt.toIso8601String(),
        'due_at': dueAt?.toIso8601String(),
        'fixed_at': fixedAt?.toIso8601String(),
        'note': note,
        'created_at': createdAt.toIso8601String(),
      };

  factory RepairModel.fromMap(Map<String, dynamic> map) => RepairModel(
        id: map['id'] as String,
        itemId: map['item_id'] as String? ?? '',
        // Negative Mengen kommen aus einer kaputten Zeile und nicht aus dem
        // Schuppen: Der Betrag ist gemeint.
        quantity: ((map['quantity'] as num?)?.toDouble() ?? 0).abs(),
        place: map['place'] as String?,
        problem: map['problem'] as String? ?? '',
        reportedAt:
            DateTime.parse(map['reported_at'] as String),
        dueAt: map['due_at'] == null
            ? null
            : DateTime.tryParse(map['due_at'] as String),
        fixedAt: map['fixed_at'] == null
            ? null
            : DateTime.parse(map['fixed_at'] as String),
        note: map['note'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

/// Was die offenen Schäden an einem Posten zusammen ausmachen.
///
/// Rein gerechnet und ohne Datenbank, damit die Regel prüfbar ist.
class RepairTally {
  RepairTally._();

  /// Summe der offenen Mengen eines Postens, über alle Orte.
  static double openForItem(List<RepairModel> alle, String itemId) {
    var summe = 0.0;
    for (final r in alle) {
      if (r.itemId != itemId || !r.isOpen) continue;
      summe += r.quantity;
    }
    return summe;
  }

  /// Summe der offenen Mengen eines Postens **an diesem Ort**.
  ///
  /// `place` darf leer oder `null` sein und heißt dann „ohne Ort" – ein
  /// echter Wert und nicht „jeder Ort". Sonst stünde die Menge ohne Ort an
  /// jedem Ort noch einmal.
  ///
  /// Verglichen wird mit [PlaceName.sameAs], wie überall im Lager: „Keller"
  /// und „keller " sind derselbe Ort, und ein Schaden darf nicht an der
  /// Schreibweise verloren gehen.
  static double openAtPlace(
      List<RepairModel> alle, String itemId, String? place) {
    final gesucht = (place ?? '').trim();
    var summe = 0.0;
    for (final r in alle) {
      if (r.itemId != itemId || !r.isOpen) continue;
      final hier = (r.place ?? '').trim();
      if (gesucht.isEmpty) {
        if (hier.isNotEmpty) continue;
      } else if (!PlaceName.sameAs(hier, gesucht)) {
        continue;
      }
      summe += r.quantity;
    }
    return summe;
  }

  /// Die offenen Schäden mit Termin, der nächste zuerst.
  ///
  /// Daraus setzt der Dienst die Weckzeiten, und daraus steht der Satz am
  /// Lager. Gerechnet und nicht gespeichert: Welcher Termin der nächste
  /// ist, ergibt sich aus den Zeilen.
  static List<RepairModel> due(List<RepairModel> alle) {
    final mitTermin = alle.where((r) => r.hasDue).toList()
      ..sort((a, b) {
        final datum = a.dueAt!.compareTo(b.dueAt!);
        return datum != 0 ? datum : a.id.compareTo(b.id);
      });
    return mitTermin;
  }

  /// Die offenen Schäden, deren Termin verstrichen ist – der älteste zuerst.
  static List<RepairModel> overdue(List<RepairModel> alle, DateTime heute) =>
      [for (final r in due(alle)) if (r.isOverdue(heute)) r];

  /// Die offenen Schäden, der längste zuerst – so steht die Liste.
  ///
  /// Bei gleichem Datum nach Kennung, damit dieselben Zeilen immer in
  /// derselben Reihenfolge erscheinen.
  static List<RepairModel> open(List<RepairModel> alle) {
    final offen = alle.where((r) => r.isOpen).toList()
      ..sort((a, b) {
        final datum = a.reportedAt.compareTo(b.reportedAt);
        return datum != 0 ? datum : a.id.compareTo(b.id);
      });
    return offen;
  }
}
