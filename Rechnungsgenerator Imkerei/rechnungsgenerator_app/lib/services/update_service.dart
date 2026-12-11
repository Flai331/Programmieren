import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../build_info.dart';
import '../utils/feedback_service.dart';

/// Was über eine veröffentlichte Fassung bekannt ist.
class UpdateInfo {
  /// Die laufende Nummer aus dem Tag `build-<N>`.
  final int buildNumber;

  /// Der Tag selbst, so wie er bei GitHub steht.
  final String tag;

  /// Woher das Paket zu holen ist.
  final String downloadUrl;

  /// Größe in Bytes, 0 wenn GitHub sie nicht nennt.
  final int sizeInBytes;

  /// Die Release-Notizen. Das ist die Commit-Beschreibung, also der
  /// einzige Ort, an dem steht, was sich geändert hat.
  final String notes;

  const UpdateInfo({
    required this.buildNumber,
    required this.tag,
    required this.downloadUrl,
    required this.sizeInBytes,
    required this.notes,
  });

  bool isNewerThan(int installedBuild) => buildNumber > installedBuild;

  /// Für die Anzeige: „38 MB". Vor dem Herunterladen über Mobilfunk ist das
  /// die Zahl, die der Imker wissen will.
  String get readableSize {
    if (sizeInBytes <= 0) return 'Größe unbekannt';
    final mb = sizeInBytes / (1024 * 1024);
    if (mb < 10) return '${mb.toStringAsFixed(1).replaceAll('.', ',')} MB';
    return '${mb.round()} MB';
  }

  /// Aus der Antwort von `releases/latest` lesen.
  ///
  /// Rein und damit prüfbar — das ganze Zerlegen steckt hier, nicht im
  /// Netzaufruf. Gibt null zurück, wenn die Veröffentlichung nichts
  /// Installierbares hergibt; die Gründe stehen jeweils daneben.
  ///
  /// `fuerTestApp` sagt, welches der beiden Pakete einer Veröffentlichung
  /// gemeint ist: Die Test-App soll sich mit der Test-App aktualisieren,
  /// die echte mit der echten. Vorgabe ist die laufende Installation; die
  /// Prüfungen setzen den Wert selbst.
  ///
  /// `nur64Bit` sagt, ob das Gerät 64-Bit ist. Dann bekommt das kleinere
  /// Paket den Vorzug: Es trägt dieselbe Nummer und denselben Schlüssel,
  /// lässt aber die 32-Bit-Bibliotheken weg und ist darum ein Drittel
  /// kleiner — über Mobilfunk der Unterschied zwischen ankommen und
  /// abbrechen. Vorgabe ist das laufende Gerät.
  static UpdateInfo? fromRelease(
    Map<String, dynamic> release, {
    bool? fuerTestApp,
    bool? nur64Bit,
  }) {
    final rohtag = release['tag_name'];
    if (rohtag is! String) return null;
    final tag = rohtag.trim();

    // Nur `build-<N>`. Ein anders benannter Tag ist keine Fassung dieser
    // App — und eine Nummer zu erraten wäre schlimmer als nichts zu tun.
    final treffer = RegExp(r'^build-(\d+)$').firstMatch(tag);
    if (treffer == null) return null;
    final nummer = int.tryParse(treffer.group(1)!);
    if (nummer == null) return null;

    final anhaenge = release['assets'];
    if (anhaenge is! List) return null;
    // An einer Veröffentlichung hängen die Pakete `BeeBrain-build-<N>.apk`,
    // `BeeBrain-64bit-build-<N>.apk` und `BeeBrain-Test-build-<N>.apk`. Jede
    // Installation nimmt ihr eigenes — die Test-App trägt einen eigenen
    // Paketnamen und steht neben der echten auf dem Gerät, das falsche wäre
    // also nicht einmal ein Update.
    final istTest = fuerTestApp ?? kIstTestApp;
    final apks = anhaenge.whereType<Map>().where((anhang) {
      final name = anhang['name'];
      if (name is! String) return false;
      final klein = name.toLowerCase();
      if (!klein.endsWith('.apk')) return false;
      return klein.contains('-test-') == istTest;
    }).toList();

    final gewaehlt = _passendesPaket(apks, nur64Bit ?? istGeraet64Bit);

    // Keines heißt: nichts zu installieren (etwa ein Release, dem nur ein
    // .aab anhängt, oder eine Fassung von vor der Test-App). Bleibt die
    // Wahl offen, wird nicht geraten: Das falsche Paket zu installieren ist
    // schlimmer, als zu sagen, dass es nicht geht.
    if (gewaehlt == null) return null;

    final url = gewaehlt['browser_download_url'];
    if (url is! String || url.isEmpty) return null;

    final groesse = gewaehlt['size'];
    final hinweise = release['body'];

    return UpdateInfo(
      buildNumber: nummer,
      tag: tag,
      downloadUrl: url,
      sizeInBytes: groesse is int ? groesse : 0,
      notes: hinweise is String ? hinweise.trim() : '',
    );
  }

  /// Ob das laufende Gerät 64-Bit ist.
  ///
  /// `Abi.current()` kommt aus der Dart-Laufzeit und sagt, für welche
  /// Architektur die laufende App gebaut ist — also nicht, was das Gerät
  /// könnte, sondern was es gerade ausführt. Genau das ist die Frage: Ein
  /// 64-Bit-Paket läuft nur dort, wo auch die laufende Fassung 64-Bit ist.
  static bool get istGeraet64Bit => Abi.current() == Abi.androidArm64;

  /// Das Paket, das auf dieses Gerät gehört.
  ///
  /// Eines allein ist die Antwort, ohne weitere Frage. Sonst entscheidet
  /// der Name: `-64bit-` läuft nur auf 64-Bit, das universale überall.
  /// Bleiben danach mehrere übrig, wird nicht geraten.
  static Map? _passendesPaket(List<Map> apks, bool geraet64Bit) {
    if (apks.length == 1) return apks.single;

    bool ist64(Map a) =>
        (a['name'] as String).toLowerCase().contains('-64bit-');

    if (geraet64Bit) {
      final klein = apks.where(ist64).toList();
      if (klein.length == 1) return klein.single;
    }

    // Auf einem 64-Bit-Gerät läuft auch das universale Paket — die
    // Veröffentlichungen bis Build 70 haben nur dieses. Andersherum gilt
    // das nicht, darum steht der Rückfall hier und nicht oben.
    final universal = apks.where((a) => !ist64(a)).toList();
    return universal.length == 1 ? universal.single : null;
  }
}

/// Wie die Nachfrage ausgegangen ist.
enum UpdateStatus {
  /// Die installierte Fassung ist die neueste.
  upToDate,

  /// Es gibt eine neuere.
  available,

  /// Kein Netz. Im Bienenstand der häufigste Fall.
  offline,

  /// GitHub war erreichbar, hat aber nichts Installierbares.
  noRelease,

  /// Etwas anderes ging schief.
  failed,
}

/// Das Ergebnis einer Nachfrage, mitsamt dem Satz, der dazu angezeigt wird.
class UpdateCheck {
  final UpdateStatus status;
  final UpdateInfo? info;

  /// Klartext für die Anzeige. Ein nackter Socket-Fehler hilft niemandem.
  final String? detail;

  const UpdateCheck(this.status, {this.info, this.detail});
}

/// Wie die Übergabe an den System-Installer ausgegangen ist.
enum InstallOutcome {
  /// Android hat die Installation übernommen und fragt den Imker.
  started,

  /// Die Erlaubnis „unbekannte Apps installieren" fehlt. Die
  /// Systemeinstellung dafür wurde geöffnet.
  permissionNeeded,

  /// Kein Android — hier gibt es keinen Installer.
  unsupported,

  /// Fehlgeschlagen.
  failed,
}

/// Nachsehen, ob es eine neuere BeeBrain gibt, sie holen und installieren.
///
/// Gegen die öffentliche GitHub-API, ohne Zugangsschlüssel: Das Repository
/// ist öffentlich. Das ist wichtig, denn ein Token im APK ließe sich
/// auslesen.
///
/// Geprüft wird nur auf Knopfdruck. Keine Hintergrundabfrage: Die API
/// erlaubt ohne Token 60 Anfragen je Stunde und Adresse, und ein
/// überraschender Download von Dutzenden Megabyte am Bienenstand wäre eine
/// Zumutung.
class UpdateService {
  static const String releaseUrl =
      'https://api.github.com/repos/Flai331/Programmieren/releases/latest';

  /// Nach Kotlin, siehe MainActivity.kt. Absichtlich kein Fremdpaket: Dieses
  /// Projekt hat file_picker wegen AGP 9 ganz verloren und den Bau an
  /// connectivity_plus 5 fast. Fünfzig Zeilen eigenes Kotlin tragen dieses
  /// Risiko nicht.
  static const MethodChannel _kanal = MethodChannel('beebrain/installer');

  /// GitHub weist Anfragen ohne User-Agent ab. Nur der App-Name und die
  /// Fassung — nichts über den Benutzer.
  static String get _userAgent => 'BeeBrain/$kBuildNumber';

  /// Nachsehen, ob etwas Neueres veröffentlicht ist.
  ///
  /// [installedBuild] ist herausziehbar, damit sich das Vergleichen prüfen
  /// lässt, ohne die Konstante im Quelltext zu ändern.
  Future<UpdateCheck> check({int installedBuild = kBuildNumber}) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final anfrage = await client.getUrl(Uri.parse(releaseUrl));
      anfrage.headers
          .set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      anfrage.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final antwort = await anfrage.close().timeout(const Duration(seconds: 20));

      if (antwort.statusCode == HttpStatus.notFound) {
        await antwort.drain();
        return const UpdateCheck(
          UpdateStatus.noRelease,
          detail: 'Es ist noch keine Fassung veröffentlicht.',
        );
      }
      if (antwort.statusCode == HttpStatus.forbidden ||
          antwort.statusCode == 429) {
        await antwort.drain();
        return const UpdateCheck(
          UpdateStatus.failed,
          detail: 'GitHub hat vorläufig genug Anfragen bekommen. '
              'In einer Stunde geht es wieder.',
        );
      }
      if (antwort.statusCode != HttpStatus.ok) {
        await antwort.drain();
        return UpdateCheck(
          UpdateStatus.failed,
          detail: 'GitHub antwortete mit ${antwort.statusCode}.',
        );
      }

      final text = await antwort.transform(utf8.decoder).join();
      final daten = jsonDecode(text);
      if (daten is! Map<String, dynamic>) {
        return const UpdateCheck(
          UpdateStatus.failed,
          detail: 'Unerwartete Antwort von GitHub.',
        );
      }

      final info = UpdateInfo.fromRelease(daten);
      if (info == null) {
        return const UpdateCheck(
          UpdateStatus.noRelease,
          detail: 'Der neuesten Veröffentlichung hängt kein installierbares '
              'Paket an.',
        );
      }

      return info.isNewerThan(installedBuild)
          ? UpdateCheck(UpdateStatus.available, info: info)
          : UpdateCheck(UpdateStatus.upToDate, info: info);
    } on SocketException {
      return const UpdateCheck(
        UpdateStatus.offline,
        detail: 'Keine Verbindung zu GitHub.',
      );
    } on TimeoutException {
      return const UpdateCheck(
        UpdateStatus.offline,
        detail: 'GitHub hat nicht geantwortet.',
      );
    } catch (e, s) {
      FeedbackService.logError(
        'Update-Prüfung fehlgeschlagen: $e',
        context: 'UpdateService.check',
        stackTrace: s,
      );
      return UpdateCheck(UpdateStatus.failed, detail: '$e');
    } finally {
      client.close();
    }
  }

  /// Ist das Paket vollständig?
  ///
  /// Das Maß ist die angekündigte Länge. Mehr prüft diese Stelle nicht: die
  /// Signatur prüft Android selbst, und eine Prüfsumme gibt GitHub nicht
  /// heraus. Was sie aber sicher erkennt, ist der häufigste Fehlschlag — ein
  /// Strom, der mitten im Laden abbrach.
  ///
  /// [expected] von 0 heißt, dass niemand eine Länge genannt hat. Dann gilt
  /// das Geladene: eine erfundene Grenze wäre schlimmer als keine.
  static bool isComplete({required int loaded, required int expected}) =>
      expected <= 0 || loaded == expected;

  /// Liegt unter [path] ein vollständiges Paket für [info]?
  ///
  /// Gebraucht für das Paket vom vorigen Versuch: ein halbes, das liegen
  /// bleibt, würde sonst bei jedem Tippen erneut an den Installer gehen und
  /// jedes Mal mit derselben Meldung scheitern.
  Future<bool> fileIsComplete(String path, UpdateInfo info) async {
    final datei = File(path);
    if (!await datei.exists()) return false;
    return isComplete(
        loaded: await datei.length(), expected: info.sizeInBytes);
  }

  /// Das Paket in das Zwischenverzeichnis laden. Gibt den Pfad zurück, oder
  /// null, wenn es nicht geklappt hat.
  ///
  /// [onProgress] bekommt den Anteil zwischen 0 und 1 — bei Dutzenden
  /// Megabyte über Mobilfunk ist ein Balken ohne Fortschritt kaum von einem
  /// Hänger zu unterscheiden.
  ///
  /// Eine abgebrochene Datei wird gelöscht. Ein halbes Paket zu installieren
  /// scheitert nur mit einer Meldung, die niemand deuten kann — wörtlich
  /// „App wurde nicht installiert", ohne Grund dahinter.
  Future<String?> download(
    UpdateInfo info, {
    void Function(double anteil, int geladen, int gesamt)? onProgress,
  }) async {
    final ordner = await getTemporaryDirectory();
    final datei = File('${ordner.path}/${info.tag}.apk');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    IOSink? senke;
    try {
      if (await datei.exists()) await datei.delete();

      final anfrage = await client.getUrl(Uri.parse(info.downloadUrl));
      anfrage.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final antwort = await anfrage.close();
      if (antwort.statusCode != HttpStatus.ok) {
        throw HttpException(
          'Herunterladen scheiterte mit ${antwort.statusCode}',
          uri: Uri.parse(info.downloadUrl),
        );
      }

      // contentLength ist bei GitHub gesetzt; die Größe aus dem Release ist
      // der Rückfall.
      final gesamt =
          antwort.contentLength > 0 ? antwort.contentLength : info.sizeInBytes;
      var geladen = 0;
      senke = datei.openWrite();
      await for (final stueck in antwort) {
        senke.add(stueck);
        geladen += stueck.length;
        if (onProgress != null) {
          onProgress(
            gesamt > 0 ? (geladen / gesamt).clamp(0.0, 1.0) : 0.0,
            geladen,
            gesamt,
          );
        }
      }
      await senke.flush();
      await senke.close();
      senke = null;

      // **Hier wird aus „die Schleife ist zu Ende" erst „die Datei ist
      // vollständig".** Bricht die Verbindung mitten im Körper ab, endet
      // `await for` ohne Fehler: ohne diese Prüfung ginge ein halbes Paket an
      // den Installer, und der sagt dazu nur „App wurde nicht installiert".
      // Am Bienenstand mit einem Balken Netz ist das der Normalfall, nicht
      // die Ausnahme.
      if (!isComplete(loaded: geladen, expected: gesamt)) {
        throw HttpException(
          'Abgebrochen bei $geladen von $gesamt Bytes',
          uri: Uri.parse(info.downloadUrl),
        );
      }

      FeedbackService.logEvent('Fassung geladen', details: {
        'Tag': info.tag,
        'Bytes': geladen.toString(),
      });
      return datei.path;
    } catch (e, s) {
      FeedbackService.logError(
        'Herunterladen fehlgeschlagen: $e',
        context: 'UpdateService.download',
        stackTrace: s,
      );
      try {
        await senke?.close();
      } catch (_) {
        // Beim Aufräumen ist ein Fehlschlag ohne Folgen.
      }
      try {
        if (await datei.exists()) await datei.delete();
      } catch (_) {
        // dito
      }
      return null;
    } finally {
      client.close();
    }
  }

  /// Das geladene Paket dem System-Installer übergeben.
  ///
  /// Installieren darf nur Android selbst, und es fragt den Imker dabei. Ab
  /// Android 8 braucht die App dafür die Erlaubnis „unbekannte Apps
  /// installieren"; fehlt sie, öffnet der Kotlin-Teil die zugehörige
  /// Systemeinstellung, statt stumm zu scheitern.
  Future<InstallOutcome> install(String apkPath) async {
    try {
      final ergebnis =
          await _kanal.invokeMethod<String>('install', {'path': apkPath});
      switch (ergebnis) {
        case 'started':
          return InstallOutcome.started;
        case 'permission':
          return InstallOutcome.permissionNeeded;
        default:
          return InstallOutcome.failed;
      }
    } on MissingPluginException {
      // Kein Android — etwa im Test oder auf dem Rechner.
      return InstallOutcome.unsupported;
    } on PlatformException catch (e, s) {
      FeedbackService.logError(
        'Installation fehlgeschlagen: ${e.message}',
        context: 'UpdateService.install',
        stackTrace: s,
      );
      return InstallOutcome.failed;
    }
  }
}
