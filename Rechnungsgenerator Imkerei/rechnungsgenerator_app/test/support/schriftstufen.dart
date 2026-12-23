/// Die Schriftstufen, bei denen jeder Bildschirm aufgebaut wird.
///
/// Klaas stellt die Schrift am Handy groß — er prüft die App mit der
/// größten Stufe, die Android anbietet, und die Prüfliste sagt das auch
/// so (Nr. 451 stellt sie am Ende zurück). Ein Bildschirm, der nur bei
/// Normalschrift aufgeht, nützt ihm nichts.
///
/// `2.0` ist diese größte Stufe. Dazwischen wird nicht geprüft: Läuft
/// eine Zeile bei 1.3 über, läuft sie bei 2.0 erst recht über — die
/// Stufe dazwischen fände nichts Eigenes und verdoppelte nur die
/// Laufzeit. Gemessen wurde das: Vor Build 99 waren alle acht Stellen,
/// die bei 1.3 oder 1.6 überliefen, auch bei 2.0 dabei.
const List<double> schriftstufen = <double>[1.0, 2.0];

/// Der Zusatz am Testnamen, damit im Protokoll steht, welche Stufe rot
/// wurde. Bei Normalschrift steht nichts dabei.
String beiSchrift(double stufe) =>
    stufe == 1.0 ? '' : ' (Schrift ×${stufe.toStringAsFixed(1)})';
