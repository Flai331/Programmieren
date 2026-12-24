import 'package:flutter/material.dart';

import '../models/models.dart';
import 'screens.dart';

/// Was hinter jedem Schlüssel aus [ScreenRegistry] aufgeht.
///
/// Getrennt von der Liste selbst, weil die Liste auch dort gebraucht wird,
/// wo es keine Oberfläche gibt – beim Säen des Verzeichnisses etwa. Dass
/// beide Seiten vollständig zueinander passen, prüft
/// `test/services/screen_registry_test.dart`: ein Bildschirm ohne Bauplan
/// wäre ein Eintrag, der ins Leere führt, und ein Bauplan ohne Eintrag ein
/// Bildschirm, zu dem kein Weg führt.
class ScreenBuilders {
  ScreenBuilders._();

  static final Map<String, Widget Function(ScreenHost host)> all = {
    ScreenRegistry.start: (host) =>
        DashboardScreen(onNavigate: host.goToScreen),
    ScreenRegistry.hives: (_) => const BeeYearScreen(),
    ScreenRegistry.invoices: (host) => InvoiceListScreen(
          // Der Schlüssel erzwingt einen frischen Stand, wenn der
          // Startbildschirm einen anderen Filter anfordert.
          key: ValueKey('invoices-${host.invoiceFilter}'),
          initialFilter: host.invoiceFilter,
        ),
    'kunden': (_) => const AddressBookScreen(),
    'artikel': (_) => const ArticlesScreen(),
    'vorlagen': (_) => const TemplatesScreen(),
    'briefe': (_) => const LetterListScreen(),
    'statistik': (_) => const StatisticsScreen(),
    ScreenRegistry.more: (_) => const SettingsScreen(),
    'honiglager': (_) => const HoneyStockScreen(),
    'lager': (_) => const StockScreen(),
    'bestellungen': (_) => const OrdersScreen(),
    'einkaeufe': (_) => const PurchaseListScreen(),
    'futter': (_) => const SupplyScreen(),
    'erntebilanz': (_) => const HarvestScreen(),
    'orte': (_) => const PlacesScreen(),
    'staende': (_) => const ApiariesScreen(),
    'wanderbuch': (_) => const TravelLogScreen(),
    'bluehkalender': (_) => const BloomCalendarScreen(),
    'firmendaten': (_) => const CompanyScreen(),
    'absender': (_) => const SendersScreen(),
    'dateien': (_) => const FilesScreen(),
    'berichte': (_) => const ReportListScreen(),
    'scannen': (_) => const ScanScreen(),
    'lupe': (_) => const MagnifierScreen(),
    'aufkleber': (_) => const LabelMakerScreen(),
    'schild': (_) => const StlMakerScreen(),
    'verzeichnisse': (_) => const CatalogScreen(),
    'einlesen': (_) => const ImportScreen(),
    'sicherung': (_) => const BackupScreen(),
  };

  /// Den Bildschirm bauen. Null heißt: diesen Schlüssel gibt es nicht –
  /// etwa, weil die Datenbank aus einer neueren Fassung stammt.
  static Widget? build(String key, ScreenHost host) => all[key]?.call(host);
}
