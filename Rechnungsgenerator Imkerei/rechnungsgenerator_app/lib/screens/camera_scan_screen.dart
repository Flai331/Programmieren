import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../services/code_scan_service.dart';
import '../services/frame_reader.dart';
import '../services/scan_stream_gate.dart';

/// Der Sucher: aus dem laufenden Kamerabild lesen.
///
/// Hinhalten, es rastet ein, der Bildschirm geht zu und gibt das Gelesene
/// zurück. Was daraus wird, entscheidet dieser Bildschirm **nicht** — das
/// macht der Bildschirm, der ihn aufgemacht hat, damit es einen Weg vom
/// Gelesenen zur Tat gibt und nicht zwei.
///
/// **Was** gelesen wird, weiß der Sucher nicht: Das sagt ihm der
/// [FrameReader], den er gereicht bekommt — QR-Codes ([QrFrameReader],
/// die Vorgabe) oder der handgeschriebene Eimer-Code
/// ([BucketCodeFrameReader]). Alles, was an beiden gleich ist, steht
/// deshalb genau einmal hier: Kamera, Lebenszyklus, die drei Absagen,
/// Licht und Pause. Kamerafehler sind die, die man nicht zweimal pflegen
/// will.
///
/// Der Takt ([ScanStreamGate]) gilt für beide und steht in einem reinen
/// Stück.
class CameraScanScreen extends StatefulWidget {
  const CameraScanScreen({super.key, this.leser});

  /// Wer die Bilder liest. `null` heißt QR — so sieht der Sucher aus, wo
  /// er schon benutzt wird.
  ///
  /// Gereicht wird die **Werkstatt**, nicht der fertige Leser: Er hält
  /// natives Gerät, und wer ihn baut, muss ihn auch wieder freigeben.
  /// Diesen Bildschirm zweimal aufzumachen soll nicht zweimal denselben
  /// Erkenner benutzen.
  final FrameReader Function()? leser;

  /// Test-Naht: welche Kamera genommen wird. `null` heißt „keine da".
  @visibleForTesting
  static Future<CameraDescription?> Function()? kameraOverride;

  /// Test-Naht: was das **Starten** der Kamera ergibt — `null` für
  /// „läuft", sonst der Fehlercode, den Android gemeldet hat.
  ///
  /// Ersetzt das Starten, nicht die Kamera: Mit dieser Naht gibt es kein
  /// Bild, nur die Oberfläche darüber. Prüfbar sind damit die drei
  /// Absagen und die Hinweiszeile. Ob ML Kit mit dem Strom mitkommt,
  /// sagt ausschließlich das Gerät.
  @visibleForTesting
  static Future<String?> Function()? startOverride;

  /// Test-Naht: der Sucher gibt diesen Code **sofort** zurück, als
  /// hätte er ihn gelesen.
  ///
  /// Damit ist der Weg vom gelesenen Code zum Blatt prüfbar, ohne eine
  /// Kamera zu erfinden — und genau der ist die Stelle, an der sich
  /// zwei Wege einschleichen könnten.
  @visibleForTesting
  static String? trefferOverride;

  /// Der Satz zu einer Absage. Rein, und darum prüfbar.
  ///
  /// Jede Absage bekommt ihren eigenen Satz **mit dem Weg, der dann noch
  /// geht**. „Kamera-Fehler" allein lässt den Imker im Keller stehen.
  @visibleForTesting
  static String absageText(String? code) => switch (code) {
        keineKamera =>
          'Dieses Gerät hat keine Kamera. NFC geht trotzdem — und ein '
              'Etikett lässt sich auch am Rechner drucken.',
        'CameraAccessDenied' ||
        'CameraAccessDeniedWithoutPrompt' ||
        'CameraAccessRestricted' =>
          'Die App darf nicht an die Kamera. In den Android-Einstellungen '
              'unter „Apps › BeeBrain › Berechtigungen" freigeben, dann '
              'nochmal. Bis dahin: Foto oder NFC.',
        'CameraPermissionsRequestOngoing' =>
          'Android fragt gerade noch nach der Kamera. Antworten, dann '
              'nochmal.',
        'cameraNotFound' =>
          'Die Kamera wurde nicht gefunden. Vielleicht hält sie gerade '
              'eine andere App — die schließen und nochmal.',
        _ => 'Die Kamera lässt sich nicht starten. Foto und NFC gehen '
            'weiter.',
      };

  /// Der eigene Code für „gar keine Kamera im Gerät". Keiner von
  /// Android: Dort kommt keine Ausnahme, sondern eine leere Liste.
  static const String keineKamera = 'keineKamera';

  @override
  State<CameraScanScreen> createState() => CameraScanScreenState();
}

enum _Stand { startet, laeuft, absage }

class CameraScanScreenState extends State<CameraScanScreen>
    with WidgetsBindingObserver {
  static const Color _peach = Color(0xFFfda085);

  late final FrameReader _leser;
  final ScanStreamGate _tor = ScanStreamGate();

  CameraController? _steuerung;
  CameraDescription? _kamera;

  _Stand _stand = _Stand.startet;
  String? _absage;
  late String _hinweis;
  bool _blitz = false;
  bool _blitzGeht = true;
  bool _pausiert = false;

  @override
  void initState() {
    super.initState();
    _leser = (widget.leser ?? QrFrameReader.new)();
    _hinweis = _leser.aufforderung;
    WidgetsBinding.instance.addObserver(this);
    _starten();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tor.aus();
    _beenden();
    _leser.dispose();
    super.dispose();
  }

  /// Android nimmt einer App im Hintergrund die Kamera.
  ///
  /// Eine Steuerung, die darauf nicht reagiert, kommt als **schwarzes
  /// Bild** zurück — ohne Fehlermeldung. Darum wird beim Wegschalten
  /// abgebaut und beim Zurückkommen neu aufgebaut.
  @override
  void didChangeAppLifecycleState(AppLifecycleState zustand) {
    switch (zustand) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _beenden();
      case AppLifecycleState.resumed:
        if (_stand != _Stand.absage && _steuerung == null && !_tor.istAus) {
          _starten();
        }
    }
  }

  Future<void> _starten() async {
    final treffer = CameraScanScreen.trefferOverride;
    if (treffer != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop(treffer);
      });
      return;
    }
    try {
      final kamera = await _waehleKamera();
      if (!mounted) return;
      if (kamera == null) {
        setState(() {
          _stand = _Stand.absage;
          _absage = CameraScanScreen.keineKamera;
        });
        return;
      }
      _kamera = kamera;

      final naht = CameraScanScreen.startOverride;
      if (naht != null) {
        final fehler = await naht();
        if (!mounted) return;
        setState(() {
          _stand = fehler == null ? _Stand.laeuft : _Stand.absage;
          _absage = fehler;
        });
        return;
      }

      final steuerung = CameraController(
        kamera,
        ResolutionPreset.high,
        enableAudio: false,
        // Der Grund für diese Zeile steht in
        // [CodeScanService.metadataFor]: Was hier hineingeht, steht dort.
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await steuerung.initialize();
      if (!mounted) {
        await steuerung.dispose();
        return;
      }
      _steuerung = steuerung;
      await steuerung.startImageStream(_bild);
      if (!mounted) return;
      setState(() => _stand = _Stand.laeuft);
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _stand = _Stand.absage;
        _absage = e.code;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stand = _Stand.absage;
        _absage = null; // der allgemeine Satz
      });
    }
  }

  Future<CameraDescription?> _waehleKamera() async {
    final naht = CameraScanScreen.kameraOverride;
    if (naht != null) return naht();
    final kameras = await availableCameras();
    if (kameras.isEmpty) return null;
    // Die rückwärtige, wenn es sie gibt: Ein Eimer steht nicht vor dem
    // Gesicht.
    return kameras.firstWhere(
      (k) => k.lensDirection == CameraLensDirection.back,
      orElse: () => kameras.first,
    );
  }

  Future<void> _beenden() async {
    final steuerung = _steuerung;
    _steuerung = null;
    if (steuerung == null) return;
    try {
      if (steuerung.value.isStreamingImages) {
        await steuerung.stopImageStream();
      }
    } catch (_) {
      // Ein Strom, der sich nicht anhalten lässt, ist schon aus.
    }
    try {
      await steuerung.dispose();
    } catch (_) {
      // dito
    }
  }

  /// Ein Bild aus dem Strom.
  ///
  /// Kommt dreißigmal je Sekunde. Alles, was hier entschieden wird,
  /// steht in [ScanStreamGate] und [ScanStreamDecision] — hier wird nur
  /// zusammengetragen und weitergegeben.
  Future<void> _bild(CameraImage bild) async {
    if (_pausiert) return;
    final jetzt = DateTime.now();
    if (!_tor.darfLesen(jetzt)) return;
    _tor.begonnen(jetzt);
    try {
      final kamera = _kamera;
      final steuerung = _steuerung;
      if (kamera == null || steuerung == null) return;

      final grad = CodeScanService.rotationDegreesFor(
        sensorOrientation: kamera.sensorOrientation,
        deviceOrientation: steuerung.value.deviceOrientation,
        frontLens: kamera.lensDirection == CameraLensDirection.front,
      );
      if (grad == null) return;

      final kennzeichen = CodeScanService.metadataFor(
        width: bild.width,
        height: bild.height,
        rotationDegrees: grad,
        bytesPerRow: bild.planes.first.bytesPerRow,
      );
      if (kennzeichen == null) return;

      final folge = await _leser.read(
        bytes: bild.planes.first.bytes,
        metadata: kennzeichen,
      );
      if (!mounted) return;
      await _entscheide(folge);
    } finally {
      _tor.beendet();
    }
  }

  /// Test-Naht: eine Lesung einspeisen, als wäre sie aus dem Strom
  /// gekommen.
  ///
  /// Der Weg **danach** – Hinweis zeigen oder einrasten, Tor zu, Strom
  /// anhalten, Bildschirm schließen – ist sonst nur mit laufender Kamera
  /// erreichbar und bliebe damit ungeprüft. Genau dort sitzt aber die
  /// Entscheidung, ob der Sucher zu früh zugeht: Ein Bildschirm, der auf
  /// jede Lesung einrastet, gibt irgendwann `null` zurück.
  @visibleForTesting
  Future<void> lesungFuerTest(FrameOutcome folge) => _entscheide(folge);

  Future<void> _entscheide(FrameOutcome folge) async {
    if (!folge.nehmen) {
      _sage(folge.hinweis ?? _leser.aufforderung);
      return;
    }
    // Erst das Tor zu, dann alles andere: Sonst kommt noch ein Bild
    // durch, während der Strom anhält, und macht ein zweites Blatt auf.
    _tor.aus();
    _sage('Gelesen: ${folge.wert}');
    await _beenden();
    if (!mounted) return;
    Navigator.of(context).pop(folge.wert);
  }

  /// Die Hinweiszeile setzen — nur, wenn sie sich ändert.
  ///
  /// `setState` fünfmal je Sekunde für denselben Satz wäre ein Neubau des
  /// Bildschirms für nichts.
  void _sage(String text) {
    if (_hinweis == text || !mounted) return;
    setState(() => _hinweis = text);
  }

  Future<void> _blitzUm() async {
    final steuerung = _steuerung;
    if (steuerung == null) return;
    final neu = !_blitz;
    try {
      await steuerung.setFlashMode(neu ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() => _blitz = neu);
    } catch (_) {
      if (!mounted) return;
      // Nicht angezeigt und tot ist zweierlei: Der Knopf verschwindet,
      // und einmal steht da, warum.
      setState(() {
        _blitzGeht = false;
        _hinweis = 'Dieses Gerät hat kein Licht';
      });
    }
  }

  Future<void> _pauseUm() async {
    final steuerung = _steuerung;
    final neu = !_pausiert;
    setState(() => _pausiert = neu);
    if (steuerung == null) return;
    try {
      if (neu) {
        await steuerung.pausePreview();
      } else {
        await steuerung.resumePreview();
      }
    } catch (_) {
      // Lässt sich das Bild nicht festhalten, läuft es weiter — und das
      // Lesen bleibt trotzdem aus, denn das hängt an `_pausiert`.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_leser.titel),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          if (_stand == _Stand.laeuft && _blitzGeht)
            IconButton(
              tooltip: _blitz ? 'Licht aus' : 'Licht an',
              icon: Icon(_blitz ? Icons.flashlight_on : Icons.flashlight_off),
              onPressed: _blitzUm,
            ),
          if (_stand == _Stand.laeuft)
            IconButton(
              tooltip: _pausiert ? 'Weiter' : 'Bild festhalten',
              icon: Icon(_pausiert ? Icons.play_arrow : Icons.pause),
              onPressed: _pauseUm,
            ),
        ],
      ),
      body: switch (_stand) {
        _Stand.startet => const Center(
            child: CircularProgressIndicator(color: _peach),
          ),
        _Stand.absage => _absageBlatt(),
        _Stand.laeuft => _sucher(),
      },
    );
  }

  Widget _absageBlatt() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_outlined,
                size: 48, color: Colors.white54),
            const SizedBox(height: 16),
            Text(
              CameraScanScreen.absageText(_absage),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.white),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back, size: 16, color: _peach),
              label: const Text('Zu Foto und NFC',
                  style: TextStyle(color: _peach)),
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: _peach)),
            ),
          ],
        ),
      );

  Widget _sucher() {
    final steuerung = _steuerung;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Ohne Steuerung gibt es kein Bild — das ist der Fall unter der
        // Test-Naht. Die Oberfläche darüber ist dieselbe.
        if (steuerung != null && steuerung.value.isInitialized)
          CameraPreview(steuerung),
        Center(
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              border: Border.all(color: _peach, width: 3),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 32,
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _hinweis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Zurück für Foto oder NFC',
                style: TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
