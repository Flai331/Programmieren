import 'package:flutter/widgets.dart' show IconData;
import 'package:flutter/material.dart' show Icons;

import 'catalog_entry_model.dart';

/// Was ein Bildschirm zum Anzeigen braucht, das nur die Navigation weiß.
///
/// Die Rechnungsliste wird vom Startbildschirm mit einem Filter geöffnet
/// („die überfälligen"), und der Startbildschirm selbst muss weiterspringen
/// können. Beides hängt am Gastgeber, nicht am Bildschirm – darum steht es
/// hier und nicht in jedem Eintrag noch einmal.
abstract class ScreenHost {
  /// Zu einem anderen Bildschirm gehen. Steht er in der Leiste, wird
  /// umgeschaltet; sonst wird er geöffnet.
  void goToScreen(String key, {String? invoiceStatusFilter});

  /// Der zuletzt angeforderte Filter der Rechnungsliste.
  String get invoiceFilter;
}

/// Ein Bildschirm, zu dem man gehen kann.
class ScreenInfo {
  /// Der unveränderliche Schlüssel. Steht in der Datenbank.
  final String key;

  /// Der Name in der Werkseinstellung. Umbenannt wird im Verzeichnis.
  final String label;

  /// Die Kurzform für die Leiste unten, wo neun Namen nebeneinander
  /// stehen. Fehlt sie, wird [label] genommen.
  final String? shortLabel;

  final IconData icon;
  final IconData selectedIcon;

  /// Eine Zeile darunter in „Mehr". Leer heißt: keine.
  final String hint;

  /// Wo der Bildschirm in der Werkseinstellung steht.
  final String group;

  /// Lässt sich nicht aus der Leiste nehmen. Gilt für Start und Mehr:
  /// ohne sie käme man nirgends mehr hin.
  final bool fixedInBar;

  const ScreenInfo({
    required this.key,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.group,
    this.shortLabel,
    this.hint = '',
    this.fixedInBar = false,
  });

  /// Was in der Leiste unten steht.
  String get barLabel => shortLabel ?? label;
}

/// Die Plätze, an denen Bildschirme stehen können.
///
/// Es sind Schlüssel eines Verzeichnisses: umbenennen und umsortieren geht,
/// und wer will, legt eigene an. [bar] und [hidden] haben eine Bedeutung,
/// die der Code kennt – alle anderen sind einfach Überschriften in „Mehr".
class ScreenGroups {
  /// Die Leiste unten.
  static const String bar = 'leiste';

  /// Steht nirgends. Nicht gelöscht – der Bildschirm ist ja da.
  static const String hidden = 'ausgeblendet';

  static const String honeyStock = 'honig_lager';
  static const String bees = 'bienen';
  static const String paper = 'papier';
  static const String tools = 'werkzeug';

  /// Die Werkseinstellung, in dieser Reihenfolge.
  static const List<String> defaults = [
    bar,
    honeyStock,
    bees,
    paper,
    tools,
    hidden,
  ];

  static const Map<String, String> defaultLabels = {
    bar: 'Leiste unten',
    honeyStock: 'Honig und Lager',
    bees: 'Bienen',
    paper: 'Papier',
    tools: 'Werkzeug',
    hidden: 'Nicht anzeigen',
  };
}

/// Alle Bildschirme der App an einer Stelle.
///
/// Wer einen neuen baut, trägt ihn hier ein – dann steht er von selbst in
/// „Wo was steht", lässt sich in die Leiste ziehen und in „Mehr" finden.
/// Eine zweite Liste mit denselben Namen gibt es nicht.
class ScreenRegistry {
  /// Der Startbildschirm. Steht fest in der Leiste.
  static const String start = 'start';

  /// „Mehr". Steht fest in der Leiste: von dort kommt man überallhin.
  static const String more = 'mehr';

  /// Die Völker. Der Startbildschirm springt dorthin.
  static const String hives = 'voelker';

  /// Die Rechnungsliste. Der Startbildschirm springt dorthin, und nur hier
  /// zeigt die Leiste den Knopf „Neu".
  static const String invoices = 'rechnungen';

  static const List<ScreenInfo> all = [
    ScreenInfo(
      key: start,
      label: 'Start',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      group: ScreenGroups.bar,
      fixedInBar: true,
    ),
    ScreenInfo(
      key: hives,
      label: 'Völker',
      icon: Icons.hive_outlined,
      selectedIcon: Icons.hive,
      hint: 'Stockkarten, Saisonplan und was zu tun ist',
      group: ScreenGroups.bar,
    ),
    ScreenInfo(
      key: 'honiglager',
      label: 'Honiglager',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
      hint: 'Honig in Eimern mit Zustand und Lagerplatz. Was dazugekauft '
          'wird, kommt über die Einkäufe herein – mit Beleg, Preis und '
          'Vorsteuer.',
      group: ScreenGroups.bar,
    ),
    ScreenInfo(
      key: invoices,
      label: 'Rechnungen',
      shortLabel: 'Rechng.',
      icon: Icons.receipt_outlined,
      selectedIcon: Icons.receipt,
      hint: 'Rechnungen, Angebote und Belege',
      group: ScreenGroups.bar,
    ),
    ScreenInfo(
      key: 'kunden',
      label: 'Kunden',
      icon: Icons.contacts_outlined,
      selectedIcon: Icons.contacts,
      hint: 'Das Adressbuch',
      group: ScreenGroups.bar,
    ),
    ScreenInfo(
      key: more,
      label: 'Mehr',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      group: ScreenGroups.bar,
      fixedInBar: true,
    ),

    // ── Honig und Lager ───────────────────────────────────────────
    ScreenInfo(
      key: 'lager',
      label: 'Gläser und Material',
      shortLabel: 'Lager',
      icon: Icons.widgets_outlined,
      selectedIcon: Icons.widgets,
      hint: 'Gläser, Futter, Mittelwände und Behandlungsmittel mit '
          'Mindestbestand.',
      group: ScreenGroups.honeyStock,
    ),
    ScreenInfo(
      key: 'artikel',
      label: 'Artikel',
      icon: Icons.shopping_bag_outlined,
      selectedIcon: Icons.shopping_bag,
      hint: 'Was du verkaufst, mit Preis',
      group: ScreenGroups.honeyStock,
    ),
    ScreenInfo(
      key: 'bestellungen',
      label: 'Bestellungen',
      icon: Icons.shopping_basket_outlined,
      selectedIcon: Icons.shopping_basket,
      hint: 'Merkzettel: wer will was bis wann. Eine ausgelieferte '
          'Bestellung bleibt offen, bis eine Rechnung daraus wird.',
      group: ScreenGroups.honeyStock,
    ),
    ScreenInfo(
      key: 'einkaeufe',
      label: 'Einkäufe',
      icon: Icons.local_shipping_outlined,
      selectedIcon: Icons.local_shipping,
      hint: 'Lieferungen mit Beleg, Preis und Vorsteuer.',
      group: ScreenGroups.honeyStock,
    ),
    ScreenInfo(
      key: 'futter',
      label: 'Futter und Einkauf',
      shortLabel: 'Futter',
      icon: Icons.local_drink_outlined,
      selectedIcon: Icons.local_drink,
      hint: 'Was die Völker an Futter brauchen, und was davon noch '
          'fehlt – als Einkaufsliste.',
      group: ScreenGroups.honeyStock,
    ),
    ScreenInfo(
      key: 'erntebilanz',
      label: 'Erntebilanz',
      icon: Icons.scale_outlined,
      selectedIcon: Icons.scale,
      hint: 'Was jedes Volk und jeder Stand gebracht hat.',
      group: ScreenGroups.honeyStock,
    ),
    ScreenInfo(
      key: 'statistik',
      label: 'Statistiken',
      shortLabel: 'Stats',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart,
      hint: 'Jahreszahlen zu Honig, Geld und Völkern',
      group: ScreenGroups.honeyStock,
    ),

    // ── Bienen ────────────────────────────────────────────────────
    ScreenInfo(
      key: 'orte',
      label: 'Orte pflegen',
      shortLabel: 'Orte',
      icon: Icons.place_outlined,
      selectedIcon: Icons.place,
      hint: 'Wo etwas liegt („Keller Regal“) und wo gearbeitet wird '
          '(Wärmeschrank, Melitherm, Abfüllplatz). Ein Aufkleber auf einem '
          'Ort führt in den Ablauf, der dort ansteht.',
      group: ScreenGroups.bees,
    ),
    ScreenInfo(
      key: 'staende',
      label: 'Bienenstände pflegen',
      shortLabel: 'Stände',
      icon: Icons.landscape_outlined,
      selectedIcon: Icons.landscape,
      hint: 'Wo die Völker stehen: Adresse oder Koordinaten zum '
          'Hinfinden, wem das Land gehört und was abgesprochen ist.',
      group: ScreenGroups.bees,
    ),
    ScreenInfo(
      key: 'wanderbuch',
      label: 'Wanderbuch',
      icon: Icons.route_outlined,
      selectedIcon: Icons.route,
      hint: 'Jede Wanderung mit Datum und Strecke, zum Ausdrucken.',
      group: ScreenGroups.bees,
    ),
    ScreenInfo(
      key: 'bluehkalender',
      label: 'Blühkalender',
      icon: Icons.local_florist_outlined,
      selectedIcon: Icons.local_florist,
      hint: 'Wann welche Tracht an welchem Stand blüht. Die App bringt '
          'keine Blütezeiten mit – in deiner Lage blüht es anders als im '
          'Lehrbuch. Was du draußen siehst, berichtigt den Zeitraum über '
          'die Jahre.',
      group: ScreenGroups.bees,
    ),

    // ── Papier ────────────────────────────────────────────────────
    ScreenInfo(
      key: 'firmendaten',
      label: 'Firmendaten',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront,
      hint: 'Name, Anschrift, Steuernummer, Bankverbindung',
      group: ScreenGroups.paper,
    ),
    ScreenInfo(
      key: 'absender',
      label: 'Absenderanschriften',
      shortLabel: 'Absender',
      icon: Icons.markunread_mailbox_outlined,
      selectedIcon: Icons.markunread_mailbox,
      hint: 'Kommt ein Beleg von einer anderen Anschrift als dem Betrieb '
          '– ein zweiter Standort, ein Verein –, steht die hier und lässt '
          'sich an Rechnung und Brief auswählen. Konto und Steuernummer '
          'bleiben die des Betriebs.',
      group: ScreenGroups.paper,
    ),
    ScreenInfo(
      key: 'vorlagen',
      label: 'Vorlagen',
      icon: Icons.design_services_outlined,
      selectedIcon: Icons.design_services,
      hint: 'Wie Rechnung und Brief aussehen',
      group: ScreenGroups.paper,
    ),
    ScreenInfo(
      key: 'briefe',
      label: 'Briefe',
      icon: Icons.mail_outline,
      selectedIcon: Icons.mail,
      group: ScreenGroups.paper,
    ),
    ScreenInfo(
      key: 'dateien',
      label: 'Dateien',
      icon: Icons.folder_outlined,
      selectedIcon: Icons.folder,
      hint: 'Druckvorlagen, Bescheinigungen und was sonst aufbewahrt '
          'werden soll – in Mappen, zum Ansehen und Drucken. Die Datei '
          'wird kopiert; das Original bleibt, wo es ist.',
      group: ScreenGroups.paper,
    ),
    ScreenInfo(
      key: 'berichte',
      label: 'Abgelegte Berichte',
      shortLabel: 'Berichte',
      icon: Icons.bug_report_outlined,
      selectedIcon: Icons.bug_report,
      hint: 'Gemeldete Fehler liegen auf dem Gerät und lassen sich von '
          'hier aus erneut senden, teilen oder kopieren.',
      group: ScreenGroups.paper,
    ),

    // ── Werkzeug ──────────────────────────────────────────────────
    ScreenInfo(
      key: 'scannen',
      label: 'Scannen',
      icon: Icons.qr_code_scanner,
      selectedIcon: Icons.qr_code_scanner,
      hint: 'Einen QR-Code fotografieren oder einen Chip anlegen – die '
          'App geht dann zu dem, was dahintersteckt: Volk, Eimer oder Ort. '
          'Derselbe Knopf steht auf dem Startbildschirm.',
      group: ScreenGroups.tools,
    ),
    ScreenInfo(
      key: 'lupe',
      label: 'Lupe',
      icon: Icons.search,
      selectedIcon: Icons.search,
      hint: 'Mit der Handykamera etwas Kleines groß ansehen – eine Milbe '
          'auf der Windel, ein Stift in der Zelle. Zoom, Fokus '
          'festhalten, Bild einfrieren. Es wird nichts gespeichert.',
      group: ScreenGroups.tools,
    ),
    ScreenInfo(
      key: 'aufkleber',
      label: 'Aufkleber machen',
      shortLabel: 'Aufkleber',
      icon: Icons.label_outline,
      selectedIcon: Icons.label,
      hint: 'Noch kein Aufkleber am Wärmeschrank? Hier entsteht einer – '
          'Name, was dort getan wird, drucken.',
      group: ScreenGroups.tools,
    ),
    ScreenInfo(
      key: 'schild',
      label: 'Schild drucken (3D)',
      shortLabel: 'Schild',
      icon: Icons.view_in_ar_outlined,
      selectedIcon: Icons.view_in_ar,
      hint: 'Hält Papier nicht lange genug – am Stand, am Eimer im '
          'Kühlraum? Dann ein Schild zum 3D-Drucken.',
      group: ScreenGroups.tools,
    ),
    ScreenInfo(
      key: 'verzeichnisse',
      label: 'Auswahllisten anpassen',
      shortLabel: 'Listen',
      icon: Icons.list_alt_outlined,
      selectedIcon: Icons.list_alt,
      hint: 'Was die App zur Auswahl stellt: Zustände am Eimer, '
          'Honigsorten, Lager-Kategorien, Buchungsgründe und Maßnahmen am '
          'Volk. Beschriftungen, Reihenfolge und Farben sind deine.',
      group: ScreenGroups.tools,
    ),
    ScreenInfo(
      key: 'einlesen',
      label: 'Daten aus dem Rechnungsgenerator',
      shortLabel: 'Einlesen',
      icon: Icons.file_download_outlined,
      selectedIcon: Icons.file_download,
      hint: 'Kunden und Vorlagen aus der alten App übernehmen.',
      group: ScreenGroups.tools,
    ),
    ScreenInfo(
      key: 'sicherung',
      label: 'Sichern und zurücklesen',
      shortLabel: 'Sicherung',
      icon: Icons.backup_outlined,
      selectedIcon: Icons.backup,
      hint: 'Alles in eine Datei und wieder zurück. Steht neben dem '
          'Übernehmen, nicht neben dem Löschen.',
      group: ScreenGroups.tools,
    ),
  ];

  /// Nachschlagen. Null heißt: Der Schlüssel steht in der Datenbank, aber
  /// die App kennt ihn nicht mehr – etwa nach einem Rückschritt auf eine
  /// ältere Fassung.
  static ScreenInfo? of(String key) {
    for (final eintrag in all) {
      if (eintrag.key == key) return eintrag;
    }
    return null;
  }

  /// Die Schlüssel, die sich nicht aus der Leiste nehmen lassen.
  static List<String> get fixedInBar =>
      all.where((e) => e.fixedInBar).map((e) => e.key).toList();

  /// Wie viele Reiter die Leiste unten höchstens trägt.
  ///
  /// Mehr als neun Namen stehen nicht nebeneinander, ohne sich zu
  /// überlagern – der zehnte wäre ein Versprechen, das die Leiste nicht
  /// hält.
  static const int maxInBar = 9;
}

/// Wo die Bildschirme stehen – so, wie der Imker es eingerichtet hat.
///
/// Dieselbe Bauart wie bei den Honigsorten: Beim Start wird das Verzeichnis
/// gelesen und hierher geschoben, danach wird synchron geantwortet, weil
/// `build()`-Methoden nicht warten können.
///
/// Gespeichert wird nur, was er geändert hat; was die App kennt und im
/// Verzeichnis (noch) nicht steht, hängt an seinem Werksplatz hinten an.
/// So verschwindet ein neuer Bildschirm nach einem Update nicht, nur weil
/// die Datenbank ihn noch nicht kennt.
class ScreenPlaces {
  ScreenPlaces._();

  static List<CatalogEntry> _gruppen = const [];
  static Map<String, CatalogEntry> _bildschirme = const {};

  /// Das gelesene Verzeichnis übernehmen.
  static void apply(
    List<CatalogEntry> gruppen,
    List<CatalogEntry> bildschirme,
  ) {
    _gruppen = [...gruppen]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    _bildschirme = {for (final e in bildschirme) e.key: e};
  }

  static void useDefaults() {
    _gruppen = const [];
    _bildschirme = const {};
  }

  /// Die Gruppen in ihrer Reihenfolge. Ohne gespeicherte: die
  /// Werkseinstellung.
  static List<String> get groups => _gruppen.isEmpty
      ? ScreenGroups.defaults
      : _gruppen.where((e) => !e.archived).map((e) => e.key).toList();

  /// Die Überschrift einer Gruppe.
  static String labelOfGroup(String key) {
    for (final gruppe in _gruppen) {
      if (gruppe.key == key) return gruppe.label;
    }
    return ScreenGroups.defaultLabels[key] ?? key;
  }

  /// Wie ein Bildschirm heißt – umbenannt oder ab Werk.
  static String labelOf(String key) =>
      _bildschirme[key]?.label ?? ScreenRegistry.of(key)?.label ?? key;

  /// Wie ein Bildschirm in der Leiste unten heißt.
  ///
  /// Dort stehen bis zu neun Namen nebeneinander, darum gibt es Kurzformen
  /// („Rechng." statt „Rechnungen"). Hat der Imker selbst einen Namen
  /// vergeben, gilt seiner: Er hat ihn für diese Leiste ausgesucht, und ihn
  /// gegen eine Kurzform aus der Werkseinstellung zu tauschen hieße, ihn zu
  /// übergehen. Die Vorschau in „Wo was steht" fragt dieselbe Regel – sonst
  /// stünde dort ein anderer Name als danach unten im Bild.
  static String barLabelOf(String key) {
    final bildschirm = ScreenRegistry.of(key);
    final name = labelOf(key);
    if (bildschirm == null) return name;
    return name == bildschirm.label ? bildschirm.barLabel : name;
  }

  /// Wo ein Bildschirm steht.
  static String groupOf(String key) =>
      _bildschirme[key]?.grouping ??
      ScreenRegistry.of(key)?.group ??
      ScreenGroups.hidden;

  /// Die Bildschirme einer Gruppe, in ihrer Reihenfolge.
  ///
  /// Nur Schlüssel, die die App auch bauen kann: Steht in der Datenbank
  /// einer aus einer neueren Fassung, führte sein Name in „Mehr" ins Leere.
  static List<String> inGroup(String group) {
    final drin = <String>[];
    for (final bildschirm in ScreenRegistry.all) {
      if (groupOf(bildschirm.key) == group) drin.add(bildschirm.key);
    }
    drin.sort((a, b) => _reihe(a).compareTo(_reihe(b)));
    return drin;
  }

  static int _reihe(String key) =>
      _bildschirme[key]?.sortOrder ??
      // Was im Verzeichnis fehlt, hängt hinten an – aber in der
      // Reihenfolge der Werkseinstellung, nicht wahllos.
      1000 + ScreenRegistry.all.indexWhere((e) => e.key == key);

  /// Die Leiste unten.
  ///
  /// Start steht immer vorn und Mehr immer hinten: Ohne sie käme man aus
  /// einem Bildschirm nicht mehr heraus, und das wäre keine Einstellung
  /// mehr, sondern eine Falle. Mehr als [ScreenRegistry.maxInBar] passen
  /// nicht nebeneinander; was darüber hinausgeht, bleibt über „Mehr"
  /// erreichbar.
  static List<String> get bar {
    final mitte = inGroup(ScreenGroups.bar)
        .where((k) => k != ScreenRegistry.start && k != ScreenRegistry.more)
        .toList();
    final platz = ScreenRegistry.maxInBar - 2;
    return [
      ScreenRegistry.start,
      ...mitte.take(platz < 0 ? 0 : platz),
      ScreenRegistry.more,
    ];
  }
}
