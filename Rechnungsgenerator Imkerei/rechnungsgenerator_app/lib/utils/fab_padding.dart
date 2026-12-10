import 'package:flutter/widgets.dart';

/// Der Platz, den eine Liste unten frei lassen muss, wenn ein Schwebeknopf
/// darüber liegt.
///
/// Warum nicht einfach eine Zahl: Der Knopf wird mit der Systemschrift größer.
/// Bei festem Polster legt er sich auf die letzte Zeile der Liste — und die
/// letzte Zeile ist oft die, zu der man gescrollt hat, weil man sie braucht.
///
/// Die Zahl steht hier einmal. Vorher stand `scale(96)` in siebzehn
/// Bildschirmen; jeder hätte sie einzeln falsch machen können.
///
/// 96 ist der Platz bei gewöhnlicher Schrift: ein `FloatingActionButton` ist
/// 56 hoch, dazu sein Abstand nach unten und etwas Luft, damit man sieht, dass
/// unter dem Knopf nichts mehr kommt.
double fabPadding(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(96);
