import '../models/models.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';
import 'stock_service.dart';

/// Was bei einer Handlung mit einem Lagerposten geschieht – eine Zeile der
/// Liste, die der Dialog zeigt und die danach gebucht wird.
///
/// Dieselbe Liste für beides, mit Absicht: was dastand, ist gebucht worden.
/// Zwei getrennte Rechnungen – eine fürs Anzeigen, eine fürs Buchen – wären
/// genau die Art Fehler, die niemand bemerkt.
class PlannedBooking {
  /// Die Kennung der Regel-Zeile, aus der diese Buchung kommt.
  final String key;

  /// Der Posten, auf den gebucht wird. Null heißt: steht nicht fest, siehe
  /// [gap] und [candidates].
  final StockItemModel? item;

  /// Was in der Liste steht – auch dann, wenn der Posten fehlt.
  final String label;

  /// Menge, immer positiv. Die Richtung sagt [isInbound].
  final double quantity;

  /// Zugang oder Abgang?
  final bool isInbound;

  /// Ist das die Ware, die bei der Handlung entsteht? Siehe
  /// [BookingRuleModel.isTarget].
  final bool isTarget;

  /// Der Buchungsgrund, mit dem diese Zeile gebucht wird.
  ///
  /// Steht hier und nicht erst beim Buchen, damit die Liste die ganze
  /// Wahrheit zeigt: Wer am Etikett „Schwund" einstellt, soll das sehen,
  /// bevor er bestätigt.
  final String reason;

  /// Mehrere Posten passen. Dann steht keiner fest – geraten wird nicht,
  /// gefragt schon.
  final List<StockItemModel> candidates;

  /// Woran es fehlt – null, wenn die Zeile gebucht wird.
  final BookingGap? gap;

  const PlannedBooking({
    required this.key,
    this.item,
    required this.label,
    required this.quantity,
    this.isInbound = false,
    this.isTarget = false,
    required this.reason,
    this.candidates = const [],
    this.gap,
  });

  bool get isBookable => item != null && quantity > 0;

  /// Steht nur deshalb nicht fest, weil mehrere Posten passen?
  bool get isAmbiguous => item == null && candidates.length > 1;

  /// Vorzeichenbehaftete Menge, so wie sie ins Lager geht.
  double get signedQuantity => isInbound ? quantity : -quantity;
}

/// Woran eine Zeile hängt, die nicht gebucht werden kann.
///
/// Trägt gleich mit, was anzulegen wäre: so kann der Dialog den fehlenden
/// Posten vorbereitet öffnen, statt den Imker suchen zu lassen.
class BookingGap {
  /// Was dem Imker gesagt wird.
  final String message;

  /// Warengruppe, Sorte und Größe des fehlenden Postens. Null, wenn nichts
  /// anzulegen ist – etwa bei einer Zeile, deren Posten gelöscht wurde.
  final String? category;
  final String? variety;
  final int? jarSizeG;

  const BookingGap({
    required this.message,
    this.category,
    this.variety,
    this.jarSizeG,
  });

  bool get canCreate => category != null;
}

/// Die Buchungsregeln anwenden: aus einer Handlung wird eine Liste von
/// Lagerbuchungen.
///
/// Hier steht keine einzige Annahme darüber, *welche* Handlung läuft. Das
/// Abfüllen ist für diesen Dienst eine Handlung wie „Kerzen ziehen" – es
/// unterscheidet sich nur darin, was [HoneyService] davor und danach am
/// Eimer festhält. Vorher kannte der Code vier feste Rollen und ein fest
/// eingebautes Honigglas; das ist der Unterschied.
class BookingService {
  final DatabaseService _db;
  final StockService _stock;

  BookingService([DatabaseService? db, StockService? stock])
    : _db = db ?? DatabaseService(),
      _stock = stock ?? StockService(db);

  /// Welche Zeilen für diesen Vorgang gelten: die der Handlung, und davon
  /// die, die zu dieser Größe passen.
  static List<BookingRuleModel> rulesFor(
    Iterable<BookingRuleModel> rules, {
    required String action,
    int? sizeG,
  }) => rules
      .where((r) => r.action == action && r.appliesTo(sizeG))
      .toList(growable: false);

  /// Braucht diese Handlung eine Größe?
  ///
  /// Abgeleitet und nicht gespeichert: Sie braucht eine, wenn irgendeine
  /// ihrer Zeilen eine verlangt – sei es über den Haken „Größe aus dem
  /// Vorgang" oder dadurch, dass die Zeile nur für eine Größe gilt. So kann
  /// die Antwort nicht von den Zeilen abweichen, zu denen sie gehört.
  static bool needsSize(Iterable<BookingRuleModel> rules) =>
      rules.any((r) => r.matchSize || r.scopeSizeG != null);

  /// Braucht diese Handlung eine Sorte? Dieselbe Überlegung.
  static bool needsVariety(Iterable<BookingRuleModel> rules) =>
      rules.any((r) => r.matchVariety);

  /// Was bei [units] Einheiten dieser Handlung gebucht wird.
  ///
  /// Eine reine Rechnung ohne Datenbank. Der Dialog zeigt diese Liste, und
  /// [run] bucht genau sie – deshalb kann nicht etwas anderes passieren als
  /// angezeigt.
  ///
  /// [chosen] beantwortet die Rückfragen: Kennung der Zeile auf Posten-Id.
  /// Passen mehrere Posten und ist keiner gewählt, bleibt die Zeile offen,
  /// statt den ersten zu nehmen.
  static List<PlannedBooking> plan({
    required String action,
    required int units,
    required List<BookingRuleModel> rules,
    required List<StockItemModel> items,
    int? sizeG,
    String? variety,
    String? varietyLabel,
    Map<String, String> chosen = const {},
  }) {
    final sorte = variety == null
        ? null
        : (varietyLabel ?? HoneyVarieties.labelOf(variety));

    // Die entstehende Ware zuerst: Sie ist der Zweck der Handlung, und die
    // Liste soll oben sagen, worum es geht. Danach die Reihenfolge der
    // Zeilen, und bei Gleichstand die Kennung – zwei Abschnitte zählen
    // getrennt von null an, ihre Zeilen dürfen trotzdem nicht springen.
    final sortiert = rulesFor(rules, action: action, sizeG: sizeG)
      ..sort((a, b) {
        if (a.isTarget != b.isTarget) return a.isTarget ? -1 : 1;
        final reihe = a.sortOrder.compareTo(b.sortOrder);
        return reihe != 0 ? reihe : a.id.compareTo(b.id);
      });

    return [
      for (final regel in sortiert)
        _booking(
          regel: regel,
          action: action,
          units: units,
          items: items,
          sizeG: sizeG,
          variety: variety,
          sorte: sorte,
          chosen: chosen,
        ),
    ];
  }

  /// Eine Zeile aus ihren möglichen Posten bauen.
  static PlannedBooking _booking({
    required BookingRuleModel regel,
    required String action,
    required int units,
    required List<StockItemModel> items,
    required int? sizeG,
    required String? variety,
    required String? sorte,
    required Map<String, String> chosen,
  }) {
    final menge = regel.quantityFor(units);
    final grund =
        regel.reason ??
        BookingActions.defaultReason(action, isInbound: regel.isInbound);

    if (!regel.isComplete) {
      return PlannedBooking(
        key: regel.id,
        label: _name(regel, sizeG: sizeG, sorte: sorte),
        quantity: menge,
        isInbound: regel.isInbound,
        isTarget: regel.isTarget,
        reason: grund,
        gap: BookingGap(message: _warumUnbrauchbar(regel)),
      );
    }

    final kandidaten = items
        .where((posten) => regel.matches(posten, sizeG: sizeG, variety: variety))
        .toList(growable: false);
    final gewaehlt = chosen[regel.id];

    // Genau einer passt: der ist es. Mehrere: nur der ausdrücklich
    // gewählte – geraten wird nicht.
    StockItemModel? treffer;
    if (kandidaten.length == 1) {
      treffer = kandidaten.first;
    } else if (gewaehlt != null) {
      for (final posten in kandidaten) {
        if (posten.id == gewaehlt) treffer = posten;
      }
    }

    final name = _name(regel, sizeG: sizeG, sorte: sorte);

    return PlannedBooking(
      key: regel.id,
      item: treffer,
      label: treffer?.displayName ?? name,
      quantity: menge,
      isInbound: regel.isInbound,
      isTarget: regel.isTarget,
      reason: grund,
      candidates: treffer == null ? kandidaten : const [],
      gap: treffer != null
          ? null
          : kandidaten.length > 1
          ? BookingGap(
              message: '${kandidaten.length} Posten passen – welcher ist es?',
            )
          : BookingGap(
              message: '$name fehlt im Lager',
              category: regel.category,
              variety: regel.matchVariety ? variety : null,
              jarSizeG: regel.matchSize ? sizeG : null,
            ),
    );
  }

  /// Wie der gesuchte Posten heißt, wenn es ihn noch nicht gibt.
  ///
  /// Aus der Warengruppe und dem, was die Haken verlangen – also aus
  /// derselben Angabe, nach der gesucht wird. Eine eigene Namensliste je
  /// Rolle gab es vorher; sie konnte von der Suche abweichen und tat es
  /// auch, sobald jemand eine Warengruppe umbenannte.
  ///
  /// Dieselbe Schreibweise wie an einem Posten ohne eigenen Namen
  /// ([StockItemModel.describe]): Der hier gesuchte Posten heißt nach dem
  /// Anlegen genau so, wie er hier gesucht wurde.
  static String _name(
    BookingRuleModel regel, {
    required int? sizeG,
    required String? sorte,
  }) {
    if (regel.isItem) return 'Gelöschter Posten';
    return StockItemModel.describe(
      regel.category ?? '',
      varietyLabel: regel.matchVariety ? sorte : null,
      sizeG: regel.matchSize ? sizeG : null,
    );
  }

  /// Warum eine Zeile nicht taugt – in einem Satz, der sagt, was zu tun ist.
  static String _warumUnbrauchbar(BookingRuleModel regel) {
    if (regel.quantity <= 0) return 'Diese Zeile hat keine Menge';
    if (regel.isTarget && !regel.isInbound) {
      return 'Was entsteht, kann kein Abgang sein – ändere die Regel';
    }
    if (regel.isItem) return 'Dieser Posten ist gelöscht – ändere die Regel';
    return 'Diese Zeile nennt keine Warengruppe – ändere die Regel';
  }

  /// [plan] mit den Posten und den Regeln aus der Datenbank.
  Future<List<PlannedBooking>> bookingsFor({
    required String action,
    required int units,
    int? sizeG,
    String? variety,
    String? varietyLabel,
    Map<String, String> chosen = const {},
  }) async {
    final posten = await _db.getAllStockItems();
    final regeln = await _db.getBookingRules(action, sizeG: sizeG);
    return plan(
      action: action,
      units: units,
      rules: regeln,
      items: posten,
      sizeG: sizeG,
      variety: variety,
      varietyLabel: varietyLabel,
      chosen: chosen,
    );
  }

  /// Genau [bookings] buchen – die Liste, die der Dialog gezeigt hat.
  ///
  /// Zeilen ohne Posten (fehlt im Lager, mehrere passen, Regel kaputt)
  /// werden übersprungen: sie standen mit Hinweis in der Liste, und was
  /// nicht gefunden ist, lässt sich nicht buchen.
  ///
  /// Gibt zurück, wieviele Zeilen gebucht wurden – der Bildschirm sagt es
  /// dem Imker, damit eine übersprungene Zeile nicht unbemerkt bleibt.
  Future<int> book({
    required List<PlannedBooking> bookings,
    DateTime? date,
    String? note,
  }) async {
    final wann = date ?? DateTime.now();
    var gebucht = 0;
    for (final buchung in bookings) {
      if (!buchung.isBookable) continue;
      await _stock.book(
        itemId: buchung.item!.id,
        quantity: buchung.signedQuantity,
        reason: buchung.reason,
        date: wann,
        note: note,
      );
      gebucht++;
    }
    return gebucht;
  }

  /// Eine Handlung ausführen: rechnen ist schon passiert, jetzt buchen und
  /// festhalten.
  Future<int> run({
    required String action,
    required int units,
    required List<PlannedBooking> bookings,
    DateTime? date,
    String? note,
  }) async {
    final name = BookingActions.labelOf(action);
    final gebucht = await book(
      bookings: bookings,
      date: date,
      note: note ?? name,
    );
    FeedbackService.logUserAction('Handlung ausgeführt', context: {
      'handlung': action,
      'anzahl': units.toString(),
      'zeilen': gebucht.toString(),
    });
    return gebucht;
  }
}
