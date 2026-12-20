import '../utils/feedback_service.dart';
import '../utils/photo_storage.dart';
import '../utils/report_store.dart';
import 'database_service.dart';
import 'personalization_service.dart';
import 'place_short_service.dart';
import 'repair_alarms.dart';
import 'season_alarms.dart';
import 'warmer_alarms.dart';

/// Alles löschen: die App steht danach da wie frisch installiert.
///
/// Gedacht für die **Test-App** (siehe `kIstTestApp`): Dort darf man mit
/// erfundenen Völkern, Eimern und Rechnungen arbeiten und danach wieder bei
/// null anfangen, ohne die echte App anzufassen. Den Knopf dazu gibt es
/// nur in der Test-Fassung.
///
/// Warum das mehr ist als [DatabaseService.clearAllData]: Jenes löscht die
/// **Daten** – Völker, Eimer, Belege, hinterlegte Dateien. Hier geht es um
/// den Zustand einer **frischen Installation**, und dazu gehören auch die
/// Einstellungen (Firmendaten sind Daten, aber Rechnungsnummern-Format,
/// Wärmeschrank-Dauern, Kartongrößen und der Stecker-Zugang sind
/// Einstellungen), die angepassten Verzeichnisse, die Fotos auf der Platte
/// und die abgelegten Fehlerberichte.
///
/// Was **nicht** gelöscht wird: die Datenbankdatei selbst. Die Tabellen
/// bleiben in ihrer Fassung stehen und werden geleert – eine gelöschte
/// Datei müsste beim nächsten Zugriff neu angelegt werden, und genau dort
/// liegen die Migrationen, die man beim Zurücksetzen nicht noch einmal
/// durchlaufen will.
class FactoryReset {
  final DatabaseService _db;
  final PersonalizationService _vorgaben;

  FactoryReset({DatabaseService? db, PersonalizationService? vorgaben})
      : _db = db ?? DatabaseService(),
        _vorgaben = vorgaben ?? PersonalizationService();

  /// Löscht alles und sät die Vorgaben neu.
  ///
  /// Die Reihenfolge ist Absicht: erst die Daten (die hängen an den
  /// Verzeichnissen), dann die Einstellungen, dann die Dateien auf der
  /// Platte. Zuletzt werden die Vorgaben neu gelesen – sonst stünde in der
  /// laufenden App noch die alte Liste im Speicher, obwohl die Tabelle
  /// längst leer ist.
  Future<void> run() async {
    // Zuerst die Weckzeiten, solange die Eimer noch dastehen, zu denen sie
    // gehören: `cancel` braucht die Kennung, und nachher ist sie nicht
    // mehr zu holen. Ohne das meldete sich der Wärmeschrank nach dem
    // Zurücksetzen noch für Eimer, die es nicht mehr gibt.
    await WarmerAlarms().cancelAll();
    // Und dieselbe Überlegung für die Reparaturtermine: Die Schäden sind
    // gleich weg, ihre Weckzeiten auf dem Gerät nicht.
    await RepairAlarms().cancelAll();

    await _db.clearAllData();

    final db = await _db.database;
    await db.delete('app_settings');
    await db.delete('catalog_entries');

    await PhotoStorage.deleteAll();
    await ReportStore.deleteAll();

    await _vorgaben.load();
    // Die Kürzel liegen auch im Speicher, nicht nur in der Tabelle.
    await PlaceShortService().load();
    // Und die Stichtag-Weckzeiten abnehmen: Die Stichtage standen in
    // `app_settings` und sind weg, die Weckzeiten auf dem Gerät nicht. Das
    // geht hier und nicht vorn, weil die Gänge im Katalog stehen und nicht
    // in der Datenbank – ihre Kennungen sind auch nachher noch da.
    await SeasonAlarms().reregister();
    FeedbackService.log('🧹 Test-App zurückgesetzt');
  }
}
