import '../models/models.dart';
import 'revenue_service.dart';

/// Was für einen Monat zu erwarten ist – aus denselben Monaten der
/// Vorjahre.
///
/// Nicht aus einem Jahresmittel: Imkerei ist saisonal. Im Dezember kommt
/// kaum eine Rechnung, im August viele. Ein Zwölftel des Jahres auf den
/// Dezember zu rechnen wäre eine Zahl, mit der man nicht planen kann.
class MonthOutlook {
  final int year;
  final int month;

  /// Wie viele Rechnungen in diesem Monat zu erwarten sind, und welcher
  /// Umsatz. `null`, wenn es für diesen Monat kein Vorjahr gibt – dann wird
  /// nicht geschätzt, sondern gesagt, dass nichts dasteht.
  final double? count;
  final double? total;

  /// Aus wie vielen Vorjahren der Wert kommt.
  final int years;

  const MonthOutlook({
    required this.year,
    required this.month,
    required this.count,
    required this.total,
    required this.years,
  });

  bool get hasBasis => count != null;

  /// „Jan", „Feb", … – dieselben Kürzel wie unter dem Umsatzdiagramm.
  String get label => const [
        'Jan',
        'Feb',
        'Mär',
        'Apr',
        'Mai',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Okt',
        'Nov',
        'Dez',
      ][month - 1];
}

/// Wie oft eine Rechnung geschrieben wird – und was daraus für die nächsten
/// zwölf Monate folgt.
class InvoiceForecast {
  /// Die Rechnungen der letzten 365 Tage.
  final int recentCount;
  final double recentTotal;

  /// Die Spanne zwischen der ersten und der letzten Rechnung in diesem
  /// Fenster, in Tagen. Daraus kommt die Häufigkeit – nicht aus den starren
  /// 365 Tagen: Wer erst im Juni angefangen hat, schreibt nicht „alle 30
  /// Tage" eine Rechnung, bloß weil das halbe Jahr davor leer ist.
  final int spanDays;

  /// Die nächsten zwölf Monate, der nächste zuerst.
  final List<MonthOutlook> months;

  const InvoiceForecast({
    required this.recentCount,
    required this.recentTotal,
    required this.spanDays,
    required this.months,
  });

  /// Genug Grundlage für eine Häufigkeit?
  ///
  /// Drei Rechnungen über mindestens dreißig Tage. Mit zwei Rechnungen an
  /// einem Tag wäre „alle 0 Tage eine" die Antwort, und das ist keine.
  bool get hasRate => recentCount >= 3 && spanDays >= 30;

  /// Alle wie viele Tage eine Rechnung geschrieben wird.
  ///
  /// Geteilt wird durch die Zwischenräume, nicht durch die Rechnungen: Bei
  /// drei Rechnungen über 60 Tage liegen zwei Lücken von je 30 Tagen
  /// dazwischen, nicht drei von 20.
  double? get everyDays => hasRate ? spanDays / (recentCount - 1) : null;

  /// Was eine Rechnung im Schnitt bringt.
  ///
  /// Gilt schon ab einer Rechnung – anders als [everyDays], das ohne drei
  /// Rechnungen über einen Monat nichts aussagt. Ein Schnitt braucht keine
  /// Häufigkeit; null heißt darum nur: es gibt keine Rechnung.
  double? get averageAmount =>
      recentCount == 0 ? null : recentTotal / recentCount;

  /// Die Monate, für die es eine Grundlage gibt.
  List<MonthOutlook> get withBasis =>
      [for (final m in months) if (m.hasBasis) m];

  /// Wie viele Rechnungen in den nächsten zwölf Monaten zu erwarten sind –
  /// aus den Monaten, für die es eine Grundlage gibt. `null`, wenn es für
  /// keinen einen gibt.
  double? get expectedCount {
    final da = withBasis;
    if (da.isEmpty) return null;
    return da.fold<double>(0, (s, m) => s + m.count!);
  }

  double? get expectedTotal {
    final da = withBasis;
    if (da.isEmpty) return null;
    return da.fold<double>(0, (s, m) => s + m.total!);
  }

  /// Wie viele der zwölf Monate keine Grundlage haben. Steht im Hinweis
  /// dabei: eine Prognose über vier von zwölf Monaten ist etwas anderes als
  /// eine über alle zwölf.
  int get monthsWithoutBasis => months.length - withBasis.length;
}

/// Rechnet die Häufigkeit der Rechnungen und schreibt sie fort.
///
/// Rein und ohne Datenbank, wie [RevenueService]: Die Auswertung hält die
/// Belege ohnehin im Speicher, und so ist jede Zahl hier ohne Oberfläche
/// prüfbar.
///
/// Gezählt werden nur **Rechnungen**. Ein Angebot wird nicht immer eine, und
/// eine Bestellung wird einmal abgerechnet – als Rechnung. Beide
/// mitzuzählen hieße, denselben Vorgang doppelt zu erwarten.
class InvoiceForecastService {
  InvoiceForecastService._();

  /// Das Fenster für die Häufigkeit: ein ganzes Jahr zurück, damit die
  /// Saison ganz darin liegt.
  static const int windowDays = 365;

  static InvoiceForecast of(List<InvoiceModel> alle, {DateTime? now}) {
    final jetzt = now ?? DateTime.now();
    final rechnungen = RevenueService.onlyInvoices(alle);

    // ── Häufigkeit: das Fenster der letzten 365 Tage ──
    final ab = jetzt.subtract(const Duration(days: windowDays));
    final imFenster = [
      for (final r in rechnungen)
        if (!r.date.isBefore(ab) && !r.date.isAfter(jetzt)) r,
    ]..sort((a, b) => a.date.compareTo(b.date));

    var summe = 0.0;
    for (final r in imFenster) {
      summe += r.total;
    }
    final spanne = imFenster.length < 2
        ? 0
        : imFenster.last.date.difference(imFenster.first.date).inDays;

    // ── Fortschreibung: je Monat das Mittel derselben Monate der Vorjahre ──
    //
    // Die Vorjahre sind die Jahre, in denen überhaupt eine Rechnung steht.
    // Ein Monat, in dem in einem solchen Jahr keine Rechnung kam, zählt als
    // Null und nicht als Lücke: Dass im Dezember nichts kommt, ist eine
    // Auskunft und keine fehlende.
    final jeJahrMonat = <int, Map<int, List<double>>>{};
    for (final r in rechnungen) {
      final jahr = jeJahrMonat.putIfAbsent(r.date.year, () => {});
      final monat = jahr.putIfAbsent(r.date.month, () => [0, 0]);
      monat[0] += 1;
      monat[1] += r.total;
    }

    final monate = <MonthOutlook>[];
    for (var i = 1; i <= 12; i++) {
      final ziel = DateTime(jetzt.year, jetzt.month + i, 1);
      // Welche Jahre können über diesen Monat etwas sagen? Alle, in denen
      // schon Rechnungen stehen und die vor dem Zielmonat liegen – das
      // laufende Jahr zählt für die kommenden Monate nicht mit, weil es sie
      // selbst noch nicht erlebt hat.
      final quellen = [
        for (final jahr in jeJahrMonat.keys)
          if (jahr < ziel.year) jahr,
      ];
      if (quellen.isEmpty) {
        monate.add(MonthOutlook(
          year: ziel.year,
          month: ziel.month,
          count: null,
          total: null,
          years: 0,
        ));
        continue;
      }
      var anzahl = 0.0;
      var betrag = 0.0;
      for (final jahr in quellen) {
        final m = jeJahrMonat[jahr]![ziel.month];
        anzahl += m?[0] ?? 0;
        betrag += m?[1] ?? 0;
      }
      monate.add(MonthOutlook(
        year: ziel.year,
        month: ziel.month,
        count: anzahl / quellen.length,
        total: betrag / quellen.length,
        years: quellen.length,
      ));
    }

    return InvoiceForecast(
      recentCount: imFenster.length,
      recentTotal: summe,
      spanDays: spanne,
      months: monate,
    );
  }
}
