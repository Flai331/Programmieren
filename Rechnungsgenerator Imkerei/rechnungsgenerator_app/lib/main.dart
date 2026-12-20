import 'dart:ui';
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:provider/provider.dart';
import 'build_info.dart';
import 'services/services.dart';
import 'screens/screens.dart';
import 'utils/feedback_service.dart';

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
        providers: [
          ChangeNotifierProvider<ConnectivityService>(
            create: (_) => ConnectivityService(),
          ),
        ],
        child: MaterialApp(
          navigatorKey: MyApp._navigatorKey,
          navigatorObservers: [FeedbackService.screenObserver],
          // Was Android im Fenster-Wechsler zeigt. Die Test-App soll
          // dort ihren eigenen Namen tragen, sonst sind zwei Fenster
          // nicht zu unterscheiden.
          title: kAppName,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFfda085),
              brightness: Brightness.light,
            ),
            appBarTheme: const AppBarTheme(
              elevation: 0,
              backgroundColor: Color(0xFFfda085),
              foregroundColor: Colors.white,
              centerTitle: false,
            ),
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Color(0xFFfda085),
              foregroundColor: Colors.white,
              elevation: 4,
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFfda085),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFfda085),
                side: const BorderSide(color: Color(0xFFfda085)),
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(
                  color: Color(0xFFfda085),
                  width: 2,
                ),
              ),
              labelStyle: const TextStyle(color: Color(0xFFfda085)),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
            ),
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Colors.white,
              selectedItemColor: Color(0xFFfda085),
              unselectedItemColor: Colors.grey,
              elevation: 8,
            ),
            cardTheme: CardThemeData(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            dividerTheme: const DividerThemeData(
              color: Colors.grey,
              thickness: 0.5,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: const ColorScheme(
              brightness: Brightness.dark,
              primary: Color(0xFFfda085),
              onPrimary: Color(0xFF1a0e08),
              primaryContainer: Color(0xFF2a1810),
              onPrimaryContainer: Color(0xFFfda085),
              secondary: Color(0xFFf6d365),
              onSecondary: Color(0xFF1a0e08),
              secondaryContainer: Color(0xFF2a2410),
              onSecondaryContainer: Color(0xFFf6d365),
              tertiary: Color(0xFF60a5fa),
              onTertiary: Color(0xFF0a1a2a),
              tertiaryContainer: Color(0xFF0a1a2a),
              onTertiaryContainer: Color(0xFF60a5fa),
              error: Color(0xFFff6b7a),
              onError: Color(0xFF1a0e08),
              errorContainer: Color(0xFF3a0f15),
              onErrorContainer: Color(0xFFff6b7a),
              surface: Color(0xFF18181c),
              onSurface: Color(0xFFf5f5f7),
              onSurfaceVariant: Color(0xFFc4c4cc),
              outline: Color(0x29ffffff),
              outlineVariant: Color(0x14ffffff),
              shadow: Color(0xFF000000),
              scrim: Color(0xFF000000),
              inverseSurface: Color(0xFFf5f5f7),
              onInverseSurface: Color(0xFF18181c),
              inversePrimary: Color(0xFFe07060),
              surfaceTint: Color(0x00000000),
            ),
            scaffoldBackgroundColor: const Color(0xFF111114),
            appBarTheme: const AppBarTheme(
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: Color(0xFF111114),
              foregroundColor: Color(0xFFf5f5f7),
              centerTitle: false,
              surfaceTintColor: Color(0x00000000),
            ),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: const Color(0xFF111114),
              surfaceTintColor: const Color(0x00000000),
              shadowColor: const Color(0x00000000),
              indicatorColor: const Color(0x33fda085),
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const TextStyle(
                    color: Color(0xFFfda085),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  );
                }
                return const TextStyle(
                  color: Color(0xFF8a8a94),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                );
              }),
              iconTheme: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const IconThemeData(color: Color(0xFFfda085));
                }
                return const IconThemeData(color: Color(0xFF8a8a94));
              }),
            ),
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Color(0xFFfda085),
              foregroundColor: Color(0xFF1a0e08),
              elevation: 0,
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFfda085),
                foregroundColor: const Color(0xFF1a0e08),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFfda085),
                side: const BorderSide(
                  color: Color(0x66fda085),
                  width: 1,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFfda085),
              ),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFF18181c),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0x29ffffff)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0x29ffffff)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: Color(0xFFfda085),
                  width: 1,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFff6b7a)),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: Color(0xFFff6b7a),
                  width: 1,
                ),
              ),
              labelStyle: const TextStyle(color: Color(0xFF8a8a94)),
              hintStyle: const TextStyle(color: Color(0xFF5a5a64)),
              floatingLabelStyle: const TextStyle(color: Color(0xFFfda085)),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
            cardTheme: CardThemeData(
              color: const Color(0xFF18181c),
              surfaceTintColor: const Color(0x00000000),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(
                  color: Color(0x14ffffff),
                  width: 1,
                ),
              ),
            ),
            dividerTheme: const DividerThemeData(
              color: Color(0x14ffffff),
              thickness: 0.5,
            ),
            chipTheme: ChipThemeData(
              backgroundColor: const Color(0xFF202024),
              side: const BorderSide(color: Color(0x1affffff)),
              labelStyle: const TextStyle(
                color: Color(0xFFc4c4cc),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            progressIndicatorTheme: const ProgressIndicatorThemeData(
              color: Color(0xFFfda085),
            ),
            snackBarTheme: SnackBarThemeData(
              backgroundColor: const Color(0xFF202024),
              contentTextStyle: const TextStyle(color: Color(0xFFf5f5f7)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: Color(0x14ffffff)),
              ),
              behavior: SnackBarBehavior.floating,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: const Color(0xFF18181c),
              surfaceTintColor: const Color(0x00000000),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0x14ffffff)),
              ),
            ),
            bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: Color(0xFF18181c),
              surfaceTintColor: Color(0x00000000),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
            ),
            listTileTheme: const ListTileThemeData(
              iconColor: Color(0xFF8a8a94),
              textColor: Color(0xFFf5f5f7),
            ),
            switchTheme: SwitchThemeData(
              thumbColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const Color(0xFF1a0e08);
                }
                return const Color(0xFF8a8a94);
              }),
              trackColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return const Color(0xFFfda085);
                }
                return const Color(0xFF2a2a30);
              }),
            ),
          ),
          themeMode: ThemeMode.dark,
          home: const MainNavigationScreen(),
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
  }
}
