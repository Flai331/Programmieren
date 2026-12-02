import '../models/models.dart';
import '../utils/app_utils.dart';

/// Ein Monat eines Jahres, in zwei Teilen.
///
/// Getrennt und nicht addiert: Der Markttag im Juli sieht in der Kasse
/// anders aus als eine Rechnung an den Hofladen, und wer den Balken ansieht,
/// will beides unterscheiden können.
class MonthRevenue {
  final int month;
  final double invoiced;
  final double cash;

  const MonthRevenue(
      {required this.month, this.invoiced = 0, this.cash = 0});

  double get total => invoiced + cash;

  bool get isEmpty => total <= 0;

  /// „Jan", „Feb", … – drei Buchstaben, weil zwölf Beschriftungen unter
  /// einem Diagramm nebeneinander passen müssen.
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

/// Ein Kunde mit dem, was er in diesem Jahr auf Rechnungen hatte.
class CustomerRevenue {
  final String name;
  final double total;

  /// Wie viele Rechnungen dahinterstehen – eine große ist etwas anderes als
  /// zwanzig kleine.
  final int invoices;

  const CustomerRevenue(
      {required this.name, required this.total, required this.invoices});

  /// „4 Rechnungen" / „1 Rechnung"
  String get invoicesLabel => invoices == 1 ? '1 Rechnung' : '$invoices Rechnungen';
}

/// Ein Jahr, zusammengerechnet: Rechnungen, Kasse, und was offen ist.
class YearRevenue {
  final int year;

  /// Summe der Rechnungen – **nur** Rechnungen.
  ///
  /// Angebote zählen nicht (sie sind kein Umsatz, solange niemand zusagt),
  /// und die alten Bestell-Belege (`documentType == 'order'`) auch nicht:
  /// Sie stehen in derselben Tabelle, sind aber Merkzettel mit Preisen und
  /// keine Forderung.
  final double invoiced;

  /// Summe der Einnahmen ohne Rechnung – Kasse, PayPal, Überweisung.
  final double cash;

  /// Rechnungen mit dem Stand „bezahlt".
  ///
  /// **Nicht die überfälligen.** Genau das stand hier bis Build 40 falsch:
  /// `'paidAmount': overdueAmount` – die grüne Zahl zeigte das Gegenteil
  /// von dem, was darüber stand.
  final double paid;

  /// Was noch nicht bezahlt ist: der Rest der Rechnungen.
  final double open;

  /// Von [open] der Teil, dessen Zahlungsziel vorbei ist.
  ///
  /// Steckt **in** [open] und steht nicht daneben: Zwei Zahlen, von denen
  /// eine in der anderen liegt, ergeben nebeneinander mehr als das Ganze.
  final double overdue;

  final List<MonthRevenue> months;
  final List<CustomerRevenue> top;

  const YearRevenue({
    required this.year,
    this.invoiced = 0,
    this.cash = 0,
    this.paid = 0,
    this.open = 0,
    this.overdue = 0,
    this.months = const [],
    this.top = const [],
  });

  /// Alles zusammen – die Zahl, die „Umsatz" heißt.
  double get total => invoiced + cash;

  bool get isEmpty => total <= 0;

  /// Der größte Monatsbalken – der Maßstab für das Diagramm.
  double get peak =>
      months.fold<double>(0, (m, e) => e.total > m ? e.total : m);

  String get totalLabel => AppUtils.formatCurrency(total);
  String get invoicedLabel => AppUtils.formatCurrency(invoiced);
  String get cashLabel => AppUtils.formatCurrency(cash);
}

/// Was in einem Jahr hereingekommen ist – aus Rechnungen **und** Kasse.
///
/// Rein und ohne Datenbank, wie [OrderService] und [JarAvailability]: Die
/// Bildschirme halten die Listen ohnehin im Speicher, und so ist jede Zahl
/// hier ohne Oberfläche prüfbar. Die Statistik-Seite rechnete bis Build 40
/// selbst – und rechnete falsch.
class RevenueService {
  RevenueService._();

  /// Nur Rechnungen. Siehe [YearRevenue.invoiced].
  static List<InvoiceModel> onlyInvoices(List<InvoiceModel> alle) =>
      [for (final i in alle) if (i.documentType == 'invoice') i];

  /// Die Jahre, in denen es etwas gab – das jüngste zuerst.
  ///
  /// Das laufende Jahr steht immer dabei, auch wenn noch nichts darin
  /// passiert ist: Eine Auswertung, die mit dem Vorjahr aufmacht, sieht aus
  /// wie eine, die nichts weiß.
  static List<int> years({
    required List<InvoiceModel> invoices,
    required List<CashEntryModel> entries,
    DateTime? now,
  }) {
    final jahre = <int>{(now ?? DateTime.now()).year};
    for (final i in onlyInvoices(invoices)) {
      jahre.add(i.date.year);
    }
    for (final e in entries) {
      jahre.add(e.date.year);
    }
    final liste = jahre.toList()..sort((a, b) => b.compareTo(a));
    return liste;
  }

  /// Ein Jahr zusammenrechnen.
  ///
  /// Gezählt wird nach dem **Datum des Belegs**, nicht nach dem Tag, an dem
  /// er eingetippt wurde: Eine Rechnung vom 28. Dezember, am 3. Januar
  /// geschrieben, gehört ins alte Jahr. Dasselbe gilt für eine Einnahme –
  /// eingetragen wird „immer mal wieder".
  static YearRevenue of({
    required int year,
    required List<InvoiceModel> invoices,
    required List<CashEntryModel> entries,
    Map<String, String> customers = const {},
    DateTime? now,
  }) {
    final jetzt = now ?? DateTime.now();
    final rechnungen = [
      for (final i in onlyInvoices(invoices)) if (i.date.year == year) i,
    ];
    final einnahmen = [
      for (final e in entries) if (e.date.year == year) e,
    ];

    var summe = 0.0;
    var bezahlt = 0.0;
    var ueberfaellig = 0.0;
    final jeMonat = <int, List<double>>{
      for (var m = 1; m <= 12; m++) m: [0, 0],
    };
    final jeKunde = <String, List<double>>{};

    for (final r in rechnungen) {
      summe += r.total;
      if (r.normalizedStatus == 'paid') {
        bezahlt += r.total;
      } else if (r.dueDate.isBefore(jetzt)) {
        ueberfaellig += r.total;
      }
      jeMonat[r.date.month]![0] += r.total;
      final kunde = jeKunde.putIfAbsent(r.customerId, () => [0, 0]);
      kunde[0] += r.total;
      kunde[1] += 1;
    }

    var kasse = 0.0;
    for (final e in einnahmen) {
      kasse += e.amount;
      jeMonat[e.date.month]![1] += e.amount;
    }

    final top = [
      for (final e in jeKunde.entries)
        CustomerRevenue(
          name: customers[e.key] ?? 'Unbekannter Kunde',
          total: e.value[0],
          invoices: e.value[1].round(),
        ),
    ]..sort((a, b) => b.total.compareTo(a.total));

    return YearRevenue(
      year: year,
      invoiced: summe,
      cash: kasse,
      paid: bezahlt,
      open: summe - bezahlt,
      overdue: ueberfaellig,
      months: [
        for (var m = 1; m <= 12; m++)
          MonthRevenue(
              month: m, invoiced: jeMonat[m]![0], cash: jeMonat[m]![1]),
      ],
      top: top.take(5).toList(),
    );
  }

  /// Der Umsatz über **alle** Jahre – für die Kachel auf dem
  /// Start-Bildschirm.
  ///
  /// Hier, damit die Kachel und die Auswertung dasselbe zählen. Stünde die
  /// Summe dort noch einmal von Hand, zeigte eine der beiden Seiten nach
  /// der nächsten Änderung etwas anderes.
  static double allTime({
    required List<InvoiceModel> invoices,
    required List<CashEntryModel> entries,
  }) {
    var summe = 0.0;
    for (final i in onlyInvoices(invoices)) {
      summe += i.total;
    }
    for (final e in entries) {
      summe += e.amount;
    }
    return summe;
  }
}
