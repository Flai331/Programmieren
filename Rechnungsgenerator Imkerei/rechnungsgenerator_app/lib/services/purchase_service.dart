import '../models/models.dart';

/// Die Einkäufe: was im Jahr zusammengekommen ist, wieviel Vorsteuer darin
/// steckt, was noch offen ist – und wer bisher geliefert hat.
///
/// Reine Rechnungen auf einer Liste, die der Bildschirm ohnehin im Speicher
/// hat: kein Zustand, keine Abfrage, ohne Oberfläche prüfbar. Wie
/// [DocumentService] für die Belege, die der Imker ausstellt.
class PurchaseService {
  const PurchaseService._();

  /// Die Einkäufe eines Jahres, der neueste zuerst.
  static List<PurchaseModel> ofYear(List<PurchaseModel> alle, int jahr) {
    final treffer = alle.where((e) => e.date.year == jahr).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return treffer;
  }

  /// Was im Jahr eingekauft wurde, brutto.
  static double yearTotal(List<PurchaseModel> alle, int jahr) =>
      _sum(ofYear(alle, jahr), (e) => e.totalGross);

  /// Die Vorsteuer des Jahres – was das Finanzamt zurückgibt.
  ///
  /// Je Einkauf aus seinem eigenen Satz gerechnet und dann summiert, nicht
  /// ein Satz auf die Jahressumme: 19 % beim Glashändler und 7 % beim
  /// Zucker stehen auf verschiedenen Rechnungen.
  static double vatTotal(List<PurchaseModel> alle, int jahr) =>
      _sum(ofYear(alle, jahr), (e) => e.vat);

  /// Was im Jahr noch nicht bezahlt ist, brutto.
  static double openTotal(List<PurchaseModel> alle, int jahr) =>
      _sum(ofYear(alle, jahr).where((e) => !e.paid), (e) => e.totalGross);

  /// Die Jahre, in denen eingekauft wurde, das neueste zuerst.
  static List<int> years(List<PurchaseModel> alle) {
    final jahre = {for (final e in alle) e.date.year}.toList()
      ..sort((a, b) => b.compareTo(a));
    return jahre;
  }

  /// Die bisherigen Lieferanten als Vorschlagsliste, der häufigste zuerst.
  ///
  /// Das ist der ganze „Lieferanten-Stamm": bei einer Handvoll Händlern
  /// braucht es keine zweite Tabelle, die gepflegt werden will. Groß- und
  /// Kleinschreibung entscheidet nicht über zwei Einträge – geschrieben
  /// wird, wie der Imker es zuerst getippt hat.
  static List<String> suppliers(List<PurchaseModel> alle) {
    final anzahl = <String, int>{};
    final schreibweise = <String, String>{};
    for (final einkauf in alle) {
      final name = einkauf.supplier?.trim() ?? '';
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      anzahl[key] = (anzahl[key] ?? 0) + 1;
      schreibweise.putIfAbsent(key, () => name);
    }
    final keys = anzahl.keys.toList()
      ..sort((a, b) {
        final haeufigkeit = anzahl[b]!.compareTo(anzahl[a]!);
        // Bei gleicher Häufigkeit alphabetisch, damit die Liste nicht bei
        // jedem Aufruf anders aussieht.
        return haeufigkeit != 0 ? haeufigkeit : a.compareTo(b);
      });
    return [for (final key in keys) schreibweise[key]!];
  }

  /// Vorschläge, die zu einer Eingabe passen – Teiltreffer, Groß- und
  /// Kleinschreibung gleich. Bei leerer Eingabe alle.
  static List<String> supplierSuggestions(
      List<PurchaseModel> alle, String eingabe) {
    final suche = eingabe.trim().toLowerCase();
    final namen = suppliers(alle);
    if (suche.isEmpty) return namen;
    return [
      for (final name in namen)
        if (name.toLowerCase().contains(suche)) name,
    ];
  }

  static double _sum(
          Iterable<PurchaseModel> liste, double Function(PurchaseModel) wert) =>
      liste.fold(0.0, (summe, e) => summe + wert(e));
}
