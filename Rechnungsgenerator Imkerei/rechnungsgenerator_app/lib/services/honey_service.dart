import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/app_utils.dart';
import '../utils/bucket_code.dart';
import '../utils/feedback_service.dart';
import '../utils/name_suggestions.dart';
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

  const HoneyBucketStatus({
    required this.bucket,
    this.bottledKg = 0,
    this.withdrawnKg = 0,
  });

  /// Was noch drin ist. Abgeleitet, nicht gespeichert: Einwaage minus allem,
  /// was heraus ist – in Gläsern oder ohne.
  double get currentKg {
    final rest = bucket.filledKg - bottledKg - withdrawnKg;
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

/// Eine Entnahme, die so nicht geht – mit dem Satz, der dem Imker gezeigt
/// wird. Geraten wird nicht: Lieber abweisen als eine Zahl zurechtbiegen,
/// die der Imker so nicht gemeint haben kann.
class HoneyWithdrawalException implements Exception {
  final String message;
  const HoneyWithdrawalException(this.message);
  @override
  String toString() => message;
}

/// Ein Eimer mit laufender Wärmeschrank-Uhr.
class WarmerTimer {
  final HoneyBucketModel bucket;
  final HoneyWarmer warmer;

  const WarmerTimer({required this.bucket, required this.warmer});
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

  bool get isPlausible => difference.abs() <= nominalKg * 0.1 + 0.05;
}

/// Was beim Abfüllen mit einem Lagerposten geschieht – eine Zeile der Liste,
/// die der Abfüll-Dialog zeigt und die danach gebucht wird.
///
/// Dieselbe Liste für beides, mit Absicht: was dastand, ist gebucht worden.
/// Zwei getrennte Rechnungen – eine fürs Anzeigen, eine fürs Buchen – wären
/// genau die Art Fehler, die niemand bemerkt.
class BottlingBooking {
  /// Die Kennung der Vorgabe-Zeile; beim gefüllten Glas [targetKey].
  final String key;

  /// Der Posten, auf den gebucht wird. Null heißt: steht nicht fest, siehe
  /// [gap] und [candidates].
  final StockItemModel? item;

  /// Was in der Liste steht – auch dann, wenn der Posten fehlt.
  final String label;

  /// Menge, immer positiv. Die Richtung sagt [isInbound].
  final double quantity;

  /// Zugang (das gefüllte Glas) oder Abgang (alles andere).
  final bool isInbound;

  /// Mehrere Posten passen. Dann steht keiner fest – geraten wird nicht,
  /// gefragt schon.
  final List<StockItemModel> candidates;

  /// Woran es fehlt – null, wenn die Zeile gebucht wird.
  final BottlingGap? gap;

  const BottlingBooking({
    required this.key,
    this.item,
    required this.label,
    required this.quantity,
    this.isInbound = false,
    this.candidates = const [],
    this.gap,
  });

  /// Die Zeile des gefüllten Glases. Keine Zeile der Vorgabe: das Glas ist
  /// der Zweck des Abfüllens und nicht einstellbar.
  static const String targetKey = 'glas';

  bool get isTarget => key == targetKey;

  bool get isBookable => item != null && quantity > 0;

  /// Steht nur deshalb nicht fest, weil mehrere Posten passen?
  bool get isAmbiguous => item == null && candidates.length > 1;

  /// Vorzeichenbehaftete Menge, so wie sie ins Lager geht.
  double get signedQuantity => isInbound ? quantity : -quantity;
}

/// Woran eine Zeile hängt, die nicht gebucht werden kann.
///
/// Trägt gleich mit, was anzulegen wäre: so kann der Abfüll-Dialog den
/// fehlenden Posten vorbereitet öffnen, statt den Imker suchen zu lassen.
class BottlingGap {
  /// Was dem Imker gesagt wird.
  final String message;

  /// Warengruppe, Sorte und Größe des fehlenden Postens. Null, wenn nichts
  /// anzulegen ist – etwa bei einer Zeile, deren Posten gelöscht wurde.
  final String? category;
  final String? variety;
  final int? jarSizeG;

  const BottlingGap({
    required this.message,
    this.category,
    this.variety,
    this.jarSizeG,
  });

  bool get canCreate => category != null;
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

  HoneyService([DatabaseService? db, StockService? stock])
      : _db = db ?? DatabaseService(),
        _stock = stock ?? StockService();

  // ── Lesen ──────────────────────────────────────────────────────

  Future<List<HoneyBucketStatus>> loadBuckets() async {
    final buckets = await _db.getAllHoneyBuckets();
    final bottled = await _db.getBottledKgPerBucket();
    final withdrawn = await _db.getWithdrawnKgPerBucket();
    return buildStatuses(
        buckets: buckets, bottled: bottled, withdrawn: withdrawn);
  }

  /// Reine Zuordnung ohne Datenbank – so ist die Logik testbar.
  static List<HoneyBucketStatus> buildStatuses({
    required List<HoneyBucketModel> buckets,
    required Map<String, double> bottled,
    Map<String, double> withdrawn = const {},
  }) =>
      [
        for (final b in buckets)
          HoneyBucketStatus(
            bucket: b,
            bottledKg: bottled[b.id] ?? 0,
            withdrawnKg: withdrawn[b.id] ?? 0,
          ),
      ];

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

  /// Die Imker, die schon an einem Eimer stehen – der häufigste zuerst.
  ///
  /// Dasselbe wie die Lieferanten im Einkauf: bei einer Handvoll Kollegen
  /// braucht es keinen Stammdatensatz. [own] ist die eigene Imkerei und
  /// steht oben, denn beim selbst geschleuderten Honig ist sie der Imker.
  static List<String> beekeepers(List<HoneyBucketModel> alle, {String? own}) =>
      NameSuggestions.rankedWith(alle.map((e) => e.beekeeper), own);

  /// Vorschläge, die zu einer Eingabe passen. Bei leerer Eingabe alle.
  static List<String> beekeeperSuggestions(
    List<HoneyBucketModel> alle,
    String eingabe, {
    String? own,
  }) =>
      NameSuggestions.matching(beekeepers(alle, own: own), eingabe);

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

  /// Zustand setzen und im Verlauf festhalten.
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
    return geaendert;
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
  /// zweite Wahrheit. Die Stundenzahl steht als Notiz dabei, damit der
  /// Verlauf für einen Menschen lesbar bleibt.
  Future<HoneyWarmer> startWarmer(HoneyBucketModel bucket,
      {DateTime? at}) async {
    final jetzt = at ?? DateTime.now();
    final verlauf = await _db.getHoneyEvents(bucket.id);
    final stunden =
        HoneyWarmer.hoursFor(wasInBefore: HoneyWarmer.wasInBeforeFrom(verlauf));
    await _logEvent(
      bucketId: bucket.id,
      date: jetzt,
      kind: HoneyEventKinds.warmerIn,
      note: '$stunden h',
    );
    return HoneyWarmer(startedAt: jetzt, requiredHours: stunden);
  }

  /// Alle Eimer, bei denen gerade eine Uhr läuft.
  ///
  /// Beim Start gebraucht: Weckzeiten überleben keinen Neustart des Handys,
  /// die Zeilen im Verlauf schon. Also werden die offenen Uhren daraus neu
  /// angemeldet.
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
      final uhr = HoneyWarmer.fromEvents(jeEimer[bucket.id] ?? const []);
      if (uhr != null) offen.add(WarmerTimer(bucket: bucket, warmer: uhr));
    }
    return offen;
  }

  /// Herausgenommen – die Uhr hört auf.
  Future<void> stopWarmer(HoneyBucketModel bucket, {DateTime? at}) =>
      _logEvent(
        bucketId: bucket.id,
        date: at ?? DateTime.now(),
        kind: HoneyEventKinds.warmerOut,
      );

  /// Lagerplatz setzen und im Verlauf festhalten.
  Future<HoneyBucketModel> setLocation(
    HoneyBucketModel bucket,
    String location, {
    String? photo,
  }) async {
    final geaendert =
        bucket.copyWith(location: location, updatedAt: DateTime.now());
    await _db.updateHoneyBucket(geaendert);
    await _logEvent(
      bucketId: bucket.id,
      date: DateTime.now(),
      kind: HoneyEventKinds.location,
      location: location,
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

  /// Was beim Abfüllen gebucht wird: das gefüllte Glas und die Vorgabe.
  ///
  /// Eine reine Rechnung ohne Datenbank. Der Abfüll-Dialog zeigt diese Liste,
  /// und [bottle] bucht genau sie – deshalb kann nicht etwas anderes
  /// passieren als angezeigt.
  ///
  /// Das gefüllte Glas steht immer zuerst und kommt aus keiner Zeile: es ist
  /// der Zweck des Abfüllens. Gefunden wird es über die **Sorte des Eimers**
  /// und die Größe, nicht über eine Auswahl – so kann ein Eimer Sommerblüte
  /// nicht mehr in den Raps-Posten laufen.
  ///
  /// [chosen] beantwortet die Rückfragen: Kennung der Zeile auf Posten-Id.
  /// Passen mehrere Posten und ist keiner gewählt, bleibt die Zeile offen,
  /// statt den ersten zu nehmen.
  static List<BottlingBooking> planBookings({
    required BottlingPlan plan,
    required String variety,
    required int jarSizeG,
    required List<BottlingRuleModel> rules,
    required List<StockItemModel> items,
    String? varietyLabel,
    Map<String, String> chosen = const {},
  }) {
    final sorte = varietyLabel ?? HoneyVarieties.labelOf(variety);
    final groesse = '$jarSizeG g';

    final liste = <BottlingBooking>[
      _booking(
        key: BottlingBooking.targetKey,
        passend: items.where((i) =>
            i.isFilledJar && i.variety == variety && i.jarSizeG == jarSizeG),
        ersatzName: 'Honig $sorte $groesse',
        quantity: plan.jars.toDouble(),
        isInbound: true,
        category: StockCategories.honey,
        variety: variety,
        jarSizeG: jarSizeG,
        chosen: chosen,
      ),
    ];

    final sortiert = [...rules]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    for (final regel in sortiert) {
      final menge = regel.quantityFor(plan.jars);

      if (regel.isItem) {
        // Fester Posten: aufzulösen ist nichts, er steht in der Zeile.
        final treffer = items.where((i) => i.id == regel.itemId).toList();
        liste.add(BottlingBooking(
          key: regel.id,
          item: treffer.isEmpty ? null : treffer.first,
          label: treffer.isEmpty ? 'Gelöschter Posten' : treffer.first.name,
          quantity: menge,
          gap: treffer.isEmpty
              ? const BottlingGap(
                  message: 'Dieser Posten ist gelöscht – ändere die Vorgabe')
              : null,
        ));
        continue;
      }

      final (
        Iterable<StockItemModel> passend,
        String ersatzName,
        String gruppe,
        String? sortenSchluessel,
      ) = switch (regel.slot) {
        BottlingSlots.emptyJar => (
            items.where((i) => i.isEmptyJar && i.jarSizeG == jarSizeG),
            'Leergut $groesse',
            StockCategories.jars,
            null,
          ),
        BottlingSlots.label => (
            items.where((i) =>
                i.isLabel && i.variety == variety && i.jarSizeG == jarSizeG),
            'Etikett $sorte $groesse',
            StockCategories.labels,
            variety,
          ),
        BottlingSlots.seal => (
            items.where((i) => i.isSeal && i.jarSizeG == jarSizeG),
            'Gewährverschluss $groesse',
            StockCategories.seals,
            null,
          ),
        // Eine Zeile aus einer späteren Fassung der App: nicht buchen und
        // nicht verschweigen.
        _ => (
            const <StockItemModel>[],
            regel.slot,
            StockCategories.other,
            null,
          ),
      };

      if (!BottlingSlots.all.contains(regel.slot)) {
        liste.add(BottlingBooking(
          key: regel.id,
          label: ersatzName,
          quantity: menge,
          gap: const BottlingGap(message: 'Diese Zeile kennt die App nicht'),
        ));
        continue;
      }

      liste.add(_booking(
        key: regel.id,
        passend: passend,
        ersatzName: ersatzName,
        quantity: menge,
        category: gruppe,
        variety: sortenSchluessel,
        jarSizeG: jarSizeG,
        chosen: chosen,
      ));
    }
    return liste;
  }

  /// Eine Zeile aus ihren möglichen Posten bauen.
  static BottlingBooking _booking({
    required String key,
    required Iterable<StockItemModel> passend,
    required String ersatzName,
    required double quantity,
    required String category,
    required String? variety,
    required int jarSizeG,
    required Map<String, String> chosen,
    bool isInbound = false,
  }) {
    final kandidaten = passend.toList(growable: false);
    final gewaehlt = chosen[key];

    // Genau einer passt: der ist es. Mehrere: nur der ausdrücklich gewählte –
    // geraten wird nicht.
    StockItemModel? treffer;
    if (kandidaten.length == 1) {
      treffer = kandidaten.first;
    } else if (gewaehlt != null) {
      for (final posten in kandidaten) {
        if (posten.id == gewaehlt) treffer = posten;
      }
    }

    return BottlingBooking(
      key: key,
      item: treffer,
      label: treffer?.name ?? ersatzName,
      quantity: quantity,
      isInbound: isInbound,
      candidates: treffer == null ? kandidaten : const [],
      gap: treffer != null
          ? null
          : kandidaten.length > 1
              ? BottlingGap(message: '${kandidaten.length} Posten passen – '
                  'welcher ist es?')
              : BottlingGap(
                  message: '$ersatzName fehlt im Lager',
                  category: category,
                  variety: variety,
                  jarSizeG: jarSizeG,
                ),
    );
  }

  /// Der Vorschlag für eine noch leere Vorgabe: Leergut, Etikett und
  /// Gewährverschluss, je eines pro Glas.
  ///
  /// Vorgeschlagen, nicht angewandt – gespeichert wird, was der Imker
  /// bestätigt. Vorgeschlagen werden Rollen und keine festen Posten: so
  /// steht die Zeile auch da, wenn der Posten noch fehlt, und der
  /// Abfüll-Dialog kann ihn anlegen lassen.
  static List<BottlingRuleModel> suggestedRules(int jarSizeG) => [
        for (var i = 0; i < _vorschlag.length; i++)
          BottlingRuleModel(
            id: const Uuid().v4(),
            jarSizeG: jarSizeG,
            slot: _vorschlag[i],
            sortOrder: i,
            createdAt: DateTime.now(),
          ),
      ];

  static const List<String> _vorschlag = [
    BottlingSlots.emptyJar,
    BottlingSlots.label,
    BottlingSlots.seal,
  ];

  /// [planBookings] mit den Posten und der Vorgabe aus der Datenbank.
  ///
  /// Der Abfüll-Dialog ruft das bei jeder Änderung auf und zeigt das
  /// Ergebnis; [bottle] bekommt dieselbe Liste zurück.
  Future<List<BottlingBooking>> bookingsFor({
    required HoneyBucketModel bucket,
    required BottlingPlan plan,
    Map<String, String> chosen = const {},
  }) async {
    final posten = await _db.getAllStockItems();
    final vorgabe = await _db.getBottlingRules(plan.jarSizeG);
    return planBookings(
      plan: plan,
      variety: bucket.variety,
      jarSizeG: plan.jarSizeG,
      rules: vorgabe,
      items: posten,
      varietyLabel: bucket.varietyLabel,
      chosen: chosen,
    );
  }

  /// Honig aus dem Eimer in Gläser füllen.
  ///
  /// Gebucht wird genau [bookings] – die Liste aus [planBookings], die der
  /// Dialog vorher angezeigt hat. Zeilen ohne Posten (fehlt im Lager,
  /// mehrere passen, Vorgabe kaputt) werden übersprungen: sie standen mit
  /// Hinweis in der Liste, und was nicht gefunden ist, lässt sich nicht
  /// buchen. Dazu kommt das Abfüll-Ereignis am Eimer, und ist der Eimer
  /// danach leer, wird sein Zustand nachgezogen.
  Future<void> bottle({
    required HoneyBucketModel bucket,
    required BottlingPlan plan,
    required List<BottlingBooking> bookings,
    DateTime? date,
    String? note,
  }) async {
    final wann = date ?? DateTime.now();
    final ziele = bookings.where((b) => b.isTarget).toList();
    final ziel = ziele.isEmpty ? null : ziele.first;

    await _logEvent(
      bucketId: bucket.id,
      date: wann,
      kind: HoneyEventKinds.bottling,
      removedKg: plan.kg,
      jarItemId: ziel?.item?.id,
      jarCount: plan.jars,
      note: note,
    );

    for (final buchung in bookings) {
      if (!buchung.isBookable) continue;
      await _stock.book(
        itemId: buchung.item!.id,
        quantity: buchung.signedQuantity,
        reason: StockReasons.bottling,
        date: wann,
        note: buchung.isInbound
            ? 'aus ${bucket.code}'
            : 'abgefüllt ${bucket.code}',
      );
    }

    await _zustandNachziehen(bucket, wann, 'vollständig abgefüllt');

    FeedbackService.logUserAction('Abgefüllt', context: {
      'eimer': bucket.code,
      'glaeser': plan.jars.toString(),
      'kg': plan.kg.toString(),
    });
  }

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
      throw const HoneyWithdrawalException(
          'Eine Entnahme braucht eine Menge über null.');
    }
    final rest = (await status(bucket)).currentKg;
    // Fließkomma-Reste nicht zum Fehler machen: 25.0 aus 24.9999 ist gemeint.
    if (kg > rest + 0.001) {
      throw HoneyWithdrawalException(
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

  /// Der Rest in einem einzelnen Eimer, mit beiden Summen gerechnet.
  Future<HoneyBucketStatus> status(HoneyBucketModel bucket) async {
    final bottled = await _db.getBottledKgPerBucket();
    final withdrawn = await _db.getWithdrawnKgPerBucket();
    return HoneyBucketStatus(
      bucket: bucket,
      bottledKg: bottled[bucket.id] ?? 0,
      withdrawnKg: withdrawn[bucket.id] ?? 0,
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
    if (HoneyStates.normalize(bucket.state) == HoneyStates.empty) return;
    await setState(bucket, HoneyStates.empty, date: wann, note: grund);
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

  Future<void> _logEvent({
    required String bucketId,
    required DateTime date,
    required String kind,
    String? state,
    double? removedKg,
    String? jarItemId,
    int? jarCount,
    String? location,
    String? note,
    String? photo,
  }) async {
    await _db.insertHoneyEvent(HoneyBucketEventModel(
      id: const Uuid().v4(),
      bucketId: bucketId,
      date: date,
      kind: kind,
      state: state,
      removedKg: removedKg,
      jarItemId: jarItemId,
      jarCount: jarCount,
      location: location,
      note: note,
      photo: photo,
      createdAt: DateTime.now(),
    ));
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
