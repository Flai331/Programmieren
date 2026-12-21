import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/app_utils.dart';
import '../utils/invoice_number_generator.dart';
import 'database_service.dart';
import 'personalization_service.dart';

/// Netto und Umsatzsteuer für **einen** Steuersatz eines Belegs.
///
/// Mehr als ein Satz steht regelmäßig auf derselben Rechnung: Honig trägt
/// 7 %, ein Glas Pflegeprodukt 19 %. Auf dem Ausdruck muss jeder Satz seine
/// eigene Zeile bekommen.
class VatSlice {
  /// Der Steuersatz in Prozent – 7 für 7 %.
  final double rate;

  /// Die Summe der Posten dieses Satzes, ohne Steuer.
  final double net;

  /// Die Umsatzsteuer auf [net].
  final double vat;

  const VatSlice({required this.rate, required this.net, required this.vat});

  /// Netto zuzüglich Steuer.
  double get gross => net + vat;
}

/// Die Dokumente: Rechnung, Angebot, Bestellung – und der Weg von den beiden
/// hinteren zur Rechnung.
///
/// Dieser Weg stand bisher zweimal fast gleich im Code, in der Rechnungsliste
/// und auf dem Start-Bildschirm. Zweimal dasselbe heißt: eine Änderung an
/// einer Stelle. Hier liegt er einmal – und ist damit ohne Oberfläche
/// prüfbar.
class DocumentService {
  final DatabaseService _db;

  DocumentService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Die Rechnung, die aus [quelle] entstanden ist – `null`, wenn es keine
  /// gibt.
  ///
  /// Reine Zuordnung über [InvoiceModel.sourceId], keine Abfrage: die Liste
  /// und der Start-Bildschirm haben die Dokumente ohnehin alle im Speicher.
  ///
  /// Daran hängt das „Abgerechnet" einer Bestellung. Dass es abgeleitet wird
  /// und nicht als Stand gespeichert ist, hat einen Grund: ein gespeicherter
  /// Stand könnte der Wirklichkeit widersprechen. Wird die Rechnung wieder
  /// gelöscht, ist die Bestellung hier von selbst wieder offen.
  static InvoiceModel? invoiceFrom(
      InvoiceModel quelle, List<InvoiceModel> alle) {
    for (final dokument in alle) {
      if (dokument.isInvoice && dokument.sourceId == quelle.id) {
        return dokument;
      }
    }
    return null;
  }

  /// Ist aus [quelle] schon eine Rechnung geworden?
  static bool isInvoiced(InvoiceModel quelle, List<InvoiceModel> alle) =>
      invoiceFrom(quelle, alle) != null;

  /// Die Summen eines Belegs: netto, Umsatzsteuer, brutto.
  ///
  /// Je Posten aus **seinem** Steuersatz gerechnet und dann summiert, nicht
  /// ein Satz auf die Gesamtsumme: Honig trägt 7 %, ein Glas Pflegeprodukt
  /// 19 %, und beide stehen auf derselben Rechnung.
  ///
  /// [isGrossPrice] sagt, ob die Preise an den Posten brutto sind – dann
  /// wird die Steuer herausgerechnet (`brutto / (1 + satz/100)`) und nicht
  /// aufgeschlagen. Der häufige Fehler wäre `brutto × satz`: bei 119 € und
  /// 19 % ergäbe das 22,61 € statt 19,00 €.
  ///
  /// Stand bisher nur als private Methode im Rechnungs-Editor. Jetzt hier,
  /// weil die Rechnung aus einer Bestellung dieselbe Rechnung braucht – und
  /// zwei Abschriften derselben Steuerrechnung laufen auseinander.
  static Map<String, double> totals(List<InvoiceItemModel> posten,
      {required bool isGrossPrice}) {
    double netto = 0;
    double steuer = 0;
    for (final satz in totalsByRate(posten, isGrossPrice: isGrossPrice)) {
      netto += satz.net;
      steuer += satz.vat;
    }
    return {'subtotal': netto, 'vat': steuer, 'total': netto + steuer};
  }

  /// Dieselbe Rechnung wie [totals], nur nach Steuersatz getrennt statt
  /// zusammengezählt – aufsteigend nach Satz (7 % vor 19 %).
  ///
  /// Das Rechnungs-PDF muss die Umsatzsteuer je Satz getrennt ausweisen und
  /// hat sie dafür bisher ein zweites Mal selbst gerechnet. Jetzt rechnet nur
  /// diese Stelle, und [totals] zählt ihr Ergebnis zusammen: eine Regel, eine
  /// Fassung.
  ///
  /// Posten ohne Steuersatz (0 %) bekommen eine eigene Zeile mit 0 € Steuer.
  /// Sie wegzulassen wäre falsch: ihr Netto gehört trotzdem in die Summe.
  static List<VatSlice> totalsByRate(List<InvoiceItemModel> posten,
      {required bool isGrossPrice}) {
    final netto = <double, double>{};
    final steuer = <double, double>{};
    for (final p in posten) {
      final einzelNetto =
          isGrossPrice ? p.total / (1 + p.taxRate / 100) : p.total;
      netto[p.taxRate] = (netto[p.taxRate] ?? 0) + einzelNetto;
      steuer[p.taxRate] =
          (steuer[p.taxRate] ?? 0) + einzelNetto * (p.taxRate / 100);
    }
    final saetze = netto.keys.toList()..sort();
    return [
      for (final satz in saetze)
        VatSlice(rate: satz, net: netto[satz]!, vat: steuer[satz]!)
    ];
  }

  /// Der Stand eines Dokuments, nachdem es verschickt wurde.
  ///
  /// [current] ist der bisherige Stand, `null` bei einem neuen Dokument.
  ///
  /// Vorrücken tut nur ein Entwurf. Alles andere bleibt, wie es ist:
  /// * eine bezahlte Rechnung stünde sonst beim zweiten Verschicken wieder
  ///   als unbezahlt da,
  /// * ein angenommenes Angebot wieder als bloß versendet,
  /// * und eine Bestellung kennt den Stand „gestellt" gar nicht – sie fiele
  ///   beim nächsten Lesen auf „Offen" zurück, ihr „Bereit" wäre weg.
  ///
  /// Dieselbe Regel gilt im Editor („Speichern & Senden") wie in der Liste
  /// („Teilen"); vorher entschied jede Stelle für sich, und die Liste setzte
  /// dabei jede Rechnung zurück.
  static String statusAfterSending(String documentType, String? current) {
    final stand = current ?? InvoiceModel.initialStatusFor(documentType);
    return stand == 'draft' ? 'sent' : stand;
  }

  /// Die Firma, wie sie auf diesen Beleg gedruckt wird.
  ///
  /// Ohne abweichenden Absender ist das die Firma selbst. Mit einem tritt
  /// dessen Anschrift an die Stelle von Name, Straße, Postleitzahl und Ort –
  /// und **nur** dort. Konto, Steuernummer und Netzadresse bleiben die der
  /// Firma: das Geld geht auf dasselbe Konto, auch wenn der Umschlag von
  /// einem anderen Standort kommt.
  ///
  /// Hier und nicht im PDF-Dienst, weil derselbe Absender im Rechnungs-PDF,
  /// im Brief-PDF und in der Vorschau des Editors gilt. Stünde die Ersetzung
  /// an jeder Stelle neu, trüge die Vorschau eine andere Anschrift als der
  /// Druck.
  static CompanyModel companyWithSender(
      CompanyModel company, SenderModel? sender) {
    if (sender == null) return company;
    return company.copyWith(
      name: sender.name,
      street: sender.street,
      zipcode: sender.zipcode,
      city: sender.city,
    );
  }

  /// Die Firma für den Druck: [firma], und wenn der Beleg einen abweichenden
  /// Absender trägt, dessen Anschrift darin.
  ///
  /// Nimmt die Kennung und nicht den Beleg, weil Rechnung und Brief denselben
  /// Weg gehen. Fehlt der Absender in der Liste – gelöscht, während der Beleg
  /// stand –, kommt die Firma unverändert zurück: lieber die
  /// Betriebsanschrift als eine leere.
  Future<CompanyModel?> printedCompany(
      String? senderId, CompanyModel? firma) async {
    if (firma == null || senderId == null) return firma;
    return companyWithSender(firma, await _db.getSender(senderId));
  }

  /// Den Haken „bar bezahlt" setzen oder wegnehmen.
  ///
  /// Mit dem Haken wird die Rechnung bezahlt: bar bezahlt sagt, **wie**
  /// bezahlt wurde, und etwas anderes als bezahlt kann es dann nicht sein.
  /// Beim Wegnehmen bleibt der Stand, wie er ist – wer den Haken entfernt,
  /// sagt nur, dass es nicht bar war, nicht, dass kein Geld kam.
  ///
  /// Die Gegenrichtung steht in [DatabaseService.updateInvoiceStatus]: geht
  /// der Stand von „bezahlt" weg, fällt der Haken.
  ///
  /// An einem Angebot oder einer Bestellung greift der Haken nicht: Dort wird
  /// kein Geld gefordert, und ein gespeicherter Haken würde beim Umwandeln
  /// zur Rechnung behaupten, sie sei schon bezahlt.
  static InvoiceModel withCashPaid(InvoiceModel beleg, bool bar) {
    final gilt = bar && beleg.isInvoice;
    return beleg.copyWith(
        cashPaid: gilt, status: gilt ? 'paid' : beleg.status);
  }

  /// Steht die Bankverbindung auf dem Beleg?
  ///
  /// Nur auf einer Rechnung, die noch nicht bar bezahlt ist. Angebot und
  /// Bestellung fordern kein Geld, und wer bar bezahlt hat, soll nicht noch
  /// überweisen.
  ///
  /// Nimmt die zwei Wahrheitswerte und nicht den Beleg, weil dieselbe Frage
  /// zweimal gestellt wird: im PDF an einem fertigen Beleg und in der
  /// Live-Vorschau des Editors an den Feldern, aus denen er noch wird. Stünde
  /// die Regel an beiden Stellen, zeigte die Vorschau ein Konto, das auf dem
  /// Beleg nicht steht.
  static bool showsBankInfo(
          {required bool istRechnung, required bool barBezahlt}) =>
      istRechnung && !barBezahlt;

  /// Steht an der Stelle der Bankverbindung der Dank für die Barzahlung?
  ///
  /// Die Gegenseite zu [showsBankInfo]: Ein leeres Feld ließe offen, ob die
  /// Bankdaten nur fehlen.
  static bool showsCashNote(
          {required bool istRechnung, required bool barBezahlt}) =>
      istRechnung && barBezahlt;

  /// Steht eine Zahlungsfrist auf dem Beleg?
  ///
  /// Bar bezahlt heißt: keine. Ein Zahlungsziel auf einer schon bezahlten
  /// Rechnung fordert Geld, das längst da ist.
  static bool showsDueDate({required bool barBezahlt}) => !barBezahlt;

  /// Das Nummernformat für diesen Dokumenttyp.
  ///
  /// Grundlage ist das eingestellte Format. Seit v8 steht es in den
  /// App-Einstellungen und nicht mehr an der Firma: so gilt es auch, bevor
  /// Firmendaten angelegt sind.
  ///
  /// Für Angebot und Bestellung tritt deren Kürzel an die Stelle des
  /// Rechnungskürzels – aus „RE-" wird „AN-", nicht „AN-RE-".
  ///
  /// Hier und nicht im Editor, weil drei Stellen eine Nummer brauchen: der
  /// Editor, [convertToInvoice] und die Schnellrechnung. Stünde die Regel
  /// dreimal, trüge dieselbe Rechnung je nach Weg ein anderes Format.
  static String numberPatternFor(String documentType) {
    final base = PersonalizationService().text(
        AppTexts.invoiceNumberPattern, InvoiceNumberGenerator.defaultPattern);
    if (documentType == 'invoice') return base;
    return InvoiceNumberGenerator.withCode(
        base, InvoiceNumberGenerator.codeFor(documentType));
  }

  /// Worauf ausgewichen wird, wenn das eingestellte Format nicht taugt: je
  /// Typ auf dessen Vorgabe, sonst bliebe das Kürzel weg.
  static String numberFallbackFor(String documentType) =>
      switch (documentType) {
        'quote' => InvoiceNumberGenerator.quoteDefaultPattern,
        'order' => InvoiceNumberGenerator.orderDefaultPattern,
        _ => InvoiceNumberGenerator.defaultPattern,
      };

  /// Betreff für den Versand.
  ///
  /// Derselbe Beleg geht aus dem Editor und aus der Liste raus; stünde der
  /// Text zweimal im Code, hieße dasselbe Dokument in der einen Mail anders
  /// als in der anderen.
  static String mailSubject(InvoiceModel dokument) {
    final datum = AppUtils.formatDate(dokument.date);
    return dokument.isInvoice
        ? 'Rechnungsnummer: ${dokument.invoiceNumber} vom $datum'
        : '${dokument.documentLabel}: ${dokument.invoiceNumber} vom $datum';
  }

  /// Der Text der Mail.
  static String mailBody(InvoiceModel dokument) =>
      switch (dokument.documentType) {
        'quote' => 'Moin,\n\nanbei unser Angebot.',
        'order' => 'Moin,\n\nanbei die Bestätigung deiner Bestellung.',
        _ => 'Moin,\n\nanbei die Rechnung für die letzte Honiglieferung.',
      };

  /// Übernimmt [quelle] als **neue** Rechnung: eigene Kennung, eigene Nummer
  /// aus dem eingestellten Format, Stand „Entwurf", Posten kopiert.
  ///
  /// Die Quelle bleibt unverändert stehen. Eine Bestellung ist auch nach dem
  /// Abrechnen noch die Bestellung – sie zu verwandeln hieße, den Beleg zu
  /// verlieren, auf den sich der Kunde beruft.
  Future<InvoiceModel> convertToInvoice(InvoiceModel quelle) async {
    final kunde = await _db.getCustomer(quelle.customerId);
    final nummer = InvoiceNumberGenerator.generate(
      pattern: numberPatternFor('invoice'),
      fallback: numberFallbackFor('invoice'),
      existingNumbers: await _db.getAllInvoiceNumbers(),
      customerName: kunde?.name,
      customerNumber: kunde?.customerNumber,
    );

    final kennung = const Uuid().v4();
    final rechnung = quelle.copyWith(
      id: kennung,
      invoiceNumber: nummer,
      documentType: 'invoice',
      status: 'draft',
      // Woher die Rechnung kommt. Daran erkennt die Bestellung, dass sie
      // abgerechnet ist, und die Rückfrage, dass es schon eine gibt — ohne
      // dass irgendwo ein Stand dafür gespeichert wird.
      sourceId: quelle.id,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    await _db.insertInvoice(rechnung);

    for (final posten in await _db.getInvoiceItems(quelle.id)) {
      await _db.insertInvoiceItem(
        posten.copyWith(id: const Uuid().v4(), invoiceId: kennung),
      );
    }
    return rechnung;
  }
}
