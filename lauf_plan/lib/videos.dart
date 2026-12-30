import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// Erklärvideos: YouTube-Suche nach der richtigen Ausführung.
// Bewusst eine Suche statt fester Video-Links – die gehen nie kaputt,
// auch wenn einzelne Videos gelöscht werden.
// Nur für das Beintraining (Einheit C).
// Schlüssel = Übungsname aus dem Plan. Wert = Suchbegriff oder fester Link
// (beginnt mit https://, z. B. ein vom Nutzer ausgesuchtes Video).
const Map<String, String> exerciseVideos = {
  // Einheit C
  'Kniebeuge (Langhantel)': 'Kniebeuge Langhantel richtige Ausführung',
  'Rumänisches Kreuzheben': 'Rumänisches Kreuzheben richtige Ausführung',
  'Bulgarian Split Squat': 'Bulgarian Split Squat richtige Ausführung',
  'Wadenheben einbeinig halten': 'Wadenheben einbeinig Achillessehne isometrisch',
  'Copenhagen Plank': 'Copenhagen Plank Adduktoren Anleitung',
  'Wadenheben beidbeinig': 'Wadenheben beidbeinig stehend richtige Ausführung',
  'Glute Bridge': 'Glute Bridge richtige Ausführung',
  'Dead Bug': 'Dead Bug Übung richtige Ausführung',
  'Seitstütz': 'Seitstütz richtige Ausführung',
  // Aus früheren Plänen (im Plan-Editor weiter wählbar)
  'Hip Thrust': 'Hip Thrust Langhantel richtige Ausführung',
  'Einbeiniges Kreuzheben (KH)': 'Einbeiniges Kreuzheben Kurzhantel Ausführung',
  'Monster Walks mit Band': 'Monster Walks Miniband Ausführung',
  'Tibialis Raises': 'https://youtube.com/shorts/3p30KbEgJbo', // vom Nutzer gewählt
  'Finisher': 'Schlitten schieben Sled Push Technik',
};

Uri videoUri(String query) => query.startsWith('https://')
    ? Uri.parse(query)
    : Uri.https('www.youtube.com', '/results', {'search_query': query});

/// [query]: Suchbegriff oder Link (siehe videoFor in main.dart).
Future<void> openVideo(BuildContext context, String query) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var ok = false;
  try {
    ok = await launchUrl(videoUri(query), mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok) {
    messenger?.showSnackBar(
        const SnackBar(content: Text('Video konnte nicht geöffnet werden.')));
  }
}

class VideoButton extends StatelessWidget {
  final String query;
  const VideoButton({super.key, required this.query});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => openVideo(context, query),
      icon: const Icon(Icons.smart_display_outlined),
      label: const Text('Erklärvideo ansehen'),
    );
  }
}
