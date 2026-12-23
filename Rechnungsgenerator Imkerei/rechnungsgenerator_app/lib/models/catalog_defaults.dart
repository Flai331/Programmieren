import 'booking_rule_model.dart';
import 'catalog_entry_model.dart';
import 'screen_registry.dart';
import 'hive_action_model.dart';
import 'hive_model.dart';
import 'honey_bucket_model.dart';
import 'stock_item_model.dart';
import 'stock_movement_model.dart';

/// Die Werkseinstellung jedes anpassbaren Verzeichnisses.
///
/// Eine Übersetzung der `static const`-Vorgaben aus den Modellen in
/// [CatalogEntry]-Zeilen: das, womit die App ausgeliefert wird, womit der
/// PersonalizationService die Tabelle sät, und worauf „Zurücksetzen"
/// zurückgeht.
///
/// Hier steht keine zweite Wahrheit, nur eine andere Form derselben – die
/// Werte kommen aus den Modellklassen, nicht noch einmal von Hand.
class CatalogDefaults {
  /// Die Werkseinträge eines Verzeichnisses, in ihrer Reihenfolge.
  static List<CatalogEntry> of(String catalog) => switch (catalog) {
        Catalogs.honeyState => _honigZustaende(),
        Catalogs.honeyCrystallization => _einfach(
            catalog,
            HoneyCrystallization.catalog,
            farbe: HoneyCrystallization.defaultColor,
          ),
        Catalogs.honeyVariety => _einfach(catalog, HoneyVarieties.catalog),
        Catalogs.honeyOrigin => _einfach(catalog, HoneyOrigins.catalog),
        Catalogs.stockCategory => _einfach(catalog, StockCategories.catalog),
        Catalogs.stockReason => _buchungsgruende(),
        Catalogs.hiveActionType => _einfach(catalog, HiveActionTypes.catalog),
        Catalogs.queenStep => _einfach(catalog, QueenSteps.catalog),
        // Stand bis Build 94 nicht hier: Die Ablegerarten wurden darum nie
        // gesät, und was der Imker an ihnen ändern wollte, hatte keine
        // Zeile, in die es hätte geschrieben werden können.
        Catalogs.nucleusKind => _einfach(catalog, NucleusKinds.catalog),
        Catalogs.hiveKind => _einfach(catalog, HiveKinds.catalog),
        Catalogs.screenGroup => _bildschirmGruppen(),
        Catalogs.screen => _bildschirme(),
        Catalogs.bookingAction => _einfach(catalog, BookingActions.catalog),
        _ => const [],
      };

  /// Alle Werkseinträge aller Verzeichnisse – für die Aussaat.
  static List<CatalogEntry> all() =>
      [for (final verzeichnis in Catalogs.seeded) ...of(verzeichnis)];

  /// Die Gruppen, in denen Bildschirme stehen.
  static List<CatalogEntry> _bildschirmGruppen() => [
        for (var i = 0; i < ScreenGroups.defaults.length; i++)
          CatalogEntry(
            catalog: Catalogs.screenGroup,
            key: ScreenGroups.defaults[i],
            label: ScreenGroups.defaultLabels[ScreenGroups.defaults[i]] ??
                ScreenGroups.defaults[i],
            sortOrder: i,
            builtIn: true,
          ),
      ];

  /// Jeder Bildschirm mit seinem Platz in der Werkseinstellung.
  ///
  /// Die Reihenfolge zählt innerhalb der Gruppe, nicht über alle hinweg –
  /// darum wird je Gruppe von vorn gezählt.
  static List<CatalogEntry> _bildschirme() {
    final zaehler = <String, int>{};
    return [
      for (final bildschirm in ScreenRegistry.all)
        CatalogEntry(
          catalog: Catalogs.screen,
          key: bildschirm.key,
          label: bildschirm.label,
          sortOrder: zaehler[bildschirm.group] =
              (zaehler[bildschirm.group] ?? -1) + 1,
          grouping: bildschirm.group,
          builtIn: true,
        ),
    ];
  }

  static List<CatalogEntry> _einfach(
    String name,
    SimpleCatalog quelle, {
    int? farbe,
  }) =>
      [
        for (var i = 0; i < quelle.defaultKeys.length; i++)
          CatalogEntry(
            catalog: name,
            key: quelle.defaultKeys[i],
            label: quelle.defaultLabels[quelle.defaultKeys[i]] ??
                quelle.defaultKeys[i],
            sortOrder: i,
            color: farbe,
            builtIn: true,
          ),
      ];

  static List<CatalogEntry> _honigZustaende() {
    final schritte = HoneyStates.defaultSteps;
    return [
      for (var i = 0; i < schritte.length; i++)
        CatalogEntry(
          catalog: Catalogs.honeyState,
          key: schritte[i],
          label: HoneyStates.defaultLabels[schritte[i]] ?? schritte[i],
          sortOrder: i,
          color: HoneyStates.defaultColors[schritte[i]],
          needsAttention:
              HoneyStates.defaultNeedsAttention.contains(schritte[i]),
          builtIn: true,
        ),
      // Neben der Kette: „leer" setzt der Dienst selbst, sobald der Eimer
      // leergeräumt ist; „nicht zum Abfüllen" und „Futter-/Backhonig" setzt
      // der Imker von Hand. Sie stehen hier, damit sie sich umbenennen
      // lassen, und ganz hinten, damit kein Ziehen in der Liste sie in die
      // Kette schiebt. Ihre Striche stehen ausdrücklich dabei – anders als
      // bei den Schritten, wo sie aus der Hakenzahl folgen.
      for (var i = 0; i < HoneyStates.defaultAside.length; i++)
        CatalogEntry(
          catalog: Catalogs.honeyState,
          key: HoneyStates.defaultAside[i],
          label: HoneyStates.defaultLabels[HoneyStates.defaultAside[i]] ??
              HoneyStates.defaultAside[i],
          sortOrder: schritte.length + i,
          color: HoneyStates.defaultColors[HoneyStates.defaultAside[i]],
          marks: HoneyStates.defaultMarks[HoneyStates.defaultAside[i]],
          needsAttention: false,
          builtIn: true,
        ),
    ];
  }

  static List<CatalogEntry> _buchungsgruende() => [
        for (var i = 0; i < StockReasons.defaultAll.length; i++)
          CatalogEntry(
            catalog: Catalogs.stockReason,
            key: StockReasons.defaultAll[i],
            label: StockReasons.defaultLabels[StockReasons.defaultAll[i]] ??
                StockReasons.defaultAll[i],
            sortOrder: i,
            direction:
                StockReasons.defaultDirections[StockReasons.defaultAll[i]],
            builtIn: true,
          ),
      ];
}
