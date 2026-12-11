import '../models/models.dart';
import 'honey_service.dart';

/// Eine Herkunft im Jahr: wie viel Honig von dort kam.
class HoneyOriginRow {
  /// Schlüssel aus [HoneyOrigins] – „geschleudert", „gekauft", „sonstiges".
  final String origin;

  /// Wie die Herkunft heißt.
  final String label;

  /// Einwaage in kg: was in die Eimer kam, nicht was noch drin ist.
  final double kg;

  const HoneyOriginRow({
    required this.origin,
    required this.label,
    required this.kg,
  });
}

/// Eine Sorte im Jahr: was kam, was in Gläsern ging, was noch steht.
class HoneyYearVarietyRow {
  final String variety;
  final String label;

  /// Einwaage in kg.
  final double kg;

  /// Davon in Gläser abgefüllt.
  final double bottledKg;

  /// Davon noch im Eimer.
  final double currentKg;

  const HoneyYearVarietyRow({
    required this.variety,
    required this.label,
    required this.kg,
    required this.bottledKg,
    required this.currentKg,
  });
}

/// Ein Imker, von dem im Jahr gekauft wurde.
class HoneyPurchaseRow {
  /// Der Name, oder leer, wenn am Eimer keiner steht.
  final String beekeeper;

  final double kg;

  /// Was gezahlt wurde. Eimer ohne Preis zählen hier mit 0 – siehe
  /// [HoneyYear.withoutPrice].
  final double total;

  const HoneyPurchaseRow({
    required this.beekeeper,
    required this.kg,
    required this.total,
  });

  /// Was das Kilo gekostet hat, oder `null`.
  double? get perKg => (total <= 0 || kg <= 0) ? null : total / kg;
}

/// Das Honigjahr in Zahlen.
class HoneyYear {
  final int year;

  /// Je Herkunft eine Zeile, die meiste Menge zuerst.
  final List<HoneyOriginRow> origins;

  /// Je Sorte eine Zeile, nach Namen sortiert.
  final List<HoneyYearVarietyRow> varieties;

  /// Je Imker eine Zeile, der teuerste Zukauf zuerst.
  final List<HoneyPurchaseRow> purchases;

  /// Einwaage aller Eimer des Jahres.
  final double kg;

  /// Davon abgefüllt und davon noch im Eimer. Die Differenz zu [kg] ist,
  /// was neben den Gläsern wegging – Met, Fassware, Futter, Reste.
  final double bottledKg;
  final double currentKg;

  /// Zukauf: Menge und Geld.
  final double purchasedKg;
  final double purchasedTotal;

  /// Der Teil von [purchasedTotal], der an einer Lieferung hängt
  /// ([HoneyBucketModel.purchaseId]).
  ///
  /// Er steckt damit **schon** in den Ausgaben des Jahres, denn dort zählt
  /// der Rechnungsbetrag der Lieferung. Die Auswertung schreibt deshalb
  /// „darin" statt „dazu" – sonst sähe die Ausgabe größer aus, als sie war.
  final double purchasedLinkedTotal;

  /// Wie viele gekaufte Eimer keinen Preis tragen. Steht dabei, damit die
  /// Euro-Summe nicht größer aussieht, als sie belegt ist – geraten wird
  /// nicht.
  final int withoutPrice;

  const HoneyYear({
    required this.year,
    required this.origins,
    required this.varieties,
    required this.purchases,
    required this.kg,
    required this.bottledKg,
    required this.currentKg,
    required this.purchasedKg,
    required this.purchasedTotal,
    required this.purchasedLinkedTotal,
    required this.withoutPrice,
  });

  /// Der Zukauf, der in den Ausgaben **nicht** steht: von Hand angelegte
  /// Eimer ohne Lieferung dahinter.
  double get purchasedLooseTotal => purchasedTotal - purchasedLinkedTotal;

  /// In diesem Jahr kam kein Honig – dann hat der Abschnitt nichts zu
  /// zeigen.
  bool get isEmpty => origins.isEmpty;

  /// Was das zugekaufte Kilo im Schnitt gekostet hat, oder `null`.
  double? get purchasedPerKg =>
      (purchasedTotal <= 0 || purchasedKg <= 0) ? null : purchasedTotal / purchasedKg;
}

/// Das Honigjahr rechnen.
///
/// Rein: Listen rein, Zeilen raus – keine Datenbank, keine Oberfläche, wie
/// [HoneyOverview]. Das Jahr steht am Eimer: beim eigenen Honig ist es das
/// Schleuderdatum, beim gekauften das Kaufdatum ([HoneyOrigins.dateLabelOf]
/// nennt dasselbe Feld je Herkunft anders).
class HoneyYearService {
  HoneyYearService._();

  /// Die Jahre, aus denen Eimer da sind – das jüngste zuerst.
  static List<int> years(Iterable<HoneyBucketModel> buckets) {
    final jahre = {for (final e in buckets) e.harvestDate.year}.toList()
      ..sort((a, b) => b.compareTo(a));
    return jahre;
  }

  static HoneyYear of({
    required List<HoneyBucketStatus> buckets,
    required int year,
  }) {
    final jahr = [
      for (final s in buckets)
        if (s.bucket.harvestDate.year == year) s,
    ];

    final jeHerkunft = <String, double>{};
    final jeSorte = <String, HoneyYearVarietyRow>{};
    final jeImker = <String, HoneyPurchaseRow>{};
    var kg = 0.0;
    var abgefuellt = 0.0;
    var imEimer = 0.0;
    var zukaufKg = 0.0;
    var zukaufEuro = 0.0;
    var zukaufMitBeleg = 0.0;
    var ohnePreis = 0;

    for (final stand in jahr) {
      final eimer = stand.bucket;
      kg += eimer.filledKg;
      abgefuellt += stand.bottledKg;
      imEimer += stand.currentKg;

      jeHerkunft[eimer.originKey] =
          (jeHerkunft[eimer.originKey] ?? 0) + eimer.filledKg;

      final vorher = jeSorte[eimer.variety];
      jeSorte[eimer.variety] = HoneyYearVarietyRow(
        variety: eimer.variety,
        // Der freie Sortenname gilt: „Phacelia" steht nicht unter
        // „Sonstige", sondern unter seinem Namen.
        label: vorher?.label ?? eimer.varietyLabel,
        kg: (vorher?.kg ?? 0) + eimer.filledKg,
        bottledKg: (vorher?.bottledKg ?? 0) + stand.bottledKg,
        currentKg: (vorher?.currentKg ?? 0) + stand.currentKg,
      );

      if (eimer.originKey != HoneyOrigins.bought) continue;
      zukaufKg += eimer.filledKg;
      final preis = eimer.priceTotal;
      if (preis == null) {
        ohnePreis++;
      } else {
        zukaufEuro += preis;
        if (eimer.purchaseId != null) zukaufMitBeleg += preis;
      }
      final wer = (eimer.beekeeper ?? '').trim();
      final zeile = jeImker[wer.toLowerCase()];
      jeImker[wer.toLowerCase()] = HoneyPurchaseRow(
        beekeeper: zeile?.beekeeper ?? wer,
        kg: (zeile?.kg ?? 0) + eimer.filledKg,
        total: (zeile?.total ?? 0) + (preis ?? 0),
      );
    }

    final herkuenfte = [
      for (final eintrag in jeHerkunft.entries)
        HoneyOriginRow(
          origin: eintrag.key,
          label: HoneyOrigins.labelOf(eintrag.key),
          kg: eintrag.value,
        ),
    ]..sort((a, b) => b.kg.compareTo(a.kg));

    final sorten = jeSorte.values.toList()
      ..sort((a, b) => a.label.compareTo(b.label));

    final imker = jeImker.values.toList()
      ..sort((a, b) {
        final geld = b.total.compareTo(a.total);
        return geld != 0 ? geld : b.kg.compareTo(a.kg);
      });

    return HoneyYear(
      year: year,
      origins: herkuenfte,
      varieties: sorten,
      purchases: imker,
      kg: kg,
      bottledKg: abgefuellt,
      currentKg: imEimer,
      purchasedKg: zukaufKg,
      purchasedTotal: zukaufEuro,
      purchasedLinkedTotal: zukaufMitBeleg,
      withoutPrice: ohnePreis,
    );
  }
}
