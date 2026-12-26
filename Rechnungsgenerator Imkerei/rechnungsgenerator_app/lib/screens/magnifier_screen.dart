import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../services/lens_info_service.dart';
import '../services/personalization_service.dart';

/// Die Lupe: mit der Handykamera etwas Kleines groß ansehen.
///
/// Gedacht für das, was man im Stand nicht erkennt — eine Milbe auf der
/// Windel, ein Stift in der Zelle, ein Flügel, der nicht stimmt. Der
/// Bildschirm **speichert nichts**: hinsehen, einfrieren, zumachen. Was
/// dokumentiert werden soll, geht weiter über das Foto an der Maßnahme.
///
/// **Was diese Lupe nicht kann, und warum kein Knopf etwas anderes
/// verspricht:** `availableCameras()` liefert auf Android nur die
/// Kamera-Kennung, die Blickrichtung und die Sensordrehung; Brennweite und
/// Naheinstellgrenze gibt das Flutter-Paket nicht heraus. Die liest
/// [LensInfoService] direkt von Android (Camera2, `LensInfo.kt`). Liefert
/// das Gerät für eine Linse keine Zahl, bleibt sie ohne Zahl – geraten wird
/// nicht.
///
/// Hat das Handy mehrere Rückkameras, stehen sie **zur Wahl**: mit ihrer
/// Naheinstellgrenze, wenn Android eine nennt, sonst nur mit ihrer Stelle.
/// Die Linse mit der kleinsten gemessenen Grenze heißt „Makro“. Der Imker
/// probiert einmal durch, welche am Ende wirklich scharf wird, und die App
/// **merkt sich seine Wahl** ([AppTexts.magnifierCamera]).
class MagnifierScreen extends StatefulWidget {
  const MagnifierScreen({super.key});

  /// Test-Naht: welche Kameras es gibt. Leere Liste heißt „keine da“.
  @visibleForTesting
  static Future<List<CameraDescription>> Function()? kamerasOverride;

  /// Test-Naht: was das **Starten** einer Kamera ergibt — `null` für
  /// „läuft“, sonst der Fehlercode, den Android gemeldet hat.
  ///
  /// Ersetzt das Starten, nicht die Kamera: Mit dieser Naht gibt es kein
  /// Bild, nur die Oberfläche darüber. Prüfbar sind damit die Absagen,
  /// die Linsenwahl und die Hinweiszeile. Ob das Bild am Ende scharf
  /// wird, sagt ausschließlich das Gerät.
  @visibleForTesting
  static Future<String?> Function()? startOverride;

  /// Test-Naht: der Zoombereich, den das Gerät meldet.
  ///
  /// Ohne laufende Kamera gibt es keinen — und ein Schieber ohne Bereich
  /// wäre nicht prüfbar.
  @visibleForTesting
  static Future<({double min, double max})> Function()? zoomBereichOverride;

  /// Die Beschriftung einer Linse im Wahlfeld. Rein, und darum prüfbar.
  ///
  /// Eine Zahl steht nur da, wenn Android sie geliefert hat. Sonst bleibt
  /// es bei „Linse N“ — N ist die Stelle in der Liste, damit die Nummern
  /// nicht springen, wenn eine Linse keine Zahl hat.
  @visibleForTesting
  static String linseText(int stelle, LensInfo? info, {required bool makro}) {
    final nahe = info?.naheCm;
    if (nahe == null) return 'Linse ${stelle + 1}';
    final cm = nahe.round();
    return makro ? 'Makro ($cm cm)' : '$cm cm';
  }

  /// Welche Linse Makro heißt: die mit der kleinsten **gemessenen**
  /// Naheinstellgrenze. Gleichstand entscheidet die erste. Liegt von keiner
  /// Linse eine Zahl vor, gibt es kein Makro — dann wird nichts geraten.
  @visibleForTesting
  static int? makroStelle(
      List<CameraDescription> kameras, Map<String, LensInfo> info) {
    int? beste;
    double? bestNahe;
    for (var i = 0; i < kameras.length; i++) {
      final nahe = info[kameras[i].name]?.naheCm;
      if (nahe == null) continue;
      if (bestNahe == null || nahe < bestNahe) {
        beste = i;
        bestNahe = nahe;
      }
    }
    return beste;
  }

  /// Der Satz unter dem Wahlfeld. Rein, und darum prüfbar.
  ///
  /// Weiß die App von keiner Linse etwas, bleibt es bei dem Satz wie
  /// bisher. Sonst sagt er, was die Zahlen bedeuten — und dass eine Linse
  /// ohne Zahl festen Fokus hat **oder** das Gerät ihre Grenze nicht
  /// verrät. Mehr behauptet er nicht: Ein fehlender Wert ist kein
  /// Beweis für Fixfokus.
  @visibleForTesting
  static String linsenHinweis({required bool etwasBekannt}) => etwasBekannt
      ? 'Die Zahl ist die nächste Entfernung, auf die diese Linse scharf '
          'stellt. Ohne Zahl hat eine Linse festen Fokus, oder Android '
          'verrät ihre Grenze nicht. Die App merkt sich deine Wahl.'
      : 'Welche Linse am nächsten scharf wird, sagt Android nicht – '
          'probier einmal durch. Die App merkt sich deine.';

  /// Der Satz zu einer Absage. Rein, und darum prüfbar.
  ///
  /// Jede Absage bekommt ihren eigenen Satz **mit dem Weg, der dann noch
  /// geht**. Wortgleich mit dem Sucher wäre falsch: Dort steht „Foto oder
  /// NFC geht weiter", hier gibt es nichts zu scannen.
  @visibleForTesting
  static String absageText(String? code) => switch (code) {
        keineKamera => 'Dieses Gerät hat keine Kamera. Ohne sie gibt es '
            'keine Lupe.',
        'CameraAccessDenied' ||
        'CameraAccessDeniedWithoutPrompt' ||
        'CameraAccessRestricted' =>
          'Die App darf nicht an die Kamera. In den Android-Einstellungen '
              'unter „Apps › BeeBrain › Berechtigungen“ freigeben, dann '
              'nochmal.',
        'CameraPermissionsRequestOngoing' =>
          'Android fragt gerade noch nach der Kamera. Antworten, dann '
              'nochmal.',
        'cameraNotFound' => 'Die Kamera wurde nicht gefunden. Vielleicht '
            'hält sie gerade eine andere App — die schließen und nochmal.',
        _ => 'Die Kamera lässt sich nicht starten.',
      };

  /// Der eigene Code für „gar keine Kamera im Gerät“. Keiner von Android:
  /// Dort kommt keine Ausnahme, sondern eine leere Liste.
  static const String keineKamera = 'keineKamera';

  /// Die Beschriftung des Fokus-Knopfs. Rein, und darum prüfbar.
  ///
  /// Der Knopf sagt, **was er tut**, nicht, wie es gerade steht: Ist der
  /// Fokus festgehalten, gibt ihn „Fokus frei“ wieder frei.
  @visibleForTesting
  static String fokusText(bool gesperrt) =>
      gesperrt ? 'Fokus frei' : 'Fokus halten';

  /// Die Beschriftung des Knopfs fürs Anhalten. Rein, und darum prüfbar.
  @visibleForTesting
  static String bildText(bool eingefroren) =>
      eingefroren ? 'Weiter' : 'Einfrieren';

  /// Die Hinweiszeile zum Fokus. Rein, und darum prüfbar.
  ///
  /// Wird der Fokus wieder freigegeben, muss der Satz **weg**. Sonst
  /// stünde „Fokus festgehalten“ über einem Bild, das längst wieder
  /// nachführt — ein Satz, der nicht stimmt.
  @visibleForTesting
  static String? fokusHinweis(bool gesperrt) =>
      gesperrt ? 'Fokus festgehalten' : null;

  /// Die Hinweiszeile zum angehaltenen Bild. Rein, und darum prüfbar.
  ///
  /// Läuft das Bild wieder, muss der Satz weg — aus demselben Grund.
  @visibleForTesting
  static String? bildHinweis(bool eingefroren) =>
      eingefroren ? 'Bild steht still' : null;

  @override
  State<MagnifierScreen> createState() => MagnifierScreenState();
}

enum _Stand { startet, laeuft, absage }

class MagnifierScreenState extends State<MagnifierScreen>
    with WidgetsBindingObserver {
  static const Color _peach = Color(0xFFfda085);
  static const Color _muted = Color(0xFF8a8a94);

  CameraController? _steuerung;
  _Stand _stand = _Stand.startet;
  String? _absage;

  /// Die rückwärtigen Kameras, unter denen gewählt werden kann.
  List<CameraDescription> _kameras = const [];
  CameraDescription? _kamera;

  /// Was Android zu den Linsen weiß, nach Kennung. Leer heißt: nichts.
  Map<String, LensInfo> _linsen = const {};

  double _zoom = 1;
  double _zoomMin = 1;
  double _zoomMax = 1;

  /// Ob das Licht an sein **soll** – nicht, ob es gerade brennt.
  ///
  /// Der Unterschied zählt beim Linsenwechsel: Dabei wird die Kamera neu
  /// aufgebaut, und eine neue Steuerung fängt mit ausgeschaltetem Licht
  /// an. Wer die Lampe angelassen hat, will sie danach wiederhaben und
  /// nicht im Dunkeln stehen.
  bool _licht = false;
  bool _lichtGeht = true;
  bool _gesperrt = false;
  bool _eingefroren = false;
  String? _hinweis;

  /// Läuft gerade ein Auf- oder Abbau der Kamera?
  ///
  /// Ohne diese Sperre könnten sich zwei Aufbauten überholen – etwa, wenn
  /// Android die App zurückholt, während noch auf eine andere Linse
  /// umgeschaltet wird. Am Ende liefe dann eine Steuerung, auf die
  /// niemand mehr zeigt.
  bool _baut = false;


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _starten();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _beenden();
    super.dispose();
  }

  /// Android nimmt einer App im Hintergrund die Kamera.
  ///
  /// Eine Steuerung, die darauf nicht reagiert, kommt als **schwarzes
  /// Bild** zurück — ohne Fehlermeldung. Darum wird beim Wegschalten
  /// abgebaut und beim Zurückkommen neu aufgebaut.
  ///
  /// Dabei geht der Bildschirm zurück auf „startet“. Sonst stünde die
  /// Lupe mit ihren Knöpfen noch da, während hinter dem schwarzen Bild
  /// keine Kamera mehr hängt — ein Knopf, der nichts mehr bewirkt.
  @override
  void didChangeAppLifecycleState(AppLifecycleState zustand) {
    switch (zustand) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (_stand == _Stand.laeuft && mounted) {
          setState(() {
            _stand = _Stand.startet;
            _eingefroren = false;
          });
        }
        _beenden();
      case AppLifecycleState.resumed:
        if (_stand != _Stand.absage && _steuerung == null) _starten();
    }
  }

  /// Die rückwärtigen Kameras holen – und die, mit der angefangen wird.
  ///
  /// Gemerkt wird die **Kennung**, nicht die Stelle in der Liste: Android
  /// darf die Reihenfolge ändern, die Kennung bleibt. Steht die gemerkte
  /// nicht mehr da, wird die erste genommen, ohne Meldung — eine Kamera,
  /// die das Gerät nicht mehr hat, ist keine Nachricht wert.
  Future<void> _kamerasHolen() async {
    final naht = MagnifierScreen.kamerasOverride;
    final alle = naht != null ? await naht() : await availableCameras();
    final hinten = alle
        .where((k) => k.lensDirection == CameraLensDirection.back)
        .toList(growable: false);
    // Keine rückwärtige: Dann lieber die, die da ist, als gar keine Lupe.
    _kameras = hinten.isNotEmpty ? hinten : alle;
    if (_kameras.isEmpty) return;
    _linsen = await LensInfoService.holen();

    final gemerkt =
        PersonalizationService().text(AppTexts.magnifierCamera, '');
    _kamera = _kameras.firstWhere(
      (k) => k.name == gemerkt,
      orElse: () => _kameras.first,
    );
  }

  Future<void> _starten() async {
    if (_baut) return;
    _baut = true;
    try {
      if (_kameras.isEmpty) await _kamerasHolen();
      if (!mounted) return;
      final kamera = _kamera;
      if (kamera == null) {
        setState(() {
          _stand = _Stand.absage;
          _absage = MagnifierScreen.keineKamera;
        });
        return;
      }

      final naht = MagnifierScreen.startOverride;
      if (naht != null) {
        final fehler = await naht();
        if (!mounted) return;
        if (fehler == null) await _zoomBereichHolen();
        if (!mounted) return;
        setState(() {
          _stand = fehler == null ? _Stand.laeuft : _Stand.absage;
          _absage = fehler;
        });
        return;
      }

      final steuerung = CameraController(
        kamera,
        // Hoch und nicht max: Die Lupe zeigt das Bild auf einem
        // Handybildschirm. Mehr Punkte kosten Wärme und bringen hier
        // nichts.
        ResolutionPreset.high,
        enableAudio: false,
      );
      await steuerung.initialize();
      if (!mounted) {
        await steuerung.dispose();
        return;
      }
      _steuerung = steuerung;
      await _zoomBereichHolen();
      await _lichtNachziehen();
      if (!mounted) return;
      setState(() => _stand = _Stand.laeuft);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _stand = _Stand.absage;
        _absage = e.code;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stand = _Stand.absage;
        _absage = null; // der allgemeine Satz
      });
    } finally {
      _baut = false;
    }
  }

  /// Die Lampe wieder anmachen, wenn sie an sein soll.
  ///
  /// Eine frisch aufgebaute Steuerung fängt dunkel an. Beim Wechsel auf
  /// eine andere Linse – und wenn Android die App zurückholt – soll das
  /// Licht weiterbrennen, wenn es vorher brannte. Wer mit der Lupe in
  /// einer Beute steht, hat keine dritte Hand für einen Knopf.
  Future<void> _lichtNachziehen() async {
    if (!_licht) return;
    try {
      await _steuerung?.setFlashMode(FlashMode.torch);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _licht = false;
        _lichtGeht = false;
        _hinweis = 'Dieses Gerät hat kein Licht';
      });
    }
  }

  /// Den Zoombereich erfragen, den **dieses** Gerät meldet.
  ///
  /// Nicht geraten und nicht fest eingetragen: Ein Schieber, der bis 10
  /// geht, während das Gerät bei 4 aufhört, führt ins Leere. Meldet das
  /// Gerät keinen Bereich, bleibt es bei 1 bis 1 — dann steht kein
  /// Schieber da.
  ///
  /// Der Anfangswert wird **auch gesetzt** und nicht nur angezeigt. Sonst
  /// stünde bei einem Gerät, dessen Bereich unter 1 anfängt, „0.6×“ am
  /// Schieber, während die Kamera auf 1× steht — eine Zahl, die lügt.
  Future<void> _zoomBereichHolen() async {
    try {
      final naht = MagnifierScreen.zoomBereichOverride;
      final (:min, :max) = naht != null
          ? await naht()
          : (
              min: await _steuerung!.getMinZoomLevel(),
              max: await _steuerung!.getMaxZoomLevel(),
            );
      if (!mounted) return;
      setState(() {
        _zoomMin = min;
        _zoomMax = max;
        _zoom = min;
      });
      await _steuerung?.setZoomLevel(min);
    } catch (_) {
      // Kein Bereich heißt: kein Schieber. Kein Grund für eine Meldung —
      // die Lupe selbst geht ja.
    }
  }

  Future<void> _beenden() async {
    final steuerung = _steuerung;
    _steuerung = null;
    if (steuerung == null) return;
    try {
      await steuerung.dispose();
    } catch (_) {
      // Beim Abbauen ist ein Fehler nichts, was man dem Imker sagen
      // müsste: Der Bildschirm ist ohnehin weg.
    }
  }

  /// Die Hinweiszeile setzen — nur, wenn sie sich ändert.
  void _sage(String? text) {
    if (_hinweis == text || !mounted) return;
    setState(() => _hinweis = text);
  }

  Future<void> _zoomSetzen(double wert) async {
    final steuerung = _steuerung;
    if (steuerung == null) return;
    setState(() => _zoom = wert);
    try {
      await steuerung.setZoomLevel(wert);
    } catch (_) {
      _sage('Dieses Gerät nimmt den Zoom nicht an');
    }
  }

  /// Die Lampe an- oder ausschalten.
  ///
  /// `FlashMode.torch` ist die Dauerlampe und kein Blitz: Sie bleibt an,
  /// bis sie wieder ausgeschaltet wird — über einen Linsenwechsel hinweg
  /// und auch, wenn die App zwischendurch im Hintergrund war
  /// (siehe [_lichtNachziehen]).
  Future<void> _lichtUm() async {
    final steuerung = _steuerung;
    if (steuerung == null) return;
    final neu = !_licht;
    try {
      await steuerung.setFlashMode(neu ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() => _licht = neu);
    } catch (_) {
      if (!mounted) return;
      // Nicht angezeigt und tot ist zweierlei: Der Knopf verschwindet,
      // und einmal steht da, warum.
      setState(() {
        _lichtGeht = false;
        _hinweis = 'Dieses Gerät hat kein Licht';
      });
    }
  }

  /// Den Fokus festhalten oder wieder freigeben.
  ///
  /// Aus der Nähe sucht die Kamera dauernd neu — das Bild pumpt, und
  /// genau in dem Augenblick, in dem man hinsieht, ist es unscharf. Wer
  /// einmal scharf hat, hält es hiermit fest.
  Future<void> _sperrenUm() async {
    final steuerung = _steuerung;
    if (steuerung == null) return;
    final neu = !_gesperrt;
    try {
      await steuerung.setFocusMode(neu ? FocusMode.locked : FocusMode.auto);
      if (!mounted) return;
      setState(() {
        _gesperrt = neu;
        _hinweis = MagnifierScreen.fokusHinweis(neu);
      });
    } catch (_) {
      _sage('Dieses Gerät lässt den Fokus nicht festhalten');
    }
  }

  /// Antippen stellt an dieser Stelle scharf.
  ///
  /// Die Stelle kommt als Anteil der Vorschau (0 bis 1) — so will es
  /// `setFocusPoint`. Ein gesperrter Fokus wird dabei gelöst: Wer
  /// woanders hintippt, will dort scharf haben und nicht die alte Stelle
  /// behalten.
  Future<void> _scharfAuf(Offset anteil, Size flaeche) async {
    final steuerung = _steuerung;
    if (steuerung == null) return;
    final punkt = Offset(
      (anteil.dx / flaeche.width).clamp(0.0, 1.0),
      (anteil.dy / flaeche.height).clamp(0.0, 1.0),
    );
    try {
      if (_gesperrt) {
        await steuerung.setFocusMode(FocusMode.auto);
        if (mounted) setState(() => _gesperrt = false);
      }
      await steuerung.setFocusPoint(punkt);
      await steuerung.setExposurePoint(punkt);
      _sage('Scharf gestellt');
    } catch (_) {
      _sage('Dieses Gerät stellt nicht auf eine Stelle scharf');
    }
  }

  /// Das Bild anhalten oder weiterlaufen lassen.
  ///
  /// Eine Milbe sitzt nicht still, und die Hand auch nicht. Angehalten
  /// lässt sich in Ruhe hinsehen.
  Future<void> _einfrierenUm() async {
    final steuerung = _steuerung;
    if (steuerung == null) return;
    final neu = !_eingefroren;
    try {
      if (neu) {
        await steuerung.pausePreview();
      } else {
        await steuerung.resumePreview();
      }
      if (!mounted) return;
      setState(() {
        _eingefroren = neu;
        _hinweis = MagnifierScreen.bildHinweis(neu);
      });
    } catch (_) {
      _sage('Dieses Gerät hält das Bild nicht an');
    }
  }

  /// Auf eine andere Linse umschalten – und sie sich merken.
  ///
  /// Zurückgesetzt wird, was an der alten Kamera hing: der festgehaltene
  /// Fokus und das angehaltene Bild. Das Licht **nicht** – es soll
  /// weiterbrennen, wenn es brannte (siehe [_lichtNachziehen]). Ob die
  /// neue Linse überhaupt eine Lampe hat, zeigt sich erst dort.
  Future<void> _linseWaehlen(CameraDescription kamera) async {
    if (kamera.name == _kamera?.name || _baut) return;
    await _beenden();
    if (!mounted) return;
    setState(() {
      _kamera = kamera;
      _stand = _Stand.startet;
      _lichtGeht = true;
      _gesperrt = false;
      _eingefroren = false;
      _hinweis = null;
    });
    await PersonalizationService()
        .setText(AppTexts.magnifierCamera, kamera.name);
    await _starten();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Lupe'),
          actions: [
            if (_stand == _Stand.laeuft && _lichtGeht)
              IconButton(
                icon: Icon(_licht ? Icons.flashlight_on : Icons.flashlight_off),
                tooltip: _licht ? 'Licht aus' : 'Licht an',
                onPressed: _lichtUm,
              ),
          ],
        ),
        body: switch (_stand) {
          _Stand.startet => const Center(child: CircularProgressIndicator()),
          _Stand.absage => _absageBlatt(),
          _Stand.laeuft => _lupe(),
        },
      );

  Widget _absageBlatt() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined,
                  size: 48, color: _muted),
              const SizedBox(height: 12),
              Text(
                MagnifierScreen.absageText(_absage),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _stand = _Stand.startet;
                    _absage = null;
                  });
                  _starten();
                },
                child: const Text('Nochmal'),
              ),
            ],
          ),
        ),
      );

  Widget _lupe() {
    final steuerung = _steuerung;
    return Column(
      children: [
        if (_kameras.length > 1) _linsenWahl(),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (steuerung != null && steuerung.value.isInitialized)
                LayoutBuilder(
                  builder: (_, platz) => GestureDetector(
                    onTapDown: (d) => _scharfAuf(
                      d.localPosition,
                      Size(platz.maxWidth, platz.maxHeight),
                    ),
                    child: CameraPreview(steuerung),
                  ),
                )
              else
                // Mit der Test-Naht gibt es keine Steuerung und darum kein
                // Bild. Die Oberfläche darüber ist trotzdem die echte.
                const ColoredBox(color: Colors.black),
              if (_hinweis != null)
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(150),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Text(
                          _hinweis!,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // Die Leiste steht ganz unten, und ganz unten liegt bei Android die
        // Navigationsleiste. Ein [Scaffold] rückt seinen Rumpf dafür nicht
        // ein, wenn er keine eigene untere Leiste hat – ohne dieses
        // [SafeArea] lagen „Fokus halten“ und „Einfrieren“ halb unter den
        // drei Systemknopfen und waren nicht zu treffen. Oben wird nichts
        // eingerückt: dort steht die AppBar, die das schon tut.
        SafeArea(top: false, child: _leiste()),
      ],
    );
  }

  /// Die Linsen zur Wahl.
  ///
  /// Trägt Android für eine Linse eine Naheinstellgrenze ein, heißt sie
  /// nach dieser Zahl; die mit der kleinsten heißt „Makro“. Ohne Zahl bleibt
  /// es bei „Linse N“. Weiß Android von keiner etwas, sieht das Feld aus wie
  /// vor Build 123 – auch der Satz darunter.
  Widget _linsenWahl() {
    final makro = MagnifierScreen.makroStelle(_kameras, _linsen);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < _kameras.length; i++)
                ChoiceChip(
                  label: Text(
                      MagnifierScreen.linseText(
                        i,
                        _linsen[_kameras[i].name],
                        makro: makro == i,
                      ),
                      style: const TextStyle(fontSize: 11)),
                  selected: _kameras[i].name == _kamera?.name,
                  selectedColor: _peach.withAlpha(51),
                  onSelected: (_) => _linseWaehlen(_kameras[i]),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            MagnifierScreen.linsenHinweis(
              etwasBekannt: makro != null,
            ),
            style: const TextStyle(fontSize: 10, color: _muted, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _leiste() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          children: [
            if (_zoomMax > _zoomMin)
              Row(
                children: [
                  const Icon(Icons.zoom_out, size: 18, color: _muted),
                  Expanded(
                    child: Slider(
                      value: _zoom.clamp(_zoomMin, _zoomMax),
                      min: _zoomMin,
                      max: _zoomMax,
                      label: '${_zoom.toStringAsFixed(1)}×',
                      onChanged: _zoomSetzen,
                    ),
                  ),
                  const Icon(Icons.zoom_in, size: 18, color: _muted),
                  const SizedBox(width: 6),
                  Text('${_zoom.toStringAsFixed(1)}×',
                      style: const TextStyle(fontSize: 12, color: _muted)),
                ],
              )
            else
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Dieses Gerät meldet keinen Zoombereich.',
                  style: TextStyle(fontSize: 10, color: _muted),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(
                  onPressed: _sperrenUm,
                  icon: Icon(_gesperrt ? Icons.lock : Icons.lock_open,
                      size: 18),
                  label: Text(MagnifierScreen.fokusText(_gesperrt)),
                ),
                OutlinedButton.icon(
                  onPressed: _einfrierenUm,
                  icon: Icon(_eingefroren ? Icons.play_arrow : Icons.pause,
                      size: 18),
                  label: Text(MagnifierScreen.bildText(_eingefroren)),
                ),
              ],
            ),
          ],
        ),
      );
}
