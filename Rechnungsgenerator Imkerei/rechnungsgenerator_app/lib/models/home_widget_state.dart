import '../utils/app_utils.dart';
import 'invoice_model.dart';

/// Ein Schnellknopf auf dem Startbildschirm: ein Kunde und ein Posten.
///
/// Nichts davon ist gespeichert. Welche vier Paare draufstehen, wird aus den
/// vergangenen Rechnungen abgelesen – genau wie die Knöpfe in der
/// Schnellrechnung. Eine gepflegte Liste wäre eine zweite Wahrheit, die beim
/// ersten Preiswechsel falsch dasteht.
class HomeWidgetButton {
  /// Der Kunde, auf den die Rechnung geht.
  final String customerId;

  /// Sein Name, wie er auf dem Knopf steht.
  final String customerName;

  /// Der Posten – [QuickItem.key], damit die Schnellrechnung ihn
  /// wiederfindet, auch wenn sich der Preis seither geändert hat.
  final String itemKey;

  /// Was auf der Rechnung stünde, z.B. „Sommerblüte 500 g".
  final String itemLabel;

  /// Wie viele Einheiten ein Tipp dazulegt.
  final double quantity;

  const HomeWidgetButton({
    required this.customerId,
    required this.customerName,
    required this.itemKey,
    required this.itemLabel,
    required this.quantity,
  });

  /// Was auf dem Knopf steht, z.B. „12 × Sommerblüte 500 g".
  String get label => '${AppUtils.formatNumber(quantity)} × $itemLabel';

  Map<String, Object?> toMap() => {
        'customerId': customerId,
        'customerName': customerName,
        'itemKey': itemKey,
        'itemLabel': itemLabel,
        'quantity': quantity,
        'label': label,
      };
}

/// Was auf dem Startbildschirm des Handys steht.
///
/// Das Widget läuft, wenn die App nicht läuft. Es kann die Datenbank nicht
/// lesen; darum legt die App diesen Zustand ab, sobald sich an den Belegen
/// etwas ändert, und Android zeigt die abgelegten Zahlen.
///
/// Abgeleitet, nicht gespeichert: Alles hier steht schon in `invoices`. Die
/// Ablage ist eine Kopie zum Anzeigen, keine zweite Wahrheit — wer die
/// Rechnung ändert, ändert die Zahl, nicht umgekehrt.
class HomeWidgetState {
  /// Rechnungen, die noch nicht bezahlt sind – dieselbe Zählung wie auf dem
  /// Start-Bildschirm, siehe [InvoiceModel.isOpen].
  final int openCount;

  /// Was diese Rechnungen zusammen ausmachen.
  final double openTotal;

  /// Rechnungen, die noch nicht heraus sind.
  final int draftCount;

  /// Die Kunden, die noch zahlen müssen – die jüngste Rechnung zuerst,
  /// jeder Name nur einmal.
  ///
  /// Der Name und nicht die Nummer: Die Frage an einer offenen Rechnung ist
  /// „wer schuldet noch?". Und jeder nur einmal, weil im Widget drei Zeilen
  /// Platz sind: Stünde derselbe Kunde mit zwei offenen Rechnungen zweimal
  /// da, wäre eine der drei Zeilen verschenkt.
  final List<String> openNames;

  /// Bis zu vier Schnellknöpfe.
  final List<HomeWidgetButton> buttons;

  const HomeWidgetState({
    required this.openCount,
    required this.openTotal,
    required this.draftCount,
    required this.openNames,
    required this.buttons,
  });

  static const HomeWidgetState empty = HomeWidgetState(
    openCount: 0,
    openTotal: 0,
    draftCount: 0,
    openNames: [],
    buttons: [],
  );

  /// Die Zahlen aus den Belegen.
  ///
  /// [customerNames] bildet Kundenkennung auf Namen ab. Fehlt ein Name,
  /// steht an der Zeile „Unbekannter Kunde" – nicht die Kennung, die sagt
  /// niemandem etwas.
  static HomeWidgetState build({
    required List<InvoiceModel> invoices,
    required Map<String, String> customerNames,
    List<HomeWidgetButton> buttons = const [],
    int maxNames = 3,
  }) {
    final offen = [
      for (final beleg in invoices)
        if (beleg.isInvoice && beleg.isOpen) beleg,
    ]..sort((a, b) => b.date.compareTo(a.date));

    var summe = 0.0;
    var entwuerfe = 0;
    for (final beleg in offen) {
      summe += beleg.total;
      if (beleg.normalizedStatus == 'draft') entwuerfe++;
    }

    final namen = <String>[];
    for (final beleg in offen) {
      if (namen.length >= maxNames) break;
      final name = customerNames[beleg.customerId] ?? 'Unbekannter Kunde';
      if (!namen.contains(name)) namen.add(name);
    }

    return HomeWidgetState(
      openCount: offen.length,
      openTotal: summe,
      draftCount: entwuerfe,
      openNames: namen,
      buttons: buttons,
    );
  }

  /// Was Android ablegt und malt.
  ///
  /// Die Beträge kommen **fertig gesetzt** herüber. Android noch einmal
  /// deutsch rechnen zu lassen hieße, dieselbe Regel zweimal zu haben – und
  /// auf einem Handy mit englischer Oberfläche stünde dann „1,234.50".
  Map<String, Object?> toMap() => {
        'openCount': openCount,
        'openTotal': openTotal,
        'openTotalLabel': AppUtils.formatCurrency(openTotal),
        'draftCount': draftCount,
        'openNames': openNames,
        'buttons': [for (final k in buttons) k.toMap()],
      };
}
