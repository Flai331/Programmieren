import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';

/// Ein Betrag, der so nicht geht – mit dem Satz für den Imker.
///
/// Dasselbe Muster wie [HoneyInputException] am Eimer: Lieber abweisen als
/// eine Zahl zurechtbiegen, die so nicht gemeint war.
class CashInputException implements Exception {
  final String message;
  const CashInputException(this.message);
  @override
  String toString() => message;
}

/// Die Einnahmen, die ohne Rechnung hereinkommen – Kasse, PayPal.
///
/// Dünn mit Absicht: Gerechnet wird nicht hier, sondern in
/// [RevenueService], der Rechnungen und Einnahmen zusammen sieht und das
/// ohne Datenbank tut. Hier steht nur das Schreiben – und die eine Regel,
/// die ein Betrag einhalten muss.
class CashService {
  final DatabaseService _db;

  CashService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Warum dieser Betrag nicht geht – oder `null`, wenn er geht.
  ///
  /// Öffentlich, weil das Eingabeblatt dieselbe Frage stellt und dieselbe
  /// Antwort anzeigt. Zwei Regeln, die auseinanderlaufen können, sind eine
  /// Regel zu viel.
  static String? warumKeinBetrag(double? betrag) {
    if (betrag == null) return 'Wie viel Geld ist hereingekommen?';
    if (betrag <= 0) {
      // Eine Rückzahlung ist keine Einnahme mit Minus: Sie wird am Eintrag
      // berichtigt, den sie betrifft. Eine negative Einnahme wäre in jeder
      // Summe anders gemeint.
      return 'Der Betrag muss größer als null sein. Eine Rückzahlung '
          'änderst du am Eintrag, zu dem sie gehört.';
    }
    return null;
  }

  Future<List<CashEntryModel>> loadAll() => _db.getAllCashEntries();

  Future<CashEntryModel> add({
    required DateTime date,
    required double? amount,
    required String source,
    String? note,
  }) async {
    final grund = warumKeinBetrag(amount);
    if (grund != null) throw CashInputException(grund);

    final eintrag = CashEntryModel(
      id: const Uuid().v4(),
      date: date,
      amount: amount!,
      source: CashSources.normalize(source),
      note: _leerIstNull(note),
      createdAt: DateTime.now(),
    );
    await _db.insertCashEntry(eintrag);
    FeedbackService.logUserAction('Einnahme eingetragen', context: {
      'quelle': eintrag.source,
      'betrag': eintrag.amount.toStringAsFixed(2),
    });
    return eintrag;
  }

  Future<CashEntryModel> update(
    CashEntryModel eintrag, {
    required DateTime date,
    required double? amount,
    required String source,
    String? note,
  }) async {
    final grund = warumKeinBetrag(amount);
    if (grund != null) throw CashInputException(grund);

    final notiz = _leerIstNull(note);
    final neu = eintrag.copyWith(
      date: date,
      amount: amount,
      source: CashSources.normalize(source),
      note: notiz,
      clearNote: notiz == null,
    );
    await _db.updateCashEntry(neu);
    FeedbackService.logUserAction('Einnahme geändert', context: {
      'quelle': neu.source,
      'betrag': neu.amount.toStringAsFixed(2),
    });
    return neu;
  }

  Future<void> delete(CashEntryModel eintrag) async {
    await _db.deleteCashEntry(eintrag.id);
    FeedbackService.logUserAction('Einnahme gelöscht');
  }

  static String? _leerIstNull(String? wert) {
    final getrimmt = (wert ?? '').trim();
    return getrimmt.isEmpty ? null : getrimmt;
  }
}
