# So wird hier gearbeitet

Klaas ist Imker und schreibt diese App für den eigenen Betrieb. Antworten auf
Deutsch, Code-Namen englisch, Kommentare und Beschriftungen deutsch.

## Dauerauftrag: die Pläne laufen weiter

**In jeder Sitzung gilt:** Sobald wieder Nutzungsguthaben da ist, wird an den
abgesprochenen Plänen weitergearbeitet — chronologisch, ein Build nach dem
anderen, ohne dass Klaas es neu anstoßen muss. Dafür gibt es eine Aufgabe im
Zeitplan, die diese Sitzung alle zwei Stunden weckt. Fehlt sie (neue Sitzung),
wird sie angelegt.

**Damit immer etwas zu tun da ist, muss ein genehmigter Vorrat da sein.**
Klaas kommt nicht jederzeit ans Handy; läuft die Arbeit leer, während er weg
ist, ist die Zeit verloren. Darum:

* **Nach jedem fertigen Build** – nicht erst, wenn nichts mehr da ist – werden
  die nächsten, noch nicht genehmigten Pläne **kompakt** vorgelegt und zur
  Genehmigung gestellt. Lieber zwei oder drei auf einmal, damit ein Vorrat
  entsteht.
* **Am Anfang jeder Sitzung** wird nachgesehen, wie viel Genehmigtes noch
  aussteht. Reicht es nicht für eine längere Abwesenheit, wird gefragt, bevor
  gebaut wird.
* Den Guthabenstand selbst sieht Claude **nicht**. Es gibt keine Anzeige dafür.
  Darum wird früh gefragt und nicht erst, wenn es knapp wird — ein Abbruch
  mitten im Bau ist das einzige Zeichen, und dann ist es zu spät zum Fragen.

Was **nicht** genehmigt ist, wird auch im Dauerbetrieb nicht gebaut. Dann wird
der Plan hingeschrieben und gewartet.

## Pläne

* Erst den Plan zusammen mit Klaas, dann bauen.
* Pläne **kompakt**: alles, was er zum Entscheiden braucht, mehr nicht.
* Fleißarbeit (Tests schreiben, Mutationsrunden, Umbenennungen, Dokumente
  fortschreiben) geben Agenten mit dem Modell **haiku**. Kontrolliert wird am
  Ende selbst — jeder Diff wird gelesen, bevor er verbucht wird.

## Ein Build ist erst fertig, wenn das alles stimmt

1. `flutter analyze --no-fatal-warnings --no-fatal-infos` → 0 Fehler, 0 Warnungen.
2. `flutter test` → alles grün.
3. Eine **Mutationsrunde** über die neuen Regeln: jede Regel absichtlich kaputt
   machen und sehen, ob ein Test rot wird. Die Mutationen laufen auf einer Kopie
   im Scratchpad, **nie** im Projekt. Was überlebt, bekommt einen Test.
4. Jeden Diff selbst lesen.
5. Die Buildnummer in **beiden** Dateien: `lib/build_info.dart` (`kBuildNumber`)
   und `pubspec.yaml` (`version: 1.0.0+N`). Die CI prüft, dass sie gleich sind.
6. Das Prüfdokument fortschreiben — siehe den eigenen Abschnitt darunter.
   Das ist keine Nacharbeit, sondern Teil des Builds.
7. Commit mit den Trailern, pushen, CI beobachten (mit `Monitor`, **nie** mit
   `sleep`), beide APK-Links melden.

## Die Prüf-PDF wächst mit — jedes Mal

`docs/BeeBrain-Gerätetest.md` ist die Liste, mit der Klaas die App am Gerät
durchgeht. **Jeder Build erweitert sie**, und die PDF wird **jedes Mal** neu
gedruckt:

```
node docs/geraetetest-pdf.mjs
```

Was dabei gilt:

* **Jede neue Funktion bekommt ihre Prüfzeile(n)** — was man tut, was dastehen
  muss. Nicht „Wärmeschrank prüfen", sondern der Weg: antippen, eingeben, was
  erscheint.
* **Ein eigener Block „Ganz neu (Build N)" ganz vorn**, damit er zuerst prüfen
  kann, was sich geändert hat, ohne das ganze Dokument zu lesen. Der Block des
  vorigen Builds bleibt stehen, bis Klaas ihn abgehakt hat.
* **Geänderte Zeilen werden berichtigt**, nicht ergänzt: die Zeile in Teil F mit
  Buildnummer und Datenbankversion muss nach jedem Build stimmen.
* **Zahlen, mit denen man nicht prüfen kann, werden ersetzt.** Eine Meldung nach
  48 Stunden ist keine Prüfung — dann steht dort eine Maßnahme über zwei
  Minuten.
* **Was der Build noch nicht kann, steht dabei.** Sonst sucht er am Gerät nach
  etwas, das es erst im nächsten gibt.

Markdown geändert und PDF nicht gedruckt heißt: **der Build ist nicht fertig.**
Der Ausdruck ist das, womit am Gerät gearbeitet wird; ein Text ohne Ausdruck
hilft dort nicht.

## Git

* Entwickelt wird auf `claude/youthful-ride-ps4nsg`. Auf keinen anderen Branch
  pushen.
* **Keinen Pull Request anlegen**, außer Klaas sagt es ausdrücklich.
* Commit-Nachricht endet mit:

  ```
  Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
  Claude-Session: <Link zur Sitzung>
  ```
* Kein Modellname in Commits, Code-Kommentaren oder sonst etwas, was ins
  Repository geht.
* **Niemals** mit `git checkout --` etwas zurücknehmen, solange unverbuchte
  Arbeit dasteht.

## Was nicht ins Repository darf

* `beebrain.jks` und jedes andere Schlüsselmaterial — das Repository ist
  öffentlich.
* Passwörter werden **nicht** im Chat erfragt oder genannt. Das TP-Link-Passwort
  liegt nie auf dem Handy, nur abgeleitete Prüfwerte.
* Klaas' E-Mail-Adressen sind privat und gehen ohne ausdrückliche Zustimmung an
  keinen fremden Dienst.

## Notion

Umgesetzte Ideen kommen auf **„In Bearbeitung"**. Auf **„Umgesetzt"** erst,
wenn Klaas es am Gerät geprüft hat.

## Was die Umgebung hier kann und nicht kann

* Flutter liegt in `/opt/flutter`: jeder Bash-Aufruf beginnt mit
  `export PATH="$PATH:/opt/flutter/bin"`.
* Die App liegt in `Rechnungsgenerator Imkerei/rechnungsgenerator_app`, das Git
  liegt eine Ebene darüber. Absolute Pfade benutzen, das Arbeitsverzeichnis
  springt.
* GitHub geht über `gh api` (REST), nicht über `gh pr`/`gh issue`.

## Fallen in diesem Projekt

* **Fremdschlüssel sind aus.** Nirgends steht `PRAGMA foreign_keys`, also feuert
  `ON DELETE CASCADE` nie. Aufgeräumt wird von Hand in `deleteHoneyBucket` und
  Geschwistern.
* **`package:collection` ist keine Abhängigkeit** — kein `firstOrNull`.
* **`flutter_local_notifications` ist in diesem Projekt unbrauchbar** (Desugaring
  gegen AGP 9.1.0). Meldungen laufen über eigenes Kotlin:
  `android/app/src/main/kotlin/com/klaasotte/beebrain/WarmerAlarms.kt`.
* Kennungen über `const Uuid().v4()`. Ein `AppUtils.generateId` gibt es nicht.
* Tests laufen gegen `sqflite_common_ffi` im Speicher. Manche bauen nur
  Teilschemata — wer eine Tabelle neu braucht, muss sie dort mit anlegen.

## Haltung im Code

* **Ableiten statt speichern.** Was sich aus vorhandenen Zeilen rechnen lässt,
  bekommt keine Spalte.
* **Eine Regel an einer Stelle.** Dieselbe Rechnung zweimal hinzuschreiben ist
  ein Fehler, auch wenn beide Fassungen stimmen.
* **Geraten wird nicht.** Lieber nachfragen als eine Zahl erfinden.
* **Keine falschen Versprechen in der Oberfläche.** Ein Knopf, der nichts tut,
  ein Aufkleber, der ins Leere führt, ein Satz, der eine Meldung zusagt, die
  nicht kommt — das ist schlimmer als eine fehlende Stelle.
* Kein toter Code.
