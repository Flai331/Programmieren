import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

// ═══════════════════════════════════════════════════════════════
//  INVOICE LAYOUT CANVAS
//  A4-Vorschau mit verschiebbaren / skalierbaren / spiegelbaren
//  Bausteinen (Logo, Header, Texte, Tabelle, etc.)
// ═══════════════════════════════════════════════════════════════

class ElementPos {
  final double x;
  final double y;
  final double w;
  final double h;
  final bool flipH;
  final bool flipV;

  const ElementPos({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.flipH = false,
    this.flipV = false,
  });

  Map<String, dynamic> toJson() =>
      {'x': x, 'y': y, 'w': w, 'h': h, 'fh': flipH, 'fv': flipV};

  factory ElementPos.fromJson(Map<String, dynamic> j) => ElementPos(
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        w: (j['w'] as num).toDouble(),
        h: (j['h'] as num).toDouble(),
        flipH: j['fh'] as bool? ?? false,
        flipV: j['fv'] as bool? ?? false,
      );

  ElementPos copyWith({
    double? x,
    double? y,
    double? w,
    double? h,
    bool? flipH,
    bool? flipV,
  }) =>
      ElementPos(
        x: x ?? this.x,
        y: y ?? this.y,
        w: w ?? this.w,
        h: h ?? this.h,
        flipH: flipH ?? this.flipH,
        flipV: flipV ?? this.flipV,
      );
}

/// Definition eines Layout-Elements
class LayoutElement {
  final String id;
  final String label;
  final Widget Function(BuildContext) builder;
  final bool isImage;
  final VoidCallback? onDoubleTap;

  const LayoutElement({
    required this.id,
    required this.label,
    required this.builder,
    this.isImage = false,
    this.onDoubleTap,
  });
}

/// Hält [wert] zwischen [unten] und [oben] — auch dann, wenn [oben]
/// unter [unten] liegt.
///
/// Dart wirft bei `clamp(unten, oben)`, sobald `unten > oben` ist. Genau
/// das passiert bei einem Element, das über den Blattrand hinausragt:
/// `refWidth - pos.w` wird dann negativ, und das bloße Anfassen des
/// Elements ließ die App abstürzen. Statt zu werfen schlägt das Element
/// am äußersten Platz an, den es noch geben kann — links am Blattrand,
/// oder auf der Mindestgröße.
///
/// Steht bewusst hier draußen und nicht im State: So prüft ein Test die
/// Regel unmittelbar, statt sie durch acht Ziehgesten hindurch zu raten.
double haltZwischen(double wert, double unten, double oben) =>
    oben <= unten ? unten : wert.clamp(unten, oben);

/// Zug-Erkenner für Element und Griffe, der einer scrollenden Seite
/// zuvorkommt.
///
/// Ein gewöhnlicher Zug-Erkenner wartet den doppelten Weg ab wie das
/// Scrollen; senkrecht gewinnt darum immer die Seite. Dieser meldet sich
/// schon beim selben Weg — und weil er tiefer im Baum liegt, ist er dann
/// zuerst dran. Bewusst nicht schon beim Aufsetzen des Fingers: Damit
/// ginge jedes Antippen und Doppeltippen verloren.
class _VorrangPan extends PanGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved.abs() >
      computeHitSlop(pointerDeviceKind, gestureSettings);
}

/// Das Orange, in dem Rahmen, Griffe und Ecke des ausgewählten
/// Elements gezeichnet werden.
const Color _orange = Color(0xFFfda085);

class InvoiceLayoutCanvas extends StatefulWidget {
  final List<LayoutElement> elements;
  final Map<String, ElementPos> initialLayout;
  final void Function(Map<String, ElementPos>) onLayoutChanged;

  const InvoiceLayoutCanvas({
    super.key,
    required this.elements,
    required this.initialLayout,
    required this.onLayoutChanged,
  });

  /// Default-Layout für alle Elemente (Standard-Rechnung)
  /// Koordinaten in PIXEL bezogen auf A4-Canvas-Breite (wird relativ skaliert).
  /// Canvas-Breite Referenz = 595 (A4 in Punkten bei 72 DPI).
  static Map<String, ElementPos> defaultLayout() {
    return {
      'header_image': const ElementPos(x: 20, y: 20, w: 555, h: 60),
      'logo': const ElementPos(x: 470, y: 90, w: 90, h: 90),
      // Firmenname-Überschrift links oben (unter Header-Bild)
      'company_header':
          const ElementPos(x: 57, y: 100, w: 450, h: 35),
      // DIN 5008 Form B — Anschriftenfeld: x=20mm, y=45mm, w=85mm, h=45mm
      // Rücksendezone (oben 17.7mm = 50pt): Mini-Absender
      'company_address':
          const ElementPos(x: 57, y: 142, w: 241, h: 50),
      // Anschriftzone (unten 27.3mm = 78pt): Empfänger
      'customer_address':
          const ElementPos(x: 57, y: 178, w: 241, h: 110),
      'invoice_meta':
          const ElementPos(x: 320, y: 178, w: 250, h: 110),
      'items_table':
          const ElementPos(x: 55, y: 340, w: 520, h: 200),
      'additional_info': const ElementPos(x: 55, y: 292, w: 520, h: 44),
      'summary': const ElementPos(x: 320, y: 560, w: 255, h: 100),
      'bank_info': const ElementPos(x: 55, y: 700, w: 520, h: 80),
      'footer': const ElementPos(x: 55, y: 800, w: 520, h: 30),
    };
  }

  /// Encode layout + optional text overrides into one JSON string.
  static String encodeLayoutWithTexts(
    Map<String, ElementPos> layout,
    Map<String, String> texts,
  ) {
    final map = <String, dynamic>{};
    for (final e in layout.entries) {
      map[e.key] = e.value.toJson();
    }
    if (texts.isNotEmpty) map['_texts'] = texts;
    return jsonEncode(map);
  }

  /// Extract custom text overrides from layoutJson.
  static Map<String, String> decodeTexts(String? json) {
    if (json == null || json.isEmpty) return {};
    try {
      final raw = jsonDecode(json) as Map<String, dynamic>;
      final texts = raw['_texts'];
      if (texts is Map) return texts.cast<String, String>();
    } catch (_) {}
    return {};
  }

  static Map<String, ElementPos> decodeLayout(String? json) {
    final defaults = defaultLayout();
    if (json == null || json.isEmpty) return defaults;
    try {
      final raw = jsonDecode(json) as Map<String, dynamic>;
      // Skip internal meta-keys (e.g. _texts)
      final posEntries = raw.entries.where((e) => !e.key.startsWith('_'));
      final saved = Map.fromEntries(posEntries).map((k, v) =>
          MapEntry(k, ElementPos.fromJson(v as Map<String, dynamic>)));

      // Migration: alte Layouts ohne company_header-Key wurden vor DIN-5008-
      // Refactor gespeichert und haben Absender/Empfänger an Kollisionsposition.
      // Adressblöcke auf neue DIN-Defaults zwingen, Header-Bild/Logo behalten.
      if (!raw.containsKey('company_header')) {
        const addressKeys = [
          'company_header',
          'company_address',
          'customer_address',
          'invoice_meta',
        ];
        for (final k in addressKeys) {
          saved[k] = defaults[k]!;
        }
      }

      // Migration: additional_info war früher bei y=542, jetzt y=292.
      // Alte gespeicherte Position zurücksetzen.
      if (saved['additional_info']?.y == 542) {
        saved['additional_info'] = defaults['additional_info']!;
      }

      // Defaults für Keys, die im gespeicherten Layout fehlen.
      final merged = <String, ElementPos>{...defaults, ...saved};
      return merged;
    } catch (_) {
      return defaults;
    }
  }

  @override
  State<InvoiceLayoutCanvas> createState() => _InvoiceLayoutCanvasState();
}

class _InvoiceLayoutCanvasState extends State<InvoiceLayoutCanvas> {
  late Map<String, ElementPos> _layout;
  String? _selectedId;

  // Referenz-Breite für Layout-Koordinaten (= A4 595pt bei 72 DPI)
  static const double refWidth = 595;
  static const double refHeight = 842;

  // Rahmen um das Blatt. Um ihn ist die Zeichenfläche innen kleiner.
  static const double _rahmen = 1;

  // Fingermaße in Bildschirmpunkten — bewusst ohne Maßstab.
  static const double _griffDicke = 24;

  @override
  void initState() {
    super.initState();
    _layout = Map<String, ElementPos>.from(widget.initialLayout);
    // Defaults für fehlende Elemente
    final defaults = InvoiceLayoutCanvas.defaultLayout();
    for (final e in widget.elements) {
      _layout[e.id] ??= defaults[e.id] ??
          const ElementPos(x: 50, y: 50, w: 200, h: 50);
    }
  }

  void _commit() => widget.onLayoutChanged(_layout);

  @override
  void didUpdateWidget(InvoiceLayoutCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final defaults = InvoiceLayoutCanvas.defaultLayout();
    for (final e in widget.elements) {
      _layout[e.id] ??= defaults[e.id] ??
          const ElementPos(x: 50, y: 50, w: 200, h: 50);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasW = constraints.maxWidth;
        final scale = canvasW / refWidth;
        final canvasH = refHeight * scale;

        return GestureDetector(
          onTap: () => setState(() => _selectedId = null),
          child: Container(
            width: canvasW,
            height: canvasH,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(
                  color: Colors.grey.shade400, width: _rahmen),
              boxShadow: const [
                BoxShadow(color: Colors.black12, blurRadius: 6),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (final el in widget.elements)
                  _buildElement(el, scale, canvasW, canvasH),
                // Nach allen Elementen, damit die Griffe obenauf liegen.
                for (final el in widget.elements)
                  if (el.id == _selectedId)
                    ..._buildHandles(
                      el,
                      scale,
                      Size(canvasW - 2 * _rahmen, canvasH - 2 * _rahmen),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildElement(
    LayoutElement el,
    double scale,
    double canvasW,
    double canvasH,
  ) {
    final pos = _layout[el.id] ??
        InvoiceLayoutCanvas.defaultLayout()[el.id] ??
        const ElementPos(x: 50, y: 50, w: 200, h: 50);
    final isSelected = _selectedId == el.id;

    return Positioned(
      left: pos.x * scale,
      top: pos.y * scale,
      width: pos.w * scale,
      height: pos.h * scale,
      child: GestureDetector(
        onTap: () => setState(() => _selectedId = el.id),
        onDoubleTap: el.onDoubleTap,
        // Verschieben lässt sich nur, was ausgewählt ist.
        //
        // Der Bogen liegt in einer scrollenden Seite, und der
        // Zug-Erkenner kommt ihr zuvor. Hätte ihn jedes Element, würde
        // jeder Wischer, der auf einem Element ansetzt, es verschieben
        // statt zu blättern — und [_commit] schreibt das sofort fest.
        // Das Kopfbild allein ist 555 von 595 Punkten breit, dort trifft
        // man kaum daneben. Angefasst wird also erst nach dem Antippen;
        // bis dahin blättert die Seite wie überall sonst.
        child: _zugFlaeche(
          aktiv: isSelected,
          onPanUpdate: (d) {
            setState(() {
              final newX = haltZwischen(
                  pos.x + d.delta.dx / scale, 0.0, refWidth - pos.w);
              final newY = haltZwischen(
                  pos.y + d.delta.dy / scale, 0.0, refHeight - pos.h);
              _layout[el.id] = pos.copyWith(x: newX, y: newY);
            });
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Inhalt mit Flip
              Positioned.fill(
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(
                      pos.flipH ? -1.0 : 1.0,
                      pos.flipV ? -1.0 : 1.0, 1.0),
                  child: Container(
                    decoration: isSelected
                        ? null
                        : BoxDecoration(
                            border: Border.all(
                              color: Colors.grey.shade200,
                              width: 0.5,
                            ),
                          ),
                    child: el.builder(context),
                  ),
                ),
              ),
              if (isSelected)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: _orange, width: 2),
                      ),
                    ),
                  ),
                ),
              // Label oben links
              if (isSelected)
                Positioned(
                  top: -18,
                  left: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    color: _orange,
                    child: Text(
                      el.label,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fläche, auf der ein Zug dem Bogen gehört und nicht der Seite.
  Widget _zugFlaeche({
    required GestureDragUpdateCallback onPanUpdate,
    required Widget child,
    HitTestBehavior? behavior,
    bool aktiv = true,
  }) {
    // Nicht aktiv heißt: gar kein Erkenner. Ein abgeschalteter würde
    // die Geste trotzdem der Seite streitig machen.
    if (!aktiv) return child;
    final einstellungen = MediaQuery.maybeGestureSettingsOf(context);
    return RawGestureDetector(
      behavior: behavior,
      gestures: {
        _VorrangPan: GestureRecognizerFactoryWithHandlers<_VorrangPan>(
          _VorrangPan.new,
          (erkenner) => erkenner
            ..gestureSettings = einstellungen
            ..onUpdate = onPanUpdate
            ..onEnd = (_) => _commit(),
        ),
      },
      child: child,
    );
  }

  /// Lage und Dicke zweier gegenüberliegender Griffe quer zur Kante.
  ///
  /// [anfang] und [ende] sind die beiden Elementkanten, [blatt] ist die
  /// Ausdehnung der Zeichenfläche in dieser Richtung. Ein Griff liegt
  /// außen an seiner Kante; reicht dort der Platz nicht, klappt er nach
  /// innen. Ein nach innen geklappter Griff bedeckt höchstens die Hälfte
  /// des Elements und wird dafür notfalls schmaler — sonst ließe es sich
  /// nicht mehr verschieben. So überlappen sich gegenüberliegende Griffe
  /// auch nie.
  ({double vor, double vorDicke, double nach, double nachDicke})
      _griffLagen(double anfang, double ende, double blatt) {
    final a = haltZwischen(anfang, 0, blatt);
    final b = haltZwischen(ende, 0, blatt);
    final vorInnen = anfang < _griffDicke;
    final nachInnen = ende + _griffDicke > blatt;
    final innen = math.min(_griffDicke, (b - a) / 2);
    final vorDicke = vorInnen ? innen : _griffDicke;
    final nachDicke = nachInnen ? innen : _griffDicke;
    return (
      vor: vorInnen ? a : a - _griffDicke,
      vorDicke: vorDicke,
      nach: nachInnen ? b - nachDicke : b,
      nachDicke: nachDicke,
    );
  }

  /// Anfang und Länge eines Griffs entlang seiner Kante: so lang wie die
  /// sichtbare Kante, mindestens aber fingerbreit.
  (double, double) _griffStrecke(double anfang, double ende, double blatt) {
    final a = haltZwischen(anfang, 0, blatt);
    final b = haltZwischen(ende, 0, blatt);
    final laenge = haltZwischen(b - a, _griffDicke, blatt);
    return (haltZwischen((a + b - laenge) / 2, 0, blatt - laenge), laenge);
  }

  /// Größengriffe und Spiegelknöpfe des ausgewählten Elements, in
  /// Koordinaten der Zeichenfläche. Im Element selbst wären sie nur dort
  /// anfassbar, wo sie auf dem Element liegen.
  List<Widget> _buildHandles(LayoutElement el, double scale, Size blatt) {
    final pos = _layout[el.id]!;
    final r = Rect.fromLTWH(pos.x * scale, pos.y * scale,
        pos.w * scale, pos.h * scale);

    final hoch = _griffLagen(r.top, r.bottom, blatt.height);
    final quer = _griffLagen(r.left, r.right, blatt.width);
    final (x, breite) = _griffStrecke(r.left, r.right, blatt.width);
    final (y, hoehe) = _griffStrecke(r.top, r.bottom, blatt.height);

    // Ist ein Griff oben oder links nach innen geklappt, rücken die
    // Spiegelknöpfe an ihm vorbei.
    final obenInnen = r.top < _griffDicke;
    final linksInnen = r.left < _griffDicke;
    // Dieselbe Frage für die andere Seite — danach richtet sich das
    // orange Quadrat der Ecke. Abgelesen an dem, was [_griffLagen]
    // entschieden hat: draußen fängt der Griff an der Elementkante
    // an, eingeklappt davor.
    final rechtsInnen = quer.nach < r.right;
    final untenInnen = hoch.nach < r.bottom;

    return [
      _kantenGriff(
        name: 'oben',
        el: el,
        scale: scale,
        rect: Rect.fromLTWH(x, hoch.vor, breite, hoch.vorDicke),
        waagrecht: true,
        onPanUpdate: (d) {
          setState(() {
            final cur = _layout[el.id]!;
            final dy = d.delta.dy / scale;
            final newY =
                haltZwischen(cur.y + dy, 0.0, cur.y + cur.h - 20);
            final newH = cur.h - (newY - cur.y);
            _layout[el.id] = cur.copyWith(y: newY, h: newH);
          });
        },
      ),
      _kantenGriff(
        name: 'unten',
        el: el,
        scale: scale,
        rect: Rect.fromLTWH(x, hoch.nach, breite, hoch.nachDicke),
        waagrecht: true,
        onPanUpdate: (d) {
          setState(() {
            final cur = _layout[el.id]!;
            final dy = d.delta.dy / scale;
            final newH =
                haltZwischen(cur.h + dy, 20.0, refHeight - cur.y);
            _layout[el.id] = cur.copyWith(h: newH);
          });
        },
      ),
      _kantenGriff(
        name: 'links',
        el: el,
        scale: scale,
        rect: Rect.fromLTWH(quer.vor, y, quer.vorDicke, hoehe),
        waagrecht: false,
        onPanUpdate: (d) {
          setState(() {
            final cur = _layout[el.id]!;
            final dx = d.delta.dx / scale;
            final newX =
                haltZwischen(cur.x + dx, 0.0, cur.x + cur.w - 20);
            final newW = cur.w - (newX - cur.x);
            _layout[el.id] = cur.copyWith(x: newX, w: newW);
          });
        },
      ),
      _kantenGriff(
        name: 'rechts',
        el: el,
        scale: scale,
        rect: Rect.fromLTWH(quer.nach, y, quer.nachDicke, hoehe),
        waagrecht: false,
        onPanUpdate: (d) {
          setState(() {
            final cur = _layout[el.id]!;
            final dx = d.delta.dx / scale;
            final newW =
                haltZwischen(cur.w + dx, 20.0, refWidth - cur.x);
            _layout[el.id] = cur.copyWith(w: newW);
          });
        },
      ),
      // Ecke unten rechts, auf demselben Weg wie die Kantengriffe:
      // draußen an der Ecke, und nur wo das Blatt zu Ende ist nach
      // innen geklappt. Früher lag sie immer **auf** dem Element — bei
      // einem kleinen Feld deckte sie dann die Griffstriche zu und bei
      // einem sehr kleinen auch die Mitte, mit der man es verschiebt.
      Positioned(
        left: quer.nach,
        top: hoch.nach,
        width: quer.nachDicke,
        height: hoch.nachDicke,
        child: GestureDetector(
          key: ValueKey('griff_ecke_${el.id}'),
          onTapUp: (d) =>
              _tippDurch(d, el, Offset(quer.nach, hoch.nach), scale),
          child: _zugFlaeche(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) {
              setState(() {
                final cur = _layout[el.id]!;
                final dx = d.delta.dx / scale;
                final dy = d.delta.dy / scale;
                final newW =
                    haltZwischen(cur.w + dx, 20.0, refWidth - cur.x);
                final newH =
                    haltZwischen(cur.h + dy, 20.0, refHeight - cur.y);
                _layout[el.id] = cur.copyWith(w: newW, h: newH);
              });
            },
            child: Align(
              // Das Quadrat sitzt an der Ecke des Elements: liegt der
              // Griff draußen, ist das seine obere linke Ecke; ist er
              // nach innen geklappt, seine untere rechte.
              alignment: Alignment(
                rechtsInnen ? 1 : -1,
                untenInnen ? 1 : -1,
              ),
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: _orange,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const Icon(Icons.open_in_full,
                    color: Colors.white, size: 10),
              ),
            ),
          ),
        ),
      ),
      // Flip-Buttons (nur bei Bildern). Zuletzt, damit kein Griff sie
      // verdeckt.
      if (el.isImage)
        Positioned(
          left: haltZwischen(
              (linksInnen ? quer.vor + quer.vorDicke : r.left) + 2,
              0,
              blatt.width - 48),
          top: haltZwischen(
              (obenInnen ? hoch.vor + hoch.vorDicke : r.top) + 2,
              0,
              blatt.height - 22),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniBtn(
                icon: Icons.swap_horiz,
                active: pos.flipH,
                onTap: () {
                  setState(() {
                    _layout[el.id] = pos.copyWith(flipH: !pos.flipH);
                  });
                  _commit();
                },
              ),
              const SizedBox(width: 4),
              _MiniBtn(
                icon: Icons.swap_vert,
                active: pos.flipV,
                onTap: () {
                  setState(() {
                    _layout[el.id] = pos.copyWith(flipV: !pos.flipV);
                  });
                  _commit();
                },
              ),
            ],
          ),
        ),
    ];
  }

  /// Ein Tipp auf einen Griff — kein Zug — geht an das Feld darunter.
  ///
  /// Die Griffe sind fingerbreit und liegen meist **neben** ihrem Feld.
  /// Dort fängt sonst eine unsichtbare Fläche Tipper ab, die dem
  /// Nachbarfeld galten: Man tippt auf den Adressblock und nichts
  /// geschieht, weil 24 Punkte Griff des Nachbarn darüberliegen.
  ///
  /// Liegt dort kein anderes Feld, bleibt es beim Nichtstun — die
  /// Auswahl aufzuheben, weil jemand einen Griff knapp verfehlt hat,
  /// wäre ärgerlicher als gar nichts zu tun.
  ///
  /// [ecke] ist die obere linke Ecke der Grifffläche in Koordinaten
  /// der Zeichenfläche; [scale] rechnet sie aufs Blatt zurück.
  void _tippDurch(
      TapUpDetails d, LayoutElement el, Offset ecke, double scale) {
    final punkt = (ecke + d.localPosition) / scale;
    // Von oben nach unten: Gezeichnet wird in der Reihenfolge von
    // `elements`, das letzte liegt also obenauf. Gesucht ist das
    // **oberste** Feld an dieser Stelle — das, was man dort sieht.
    for (final anderes in widget.elements.reversed) {
      final pos = _layout[anderes.id];
      if (pos == null) continue;
      final feld = Rect.fromLTWH(pos.x, pos.y, pos.w, pos.h);
      if (!feld.contains(punkt)) continue;
      // Ist das oberste das eigene — der Griff ist nach innen geklappt
      // und liegt auf seinem Feld —, bleibt alles, wie es ist. Ein Feld
      // auszuwählen, das hier gar nicht zu sehen ist, wäre schlimmer
      // als nichts zu tun.
      if (anderes.id != el.id) {
        setState(() => _selectedId = anderes.id);
      }
      return;
    }
  }

  /// Ein Griff an einer Kante: durchsichtige Fingerfläche mit einem
  /// schmalen Strich in der Mitte. [waagrecht] heißt obere oder untere
  /// Kante.
  Widget _kantenGriff({
    required String name,
    required LayoutElement el,
    required Rect rect,
    required bool waagrecht,
    required double scale,
    required GestureDragUpdateCallback onPanUpdate,
  }) {
    return Positioned.fromRect(
      rect: rect,
      child: MouseRegion(
        cursor: waagrecht
            ? SystemMouseCursors.resizeRow
            : SystemMouseCursors.resizeColumn,
        child: GestureDetector(
          key: ValueKey('griff_${name}_${el.id}'),
          onTapUp: (d) => _tippDurch(d, el, rect.topLeft, scale),
          child: _zugFlaeche(
            onPanUpdate: onPanUpdate,
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: Container(
                width: waagrecht ? 20 : 3,
                height: waagrecht ? 3 : 20,
                decoration: BoxDecoration(
                  color: _orange,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniBtn extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _MiniBtn({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: active
              ? _orange
              : Colors.black54,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Icon(icon, color: Colors.white, size: 12),
      ),
    );
  }
}
