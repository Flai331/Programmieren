import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'absturz.dart';
import 'hintergrund.dart';
import 'protokoll.dart';
import 'seiten/einstellungen_seite.dart';
import 'seiten/quellen_seite.dart';
import 'seiten/schichten_seite.dart';
import 'seiten/zeitung_seite.dart';
import 'stand.dart';
import 'update.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Unerwartete Fehler ins Fehlerprotokoll schreiben
  final vorher = FlutterError.onError;
  FlutterError.onError = (d) {
    Protokoll.fehler('App', '${d.exceptionAsString()} – ${d.stack.toString().split('\n').take(3).join(' | ')}');
    vorher?.call(d);
  };
  PlatformDispatcher.instance.onError = (e, st) {
    Protokoll.fehler('App', '$e – ${st.toString().split('\n').take(3).join(' | ')}');
    return false;
  };
  // Ist die App zuletzt abgestürzt? Dann steht es jetzt im Fehlerprotokoll.
  await abstuerzePruefen();
  final stand = await AppStand.laden();
  await stand.vorschauEinlesen();
  try {
    await hintergrundStarten();
    await plane(stand);
  } catch (e) {
    debugPrint('MORGENPOST: Hintergrund nicht verfügbar: $e');
    await Protokoll.fehler('Hintergrund', 'Nicht verfügbar: $e');
  }
  runApp(MorgenpostApp(stand: stand));
}

class MorgenpostApp extends StatelessWidget {
  const MorgenpostApp({super.key, required this.stand, this.imTest = false});

  final AppStand stand;
  final bool imTest;

  @override
  Widget build(BuildContext context) {
    ThemeData thema(Brightness b) => ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3A3A3A), brightness: b),
          useMaterial3: true,
        );
    return MaterialApp(
      title: 'Morgenpost',
      debugShowCheckedModeBanner: false,
      theme: thema(Brightness.light),
      darkTheme: thema(Brightness.dark),
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Hauptseite(stand: stand, imTest: imTest),
    );
  }
}

class Hauptseite extends StatefulWidget {
  const Hauptseite({super.key, required this.stand, this.imTest = false});

  final AppStand stand;
  final bool imTest;

  @override
  State<Hauptseite> createState() => _HauptseiteState();
}

class _HauptseiteState extends State<Hauptseite> with WidgetsBindingObserver {
  int _seite = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.stand.addListener(_neuPlanen);
    if (!widget.imTest) Future.delayed(const Duration(seconds: 3), _updatePruefen);
  }

  // Beim Start still nach einer neuen App-Version schauen (einmal pro Start).
  Future<void> _updatePruefen() async {
    try {
      final installiert = await installierteVersion();
      final neu = await neuesteVersion();
      if (mounted && istNeuer(installiert, neu)) await frageNachUpdate(context, installiert, neu!);
    } catch (e) {
      debugPrint('MORGENPOST: Update-Prüfung fehlgeschlagen: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.stand.removeListener(_neuPlanen);
    super.dispose();
  }

  // Nach jeder Änderung (Schicht, Regel, …) den Hintergrundtermin neu setzen.
  void _neuPlanen() {
    if (widget.imTest) return;
    plane(widget.stand).catchError((Object e) => debugPrint('MORGENPOST: planen fehlgeschlagen: $e'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Wieder geöffnet: Ausgaben aus dem Hintergrund einlesen
    if (state == AppLifecycleState.resumed && !widget.imTest) widget.stand.neuLaden();
  }

  @override
  Widget build(BuildContext context) {
    final seiten = [
      ZeitungSeite(stand: widget.stand, automatisch: !widget.imTest),
      SchichtenSeite(stand: widget.stand),
      QuellenSeite(stand: widget.stand),
      EinstellungenSeite(stand: widget.stand),
    ];
    return Scaffold(
      body: IndexedStack(index: _seite, children: seiten),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _seite,
        onDestinationSelected: (i) => setState(() => _seite = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.newspaper_outlined), selectedIcon: Icon(Icons.newspaper), label: 'Zeitung'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Schichten'),
          NavigationDestination(icon: Icon(Icons.rss_feed_outlined), selectedIcon: Icon(Icons.rss_feed), label: 'Quellen'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Einstellungen'),
        ],
      ),
    );
  }
}
