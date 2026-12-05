import 'package:beebrain/models/models.dart';
import 'package:beebrain/services/database_service.dart';
import 'package:beebrain/services/stock_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Die Entnahme am Regal.
///
/// Hier steht die Regel, die der Bildschirm nur noch aufruft: Material geht
/// am Regal **heraus**, nie herein. Der Zugang läuft über die Lieferung, mit
/// Beleg und Preis – würde er auch am Regal gebucht, stünde derselbe Karton
/// zweimal im Bestand. Und eine Menge von 0 oder weniger wird abgewiesen
/// statt gebucht: Eine Buchung über nichts steht später im Verlauf und sagt
/// nichts.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final datenbank = DatabaseService();
  final jetzt = DateTime(2026, 8, 1, 10);

  Future<StockService> seede() async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(version: 25));
    addTearDown(() async {
      datenbank.databaseForTests = null;
      await db.close();
    });
    await datenbank.createSchemaForTests(db);
    datenbank.databaseForTests = db;

    await datenbank.insertStockItem(StockItemModel(
      id: 'lager-1',
      name: 'Gläser 500 g',
      category: StockCategories.jars,
      unit: 'Stk',
      createdAt: jetzt,
    ));
    await datenbank.insertStockMovement(StockMovementModel(
      id: 'bew-1',
      itemId: 'lager-1',
      date: jetzt,
      quantity: 120,
      reason: StockReasons.purchase,
      createdAt: jetzt,
    ));
    return StockService(datenbank);
  }

  test('die Entnahme zieht ab und zählt nicht hinzu', () async {
    final lager = await seede();
    await lager.bookShelfWithdrawal(
        itemId: 'lager-1', quantity: 12, place: 'Regal 2');

    final bestaende = await datenbank.getStockBalances();
    expect(bestaende['lager-1'], 108,
        reason: 'am Regal wird entnommen, nicht zugebucht');
  });

  test('gebucht wird als Verbrauch, mit dem Regal in der Spalte', () async {
    final lager = await seede();
    final buchung = await lager.bookShelfWithdrawal(
        itemId: 'lager-1', quantity: 12, place: 'Regal 2');

    expect(buchung.quantity, -12);
    expect(buchung.reason, StockReasons.consumption,
        reason: 'ein Zugang wäre die Lieferung, und die hat einen Beleg');
    expect(buchung.place, 'Regal 2',
        reason: 'daraus rechnet sich der Bestand des Ortes – in der Notiz '
            'stünde derselbe Ort ein zweites Mal');
    expect(buchung.note, 'Entnahme am Regal',
        reason: 'die Notiz sagt, was passiert ist; wo, steht in der Spalte');
  });

  test('die Entnahme mindert den Bestand des Ortes', () async {
    final lager = await seede();
    // Erst 120 ins Regal legen, dann 12 herausnehmen.
    await lager.book(
        itemId: 'lager-1',
        quantity: 120,
        reason: StockReasons.purchase,
        place: 'Regal 2');
    await lager.bookShelfWithdrawal(
        itemId: 'lager-1', quantity: 12, place: 'Regal 2');

    final jeOrt = await datenbank.getStockBalancesByPlace();
    expect(jeOrt['lager-1']?['regal 2'], 108,
        reason: 'der Ort führt seinen eigenen Bestand');
  });

  test('der Ort kommt mit der Entnahme an den Posten', () async {
    final lager = await seede();
    await lager.bookShelfWithdrawal(
        itemId: 'lager-1', quantity: 12, place: 'Regal 2');

    final orte = await datenbank.getStockItemPlaces(itemId: 'lager-1');
    expect(orte.map((o) => o.place), ['Regal 2'],
        reason: 'sonst stünde ein Bestand an einem Ort, den die Liste des '
            'Postens nicht kennt');
  });

  test('eine Entnahme über 0 wird abgewiesen', () async {
    final lager = await seede();
    await expectLater(
      lager.bookShelfWithdrawal(
          itemId: 'lager-1', quantity: 0, place: 'Regal 2'),
      throwsArgumentError,
    );

    final bestaende = await datenbank.getStockBalances();
    expect(bestaende['lager-1'], 120, reason: 'nichts gebucht');
    expect(await datenbank.getStockMovements('lager-1'), hasLength(1),
        reason: 'eine Buchung über nichts hat im Verlauf nichts zu suchen');
  });

  test('eine negative Menge ist keine Rückgabe und wird abgewiesen', () async {
    final lager = await seede();
    await expectLater(
      lager.bookShelfWithdrawal(
          itemId: 'lager-1', quantity: -5, place: 'Regal 2'),
      throwsArgumentError,
    );

    final bestaende = await datenbank.getStockBalances();
    expect(bestaende['lager-1'], 120,
        reason: 'sonst machte ein Minus vor der Zahl aus der Entnahme einen '
            'Zugang – die Rückgabe führt die App nicht');
  });

  test('der abgewiesene Satz ist der, den der Imker zu sehen bekommt',
      () async {
    final lager = await seede();
    try {
      await lager.bookShelfWithdrawal(
          itemId: 'lager-1', quantity: 0, place: 'Regal 2');
      fail('hätte abweisen müssen');
    } on ArgumentError catch (e) {
      expect('${e.message}', 'Eine Entnahme über 0 ist keine Entnahme.',
          reason: 'der Bildschirm zeigt genau diesen Satz, er darf nicht '
              'ins Leere laufen');
    }
  });
}
