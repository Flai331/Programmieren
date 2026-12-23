import 'package:flutter/material.dart';

/// Eine Listenzeile mit einem Anhang rechts, der bei großer Schrift
/// darunter rutscht.
///
/// Das Muster steht überall in der App: links Name und Beschreibung,
/// rechts eine Zahl, ein Datum oder ein Aufkleber mit dem Zustand. Der
/// linke Teil darf schrumpfen, der rechte nicht — und genau daran lief
/// es auseinander: Stellt Klaas die Schrift am Handy auf die größte
/// Stufe, wird der rechte Teil doppelt so breit, der linke gibt nicht
/// weiter nach, und die Zeile läuft über den Rand hinaus. Bis Build 98
/// war das an sechs Bildschirmen so, mit bis zu 269 Pixeln.
///
/// Darum wird hier gemessen statt geschätzt: Ist weniger Platz da, als
/// der Inhalt bei der eingestellten Schriftgröße braucht, stehen die
/// beiden Teile untereinander. Lieber eine höhere Zeile als ein halber
/// Zustand.
///
/// [engerAls] ist die Breite, die die Zeile bei **normaler** Schrift
/// nebeneinander braucht — die Schriftstufe wird daraufgerechnet. Die
/// Zahl kommt aus dem gemessenen Überlauf des jeweiligen Bildschirms,
/// nicht aus dem Gefühl.
class ZeileMitAnhang extends StatelessWidget {
  const ZeileMitAnhang({
    super.key,
    required this.inhalt,
    required this.anhang,
    required this.engerAls,
    this.abstand = 8,
  });

  /// Der Teil, der den Platz bekommt: Name, Beschreibung, Symbol.
  final Widget inhalt;

  /// Der Teil, der ganz dastehen muss: Zahl, Datum, Aufkleber.
  final Widget anhang;

  /// Ab welcher Breite nebeneinander, bei normaler Schrift.
  final double engerAls;

  /// Abstand zwischen beiden — waagerecht wie senkrecht.
  final double abstand;

  @override
  Widget build(BuildContext context) {
    final skala = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, raum) {
        if (raum.maxWidth >= skala.scale(engerAls)) {
          return Row(
            children: <Widget>[
              Expanded(child: inhalt),
              SizedBox(width: abstand),
              anhang,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            inhalt,
            SizedBox(height: abstand),
            anhang,
          ],
        );
      },
    );
  }
}
