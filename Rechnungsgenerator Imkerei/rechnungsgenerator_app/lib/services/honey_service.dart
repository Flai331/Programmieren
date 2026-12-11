import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/app_utils.dart';
import '../utils/bucket_code.dart';
import '../utils/feedback_service.dart';
import 'booking_service.dart';
import 'database_service.dart';
import 'stock_service.dart';

/// Ein Eimer mit seinem errechneten Inhalt.
class HoneyBucketStatus {
  final HoneyBucketModel bucket;

  /// Summe aller Abfüllungen aus diesem Eimer, in kg – nur was in Gläser
  /// ging. Die Statistik „abgefüllt" rechnet damit.
  final double bottledKg;

  /// Summe aller Entnahmen ohne Gläser – Met, Fassware, Futterhonig.
  final double withdrawnKg;

  /// Summe der als Rest gebuchten Mengen – Tara und Rückstellprobe.
  ///
  /// Zählt wie eine Entnahme gegen den Inhalt, steht aber getrennt: in keiner
  /// Statistik über verkaufsfähigen Honig hat diese Menge etwas zu suchen.
  final double remainderKg;

  const HoneyBucketStatus({
    required this.bucket,
    this.bottledKg = 0,
    this.withdrawnKg = 0,
    this.remainderKg = 0,
  });

  /// Was noch drin ist. Abgeleitet, nicht gespeichert: Einwaage minus allem,
  /// was heraus ist – in Gläsern, ohne Gläser oder als Rest.
  double get currentKg {
    final rest = bucket.filledKg - bottledKg - withdrawnKg - remainderKg;
    // Rundungsreste aus Fließkomma nicht als Restmenge ausgeben.
    return rest.abs() < 0.001 ? 0 : rest;
  }

  /// Nichts mehr drin – unabhängig davon, ob der Zustand schon auf „leer"
  /// steht. Die beiden können auseinanderlaufen, wenn von Hand abgefüllt
  /// wurde, ohne den Zustand nachzuziehen.
  bool get isEmptied => currentKg <= 0;

  /// Anteil, der noch im Eimer ist – 0.0 bis 1.0.
  double get remainingShare =>
      bucket.filledKg <= 0 ? 0 : (currentKg / bucket.filledKg).clamp(0.0, 1.0);

  /// Wartet an diesem Eimer eine Arbeit von mir?
  ///
  /// Was neben der Kette steht, wartet nicht: Am leeren Eimer ist nichts mehr
  /// zu tun, und am Honig, der als Met oder Futter weggeht, wartet kein
  /// Arbeitsschritt – auch nicht, wenn er kandiert ist.
  bool get needsAttention => bucket.needsAttention && !bucket.isAside;

  String get code => bucket.code;
  String get state => bucket.state;

  /// z.B. „20 kg von 25 kg"
  String get fillLabel =>
      '${AppUtils.formatNumber(currentKg)} kg von '
      '${AppUtils.formatNumber(bucket.filledKg)} kg';

  String get currentLabel => '${AppUtils.formatNumber(currentKg)} kg';
}

/// Eine Zahl am Eimer, die so nicht geht – mit dem Satz, der dem Imker
/// gezeigt wird. Geraten wird nicht: Lieber abweisen als eine Zahl
/// zurechtbiegen, die der Imker so nicht gemeint haben kann.
///
/// Gilt für die Entnahme ebenso wie für eine berichtigte Einwaage. Ein
/// zweiter, gleich aussehender Ausnahmetyp daneben wäre zwei Wege für
/// dieselbe Sache.
class HoneyInputException implements Exception {
  final String message;
  const HoneyInputException(this.message);
  @override
  String toString() => message;
}

/// Was in einem Jahr wirklich in Gläsern gelandet ist.
///
/// „Wirklich" ist hier das Wort, auf das es ankommt: Gezählt werden nur
/// Abfüll-Zeilen. Tara und Rückstellprobe ([HoneyEventKinds.remainder]) sind
/// keine Ware, und Met oder Futterhonig ([HoneyEventKinds.withdrawal]) kam
/// nie in ein Glas.
class BottledTotal {
  final double kg;
  final int jars;

  const BottledTotal({this.kg = 0, this.jars = 0});

  bool get isEmpty => kg <= 0 && jars <= 0;

  /// „310 kg · 620 Gläser" – oder nur das, was dasteht.
  String get label {
    final teile = <String>[
      if (kg > 0) '${AppUtils.formatNumber(kg)} kg',
      if (jars > 0) '$jars Gläser',
    ];
    return teile.join(' · ');
  }
}

/// Was ein Rückgängig an einer Verlaufszeile tun würde.
///
/// Erst vorlegen, dann tun. Der Verlauf ist kein Papierkorb: Was hier
/// zurückgedreht wird, ist weg – darum steht vorher da, was passiert, und bei
/// vermuteten Lagerzeilen entscheidet der Imker.
class HoneyUndoPlan {
  final HoneyBucketEventModel event;

  /// Der Satz, den der Imker in der Rückfrage liest.
  final String effect;

  /// Null, wenn es geht – sonst der Grund, warum nicht.
  final String? blocked;

  /// Die Lagerzeilen, die mit zurückgehen.
  final List<StockMovementModel> movements;

  /// Tragen die Zeilen die Kennung dieser Abfüllung?
  ///
  /// Falsch heißt: über Notiz und Datum **gefunden**, nicht verknüpft – so
  /// sind alle Abfüllungen aus der Zeit vor Schema v18. Dann sind sie ein
  /// Vorschlag und kein Befund, und die Rückfrage sagt das.
  final bool movementsCertain;

  const HoneyUndoPlan({
    required this.event,
    required this.effect,
    this.blocked,
    this.movements = const [],
    this.movementsCertain = true,
  });

  bool get isPossible => blocked == null;

  bool get hasMovements => movements.isNotEmpty;
}

/// Ein Rückgängig, das so nicht geht – mit dem Satz für den Imker.
class HoneyUndoException implements Exception {
  final String message;
  const HoneyUndoException(this.message);
  @override
  String toString() => message;
}

/// Lagerzeilen zu einer Abfüllung und wie sicher der Treffer ist.
class _LagerTreffer {
  final List<StockMovementModel> zeilen;
  final bool sicher;
  const _LagerTreffer(this.zeilen, this.sicher);
}

/// Ein Eimer mit laufender Wärmeschrank-Uhr.
class WarmerTimer {
  final HoneyBucketModel bucket;
  final HoneyWarmer warmer;

  const WarmerTimer({required this.bucket, required this.warmer});
}

/// Ein Eimer mit einer laufenden Uhr – einer Maßnahme oder einem Intervall.
///
/// Das Gegenstück zu [WarmerTimer]: dort die Wärmeschrank-Uhr aus dem
/// Verlauf, hier die Uhr aus der Tabelle. Zwei Klassen, weil es zwei
/// verschiedene Dinge sind – die eine endet, wenn der Eimer herauskommt, die
/// andere, wenn ihre Zeiten um sind oder jemand sie stoppt.
class BucketTimerRun {
  final HoneyBucketModel bucket;
  final BucketTimerModel timer;

  const BucketTimerRun({required this.bucket, required this.timer});
}

/// Rechnung einer Abfüllung: kg im Eimer gegen Gläser im Regal.
class BottlingPlan {
  /// Entnommene Menge in kg.
  final double kg;

  /// Anzahl gefüllter Gläser.
  final int jars;

  /// Füllgewicht eines Glases in Gramm.
  final int jarSizeG;

  const BottlingPlan({
    required this.kg,
    required this.jars,
    required this.jarSizeG,
  });

  /// Was die Gläser nominal wiegen. Weicht von [kg] ab, wenn beim Abfüllen
  /// etwas im Hahn bleibt oder bewusst voller gefüllt wurde.
  double get nominalKg => jars * jarSizeG / 1000;

  /// Differenz zwischen Entnahme und nominalem Gewicht – der Verlust beim
  /// Abfüllen, wenn positiv.
  double get difference => kg - nominalKg;
}

/// Eine Zeile zugekauften Honigs auf einer Lieferung: so viele Eimer
/// derselben Sorte, jeder so schwer, jeder zu diesem Preis.
///
/// **Eine Zeile, mehrere Eimer:** Wer drei Eimer Sommerblüte vom selben
/// Kollegen holt, tippt nicht dreimal dasselbe. Jeder Eimer bekommt
/// trotzdem seinen eigenen Datensatz mit eigenem Code – er steht ja auch
/// einzeln im Keller und wird einzeln abgefüllt.
///
/// Der Preis steht **je Eimer**, nicht je Zeile: So wird nichts geteilt und
/// nichts gerundet, und am Eimer steht genau die Zahl, die er gekostet hat.
class HoneyPurchaseLine {
  /// Sortenschlüssel, siehe [HoneyVarieties].
  final String variety;

  /// Freier Sortenname – nur bei [HoneyVarieties.other] sinnvoll.
  final String? varietyName;

  /// Wie viele Eimer dieser Art geliefert wurden.
  final int count;

  /// Einwaage je Eimer in kg. Sie ist auch das Gebinde: Was der Kollege
  /// als 25er verkauft, wiegt gewogen 24,8 – und gerechnet wird mit dem,
  /// was auf der Waage stand.
  final double filledKg;

  /// Was **ein** Eimer gekostet hat, brutto. Null heißt „kein Preis
  /// angegeben" – nicht 0 €.
  final double? pricePerBucket;

  const HoneyPurchaseLine({
    required this.variety,
    this.varietyName,
    required this.count,
    required this.filledKg,
    this.pricePerBucket,
  });

  /// Wie viel Honig die Zeile bringt.
  double get kg => count * filledKg;

  /// Was die Zeile kostet, oder `null`, wenn kein Preis dasteht.
  double? get total {
    final preis = pricePerBucket;
    return preis == null ? null : count * preis;
  }

  /// Was die Zeilen zusammen kosten – `null`, solange an keiner ein Preis
  /// steht. „0,00 €" wäre etwas anderes als „kein Preis angegeben", wie
  /// bei den Lagerposten der Lieferung.
  static double? sum(Iterable<HoneyPurchaseLine> lines) {
    double summe = 0;
    var gab = false;
    for (final zeile in lines) {
      final wert = zeile.total;
      if (wert == null) continue;
      summe += wert;
      gab = true;
    }
    return gab ? summe : null;
  }
}

/// Was ein zugekaufter Eimer gekostet hat – beide Seiten derselben Zahl.
///
/// Gespeichert wird nur [total]: Das steht auf dem Zettel des Kollegen.
/// [perKg] ist gerechnet und zieht mit, wenn die Einwaage berichtigt wird.
class HoneyPricePlan {
  final double? total;
  final double? perKg;

  const HoneyPricePlan({this.total, this.perKg});

  bool get isEmpty => total == null;
}

/// Honig im Lager: Eimer, ihre Zustände und das Abfüllen in Gläser.
///
/// Der Inhalt eines Eimers wird abgeleitet, nicht gespeichert – wie beim
/// Saison-Stand und beim Materialbestand. Zustand und Platz dagegen stehen
/// als Spalte am Eimer: Sie werden direkt gesetzt, nicht errechnet. Jede
/// Änderung schreibt zusätzlich ein Ereignis, damit der Verlauf lückenlos
/// bleibt.
class HoneyService {
  final DatabaseService _db;
  final StockService _stock;
  final BookingService _bookings;

  HoneyService([DatabaseService? db, StockService? stock])
      : _db = db ?? DatabaseService(),
        _stock = stock ?? StockService(),
        _bookings = BookingService(db, stock);

  // ── Lesen ──────────────────────────────────────────────────────

  Future<List<HoneyBucketStatus>> loadBuckets() async {
    final buckets = await _db.getAllHoneyBuckets();
    final bottled = await _db.getBottledKgPerBucket();
    final withdrawn = await _db.getWithdrawnKgPerBucket();
    final rest = await _db.getRemainderKgPerBucket();
    return buildStatuses(
        buckets: buckets,
        bottled: bottled,
        withdrawn: withdrawn,
        remainder: rest);
  }

  /// Reine Zuordnung ohne Datenbank – so ist die Logik testbar.
  static List<HoneyBucketStatus> buildStatuses({
    required List<HoneyBucketModel> buckets,
    required Map<String, double> bottled,
    Map<String, double> withdrawn = const {},
    Map<String, double> remainder = const {},
  }) =>
      [
        for (final b in buckets)
          HoneyBucketStatus(
            bucket: b,
            bottledKg: bottled[b.id] ?? 0,
            withdrawnKg: withdrawn[b.id] ?? 0,
            remainderKg: remainder[b.id] ?? 0,
          ),
      ];

  /// Die Abfüllungen eines Jahres, zusammengezählt.
  ///
  /// Reine Rechnung über die Verlaufszeilen, damit sie ohne Gerät prüfbar
  /// ist. Gezählt wird, was in Gläsern steht – nicht, was aus den Eimern
  /// heraus ist: Das sind zwei verschiedene Zahlen, seit ein Rest als Tara
  /// weggebucht werden kann.
  static BottledTotal bottledIn(
      List<HoneyBucketEventModel> events, int year) {
    var kg = 0.0;
    var glaeser = 0;
    for (final e in events) {
      if (!e.isBottling || e.date.year != year) continue;
      kg += e.removedKg ?? 0;
      glaeser += e.jarCount ?? 0;
    }
    return BottledTotal(kg: kg, jars: glaeser);
  }

  /// Die Abfüll-Zeilen aller Eimer – Grundlage für [bottledIn].
  Future<List<HoneyBucketEventModel>> bottlingEvents() =>
      _db.getHoneyEventsOfKinds([HoneyEventKinds.bottling]);

  /// Eimer, an denen etwas zu tun ist.
  ///
  /// Was neben der Kette steht, bleibt außen vor: am leeren Eimer ist nichts
  /// mehr zu tun, und am Honig, der als Met oder Futter weggeht, wartet kein
  /// Arbeitsschritt mehr.
  static List<HoneyBucketStatus> needingAttention(
          List<HoneyBucketStatus> alle) =>
      alle
          .where((s) => s.needsAttention)
          .toList(growable: false);

  /// Noch vorhandene kg je Sorte – der Honig, der in Gläser gehen kann.
  ///
  /// Draußen bleibt, was leer ist, und was für etwas anderes bestimmt ist:
  /// Es liegt noch im Keller, aber es ist keine abfüllbare Ware mehr.
  /// [asideKg] nennt diese Menge getrennt, damit sie nicht stillschweigend
  /// verschwindet.
  static Map<String, double> kgPerVariety(List<HoneyBucketStatus> alle) {
    final summe = <String, double>{};
    for (final s in alle) {
      if (!_zaehltAlsVorrat(s)) continue;
      summe[s.bucket.variety] = (summe[s.bucket.variety] ?? 0) + s.currentKg;
    }
    return summe;
  }

  /// Gesamtmenge abfüllbaren Honigs in Eimern, in kg.
  static double totalKg(List<HoneyBucketStatus> alle) {
    var summe = 0.0;
    for (final s in alle) {
      if (_zaehltAlsVorrat(s)) summe += s.currentKg;
    }
    return summe;
  }

  /// Was in Eimern liegt, aber nicht in Gläser geht – Met, Fassware, Futter.
  static double asideKg(List<HoneyBucketStatus> alle) {
    var summe = 0.0;
    for (final s in alle) {
      if (s.currentKg > 0 && s.bucket.isAside) summe += s.currentKg;
    }
    return summe;
  }

  static bool _zaehltAlsVorrat(HoneyBucketStatus s) =>
      s.currentKg > 0 && !s.bucket.isAside;

  /// Eimer nach Zustand gruppieren – Grundlage für die Filterleiste.
  static Map<String, List<HoneyBucketStatus>> byState(
      List<HoneyBucketStatus> alle) {
    final gruppen = <String, List<HoneyBucketStatus>>{};
    for (final s in alle) {
      (gruppen[s.bucket.state] ??= []).add(s);
    }
    return gruppen;
  }

  // ── Anlegen ────────────────────────────────────────────────────

  /// Neuen Eimer anlegen und seinen Code vergeben.
  ///
  /// Die Nummer ist global laufend. Der zurückgegebene Eimer trägt den Code,
  /// der von Hand aufzuschreiben ist – siehe [HoneyBucketModel.labelHint].
  Future<HoneyBucketModel> createBucket({
    required String variety,
    String? varietyName,
    String? origin,
    String? originName,
    String? beekeeper,
    required DateTime harvestDate,
    required double filledKg,
    double? bucketSizeKg,
    double? waterContent,
    String state = HoneyStates.extracted,
    String? location,
    int? placeNumber,
    double? priceTotal,
    String? purchaseId,
    String? labelPhoto,
    String? note,
  }) async {
    final nummer = BucketCode.nextNumber(await _db.getHighestBucketNumber());
    final bucket = HoneyBucketModel(
      id: const Uuid().v4(),
      // Das Jahr aus dem Schleuderdatum, nicht aus heute: ein nachgetragener
      // Eimer soll sein Erntejahr auf dem Deckel tragen.
      code: BucketCode.format(variety, nummer, harvestDate.year),
      number: nummer,
      variety: variety,
      varietyName: varietyName,
      origin: origin,
      originName: originName,
      beekeeper: beekeeper,
      harvestDate: harvestDate,
      bucketSizeKg: bucketSizeKg,
      filledKg: filledKg,
      waterContent: waterContent,
      state: state,
      location: location,
      placeNumber: placeNumber,
      priceTotal: priceTotal,
      purchaseId: purchaseId,
      labelPhoto: labelPhoto,
      note: note,
      createdAt: DateTime.now(),
    );
    await _db.insertHoneyBucket(bucket);
    // Der Anfangszustand gehört in den Verlauf, sonst fehlt der erste
    // Eintrag und der Eimer sieht aus, als hätte er immer so dagestanden.
    await _logEvent(
      bucketId: bucket.id,
      date: harvestDate,
      kind: HoneyEventKinds.state,
      state: state,
      note: 'angelegt',
    );
    FeedbackService.logUserAction('Eimer angelegt', context: {
      'code': bucket.code,
      'kg': filledKg.toString(),
    });
    return bucket;
  }

  /// Die zugekauften Eimer einer Lieferung anlegen.
  ///
  /// **Nur anlegen, nie ersetzen.** Die Lagerposten einer Lieferung weichen
  /// beim zweiten Speichern den neuen ([StockService.bookPurchase]) – ein
  /// Eimer darf das nicht: An ihm hängen Verlauf, Abfüllungen und ein Code,
  /// der mit Permanentmarker auf dem Deckel steht. Darum legt diese Methode
  /// nur dazu, und der Editor zeigt die schon entstandenen Eimer als
  /// Bestand statt als Eingabefelder.
  ///
  /// Der Imker ist der Lieferant der Rechnung: eine zweite Eingabe für
  /// denselben Namen wäre eine zweite Wahrheit. Das Datum ist das
  /// Lieferdatum – bei gekauftem Honig heißt `harvest_date` „Kaufdatum"
  /// ([HoneyOrigins.dateLabelOf]).
  ///
  /// Der Zustand ist der Anfang der Kette („geschleudert"), wie beim Anlegen
  /// von Hand. Was der Kollege schon gemacht hat, weiß die App nicht; gesetzt
  /// wird es am Eimer.
  Future<List<HoneyBucketModel>> createPurchasedBuckets({
    required String purchaseId,
    required DateTime date,
    required List<HoneyPurchaseLine> lines,
    String? beekeeper,
    String? location,
  }) async {
    final eimer = <HoneyBucketModel>[];
    for (final zeile in lines) {
      if (zeile.count <= 0 || zeile.filledKg <= 0) continue;
      for (var i = 0; i < zeile.count; i++) {
        eimer.add(await createBucket(
          variety: zeile.variety,
          varietyName: zeile.varietyName,
          origin: HoneyOrigins.bought,
          beekeeper: beekeeper,
          harvestDate: date,
          filledKg: zeile.filledKg,
          location: location,
          priceTotal: zeile.pricePerBucket,
          purchaseId: purchaseId,
        ));
      }
    }
    return eimer;
  }

  // ── Ändern ─────────────────────────────────────────────────────

  /// Die Stammdaten eines bestehenden Eimers: Herkunft, Imker, freier Name,
  /// Datum und Notiz.
  ///
  /// **Der Code bleibt**, auch wenn sich das Datum ändert. Er steht mit
  /// Permanentmarker auf dem Eimer im Keller, und was dort steht, kann die
  /// App nicht umschreiben – ein Code, der nicht mehr zum Eimer passt, wäre
  /// schlimmer als ein Jahr, das nicht zum Datum passt.
  ///
  /// Einwaage und Sorte stehen hier nicht: aus der Einwaage wird der Inhalt
  /// gerechnet, eine stille Änderung verschöbe jede Abfüllung – und die
  /// Sorte steckt im Code.
  ///
  /// Leere Eingaben löschen das Feld. Ein Imker, der nur ein Tippfehler
  /// war, muss wieder weggehen können.
  Future<HoneyBucketModel> updateBasics(
    HoneyBucketModel bucket, {
    required String origin,
    String? originName,
    String? beekeeper,
    required DateTime harvestDate,
    String? note,
  }) async {
    // Der freie Name gehört zu „Sonstiges". Wechselt die Herkunft weg,
    // muss er weg – sonst stünde „Methonig" an einem gekauften Eimer.
    final freierName = origin == HoneyOrigins.other
        ? _leerIstNull(originName)
        : null;
    final imker = _leerIstNull(beekeeper);
    final notiz = _leerIstNull(note);

    final neu = bucket.copyWith(
      origin: origin,
      originName: freierName,
      clearOriginName: freierName == null,
      beekeeper: imker,
      clearBeekeeper: imker == null,
      harvestDate: harvestDate,
      note: notiz,
      clearNote: notiz == null,
      updatedAt: DateTime.now(),
    );
    await _db.updateHoneyBucket(neu);

    FeedbackService.logUserAction('Stammdaten geändert', context: {
      'code': neu.code,
      'herkunft': neu.originKey,
    });
    return neu;
  }

  static String? _leerIstNull(String? wert) {
    final getrimmt = (wert ?? '').trim();
    return getrimmt.isEmpty ? null : getrimmt;
  }

  /// Warum diese Einwaage nicht geht – oder `null`, wenn sie geht.
  ///
  /// Rein und darum ohne Datenbank prüfbar. Mehr als diese zwei Grenzen gibt
  /// es nicht: Nach oben ist eine Berichtigung immer erlaubt, nach unten so
  /// weit, wie noch nichts heraus ist. Eine Einwaage unter dem
  /// Herausgenommenen setzte den Eimer ins Minus – und ein Eimer mit
  /// „−1,6 kg drin" ist keine Zahl, sondern ein Rechenfehler mit
  /// Vorzeichen.
  ///
  /// Öffentlich, weil das Blatt dieselbe Frage stellt, bevor es speichert –
  /// und dieselbe Antwort anzeigt. Zwei Grenzen, die auseinanderlaufen
  /// können, sind eine Grenze zu viel.
  static String? warumKeineEinwaage(double kg, HoneyBucketStatus status) {
    if (kg <= 0) return 'Ein Eimer ohne Einwaage lässt sich nicht rechnen.';
    final heraus =
        status.bottledKg + status.withdrawnKg + status.remainderKg;
    // Der Rundungsrest aus Fließkomma darf nicht zur Grenze werden: Wer
    // genau auf das Herausgenommene berichtigt, meint „der Eimer ist leer",
    // und daran soll ein Tausendstel Gramm nicht scheitern.
    if (kg < heraus - 0.001) {
      return 'Aus dem Eimer sind schon ${AppUtils.formatNumber(heraus)} kg '
          'heraus. Weniger kann die Einwaage nicht gewesen sein.';
    }
    return null;
  }

  /// Einwaage, Gebinde und Wassergehalt eines bestehenden Eimers
  /// berichtigen.
  ///
  /// **Eine eigene Tür neben [updateBasics]**, weil es eine andere Sache
  /// ist: Eine geänderte Herkunft korrigiert eine Angabe, eine geänderte
  /// Einwaage verschiebt jede Rechnung über diesen Eimer – der Inhalt wird
  /// aus ihr gerechnet ([HoneyBucketStatus.currentKg]). Darum steht die
  /// Berichtigung im Verlauf und die Stammdaten stehen es nicht.
  ///
  /// Keine Buchung wird angefasst. Abfüllungen und Entnahmen tragen ihre
  /// eigenen Kilo; was sich ändert, ist allein der Rest im Eimer.
  ///
  /// Gebinde und Wassergehalt sind frei – `null` löscht sie. Der Eimer, an
  /// dem „25 kg Gebinde" aus Versehen stand, muss die Angabe wieder
  /// loswerden können.
  Future<HoneyBucketModel> correctAmounts(
    HoneyBucketStatus status, {
    required double filledKg,
    double? bucketSizeKg,
    double? waterContent,
  }) async {
    final grund = warumKeineEinwaage(filledKg, status);
    if (grund != null) throw HoneyInputException(grund);

    final bucket = status.bucket;
    final zeilen = <String>[
      if (!_gleich(bucket.filledKg, filledKg))
        _berichtigt('Einwaage', bucket.filledKg, filledKg, 'kg'),
      if (!_gleich(bucket.bucketSizeKg, bucketSizeKg))
        _berichtigt('Gebinde', bucket.bucketSizeKg, bucketSizeKg, 'kg'),
      if (!_gleich(bucket.waterContent, waterContent))
        _berichtigt('Wassergehalt', bucket.waterContent, waterContent, '%'),
    ];
    // Nichts geändert heißt nichts zu tun: Eine Verlaufszeile „Berichtigung"
    // ohne Berichtigung wäre eine Zeile, die lügt.
    if (zeilen.isEmpty) return bucket;

    final neu = bucket.copyWith(
      filledKg: filledKg,
      bucketSizeKg: bucketSizeKg,
      clearBucketSizeKg: bucketSizeKg == null,
      waterContent: waterContent,
      clearWaterContent: waterContent == null,
      updatedAt: DateTime.now(),
    );
    await _db.updateHoneyBucket(neu);
    await _logEvent(
      bucketId: bucket.id,
      date: DateTime.now(),
      kind: HoneyEventKinds.correction,
      note: zeilen.join(' · '),
    );

    FeedbackService.logUserAction('Eimer berichtigt', context: {
      'code': neu.code,
      'was': zeilen.join(' · '),
    });
    return neu;
  }

  /// „Einwaage 25 kg → 23,4 kg", „Gebinde 25 kg → nicht angegeben".
  ///
  /// Alt **und** neu, denn das ist der Zweck der Zeile: Wer in einem Jahr
  /// auf den Füllstand sieht, soll sehen können, mit welcher Zahl vorher
  /// gerechnet wurde.
  static String _berichtigt(
      String was, double? alt, double? neu, String einheit) {
    String zahl(double? wert) => wert == null
        ? 'nicht angegeben'
        : '${AppUtils.formatNumber(wert)} $einheit';
    return '$was ${zahl(alt)} → ${zahl(neu)}';
  }

  /// Zwei Zahlen, die dieselbe sind – `null` eingeschlossen.
  ///
  /// Auf ein Tausendstel, nicht auf das Bit: `23.4` aus einem Textfeld ist
  /// nicht dasselbe Fließkomma wie `23.4` aus der Datenbank, und eine
  /// Berichtigung „23,4 kg → 23,4 kg" hilft niemandem.
  static bool _gleich(double? a, double? b) {
    if (a == null || b == null) return a == null && b == null;
    return (a - b).abs() < 0.001;
  }

  /// Zustand setzen und im Verlauf festhalten.
  ///
  /// Wird der Eimer dabei **leer**, hören seine Uhren auf – siehe
  /// [closeClocksOfEmptied]. Hier und nicht in den Bildschirmen, weil es
  /// vier Wege gibt, einen Eimer zu leeren (abfüllen, entnehmen, Rest
  /// buchen, den Zustand von Hand setzen), und die Regel an einer Stelle
  /// stehen soll.
  Future<HoneyBucketModel> setState(
    HoneyBucketModel bucket,
    String newState, {
    DateTime? date,
    String? note,
  }) async {
    final geaendert =
        bucket.copyWith(state: newState, updatedAt: DateTime.now());
    await _db.updateHoneyBucket(geaendert);
    await _logEvent(
      bucketId: bucket.id,
      date: date ?? DateTime.now(),
      kind: HoneyEventKinds.state,
      state: newState,
      note: note,
    );
    if (HoneyStates.normalize(newState) == HoneyStates.empty) {
      await closeClocksOfEmptied(geaendert, at: date);
    }
    return geaendert;
  }

  /// Ein leerer Eimer steht nicht mehr im Wärmeschrank.
  ///
  /// **Warum es das gibt:** Ein Eimer wurde abgefüllt und war leer, aber die
  /// Wärmeschrank-Uhr lief weiter. Auf dem Start-Bildschirm stand noch
  /// Wochen später „1 Eimer drin, FR-26-005 ist durch" – für einen Eimer,
  /// in dem nichts mehr war. Wer das liest, geht zum Schrank und findet
  /// nichts. Das ist genau die Art falsches Versprechen, die schlimmer ist
  /// als eine fehlende Stelle.
  ///
  /// Geschrieben wird dasselbe wie beim Herausnehmen von Hand: eine
  /// „herausgenommen"-Zeile im Verlauf, und die Uhren am Eimer werden
  /// geschlossen. Nichts wird gelöscht und nichts erfunden – es steht da,
  /// wann es passiert ist.
  ///
  /// Zurück kommen die Uhren, die dabei geschlossen wurden: Ihre Weckzeiten
  /// muss die Oberfläche abnehmen, der Dienst hat kein Gerät – über
  /// [WarmerAlarms.cancelTimer] und [WarmerAlarms.cancel].
  ///
  /// Wird eine Buchung rückgängig gemacht und ist wieder Honig im Eimer,
  /// bleibt die Uhr **zu**: Dass der Eimer danach wieder im Schrank steht,
  /// weiß niemand, und eine Uhr, die von allein wieder anläuft, wäre eine
  /// Behauptung über die Wirklichkeit.
  Future<List<BucketTimerModel>> closeClocksOfEmptied(
    HoneyBucketModel bucket, {
    DateTime? at,
  }) async {
    final jetzt = at ?? DateTime.now();

    final uhr = HoneyWarmer.fromEvents(await _db.getHoneyEvents(bucket.id));
    if (uhr != null) {
      // Eine Buchung darf ein Datum in der Vergangenheit tragen. Vor dem
      // Hineinstellen kann der Eimer aber nicht leer gewesen sein – dann
      // zählt der Start, sonst bliebe die Uhr trotz der Zeile offen.
      final ende = jetzt.isBefore(uhr.startedAt) ? uhr.startedAt : jetzt;
      // Dasselbe wie der Knopf „herausgenommen": eine Regel, eine Stelle.
      return stopWarmer(bucket, at: ende, note: 'Eimer ist leer');
    }

    // Kein Wärmeschrank, aber vielleicht eine Maßnahme mit Zeit („nach 6 h
    // drehen"). Die meint den Eimer, und in dem ist nichts mehr.
    final offen = await _db.getBucketTimers(bucket.id, onlyRunning: true);
    if (offen.isNotEmpty) await _db.finishBucketTimersOf(bucket.id, jetzt);
    return offen;
  }

  /// Einen Schritt weiter in der Kette. Gibt den Eimer unverändert zurück,
  /// wenn es keinen nächsten Schritt gibt.
  Future<HoneyBucketModel> advanceState(HoneyBucketModel bucket) async {
    final naechster = HoneyStates.next(bucket.state);
    if (naechster == null) return bucket;
    return setState(bucket, naechster);
  }

  /// Die Markierung setzen oder entfernen – grob kristallin, kandiert.
  ///
  /// Ändert die Haken nicht: das ist kein Arbeitsschritt, sondern etwas, das
  /// dazwischenkommt. Der Weg zurück ist [throughMelitherm].
  Future<HoneyBucketModel> setCrystallization(
    HoneyBucketModel bucket,
    String? value,
  ) async {
    final geaendert = bucket.copyWith(
      crystallization: value,
      clearCrystallization: value == null,
      updatedAt: DateTime.now(),
    );
    await _db.updateHoneyBucket(geaendert);
    await _logEvent(
      bucketId: bucket.id,
      date: DateTime.now(),
      kind: HoneyEventKinds.crystallization,
      note: value == null
          ? 'Markierung entfernt'
          : HoneyCrystallization.labelOf(value),
    );
    return geaendert;
  }

  /// Durch das Melitherm: Markierung weg, zurück auf den ersten Haken.
  ///
  /// Geschleudert und Melitherm sind derselbe Zustand – danach ist der Honig
  /// flüssig, und die Kette beginnt von vorn. Dabei gehen die späteren Haken
  /// verloren, deshalb fragt die Oberfläche vorher nach.
  Future<HoneyBucketModel> throughMelitherm(HoneyBucketModel bucket) async {
    final erster = HoneyStates.stateForTicks(1);
    final geaendert = bucket.copyWith(
      state: erster,
      clearCrystallization: true,
      updatedAt: DateTime.now(),
    );
    await _db.updateHoneyBucket(geaendert);
    await _logEvent(
      bucketId: bucket.id,
      date: DateTime.now(),
      kind: HoneyEventKinds.state,
      state: erster,
      note: 'durch das Melitherm',
    );
    return geaendert;
  }

  // ── Wärmeschrank ───────────────────────────────────────────────

  /// Die Uhr starten: der Eimer steht jetzt im Wärmeschrank.
  ///
  /// Von Hand gestartet, mit Absicht. Ein Haken beschreibt den Honig und
  /// sagt nichts darüber, wo der Eimer steht – deshalb hängt die Uhr nicht
  /// an der Hakenliste.
  ///
  /// Gespeichert wird allein die Verlaufszeile; Fälligkeit und Restzeit
  /// rechnet [HoneyWarmer.fromEvents] daraus. Keine neue Spalte, keine
  /// zweite Wahrheit: Die Stundenzahl steht als Notiz dabei – lesbar für
  /// einen Menschen und gleichzeitig die Angabe, aus der die Uhr gelesen
  /// wird.
  ///
  /// [hours] ist die eingegebene Dauer. Ohne sie bleibt es beim Vorschlag
  /// (48 h, beim zweiten Mal 24) – der ist die Regel, nicht das Gesetz: ein
  /// stark kandierter 25er braucht länger als ein angetauter Rest.
  Future<HoneyWarmer> startWarmer(HoneyBucketModel bucket,
      {int? hours, DateTime? at}) async {
    final jetzt = at ?? DateTime.now();
    final verlauf = await _db.getHoneyEvents(bucket.id);
    final stunden = _stunden(hours) ??
        HoneyWarmer.hoursFor(wasInBefore: HoneyWarmer.wasInBeforeFrom(verlauf));
    await _logEvent(
      bucketId: bucket.id,
      date: jetzt,
      kind: HoneyEventKinds.warmerIn,
      note: '$stunden h',
    );
    return HoneyWarmer(startedAt: jetzt, requiredHours: stunden);
  }

  /// Wie viele Stunden dieser Eimer diesmal vorgeschlagen bekommt.
  ///
  /// Dieselbe Regel wie in [startWarmer] – einmal geschrieben, damit das
  /// Eingabefeld nicht eine andere Zahl vorschlägt als der Dienst nimmt.
  Future<int> suggestedWarmerHours(HoneyBucketModel bucket) async {
    final verlauf = await _db.getHoneyEvents(bucket.id);
    return HoneyWarmer.hoursFor(
        wasInBefore: HoneyWarmer.wasInBeforeFrom(verlauf));
  }

  /// Eine eingegebene Dauer, oder null. Dieselben Grenzen wie überall:
  /// unter einer Stunde ist keine Uhr, über 500 ein Tippfehler.
  static int? _stunden(int? hours) =>
      (hours == null || hours < 1 || hours > 500) ? null : hours;

  /// Alle Eimer, bei denen gerade eine Uhr läuft.
  ///
  /// Beim Start gebraucht: Weckzeiten überleben keinen Neustart des Handys,
  /// die Zeilen im Verlauf schon. Also werden die offenen Uhren daraus neu
  /// angemeldet.
  ///
  /// Ein **leerer** Eimer zählt nicht mit. Seit [closeClocksOfEmptied] wird
  /// die Uhr beim Leerwerden beendet; aus älteren Fassungen stehen aber
  /// Eimer in der Datenbank, die leer sind und deren Uhr offen blieb. Die
  /// verschwinden damit beim nächsten Öffnen von selbst aus dem Streifen,
  /// ohne dass jemand Zeilen aufräumen muss.
  Future<List<WarmerTimer>> runningWarmers() async {
    final buckets = await _db.getAllHoneyBuckets();
    final zeilen = await _db.getHoneyEventsOfKinds(
        [HoneyEventKinds.warmerIn, HoneyEventKinds.warmerOut]);

    final jeEimer = <String, List<HoneyBucketEventModel>>{};
    for (final zeile in zeilen) {
      (jeEimer[zeile.bucketId] ??= []).add(zeile);
    }

    final offen = <WarmerTimer>[];
    for (final bucket in buckets) {
      if (bucket.isEmpty) continue;
      final uhr = HoneyWarmer.fromEvents(jeEimer[bucket.id] ?? const []);
      if (uhr != null) offen.add(WarmerTimer(bucket: bucket, warmer: uhr));
    }
    return offen;
  }

  /// Ein Eimer an seiner Kennung, oder null.
  Future<HoneyBucketModel?> bucketById(String id) => _db.getHoneyBucket(id);

  /// Die Kennungen aller Eimer, für die noch eine Weckzeit stehen **könnte**
  /// – auch die leeren und die gelöschten.
  ///
  /// Nicht dasselbe wie [runningWarmers] und [runningTimers]: Die beiden
  /// sagen, was gerade wirklich läuft, und lassen leere Eimer weg. Zum
  /// Abnehmen ist genau die weitere Liste richtig. Eine Weckzeit, die aus
  /// einer älteren Fassung noch für einen leeren Eimer steht, muss weg –
  /// wer die Liste zum Anmelden nimmt, fände sie nie wieder.
  Future<Set<String>> bucketIdsWithClocks() async {
    final zeilen = await _db.getHoneyEventsOfKinds(
        [HoneyEventKinds.warmerIn, HoneyEventKinds.warmerOut]);
    final jeEimer = <String, List<HoneyBucketEventModel>>{};
    for (final zeile in zeilen) {
      (jeEimer[zeile.bucketId] ??= []).add(zeile);
    }
    return {
      for (final eintrag in jeEimer.entries)
        if (HoneyWarmer.fromEvents(eintrag.value) != null) eintrag.key,
      for (final uhr in await _db.getRunningBucketTimers()) uhr.bucketId,
    };
  }

  /// „2 Eimer drin, der nächste um 14:30 durch" – eine Zeile für den
  /// Start-Bildschirm.
  ///
  /// Die Uhren weckten bisher nur die Meldungen; am Bildschirm stand
  /// nirgends, was gerade im Schrank steht. Leer heißt: keine Uhr läuft,
  /// dann hat der Bildschirm nichts zu melden. Rein gerechnet, damit der
  /// Satz ohne Gerät prüfbar ist.
  static String warmerLine(List<WarmerTimer> running, {DateTime? now}) {
    if (running.isEmpty) return '';
    final jetzt = now ?? DateTime.now();
    final naechster = running.reduce((a, b) =>
        a.warmer.dueAt.isBefore(b.warmer.dueAt) ? a : b);
    final allein = running.length == 1;
    final anzahl = allein ? '1 Eimer drin' : '${running.length} Eimer drin';

    if (naechster.warmer.isDue(jetzt)) {
      // Fällig heißt: hol ihn heraus. Dann steht der Code da und keine
      // Uhrzeit in der Vergangenheit – die wäre nur eine Rechenaufgabe.
      return '$anzahl, ${naechster.bucket.code} ist durch';
    }
    final wann = _durchZeit(naechster.warmer.dueAt, jetzt);
    return allein ? '$anzahl, $wann durch' : '$anzahl, der nächste $wann durch';
  }

  /// „um 14:30", „morgen um 14:30", „am 05.12.2026 um 14:30".
  ///
  /// Eine Uhrzeit allein wäre bei einer 48-Stunden-Uhr eine Falle: „um
  /// 14:30" liest sich wie heute.
  static String _durchZeit(DateTime faellig, DateTime jetzt) {
    final zeit = AppUtils.formatTime(faellig);
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final tag = DateTime(faellig.year, faellig.month, faellig.day);
    final tage = tag.difference(heute).inDays;
    if (tage <= 0) return 'um $zeit';
    if (tage == 1) return 'morgen um $zeit';
    return 'am ${AppUtils.formatDate(faellig)} um $zeit';
  }

  /// Herausgenommen – die Uhr hört auf, und die Maßnahmen dazu auch.
  ///
  /// Gibt die Uhren zurück, die dabei geschlossen wurden: Ihre Weckzeiten
  /// muss noch jemand abnehmen, und das kann nur die Oberfläche
  /// ([WarmerAlarms]). Der Dienst rührt das Gerät nicht an – er hat keine.
  ///
  /// [note] steht hinterher im Verlauf. Von Hand herausgenommen braucht es
  /// keine – das ist der Normalfall; kam die Zeile von allein, weil der
  /// Eimer leer wurde, muss dort stehen, warum.
  Future<List<BucketTimerModel>> stopWarmer(HoneyBucketModel bucket,
      {DateTime? at, String? note}) async {
    final jetzt = at ?? DateTime.now();
    await _logEvent(
      bucketId: bucket.id,
      date: jetzt,
      kind: HoneyEventKinds.warmerOut,
      note: note,
    );
    // „Nach 6 h drehen" meint den Eimer im Schrank. Ist er heraus, meint es
    // nichts mehr – eine Meldung danach wäre eine Lüge.
    final offen = await _db.getBucketTimers(bucket.id, onlyRunning: true);
    if (offen.isNotEmpty) {
      await _db.finishBucketTimersOf(bucket.id, jetzt);
    }
    return offen;
  }

  /// Eine Uhr am Eimer starten: eine Maßnahme mit Zeit oder ein Intervall.
  ///
  /// Ohne Beschriftung und ohne brauchbare Zeit wird keine gestartet – eine
  /// Uhr, die nicht sagt, was zu tun ist, meldet sich und niemand weiß,
  /// warum.
  Future<BucketTimerModel?> startTimer(
    HoneyBucketModel bucket, {
    required String label,
    required int intervalMinutes,
    int repeats = 1,
    DateTime? at,
  }) async {
    final text = label.trim();
    if (text.isEmpty || intervalMinutes < 1 || repeats < 1) return null;
    final uhr = BucketTimerModel(
      id: const Uuid().v4(),
      bucketId: bucket.id,
      label: text,
      startedAt: at ?? DateTime.now(),
      intervalMinutes: intervalMinutes,
      repeats: repeats,
      createdAt: DateTime.now(),
    );
    await _db.insertBucketTimer(uhr);
    return uhr;
  }

  /// Eine Uhr abschließen – der Stopp-Knopf.
  Future<void> stopTimer(BucketTimerModel timer, {DateTime? at}) =>
      _db.finishBucketTimer(timer.id, at ?? DateTime.now());

  /// Die Uhren eines Eimers; [onlyRunning] lässt die abgeschlossenen weg.
  Future<List<BucketTimerModel>> timersOf(HoneyBucketModel bucket,
          {bool onlyRunning = true}) =>
      _db.getBucketTimers(bucket.id, onlyRunning: onlyRunning);

  /// Alle laufenden Uhren mit ihren Eimern.
  ///
  /// Beim Start der App gebraucht, genau wie [runningWarmers]: Weckzeiten
  /// überleben keinen Neustart des Handys, die Zeilen schon.
  Future<List<BucketTimerRun>> runningTimers() async {
    final uhren = await _db.getRunningBucketTimers();
    if (uhren.isEmpty) return const [];
    final eimer = {
      for (final e in await _db.getAllHoneyBuckets()) e.id: e,
    };
    final laeufe = <BucketTimerRun>[];
    for (final uhr in uhren) {
      final zuEimer = eimer[uhr.bucketId];
      // Ein Eimer, den es nicht mehr gibt: `deleteHoneyBucket` räumt
      // seine Uhren mit – von allein tut die Datenbank das nicht, denn
      // `PRAGMA foreign_keys` ist aus. Diese Zeile ist die Vorsicht für
      // Reihen, die aus einer älteren Fassung übrig sind.
      //
      // Ein leerer Eimer zählt genauso nicht mit: „nach 6 h drehen" meint
      // Honig, der da ist. Siehe [closeClocksOfEmptied].
      if (zuEimer != null && !zuEimer.isEmpty) {
        laeufe.add(BucketTimerRun(bucket: zuEimer, timer: uhr));
      }
    }
    return laeufe;
  }

  /// Die laufenden Melitherm-Durchgänge.
  ///
  /// Erkannt an der Beschriftung ([BucketTimerModel.melithermLabel]) und
  /// nicht an einer eigenen Spalte: Eine Uhr ist eine Uhr, und was sie
  /// bedeutet, steht in ihrem Namen. Eine zweite Tabelle für Melitherm-Uhren
  /// wäre dieselbe Zeile zweimal.
  Future<List<BucketTimerRun>> melithermRuns() async => [
        for (final lauf in await runningTimers())
          if (lauf.timer.label == BucketTimerModel.melithermLabel) lauf,
      ];

  /// Was beim letzten Melitherm-Lauf eines Eimers **dieser Größe**
  /// eingetragen war – der Vorschlag für den nächsten.
  ///
  /// Null heißt: es gab noch keinen, und dann wird auch nichts
  /// vorgeschlagen. Eine erfundene Minutenzahl sähe aus wie eine gemessene,
  /// und wie lange ein Eimer durchs Melitherm braucht, weiß der Imker und
  /// nicht dieser Quelltext.
  Future<BucketTimerModel?> lastMelitherm(HoneyBucketModel bucket) =>
      _db.getLastBucketTimerLabelled(BucketTimerModel.melithermLabel,
          sizeKg: bucket.bucketSizeKg);

  /// Lagerplatz setzen und im Verlauf festhalten.
  ///
  /// Der Platz sind zwei Angaben: der Name des Ortes („Keller Regal") und
  /// die Nummer darin (1). Ohne Ort steht der Eimer nirgends, und die
  /// Nummer geht mit – eine 1 allein ist kein Lagerplatz. Diese Regel steht
  /// **nicht** hier, sondern in [HoneyBucketModel.copyWith]: dort fällt die
  /// Nummer mit dem Ort, gleich wer den Eimer ändert.
  Future<HoneyBucketModel> setLocation(
    HoneyBucketModel bucket,
    String? location, {
    int? number,
    String? photo,
  }) async {
    final ort = (location ?? '').trim();
    final geaendert = bucket.copyWith(
      location: ort.isEmpty ? null : ort,
      clearLocation: ort.isEmpty,
      placeNumber: number,
      clearPlaceNumber: number == null,
      updatedAt: DateTime.now(),
    );
    await _db.updateHoneyBucket(geaendert);
    await _logEvent(
      bucketId: bucket.id,
      date: DateTime.now(),
      kind: HoneyEventKinds.location,
      // Ort und Nummer getrennt, nicht als eine Zeile: Das Zurücknehmen
      // setzt beides zurück, und ein zusammengesetzter Text ließe sich
      // dafür nur raten.
      location: geaendert.location,
      placeNumber: geaendert.placeNumber,
      photo: photo,
    );
    return geaendert;
  }

  // ── Abfüllen ───────────────────────────────────────────────────

  /// Abfüllung rechnen: Aus einer der beiden Angaben die andere ableiten.
  ///
  /// Ein 500-g-Glas wiegt 0,5 kg – Honig wird nach Gewicht verkauft, nicht
  /// nach Volumen. Sind beide Angaben da, bleiben beide stehen; die
  /// Differenz ist dann der Verlust beim Abfüllen.
  static BottlingPlan planBottling({
    required int jarSizeG,
    double? kg,
    int? jars,
  }) {
    if (jarSizeG <= 0) {
      return BottlingPlan(kg: kg ?? 0, jars: jars ?? 0, jarSizeG: jarSizeG);
    }
    if (jars != null && kg != null) {
      return BottlingPlan(kg: kg, jars: jars, jarSizeG: jarSizeG);
    }
    if (jars != null) {
      return BottlingPlan(
          kg: jars * jarSizeG / 1000, jars: jars, jarSizeG: jarSizeG);
    }
    if (kg != null) {
      // Abgerundet: Ein halb volles Glas kommt nicht ins Regal.
      final anzahl = (kg * 1000 / jarSizeG).floor();
      return BottlingPlan(kg: kg, jars: anzahl, jarSizeG: jarSizeG);
    }
    return BottlingPlan(kg: 0, jars: 0, jarSizeG: jarSizeG);
  }

  /// Preis rechnen: Aus einer der beiden Angaben die andere ableiten.
  ///
  /// Wie kg ↔ Gläser beim Abfüllen: Man tippt, was auf dem Zettel steht,
  /// und sieht die andere Seite. Ohne Einwaage lässt sich aus €/kg kein
  /// Gesamtpreis machen – geraten wird nicht.
  static HoneyPricePlan planPrice({
    required double kg,
    double? total,
    double? perKg,
  }) {
    if (total != null) {
      return HoneyPricePlan(total: total, perKg: kg > 0 ? total / kg : null);
    }
    if (perKg != null && kg > 0) {
      return HoneyPricePlan(total: perKg * kg, perKg: perKg);
    }
    return const HoneyPricePlan();
  }

  /// Was beim Abfüllen gebucht wird.
  ///
  /// Nur noch die Übersetzung „Abfüllung" → „Handlung mit Größe und Sorte";
  /// gerechnet wird in [BookingService.plan]. Das gefüllte Glas ist dort
  /// eine Zeile wie jede andere – die mit dem Haken „das entsteht hier".
  /// Vorher stand es fest im Programm, und wer sein Honigglas anders
  /// führte, hatte keine Handhabe.
  static List<PlannedBooking> planBookings({
    required BottlingPlan plan,
    required String variety,
    required int jarSizeG,
    required List<BookingRuleModel> rules,
    required List<StockItemModel> items,
    String? varietyLabel,
    Map<String, String> chosen = const {},
  }) => BookingService.plan(
    action: BookingActions.bottling,
    units: plan.jars,
    rules: rules,
    items: items,
    sizeG: jarSizeG,
    variety: variety,
    varietyLabel: varietyLabel,
    chosen: chosen,
  );

  /// Der Vorschlag für einen noch leeren Größen-Abschnitt: Leergut, Etikett
  /// und Gewährverschluss, je eines pro Glas.
  ///
  /// Vorgeschlagen, nicht angewandt – gespeichert wird, was der Imker
  /// bestätigt. Vorgeschlagen werden Warengruppen und keine festen Posten:
  /// so steht die Zeile auch da, wenn der Posten noch fehlt, und der
  /// Abfüll-Dialog kann ihn anlegen lassen.
  static List<BookingRuleModel> suggestedRules(int jarSizeG) =>
      BookingDefaults.forSize(jarSizeG);

  /// [planBookings] mit den Posten und den Regeln aus der Datenbank.
  ///
  /// Der Abfüll-Dialog ruft das bei jeder Änderung auf und zeigt das
  /// Ergebnis; [bottle] bekommt dieselbe Liste zurück.
  Future<List<PlannedBooking>> bookingsFor({
    required HoneyBucketModel bucket,
    required BottlingPlan plan,
    Map<String, String> chosen = const {},
  }) => _bookings.bookingsFor(
    action: BookingActions.bottling,
    units: plan.jars,
    sizeG: plan.jarSizeG,
    variety: bucket.variety,
    varietyLabel: bucket.varietyLabel,
    chosen: chosen,
  );

  /// Honig aus dem Eimer in Gläser füllen.
  ///
  /// Gebucht wird genau [bookings] – die Liste aus [planBookings], die der
  /// Dialog vorher angezeigt hat. Zeilen ohne Posten (fehlt im Lager,
  /// mehrere passen, Vorgabe kaputt) werden übersprungen: sie standen mit
  /// Hinweis in der Liste, und was nicht gefunden ist, lässt sich nicht
  /// buchen. Dazu kommt das Abfüll-Ereignis am Eimer, und ist der Eimer
  /// danach leer, wird sein Zustand nachgezogen.
  ///
  /// Mit [emptyBucket] wird der Eimer danach leer gebucht, auch wenn
  /// rechnerisch noch etwas drin steht: Tara und Rückstellprobe – siehe
  /// [bookRemainder].
  Future<void> bottle({
    required HoneyBucketModel bucket,
    required BottlingPlan plan,
    required List<PlannedBooking> bookings,
    DateTime? date,
    String? note,
    bool emptyBucket = false,
  }) async {
    final wann = date ?? DateTime.now();
    final ziele = bookings.where((b) => b.isTarget).toList();
    final ziel = ziele.isEmpty ? null : ziele.first;

    final abfuellung = await _logEvent(
      bucketId: bucket.id,
      date: wann,
      kind: HoneyEventKinds.bottling,
      removedKg: plan.kg,
      jarItemId: ziel?.item?.id,
      jarCount: plan.jars,
      note: note,
    );

    // Gebucht wird mit dem Grund, der an der Zeile steht – nicht mehr
    // pauschal mit „Abfüllung". Wer den Schwund beim Abfüllen getrennt
    // sehen will, stellt das an der Zeile ein und findet es im Lager
    // wieder.
    for (final buchung in bookings) {
      if (!buchung.isBookable) continue;
      await _stock.book(
        itemId: buchung.item!.id,
        quantity: buchung.signedQuantity,
        reason: buchung.reason,
        date: wann,
        note: movementNote(bucket.code, inbound: buchung.isInbound),
        // Die Zeile weiß, woraus sie kam – so lässt sich die Abfüllung
        // zurückdrehen, ohne im Lager zu raten.
        honeyEventId: abfuellung,
      );
    }

    if (emptyBucket) {
      // Bucht den Rest und zieht den Zustand selbst nach – mit der Begründung,
      // die dann im Verlauf steht.
      await bookRemainder(bucket, date: wann);
    } else {
      await _zustandNachziehen(bucket, wann, 'vollständig abgefüllt');
    }

    FeedbackService.logUserAction('Abgefüllt', context: {
      'eimer': bucket.code,
      'glaeser': plan.jars.toString(),
      'kg': plan.kg.toString(),
      'leer': emptyBucket.toString(),
    });
  }

  /// Der Rest ist Tara und Rückstellprobe: Eimer leer.
  ///
  /// Weder Abfüllung noch Entnahme, sondern eine eigene Art – siehe
  /// [HoneyEventKinds.remainder]. Darum bleibt die Statistik „abgefüllt" bei
  /// der Menge, die wirklich in Gläsern steht, und „entnommen" bei dem, was
  /// als Met oder Futter wegging.
  ///
  /// Gibt die gebuchte Menge zurück. Ist nichts mehr drin, wird nichts
  /// gebucht – der Zustand wird trotzdem nachgezogen, denn gemeint war „der
  /// ist leer".
  Future<double> bookRemainder(
    HoneyBucketModel bucket, {
    DateTime? date,
    String? note,
  }) async {
    final wann = date ?? DateTime.now();
    final rest = (await status(bucket)).currentKg;
    final grund = (note ?? '').trim().isEmpty ? remainderReason : note!.trim();

    if (rest > 0) {
      await _logEvent(
        bucketId: bucket.id,
        date: wann,
        kind: HoneyEventKinds.remainder,
        removedKg: rest,
        note: grund,
      );
    }
    await _zustandNachziehen(
        bucket, wann, rest > 0 ? 'leer · $grund' : 'leer');

    FeedbackService.logUserAction('Eimer leer', context: {
      'eimer': bucket.code,
      'rest': rest.toString(),
    });
    return rest > 0 ? rest : 0;
  }

  /// Die Notiz an einer Lagerzeile aus einer Abfüllung.
  ///
  /// Einmal geschrieben: Dieselbe Stelle buchte sie, und dieselbe sucht alte
  /// Zeilen danach – Abfüllungen von vor Schema v18 tragen keine Kennung.
  static String movementNote(String code, {required bool inbound}) =>
      inbound ? 'aus $code' : 'abgefüllt $code';

  /// Der Satz, der an einer Rest-Zeile steht, wenn der Imker keinen eigenen
  /// angibt. Einmal geschrieben: der Haken im Abfüll-Dialog zeigt denselben.
  static const String remainderReason = 'Tara und Rückstellprobe';

  /// Honig ohne Gläser aus dem Eimer nehmen – Met, Fassware, Futterhonig.
  ///
  /// Die Kilogramm verschwinden nicht stillschweigend: Sie stehen als eigene
  /// Verlaufszeile am Eimer, der Rest sinkt, und ist nichts mehr drin, wird
  /// der Zustand nachgezogen. Gebucht wird nichts im Lager – es gibt kein
  /// Glas, also kein Ziel.
  ///
  /// Eine Menge, die nicht passt, wird **abgewiesen** und nicht gekürzt: Wer
  /// 30 kg aus einem Eimer mit 25 kg nehmen will, hat sich verschrieben oder
  /// den falschen Eimer offen – beides ist nichts, was die App stillschweigend
  /// geradebiegen darf.
  Future<void> withdraw({
    required HoneyBucketModel bucket,
    required double kg,
    String? note,
    DateTime? date,
  }) async {
    if (kg <= 0) {
      throw const HoneyInputException(
          'Eine Entnahme braucht eine Menge über null.');
    }
    final rest = (await status(bucket)).currentKg;
    // Fließkomma-Reste nicht zum Fehler machen: 25.0 aus 24.9999 ist gemeint.
    if (kg > rest + 0.001) {
      throw HoneyInputException(
          'Im Eimer ${bucket.code} sind nur noch '
          '${AppUtils.formatNumber(rest)} kg.');
    }

    final wann = date ?? DateTime.now();
    await _logEvent(
      bucketId: bucket.id,
      date: wann,
      kind: HoneyEventKinds.withdrawal,
      removedKg: kg,
      note: note,
    );
    await _zustandNachziehen(
        bucket, wann, 'vollständig entnommen${_alsGrund(note)}');

    FeedbackService.logUserAction('Honig entnommen', context: {
      'eimer': bucket.code,
      'kg': kg.toString(),
      'zustand': bucket.state,
    });
  }

  // ── Rückgängig ─────────────────────────────────────────────────

  /// Was ein Rückgängig an dieser Verlaufszeile tun würde.
  ///
  /// Erst fragen, dann tun: Der Imker bekommt den Satz zu lesen, bevor etwas
  /// passiert – und bei einer Abfüllung dazu die Lagerzeilen, die mitgehen.
  /// Geraten wird nichts stillschweigend: Zeilen ohne Kennung sind als
  /// vermutet gekennzeichnet (siehe [HoneyUndoPlan.movementsCertain]).
  Future<HoneyUndoPlan> undoPlan(HoneyBucketEventModel event) async {
    final bucket = await _db.getHoneyBucket(event.bucketId);
    final zeilen = await _db.getHoneyEvents(event.bucketId);
    final lager = await _lagerZeilen(event, bucket);
    final stand = bucket == null ? null : await status(bucket);
    return planUndo(
      event: event,
      bucket: bucket,
      events: zeilen,
      movements: lager.zeilen,
      movementsCertain: lager.sicher,
      isEmptied: stand?.isEmptied ?? false,
    );
  }

  /// Die Rechnung dahinter, ohne Datenbank – damit jeder Fall ohne Gerät
  /// prüfbar ist.
  @visibleForTesting
  static HoneyUndoPlan planUndo({
    required HoneyBucketEventModel event,
    required HoneyBucketModel? bucket,
    required List<HoneyBucketEventModel> events,
    List<StockMovementModel> movements = const [],
    bool movementsCertain = true,
    bool isEmptied = false,
  }) {
    HoneyUndoPlan nein(String grund) => HoneyUndoPlan(
        event: event, effect: '', blocked: grund, movementsCertain: true);
    HoneyUndoPlan ja(String satz) => HoneyUndoPlan(
          event: event,
          effect: satz,
          movements: movements,
          movementsCertain: movementsCertain || movements.isEmpty,
        );

    if (bucket == null) return nein('Diesen Eimer gibt es nicht mehr.');

    final kg = event.removedKg ?? 0;
    final menge = AppUtils.formatNumber(kg);

    switch (event.kind) {
      case HoneyEventKinds.bottling:
        // Vom Lager redet dieser Satz nicht: Welche Zeilen mitgehen, steht
        // in der Rückfrage daneben – und ob sie mitgehen, entscheidet der
        // Imker.
        return ja(kg > 0
            ? '$menge kg kommen zurück in den Eimer ${bucket.code}.'
            : 'Die Abfüllung verschwindet aus dem Verlauf.');

      case HoneyEventKinds.remainder:
        return ja('$menge kg Rest kommen zurück in den Eimer '
            '${bucket.code} – er gilt dann nicht mehr als leer.');

      case HoneyEventKinds.withdrawal:
        return ja('$menge kg kommen zurück in den Eimer ${bucket.code}.');

      case HoneyEventKinds.state:
        // Nur die jüngste Zustandszeile: Eine ältere zurückzunehmen hieße,
        // den Verlauf umzuschreiben – der Zustand danach stand ja auch mal da.
        if (!_istJuengste(events, event)) {
          return nein('Darüber liegen neuere Zustände. Nimm zuerst die '
              'jüngste Zeile zurück.');
        }
        if (HoneyStates.normalize(event.state ?? '') == HoneyStates.empty &&
            isEmptied) {
          return nein('„Leer" setzt die App selbst, solange nichts im Eimer '
              'ist. Nimm die Buchung zurück, die ihn geleert hat.');
        }
        final vorher = _vorherige(events, event);
        if (vorher?.state == null) {
          return nein('Das ist der erste Zustand dieses Eimers.');
        }
        return ja('Der Zustand geht zurück auf '
            '„${HoneyStates.labelOf(vorher!.state!)}".');

      case HoneyEventKinds.location:
        if (!_istJuengste(events, event)) {
          return nein('Darüber liegen neuere Plätze. Nimm zuerst die '
              'jüngste Zeile zurück.');
        }
        final vorhin = _vorherige(events, event);
        final vorher = vorhin == null
            ? ''
            : PlaceName.numbered(vorhin.location, vorhin.placeNumber);
        return ja(vorher.isEmpty
            ? 'Der Eimer hat danach keinen Platz mehr eingetragen.'
            : 'Der Platz geht zurück auf „$vorher".');

      case HoneyEventKinds.crystallization:
        if (!_istJuengste(events, event)) {
          return nein('Darüber liegen neuere Markierungen. Nimm zuerst die '
              'jüngste Zeile zurück.');
        }
        final vorher = _markierungAus(_vorherige(events, event));
        return ja(vorher == null
            ? 'Die Markierung ist danach weg.'
            : 'Die Markierung geht zurück auf '
                '„${HoneyCrystallization.labelOf(vorher)}".');

      case HoneyEventKinds.correction:
        // Ohne diesen Fall fiele die Berichtigung in den `default`-Zweig
        // und das Rückgängig verspräche, was es nicht hält: Die Zeile ginge
        // weg, die alte Einwaage käme nicht zurück. Dann stünde der
        // Füllstand auf der neuen Zahl, und im Verlauf stünde nicht mehr,
        // woher sie kommt.
        return nein('Eine Berichtigung lässt sich nicht zurücknehmen. Trag '
            'die Einwaage neu ein – dann steht beides im Verlauf.');

      case HoneyEventKinds.warmerIn:
      case HoneyEventKinds.warmerOut:
        return ja('Die Zeile verschwindet, und die Wärmeschrank-Uhr rechnet '
            'ohne sie weiter.');

      default:
        return ja('Die Zeile verschwindet aus dem Verlauf.');
    }
  }

  /// Die jüngste Zeile derselben Art – [getHoneyEvents] liefert absteigend.
  static bool _istJuengste(
      List<HoneyBucketEventModel> events, HoneyBucketEventModel event) {
    final gleiche = _gleicheArt(events, event);
    return gleiche.isNotEmpty && gleiche.first.id == event.id;
  }

  /// Die Zeile derselben Art direkt davor.
  static HoneyBucketEventModel? _vorherige(
      List<HoneyBucketEventModel> events, HoneyBucketEventModel event) {
    final gleiche = _gleicheArt(events, event);
    final stelle = gleiche.indexWhere((e) => e.id == event.id);
    if (stelle < 0 || stelle + 1 >= gleiche.length) return null;
    return gleiche[stelle + 1];
  }

  static List<HoneyBucketEventModel> _gleicheArt(
          List<HoneyBucketEventModel> events, HoneyBucketEventModel event) =>
      events.where((e) => e.kind == event.kind).toList(growable: false);

  /// Welche Markierung an einer Zeile stand.
  ///
  /// Gespeichert wurde nur ihre Beschriftung – gelesen wird sie darum über
  /// das Verzeichnis zurück. Passt keine, war die Markierung abgenommen.
  static String? _markierungAus(HoneyBucketEventModel? event) {
    final text = (event?.note ?? '').trim();
    if (text.isEmpty) return null;
    for (final schluessel in HoneyCrystallization.all) {
      if (HoneyCrystallization.labelOf(schluessel) == text) return schluessel;
    }
    return null;
  }

  Future<_LagerTreffer> _lagerZeilen(
      HoneyBucketEventModel event, HoneyBucketModel? bucket) async {
    if (!event.isBottling || bucket == null) {
      return const _LagerTreffer([], true);
    }
    final verknuepft = await _db.getStockMovementsForHoneyEvent(event.id);
    if (verknuepft.isNotEmpty) return _LagerTreffer(verknuepft, true);
    // Abfüllungen von vor Schema v18 tragen keine Kennung. Dann bleibt die
    // Notiz, und die ist nicht eindeutig: Zwei Abfüllungen desselben Eimers
    // am selben Tag sehen gleich aus.
    final geraten = await _db.findUnlinkedHoneyMovements(
      notes: [
        movementNote(bucket.code, inbound: true),
        movementNote(bucket.code, inbound: false),
      ],
      date: event.date,
    );
    return _LagerTreffer(geraten, geraten.isEmpty);
  }

  /// Eine Verlaufszeile zurückdrehen.
  ///
  /// [withMovements] entscheidet über die Lagerzeilen – bei vermuteten
  /// Treffern ist das die Antwort des Imkers auf die Rückfrage. Der Plan wird
  /// dabei neu gerechnet: Was auf dem Bildschirm stand, kann älter sein als
  /// die Daten.
  Future<HoneyUndoPlan> undo(
    HoneyBucketEventModel event, {
    bool withMovements = true,
  }) async {
    final plan = await undoPlan(event);
    if (!plan.isPossible) throw HoneyUndoException(plan.blocked!);

    if (withMovements) {
      for (final zeile in plan.movements) {
        await _db.deleteStockMovement(zeile.id);
      }
    }

    final bucket = await _db.getHoneyBucket(event.bucketId);
    final zeilen = await _db.getHoneyEvents(event.bucketId);
    if (bucket != null) {
      final jetzt = DateTime.now();
      switch (event.kind) {
        case HoneyEventKinds.state:
          final vorher = _vorherige(zeilen, event)!.state!;
          await _db.updateHoneyBucket(
              bucket.copyWith(state: vorher, updatedAt: jetzt));
        case HoneyEventKinds.location:
          // Ort **und** Nummer zurück: Bis Build 62 stand hier nur der
          // zusammengesetzte Text, und der landete als Ortsname am Eimer.
          final vorhin = _vorherige(zeilen, event);
          final ort = (vorhin?.location ?? '').trim();
          await _db.updateHoneyBucket(bucket.copyWith(
            location: ort,
            clearLocation: ort.isEmpty,
            placeNumber: vorhin?.placeNumber,
            clearPlaceNumber: vorhin?.placeNumber == null,
            updatedAt: jetzt,
          ));
        case HoneyEventKinds.crystallization:
          final vorher = _markierungAus(_vorherige(zeilen, event));
          await _db.updateHoneyBucket(bucket.copyWith(
            crystallization: vorher,
            clearCrystallization: vorher == null,
            updatedAt: jetzt,
          ));
        default:
          break;
      }
    }

    await _db.deleteHoneyEvent(event.id);
    if (bucket != null) await _zustandZurueckziehen(bucket);

    FeedbackService.logUserAction('Rückgängig', context: {
      'art': event.kind,
      'eimer': bucket?.code ?? event.bucketId,
      'lagerzeilen': withMovements ? plan.movements.length.toString() : '0',
    });
    return plan;
  }

  /// Nach einem Rückgängig: Ist wieder Honig im Eimer, kann er nicht „leer"
  /// sein.
  ///
  /// Der Zustand geht auf den Haken davor zurück, und die automatische
  /// „leer"-Zeile verschwindet mit – sie war die Folge einer Buchung, die es
  /// nicht mehr gibt. Das Gegenstück zu [_zustandNachziehen].
  Future<void> _zustandZurueckziehen(HoneyBucketModel bucket) async {
    final frisch = await _db.getHoneyBucket(bucket.id);
    if (frisch == null) return;
    if (HoneyStates.normalize(frisch.state) != HoneyStates.empty) return;
    if ((await status(frisch)).isEmptied) return;

    final zeilen = await _db.getHoneyEvents(bucket.id);
    final zustaende = zeilen
        .where((e) => e.kind == HoneyEventKinds.state)
        .toList(growable: false);
    final leer = zustaende.where(
        (e) => HoneyStates.normalize(e.state ?? '') == HoneyStates.empty);
    final leerZeile = leer.isEmpty ? null : leer.first;
    if (leerZeile != null) await _db.deleteHoneyEvent(leerZeile.id);

    // Jeder angelegte Eimer trägt seinen Anfangszustand im Verlauf (siehe
    // [createBucket]), darum gibt es dieses „davor" in echten Daten immer.
    // Der erste Haken der Kette ist nur der Notnagel für Daten, in denen die
    // Zeile fehlt – lieber ein Zustand am Anfang der Kette als einer, der
    // „erledigt" behauptet, während 24 kg im Eimer stehen.
    final davor = zustaende.where((e) =>
        e.id != leerZeile?.id &&
        HoneyStates.normalize(e.state ?? '') != HoneyStates.empty);
    await _db.updateHoneyBucket(frisch.copyWith(
      state: davor.isEmpty ? HoneyStates.stateForTicks(1) : davor.first.state,
      updatedAt: DateTime.now(),
    ));
  }

  /// Der Rest in einem einzelnen Eimer, mit beiden Summen gerechnet.
  Future<HoneyBucketStatus> status(HoneyBucketModel bucket) async {
    final bottled = await _db.getBottledKgPerBucket();
    final withdrawn = await _db.getWithdrawnKgPerBucket();
    final rest = await _db.getRemainderKgPerBucket();
    return HoneyBucketStatus(
      bucket: bucket,
      bottledKg: bottled[bucket.id] ?? 0,
      withdrawnKg: withdrawn[bucket.id] ?? 0,
      remainderKg: rest[bucket.id] ?? 0,
    );
  }

  /// Ist nichts mehr drin, auf „leer" nachziehen.
  ///
  /// Eine Stelle für beide Wege aus dem Eimer. Getrennt gerechnet hielte ein
  /// Eimer, aus dem erst entnommen und dann abgefüllt wurde, seinen alten
  /// Zustand – jede Seite sähe nur ihre Hälfte.
  Future<void> _zustandNachziehen(
      HoneyBucketModel bucket, DateTime wann, String grund) async {
    final stand = await status(bucket);
    if (!stand.isEmptied) return;
    // Den Zustand frisch lesen statt dem übergebenen Modell zu glauben: Das
    // kann älter sein als die Buchung, die gerade davor lief – beim Abfüllen
    // mit Haken „Eimer ist leer" genau so. Dann stünde „leer" zweimal im
    // Verlauf.
    final frisch = await _db.getHoneyBucket(bucket.id) ?? bucket;
    if (HoneyStates.normalize(frisch.state) == HoneyStates.empty) return;
    await setState(frisch, HoneyStates.empty, date: wann, note: grund);
  }

  static String _alsGrund(String? note) {
    final text = (note ?? '').trim();
    return text.isEmpty ? '' : ' · $text';
  }

  // ── Code erkennen ──────────────────────────────────────────────

  /// Eine Lesung (Kamera oder Tastatur) einem Eimer zuordnen.
  ///
  /// Gibt das Abgleichergebnis samt Eimer zurück. Bei Mehrdeutigkeit bleibt
  /// [HoneyCodeLookup.bucket] leer und die Kandidaten stehen zur Auswahl –
  /// geraten wird nicht.
  Future<HoneyCodeLookup> lookupCode(String read) async {
    final codes = await _db.getAllBucketCodes();
    final treffer = BucketCode.match(read, codes);
    if (treffer.code == null) {
      return HoneyCodeLookup(match: treffer, candidates: const []);
    }
    final bucket = await _db.getHoneyBucketByCode(treffer.code!);
    return HoneyCodeLookup(match: treffer, bucket: bucket);
  }

  /// Eine Kamera-Lesung einem Eimer zuordnen.
  ///
  /// Wie [lookupCode], nur mit vielen Bruchstücken statt einer Eingabe:
  /// Ein Foto liefert immer mehr Text als den Code. Welches Bruchstück
  /// gewinnt, entscheidet [BucketCode.matchAny] – zeichengenau schlägt
  /// korrigiert, und bei Gleichstand wird gefragt.
  Future<HoneyCodeLookup> lookupReading(List<String> fragments) async {
    final codes = await _db.getAllBucketCodes();
    final treffer = BucketCode.matchAny(fragments, codes);
    if (treffer.code == null) {
      return HoneyCodeLookup(match: treffer, candidates: const []);
    }
    final bucket = await _db.getHoneyBucketByCode(treffer.code!);
    return HoneyCodeLookup(match: treffer, bucket: bucket);
  }

  // ── intern ─────────────────────────────────────────────────────

  /// Gibt die Kennung der geschriebenen Zeile zurück – die Lagerbuchungen
  /// einer Abfüllung tragen sie, damit sie sich wiederfinden lassen.
  Future<String> _logEvent({
    required String bucketId,
    required DateTime date,
    required String kind,
    String? state,
    double? removedKg,
    String? jarItemId,
    int? jarCount,
    String? location,
    int? placeNumber,
    String? note,
    String? photo,
  }) async {
    final id = const Uuid().v4();
    await _db.insertHoneyEvent(HoneyBucketEventModel(
      id: id,
      bucketId: bucketId,
      date: date,
      kind: kind,
      state: state,
      removedKg: removedKg,
      jarItemId: jarItemId,
      jarCount: jarCount,
      location: location,
      placeNumber: placeNumber,
      note: note,
      photo: photo,
      createdAt: DateTime.now(),
    ));
    return id;
  }
}

/// Ergebnis einer Code-Suche.
class HoneyCodeLookup {
  final BucketCodeMatch match;

  /// Der gefundene Eimer, null bei Mehrdeutigkeit oder ohne Treffer.
  final HoneyBucketModel? bucket;

  /// Bei Mehrdeutigkeit: die Eimer, die in Frage kommen.
  final List<HoneyBucketModel> candidates;

  const HoneyCodeLookup({
    required this.match,
    this.bucket,
    this.candidates = const [],
  });

  bool get isResolved => bucket != null;

  bool get isAmbiguous =>
      match.confidence == BucketCodeConfidence.ambiguous;

  /// Soll der Treffer dem Nutzer zur Bestätigung gezeigt werden?
  bool get needsConfirmation => match.needsConfirmation;
}
