import 'dart:ui';
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'app_theme.dart';
import 'build_info.dart';
import 'services/services.dart';
import 'screens/screens.dart';
import 'utils/feedback_service.dart';
import 'widgets/guided_test_band.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Schriftlizenz anmelden ───────────────────────────────────
  // Roboto liegt als Datei im Paket (siehe PdfFonts) und steht unter der
  // Apache-2.0-Lizenz. Die verlangt, dass der Lizenztext mitgeliefert wird;
  // damit steht er unter „Lizenzen" in den Einstellungen. Wird erst
  // gelesen, wenn jemand nachschaut.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString(PdfFonts.licenseAsset);
    yield LicenseEntryWithLineBreaks(const ['Roboto'], text);
  });

  // ── Fehler-Abfangen ──────────────────────────────────────────
  bool isIgnorable(String msg) =>
      msg.contains('NetworkManager') ||
      msg.contains('connectivity_plus');

  FlutterError.onError = (details) {
    final msg = details.exception.toString();
    if (isIgnorable(msg)) {
      FeedbackService.log('Ignoriert: $msg');
      return;
    }
    FeedbackService.logError(msg,
        context: 'FlutterError', stackTrace: details.stack);
    FeedbackService.showAutoErrorDialog();
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    final msg = error.toString();
    if (isIgnorable(msg)) {
      FeedbackService.log('Ignoriert: $msg');
      return true;
    }
    FeedbackService.logError(msg,
        context: 'AsyncError', stackTrace: stack);
    FeedbackService.showAutoErrorDialog();
    return true;
  };

  // ── Lokale SQLite-Datenbank initialisieren ───────────────────
  final dbService = DatabaseService();
  await dbService.database;
  FeedbackService.log('✓ Lokale Datenbank initialisiert');

  // ── Anpassbare Verzeichnisse laden ──────────────────────────
  // Muss vor runApp stehen: die Bildschirme fragen die Beschriftungen
  // synchron aus ihren build()-Methoden ab.
  await PersonalizationService().load();

  // ── Kürzel der Aufstellungsorte laden ───────────────────────
  // Aus demselben Grund vor runApp: Sie stehen im Namen jedes Volkes, und
  // der wird in build() gebildet.
  await PlaceShortService().load();

  // ── Wärmeschrank-Uhren neu anmelden ─────────────────────────
  // Ein Neustart des Handys löscht alle Weckzeiten; die Uhren selbst stehen
  // im Eimer-Verlauf. Also von dort wiederherstellen. Scheitert das, läuft
  // die App weiter – die Uhr am Eimer stimmt auch ohne Meldung.
  await WarmerAlarms().reregister();

  // ── Mahn-Weckzeiten neu setzen ──────────────────────────────
  // Aus demselben Grund: Die Rechnungen stehen in der Datenbank, die
  // Weckzeiten auf dem Gerät. Scheitert das, läuft die App weiter – die
  // überfälligen Rechnungen stehen auch ohne Meldung in der Liste.
  await DunningAlarms().reregister();

  // ── Stichtag-Weckzeiten neu setzen ──────────────────────────
  // Und aus einem zweiten Grund: Eine Weckzeit gilt für einen Zeitpunkt, der
  // Stichtag kommt jedes Jahr wieder. Nach der Meldung setzt der nächste
  // Start die des folgenden Jahres. Scheitert das, läuft die App weiter –
  // der Stichtag steht auch ohne Meldung im Gang.
  await SeasonAlarms().reregister();
  await RepairAlarms().reregister();

  final connectivityService = ConnectivityService();
  await connectivityService.initialize();
  FeedbackService.log('✓ Connectivity-Service initialisiert');

  // ── Widget auf dem Startbildschirm ──────────────────────────
  // Es kann die Datenbank nicht lesen, also legt die App die Zahlen ab:
  // jetzt und von hier an nach jeder Änderung an den Rechnungen. Scheitert
  // das, läuft die App weiter – im Widget steht dann der alte Stand.
  DatabaseService.onInvoicesChanged = () => HomeWidgetService.refresh();
  await HomeWidgetService.refresh(db: dbService);

  runApp(const MyApp());
}

/// Die Dienste, die der ganzen App zur Verfügung stehen.
///
/// Steht hier als eigene Liste, damit ein Test sie zweimal aufbauen und
/// wieder abbauen kann — genau daran fiel der Fehler auf, der unten
/// beschrieben ist.
List<SingleChildWidget> appProviders() => <SingleChildWidget>[
      // `.value`, nicht `create`: Der Dienst ist ein Singleton und wurde
      // in `main()` schon angelegt und gestartet. Mit `create` würde der
      // Provider ihn beim Abbau **entsorgen** — und weil es nur diesen
      // einen gibt, wirft danach jeder Zugriff auf ihn „was used after
      // being disposed". Bemerkt an drei Tests, die den Bildschirm „Mehr"
      // zweimal aufbauten.
      ChangeNotifierProvider<ConnectivityService>.value(
        value: ConnectivityService(),
      ),
    ];

class MyApp extends StatefulWidget {
  static final _repaintKey = GlobalKey();
  static final _navigatorKey = GlobalKey<NavigatorState>();

  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FeedbackService.setRepaintKey(MyApp._repaintKey);
      FeedbackService.setNavigatorKey(MyApp._navigatorKey);
      FeedbackService.log('✓ FeedbackService konfiguriert');
    });
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: MyApp._repaintKey,
      child: MultiProvider(
        providers: appProviders(),
        child: MaterialApp(
          navigatorKey: MyApp._navigatorKey,
          // Was Android im Fenster-Wechsler zeigt. Die Test-App soll
          // dort ihren eigenen Namen tragen, sonst sind zwei Fenster
          // nicht zu unterscheiden.
          title: kAppName,
          theme: BeeBrainTheme.hell(),
          darkTheme: BeeBrainTheme.dunkel(),
          themeMode: ThemeMode.dark,
          home: const MainNavigationScreen(),
          // Das Band des geführten Durchgangs steht unter der App,
          // nicht darüber: So wird die App kürzer, statt dass ihre
          // Leiste unten verschwindet. Läuft kein Durchgang, baut das
          // Band nichts und die App hat den ganzen Platz.
          builder: (_, kind) => Column(
            children: [
              Expanded(child: kind ?? const SizedBox.shrink()),
              GuidedTestBand(),
            ],
          ),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
  }
}
