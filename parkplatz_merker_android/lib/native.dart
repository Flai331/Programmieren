import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

class NativeBridge {
  static const _channel = MethodChannel('parkplatz_merker/native');

  /// Holt alle Rohereignisse ab und leert das Journal.
  static Future<List<String>> drainEvents() async {
    try {
      final result = await _channel.invokeMethod('drainEvents');
      if (result is List) {
        return List<String>.from(
          result.cast<Object?>().map((e) => e.toString()),
        );
      }
      return [];
    } on PlatformException catch (e) {
      print('drainEvents error: ${e.message}');
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Holt die aktuelle Konfiguration ab.
  static Future<Map<String, dynamic>> getConfig() async {
    try {
      final result = await _channel.invokeMethod('getConfig');
      if (result is Map<Object?, Object?>) {
        final map = Map<String, dynamic>.from(result);
        if (map['launchApps'] is List) {
          map['launchApps'] = List<Map<String, dynamic>>.from(
            (map['launchApps'] as List).map((a) {
              if (a is Map<Object?, Object?>) {
                return Map<String, dynamic>.from(a);
              }
              return a as Map<String, dynamic>;
            }),
          );
        }
        if (map['headphones'] is List) {
          map['headphones'] = List<Map<String, dynamic>>.from(
            (map['headphones'] as List).map((h) {
              if (h is Map<Object?, Object?>) {
                return Map<String, dynamic>.from(h);
              }
              return h as Map<String, dynamic>;
            }),
          );
        }
        return map;
      }
      return _defaultConfig();
    } on PlatformException catch (e) {
      debugPrint('getConfig error: ${e.message}');
      return _defaultConfig();
    } on MissingPluginException {
      return _defaultConfig();
    }
  }

  static Map<String, dynamic> _defaultConfig() {
    return {
      'activityEnabled': true,
      'chargerEnabled': true,
      'deviceMode': 'none',
      'deviceAddress': null,
      'deviceName': null,
      'launchPackage': '',
      'launchLabel': '',
      'launchApps': <Map<String, dynamic>>[],
      'closeOnGone': true,
      'closeActionTitle': '',
      'closeActionIndex': -1,
      'closeWidget': '',
      'forceStopFallback': false,
      'volumeEnabled': false,
      'volMusic': -1,
      'volRing': -1,
      'volNotification': -1,
      'ringerMode': 'keep',
      'volumeRestore': true,
      'headphones': <Map<String, dynamic>>[],
    };
  }

  /// Setzt die Konfiguration.
  static Future<void> setConfig({
    bool? activityEnabled,
    bool? chargerEnabled,
    String? deviceMode,
    String? deviceAddress,
    String? deviceName,
    String? launchPackage,
    String? launchLabel,
    bool? closeOnGone,
    String? closeActionTitle,
    int? closeActionIndex,
    String? closeWidget,
    bool? forceStopFallback,
    List<Map<String, dynamic>>? launchApps,
    bool? volumeEnabled,
    int? volMusic,
    int? volRing,
    int? volNotification,
    String? ringerMode,
    bool? volumeRestore,
    List<Map<String, dynamic>>? headphones,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (activityEnabled != null) params['activityEnabled'] = activityEnabled;
      if (chargerEnabled != null) params['chargerEnabled'] = chargerEnabled;
      if (deviceMode != null) params['deviceMode'] = deviceMode;
      if (deviceAddress != null) params['deviceAddress'] = deviceAddress;
      if (deviceName != null) params['deviceName'] = deviceName;
      if (launchPackage != null) params['launchPackage'] = launchPackage;
      if (launchLabel != null) params['launchLabel'] = launchLabel;
      if (closeOnGone != null) params['closeOnGone'] = closeOnGone;
      if (closeActionTitle != null) params['closeActionTitle'] = closeActionTitle;
      if (closeActionIndex != null) params['closeActionIndex'] = closeActionIndex;
      if (closeWidget != null) params['closeWidget'] = closeWidget;
      if (forceStopFallback != null) params['forceStopFallback'] = forceStopFallback;
      if (launchApps != null) params['launchApps'] = launchApps;
      if (volumeEnabled != null) params['volumeEnabled'] = volumeEnabled;
      if (volMusic != null) params['volMusic'] = volMusic;
      if (volRing != null) params['volRing'] = volRing;
      if (volNotification != null) params['volNotification'] = volNotification;
      if (ringerMode != null) params['ringerMode'] = ringerMode;
      if (volumeRestore != null) params['volumeRestore'] = volumeRestore;
      if (headphones != null) params['headphones'] = headphones;
      await _channel.invokeMethod('setConfig', params);
    } on PlatformException catch (e) {
      debugPrint('setConfig error: ${e.message}');
    } on MissingPluginException {
      debugPrint('setConfig: platform not available');
    }
  }

  /// Registriert Aktivitätsübergänge.
  static Future<Map<String, dynamic>> registerTransitions() async {
    try {
      final result = await _channel.invokeMethod('registerTransitions');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': false, 'error': 'Unerwartetes Format'};
    } on PlatformException catch (e) {
      return {'ok': false, 'error': e.message};
    } on MissingPluginException {
      return {'ok': false, 'error': 'Platform nicht verfügbar'};
    }
  }

  /// Holt den aktuellen Standort (hohe Genauigkeit, max. 30 s).
  static Future<Map<String, dynamic>?> getCurrentLocation() async {
    try {
      final result = await _channel.invokeMethod('getCurrentLocation');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return null;
    } on PlatformException catch (e) {
      print('getCurrentLocation error: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Holt den letzten bekannten Standort (schnell).
  static Future<Map<String, dynamic>?> getLastLocation() async {
    try {
      final result = await _channel.invokeMethod('getLastLocation');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return null;
    } on PlatformException catch (e) {
      print('getLastLocation error: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Sucht eine Adresse: Treffer mit `lat`, `lng`, `label`.
  static Future<List<Map<String, dynamic>>> geocode(String query) async {
    try {
      final result = await _channel.invokeMethod('geocode', {'query': query});
      if (result is! List) return [];
      return result
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } on PlatformException catch (e) {
      print('geocode error: ${e.message}');
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Macht eine Reverse-Geocoding-Anfrage.
  static Future<String?> reverseGeocode(double lat, double lng) async {
    try {
      final result = await _channel.invokeMethod('reverseGeocode', {
        'lat': lat,
        'lng': lng,
      });
      return result is String ? result : null;
    } on PlatformException catch (e) {
      print('reverseGeocode error: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Öffnet die Navigationsziele (Google Maps).
  /// Öffnet eine Internetadresse im Browser (z. B. Download der neuesten APK).
  static Future<bool> openUrl(String url) async {
    try {
      final result = await _channel.invokeMethod('openUrl', {'url': url});
      return result is bool ? result : false;
    } on PlatformException catch (e) {
      print('openUrl error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Lädt die neueste APK und übergibt sie an den Installer (dauert 10–60 s).
  /// `null` = Installation gestartet, `'install_permission'` = Erlaubnis fehlt,
  /// sonst ein Fehlertext.
  static Future<String?> startUpdate() async {
    try {
      final result = await _channel.invokeMethod('startUpdate');
      return result is String ? result : null;
    } on PlatformException catch (e) {
      print('startUpdate error: ${e.message}');
      return e.message ?? 'Update fehlgeschlagen';
    } on MissingPluginException {
      return 'Nicht verfügbar';
    }
  }

  /// Fortschritt des Downloads in Prozent (0–100), -1 wenn keiner läuft.
  static Future<int> updateProgress() async {
    try {
      final result = await _channel.invokeMethod('updateProgress');
      return result is int ? result : -1;
    } on PlatformException catch (e) {
      print('updateProgress error: ${e.message}');
      return -1;
    } on MissingPluginException {
      return -1;
    }
  }

  /// Öffnet die Einstellung „Unbekannte Apps installieren“ für diese App.
  static Future<void> openInstallPermission() async {
    try {
      await _channel.invokeMethod('openInstallPermission');
    } on PlatformException catch (e) {
      debugPrint('openInstallPermission error: ${e.message}');
    } on MissingPluginException {
      debugPrint('openInstallPermission: platform not available');
    }
  }

  static Future<bool> openNavigation(double lat, double lng) async {
    try {
      final result = await _channel.invokeMethod('openNavigation', {
        'lat': lat,
        'lng': lng,
      });
      return result is bool ? result : false;
    } on PlatformException catch (e) {
      print('openNavigation error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Startet die Gerätesuche.
  static Future<Map<String, dynamic>> startDeviceSearch() async {
    try {
      final result = await _channel.invokeMethod('startDeviceSearch');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': false, 'error': 'Unerwartetes Format'};
    } on PlatformException catch (e) {
      return {'ok': false, 'error': e.message};
    } on MissingPluginException {
      return {'ok': false, 'error': 'Platform nicht verfügbar'};
    }
  }

  /// Holt die Suchtergebnisse.
  static Future<Map<String, dynamic>> getSearchResults() async {
    try {
      final result = await _channel.invokeMethod('getSearchResults');
      if (result is Map<Object?, Object?>) {
        final map = Map<String, dynamic>.from(result);
        if (map['devices'] is List) {
          map['devices'] = List<Map<String, dynamic>>.from(
            (map['devices'] as List).map((d) {
              if (d is Map<Object?, Object?>) {
                return Map<String, dynamic>.from(d);
              }
              return d as Map<String, dynamic>;
            }),
          );
        }
        return map;
      }
      return {'running': false, 'devices': []};
    } on PlatformException catch (e) {
      print('getSearchResults error: ${e.message}');
      return {'running': false, 'devices': []};
    } on MissingPluginException {
      return {'running': false, 'devices': []};
    }
  }

  /// Stoppt die Gerätesuche.
  static Future<void> stopDeviceSearch() async {
    try {
      await _channel.invokeMethod('stopDeviceSearch');
    } on PlatformException catch (e) {
      print('stopDeviceSearch error: ${e.message}');
    } on MissingPluginException {
      print('stopDeviceSearch: platform not available');
    }
  }

  /// Plant einen Reminder.
  static Future<bool> scheduleTicket(int untilMs, double lat, double lng, String text) async {
    try {
      final result = await _channel.invokeMethod('scheduleTicket', {
        'untilMs': untilMs,
        'lat': lat,
        'lng': lng,
        'text': text,
      });
      return result is bool ? result : false;
    } on PlatformException catch (e) {
      debugPrint('scheduleTicket error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Bricht einen Reminder ab.
  static Future<void> cancelReminder() async {
    try {
      await _channel.invokeMethod('cancelReminder');
    } on PlatformException catch (e) {
      print('cancelReminder error: ${e.message}');
    } on MissingPluginException {
      print('cancelReminder: platform not available');
    }
  }

  /// Listet alle installierten Launcher-Apps auf.
  static Future<List<Map<String, String>>> listApps() async {
    try {
      final result = await _channel.invokeMethod('listApps');
      if (result is List) {
        return List<Map<String, String>>.from(
          result.cast<Object?>().map((e) {
            if (e is Map<Object?, Object?>) {
              return Map<String, String>.from(e.cast<String, String>());
            }
            return <String, String>{};
          }),
        );
      }
      return [];
    } on PlatformException catch (e) {
      debugPrint('listApps error: ${e.message}');
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Öffnet die Einstellungen für Overlay-Berechtigung.
  static Future<void> openOverlaySettings() async {
    try {
      await _channel.invokeMethod('openOverlaySettings');
    } on PlatformException catch (e) {
      debugPrint('openOverlaySettings error: ${e.message}');
    } on MissingPluginException {
      debugPrint('openOverlaySettings: platform not available');
    }
  }

  /// Testet den App-Start.
  static Future<void> testLaunch() async {
    try {
      await _channel.invokeMethod('testLaunch');
    } on PlatformException catch (e) {
      debugPrint('testLaunch error: ${e.message}');
    } on MissingPluginException {
      debugPrint('testLaunch: platform not available');
    }
  }

  /// Listet Ausschaltknopf-Optionen auf.
  static Future<Map<String, dynamic>> listCloseActions(String? package) async {
    try {
      final result = await _channel.invokeMethod('listCloseActions', {'package': package});
      if (result is Map<Object?, Object?>) {
        final map = Map<String, dynamic>.from(result);
        // Einträge von Android kommen als Map<Object?, Object?> an.
        map['actions'] = ((map['actions'] as List?) ?? const [])
            .whereType<Map<Object?, Object?>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        map['widgetButtons'] = ((map['widgetButtons'] as List?) ?? const [])
            .whereType<Map<Object?, Object?>>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        return map;
      }
      return {'actions': [], 'actionless': false, 'hasNotification': false, 'widgetButtons': []};
    } on PlatformException catch (e) {
      debugPrint('listCloseActions error: ${e.message}');
      return {'actions': [], 'actionless': false, 'hasNotification': false, 'widgetButtons': []};
    } on MissingPluginException {
      return {'actions': [], 'actionless': false, 'hasNotification': false, 'widgetButtons': []};
    }
  }

  /// Testet einen Widget-Knopf.
  static Future<bool> testWidgetButton(String package, String key) async {
    try {
      final result = await _channel.invokeMethod('testWidgetButton', {
        'package': package,
        'key': key,
      });
      return result is bool ? result : false;
    } on PlatformException catch (e) {
      debugPrint('testWidgetButton error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Testet das App-Beenden.
  static Future<void> testClose() async {
    try {
      await _channel.invokeMethod('testClose');
    } on PlatformException catch (e) {
      debugPrint('testClose error: ${e.message}');
    } on MissingPluginException {
      debugPrint('testClose: platform not available');
    }
  }

  /// Oeffnet die Benachrichtigungszugriff-Einstellungen.
  static Future<void> openNotificationListenerSettings() async {
    try {
      await _channel.invokeMethod('openNotificationListenerSettings');
    } on PlatformException catch (e) {
      debugPrint('openNotificationListenerSettings error: ${e.message}');
    } on MissingPluginException {
      debugPrint('openNotificationListenerSettings: platform not available');
    }
  }

  /// Oeffnet die Bedienungshilfen-Einstellungen.
  static Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      debugPrint('openAccessibilitySettings error: ${e.message}');
    } on MissingPluginException {
      debugPrint('openAccessibilitySettings: platform not available');
    }
  }

  /// Holt den nativen Status.
  static Future<Map<String, dynamic>> getNativeStatus() async {
    try {
      final result = await _channel.invokeMethod('getNativeStatus');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return {};
    } on PlatformException catch (e) {
      print('getNativeStatus error: ${e.message}');
      return {};
    } on MissingPluginException {
      return {};
    }
  }

  /// Öffnet die App-Details in den Einstellungen.
  static Future<void> openAppDetails() async {
    try {
      await _channel.invokeMethod('openAppDetails');
    } on PlatformException catch (e) {
      print('openAppDetails error: ${e.message}');
    } on MissingPluginException {
      print('openAppDetails: platform not available');
    }
  }

  /// Öffnet die Batterie-Einstellungen.
  static Future<void> openBatterySettings() async {
    try {
      await _channel.invokeMethod('openBatterySettings');
    } on PlatformException catch (e) {
      print('openBatterySettings error: ${e.message}');
    } on MissingPluginException {
      print('openBatterySettings: platform not available');
    }
  }

  /// Macht eine einzelne Suchrunde (~12 s).
  static Future<Map<String, dynamic>> scanOnce() async {
    try {
      final result = await _channel.invokeMethod('scanOnce');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return {'ok': false, 'found': false, 'error': 'Unerwartetes Format'};
    } on PlatformException catch (e) {
      return {'ok': false, 'found': false, 'error': e.message};
    } on MissingPluginException {
      return {'ok': false, 'found': false, 'error': 'Platform nicht verfügbar'};
    }
  }

  /// Startet die Routine wie Einsteigen.
  static Future<void> routineStart() async {
    try {
      await _channel.invokeMethod('routineStart');
    } on PlatformException catch (e) {
      debugPrint('routineStart error: ${e.message}');
    } on MissingPluginException {
      debugPrint('routineStart: platform not available');
    }
  }

  /// Beendet die Routine wie Aussteigen.
  static Future<void> routineEnd() async {
    try {
      await _channel.invokeMethod('routineEnd');
    } on PlatformException catch (e) {
      debugPrint('routineEnd error: ${e.message}');
    } on MissingPluginException {
      debugPrint('routineEnd: platform not available');
    }
  }

  /// Prüft, ob eine App noch läuft (Benachrichtigung vorhanden).
  static Future<bool> appRunning(String package) async {
    try {
      final result = await _channel.invokeMethod('appRunning', {'package': package});
      return result is bool ? result : false;
    } on PlatformException catch (e) {
      debugPrint('appRunning error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Simuliert: Transmitter gefunden (simulierter Fahrtstart).
  static Future<void> fakeDeviceSeen() async {
    try {
      await _channel.invokeMethod('fakeDeviceSeen');
    } on PlatformException catch (e) {
      debugPrint('fakeDeviceSeen error: ${e.message}');
    } on MissingPluginException {
      debugPrint('fakeDeviceSeen: platform not available');
    }
  }

  /// Simuliert: Transmitter weg (simuliertes Aussteigen).
  static Future<void> fakeDeviceGone() async {
    try {
      await _channel.invokeMethod('fakeDeviceGone');
    } on PlatformException catch (e) {
      debugPrint('fakeDeviceGone error: ${e.message}');
    } on MissingPluginException {
      debugPrint('fakeDeviceGone: platform not available');
    }
  }

  /// Simuliert eine einzelne Suche.
  static Future<void> fakeScan(bool found, int rssi) async {
    try {
      await _channel.invokeMethod('fakeScan', {'found': found, 'rssi': rssi});
    } on PlatformException catch (e) {
      debugPrint('fakeScan error: ${e.message}');
    } on MissingPluginException {
      debugPrint('fakeScan: platform not available');
    }
  }

  /// Aktualisiert das Car-Widget mit den neuesten Parkplatz-Daten.
  static Future<void> updateWidget(Map<String, dynamic>? spot) async {
    try {
      await _channel.invokeMethod('updateWidget', spot);
    } on PlatformException catch (e) {
      debugPrint('updateWidget error: ${e.message}');
    } on MissingPluginException {
      debugPrint('updateWidget: platform not available');
    }
  }

  /// Signalisiert dem Hintergrund-Lauf, dass er beendet ist.
  static Future<void> backgroundDone() async {
    try {
      await _channel.invokeMethod('backgroundDone');
    } on PlatformException catch (e) {
      debugPrint('backgroundDone error: ${e.message}');
    } on MissingPluginException {
      debugPrint('backgroundDone: platform not available');
    }
  }

  /// Holt Lautstärke-Info.
  static Future<Map<String, dynamic>> getVolumeInfo() async {
    try {
      final result = await _channel.invokeMethod('getVolumeInfo');
      if (result is Map<Object?, Object?>) {
        return Map<String, dynamic>.from(result);
      }
      return {};
    } on PlatformException catch (e) {
      debugPrint('getVolumeInfo error: ${e.message}');
      return {};
    } on MissingPluginException {
      return {};
    }
  }

  /// Wendet Lautstärke-Profil an.
  static Future<void> applyVolumeNow() async {
    try {
      await _channel.invokeMethod('applyVolumeNow');
    } on PlatformException catch (e) {
      debugPrint('applyVolumeNow error: ${e.message}');
    } on MissingPluginException {
      debugPrint('applyVolumeNow: platform not available');
    }
  }

  /// Stellt Lautstärke zurück.
  static Future<void> restoreVolumeNow() async {
    try {
      await _channel.invokeMethod('restoreVolumeNow');
    } on PlatformException catch (e) {
      debugPrint('restoreVolumeNow error: ${e.message}');
    } on MissingPluginException {
      debugPrint('restoreVolumeNow: platform not available');
    }
  }

  /// Öffnet Nicht-stören-Zugriff-Einstellungen.
  static Future<void> openDndSettings() async {
    try {
      await _channel.invokeMethod('openDndSettings');
    } on PlatformException catch (e) {
      debugPrint('openDndSettings error: ${e.message}');
    } on MissingPluginException {
      debugPrint('openDndSettings: platform not available');
    }
  }

  /// Listet alle gekoppelten Geräte auf.
  static Future<List<Map<String, dynamic>>> listBondedDevices() async {
    try {
      final result = await _channel.invokeMethod('listBondedDevices');
      if (result is List) {
        return List<Map<String, dynamic>>.from(
          result.cast<Object?>().map((e) {
            if (e is Map<Object?, Object?>) {
              return Map<String, dynamic>.from(e);
            }
            return <String, dynamic>{};
          }),
        );
      }
      return [];
    } on PlatformException catch (e) {
      debugPrint('listBondedDevices error: ${e.message}');
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Holt Kopfhörer-Status (ausgewählte Geräte mit Verbindungszustand).
  static Future<List<Map<String, dynamic>>> getHeadphones() async {
    try {
      final result = await _channel.invokeMethod('getHeadphones');
      if (result is List) {
        return List<Map<String, dynamic>>.from(
          result.cast<Object?>().map((e) {
            if (e is Map<Object?, Object?>) {
              return Map<String, dynamic>.from(e);
            }
            return <String, dynamic>{};
          }),
        );
      }
      return [];
    } on PlatformException catch (e) {
      debugPrint('getHeadphones error: ${e.message}');
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Löscht einen gespeicherten Kopfhörer-Ort.
  static Future<void> forgetHeadphone(String address) async {
    try {
      await _channel.invokeMethod('forgetHeadphone', {'address': address});
    } on PlatformException catch (e) {
      debugPrint('forgetHeadphone error: ${e.message}');
    } on MissingPluginException {
      debugPrint('forgetHeadphone: platform not available');
    }
  }

  /// Fahrmodus-Einstellungen (Aufbau siehe PLAN_FAHRMODUS_SCHRITT1.md).
  static Future<Map<String, dynamic>> getDriveConfig() async {
    try {
      final result = await _channel.invokeMethod('getDriveConfig');
      if (result is Map) return _deepMap(result);
      return defaultDriveConfig();
    } on PlatformException catch (e) {
      debugPrint('getDriveConfig error: ${e.message}');
      return defaultDriveConfig();
    } on MissingPluginException {
      return defaultDriveConfig();
    }
  }

  static Map<String, dynamic> defaultDriveConfig() => {
    'enabled': false,
    'openMaps': true,
    'split': true,
    'apps': <String, dynamic>{},
    'senders': <dynamic>[],
    'audio': <String, dynamic>{'headphones': '', 'bluetooth': '', 'speaker': ''},
    'media': 'auto',
    'pauseApps': <dynamic>[],
    'overlay': <String, dynamic>{
      'portrait': 'top',
      'landscape': 'right',
      'seconds': 10,
      'large': false,
    },
    'reply': <String, dynamic>{
      'handsFree': true,
      'send': 'confirm',
      'listenSeconds': 5,
    },
  };

  static Map<String, dynamic> _deepMap(Map<dynamic, dynamic> map) =>
      map.map((k, v) => MapEntry(k.toString(), _deepValue(v)));

  static dynamic _deepValue(dynamic value) {
    if (value is Map) return _deepMap(value);
    if (value is List) return value.map(_deepValue).toList();
    return value;
  }

  static Future<void> setDriveConfig(Map<String, dynamic> config) async {
    try {
      await _channel.invokeMethod('setDriveConfig', config);
    } on PlatformException catch (e) {
      debugPrint('setDriveConfig error: ${e.message}');
    } on MissingPluginException {
      debugPrint('setDriveConfig: platform not available');
    }
  }

  /// Installierte bekannte Messenger: `package` und `label`.
  static Future<List<Map<String, String>>> driveApps() async {
    try {
      final result = await _channel.invokeMethod('driveApps');
      if (result is! List) return [];
      return result
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v.toString())))
          .toList();
    } on PlatformException catch (e) {
      debugPrint('driveApps error: ${e.message}');
      return [];
    } on MissingPluginException {
      return [];
    }
  }

  /// Testnachricht; liefert die angewendete Stufe bzw. `off`.
  static Future<String?> driveTest() async {
    try {
      final result = await _channel.invokeMethod('driveTest');
      return result is String ? result : null;
    } on PlatformException catch (e) {
      debugPrint('driveTest error: ${e.message}');
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Zustand für die Fahransicht: `enabled`, `session`, `paused`, `testing`,
  /// `active` und `messages` (neueste zuerst). Leer, wenn nicht verfügbar.
  static Future<Map<String, dynamic>> driveState() async {
    try {
      final result = await _channel.invokeMethod('driveState');
      if (result is Map) return _deepMap(result);
      return {};
    } on PlatformException catch (e) {
      debugPrint('driveState error: ${e.message}');
      return {};
    } on MissingPluginException {
      return {};
    }
  }

  /// Fahrmodus für diese Fahrt aus (true) bzw. wieder an.
  static Future<void> drivePause(bool paused) => _call('drivePause', paused);

  /// Fahrmodus-Test ohne Auto starten bzw. beenden.
  static Future<void> driveTestMode(bool on) => _call('driveTestMode', on);

  /// Liest eine Nachricht der Liste vor; `time` findet sie auch, wenn neue dazukamen.
  static Future<void> driveSpeak(int index, {int? time}) =>
      _call('driveSpeak', {'index': index, 'time': time});

  /// Antwort per Sprache auf die Nachricht mit diesem Zeitstempel starten.
  static Future<void> driveReply(int time) => _call('driveReply', {'time': time});

  /// Öffnet eine andere App. false = nicht möglich.
  static Future<bool> openApp(String package) async {
    try {
      final result = await _channel.invokeMethod('openApp', {'package': package});
      return result == true;
    } on PlatformException catch (e) {
      debugPrint('openApp error: ${e.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> _call(String method, Object argument) async {
    try {
      await _channel.invokeMethod(method, argument);
    } on PlatformException catch (e) {
      debugPrint('$method error: ${e.message}');
    } on MissingPluginException {
      debugPrint('$method: platform not available');
    }
  }
}
