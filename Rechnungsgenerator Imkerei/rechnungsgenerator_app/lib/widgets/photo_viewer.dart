import 'dart:io';

import 'package:flutter/material.dart';

/// Ein Bild bildschirmfüllend ansehen – zum Zoomen und Wischen.
///
/// Gebraucht wird das überall dort, wo Bilder nur als Vorschau stehen: im
/// Fehlerbericht und bei den hinterlegten Dateien. Ein Aufkleber, den man
/// auf dem Daumennagel nicht lesen kann, ist kein Beleg.
///
/// [paths] sind die Bilder in der Reihenfolge, in der sie dastehen;
/// [startIndex] ist das angetippte. [title] steht oben – ohne ihn zählt die
/// Leiste mit („Bild 2 von 3"), und bei einem einzelnen Bild steht dort
/// schlicht „Bild".
Future<void> showPhotos(
  BuildContext context,
  List<String> paths, {
  int startIndex = 0,
  String? title,
}) {
  if (paths.isEmpty) return Future<void>.value();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          PhotoViewer(paths: paths, startIndex: startIndex, title: title),
    ),
  );
}

/// Die Seite hinter [showPhotos]. Steht hier offen, damit sie sich prüfen
/// lässt, ohne einen Navigator aufzubauen.
class PhotoViewer extends StatefulWidget {
  final List<String> paths;
  final int startIndex;
  final String? title;

  const PhotoViewer({
    super.key,
    required this.paths,
    this.startIndex = 0,
    this.title,
  });

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _seiten;
  late int _jetzt;

  @override
  void initState() {
    super.initState();
    // Ein Index außerhalb der Liste wäre ein Fehler im Aufrufer, soll aber
    // nicht den Bildschirm zerreißen: dann eben das erste Bild.
    _jetzt = (widget.startIndex >= 0 && widget.startIndex < widget.paths.length)
        ? widget.startIndex
        : 0;
    _seiten = PageController(initialPage: _jetzt);
  }

  @override
  void dispose() {
    _seiten.dispose();
    super.dispose();
  }

  /// Was oben steht. Mit eigenem Titel dieser; sonst die Zählung, damit man
  /// weiß, ob noch eins kommt.
  String get _kopf {
    if (widget.title != null) return widget.title!;
    if (widget.paths.length < 2) return 'Bild';
    return 'Bild ${_jetzt + 1} von ${widget.paths.length}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_kopf),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Schließen',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: PageView.builder(
        controller: _seiten,
        itemCount: widget.paths.length,
        onPageChanged: (i) => setState(() => _jetzt = i),
        itemBuilder: (_, i) => Center(
          child: InteractiveViewer(
            maxScale: 6,
            child: Image.file(
              File(widget.paths[i]),
              // Hier darf ein kaputtes Bild nicht verschwinden: Angetippt
              // hat es der Imker mit Absicht, und ein schwarzer Bildschirm
              // sähe aus, als hinge die App.
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Dieses Bild lässt sich nicht mehr lesen.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
