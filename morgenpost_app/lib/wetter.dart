import 'dart:convert';

import 'package:http/http.dart' as http;

const _wmo = {
  0: 'klar', 1: 'überwiegend klar', 2: 'teils bewölkt', 3: 'bedeckt', 45: 'Nebel', 48: 'Reifnebel',
  51: 'leichter Niesel', 53: 'Niesel', 55: 'starker Niesel', 56: 'gefrierender Niesel', 57: 'gefrierender Niesel',
  61: 'leichter Regen', 63: 'Regen', 65: 'starker Regen', 66: 'gefrierender Regen', 67: 'gefrierender Regen',
  71: 'leichter Schneefall', 73: 'Schneefall', 75: 'starker Schneefall', 77: 'Schneegriesel',
  80: 'Regenschauer', 81: 'Regenschauer', 82: 'heftige Schauer', 85: 'Schneeschauer', 86: 'Schneeschauer',
  95: 'Gewitter', 96: 'Gewitter mit Hagel', 99: 'Gewitter mit Hagel',
};

class Ort {
  Ort(this.name, this.breite, this.laenge);
  final String name;
  final double breite;
  final double laenge;
}

/// Ortssuche über Open-Meteo (kostenlos, ohne Schlüssel).
Future<List<Ort>> sucheOrt(String name) async {
  final r = await http
      .get(Uri.https('geocoding-api.open-meteo.com', '/v1/search',
          {'name': name, 'count': '8', 'language': 'de', 'format': 'json'}))
      .timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw Exception('Ortssuche fehlgeschlagen (${r.statusCode})');
  final liste = (jsonDecode(r.body) as Map)['results'] as List? ?? [];
  return liste.map((o) {
    final m = o as Map;
    final zusatz = [m['admin1'], m['country']].whereType<String>().join(', ');
    return Ort('${m['name']}${zusatz.isEmpty ? '' : ' ($zusatz)'}', (m['latitude'] as num).toDouble(),
        (m['longitude'] as num).toDouble());
  }).toList();
}

/// Wetter für heute und morgen – oder null, wenn nicht verfügbar.
Future<Map<String, dynamic>?> holeWetter(String ort, double? breite, double? laenge) async {
  if (breite == null || laenge == null) return null;
  try {
    final r = await http
        .get(Uri.https('api.open-meteo.com', '/v1/forecast', {
          'latitude': '$breite',
          'longitude': '$laenge',
          'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max,sunrise,sunset',
          'timezone': 'auto',
          'forecast_days': '2',
        }))
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return null;
    final d = (jsonDecode(r.body) as Map)['daily'] as Map;
    List l(String k) => d[k] as List;
    final tage = <Map<String, dynamic>>[];
    for (var i = 0; i < 2; i++) {
      tage.add({
        'name': i == 0 ? 'Heute' : 'Morgen',
        'text': _wmo[(l('weather_code')[i] as num).toInt()] ?? '–',
        'max': (l('temperature_2m_max')[i] as num).round(),
        'min': (l('temperature_2m_min')[i] as num).round(),
        'regen': l('precipitation_probability_max')[i] ?? 0,
        'wind': (l('wind_speed_10m_max')[i] as num).round(),
        'aufgang': (l('sunrise')[i] as String).split('T').last,
        'untergang': (l('sunset')[i] as String).split('T').last,
      });
    }
    return {'ort': ort.split(' (').first, 'tage': tage};
  } catch (_) {
    return null;
  }
}
