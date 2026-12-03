import '../models/place_short.dart';
import '../utils/feedback_service.dart';
import 'database_service.dart';

/// Die Kürzel der Aufstellungsorte, aus der Tabelle `place_shorts`.
///
/// Die Kürzel stehen in jedem Volknamen („1 **WS** Zuhause"), also auch in
/// Listen, auf Etiketten und im Scanner. Sie jedes Mal zu lesen hieße, vor
/// jedem Namen in die Datenbank zu greifen; darum werden sie einmal
/// geladen und in [PlaceShorts] hinterlegt – und nach jeder Änderung neu.
class PlaceShortService {
  final DatabaseService _db;
  PlaceShortService([DatabaseService? db]) : _db = db ?? DatabaseService();

  /// Alle Kürzel lesen und für die Namensbildung hinterlegen.
  Future<Map<String, String>> load() async {
    try {
      final db = await _db.database;
      final reihen = await db.query('place_shorts');
      final kuerzel = {
        for (final r in reihen)
          (r['name'] as String? ?? ''): (r['short'] as String? ?? ''),
      };
      PlaceShorts.use(kuerzel);
      return PlaceShorts.all;
    } catch (e) {
      // Ohne Kürzel steht der Aufstellungsort ausgeschrieben im Namen –
      // unschön, aber keine kaputte Liste.
      FeedbackService.logError('Kürzel laden: $e', context: 'place_shorts');
      return const {};
    }
  }

  /// Das Kürzel eines Aufstellungsorts setzen oder entfernen.
  ///
  /// Ein leeres Kürzel löscht die Zeile: „kein Kürzel" ist kein Kürzel aus
  /// Leerzeichen. Der Name wird getrimmt gespeichert, verglichen wird
  /// ohne Rücksicht auf Groß- und Kleinschreibung – „Wirtschaftsstand" und
  /// „wirtschaftsstand" sind derselbe Stand.
  Future<void> set(String platz, String? kuerzel) async {
    final name = platz.trim();
    if (name.isEmpty) return;
    final kurz = (kuerzel ?? '').trim();
    final db = await _db.database;
    await db.delete('place_shorts',
        where: 'LOWER(TRIM(name)) = ?', whereArgs: [name.toLowerCase()]);
    if (kurz.isNotEmpty) {
      await db.insert('place_shorts', {'name': name, 'short': kurz});
    }
    FeedbackService.log(
        '📝 Kürzel: „$name" ${kurz.isEmpty ? 'entfernt' : '→ „$kurz"'}');
    await load();
  }

  /// Das gespeicherte Kürzel eines Aufstellungsorts, frisch aus der
  /// Datenbank – für den Bildschirm, der es zum Ändern anbietet.
  Future<String?> of(String platz) async {
    final gesucht = platz.trim().toLowerCase();
    if (gesucht.isEmpty) return null;
    final db = await _db.database;
    final reihen = await db.query('place_shorts',
        where: 'LOWER(TRIM(name)) = ?', whereArgs: [gesucht], limit: 1);
    if (reihen.isEmpty) return null;
    final kurz = (reihen.first['short'] as String? ?? '').trim();
    return kurz.isEmpty ? null : kurz;
  }
}
