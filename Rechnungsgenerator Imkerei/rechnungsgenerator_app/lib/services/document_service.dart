import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/invoice_number_generator.dart';
import 'database_service.dart';
import 'personalization_service.dart';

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

  /// Übernimmt [quelle] als **neue** Rechnung: eigene Kennung, eigene Nummer
  /// aus dem eingestellten Format, Stand „Entwurf", Posten kopiert.
  ///
  /// Die Quelle bleibt unverändert stehen. Eine Bestellung ist auch nach dem
  /// Abrechnen noch die Bestellung – sie zu verwandeln hieße, den Beleg zu
  /// verlieren, auf den sich der Kunde beruft.
  Future<InvoiceModel> convertToInvoice(InvoiceModel quelle) async {
    // Das Format steht seit v8 in den App-Einstellungen, nicht mehr an der
    // Firma — es gilt also auch, bevor Firmendaten angelegt sind.
    final format = PersonalizationService().text(
        AppTexts.invoiceNumberPattern, InvoiceNumberGenerator.defaultPattern);
    final kunde = await _db.getCustomer(quelle.customerId);
    final nummer = InvoiceNumberGenerator.generate(
      pattern: format,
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
