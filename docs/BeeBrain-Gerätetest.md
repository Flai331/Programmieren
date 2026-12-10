# BeeBrain am Gerät prüfen

Stand: Build 65 · 10. Dezember 2026

Die Reihenfolge ist die, in der du die App wirklich benutzt: erst
einrichten, dann Völker, dann Honig, dann verkaufen, dann nachsehen. Wer
von oben nach unten durchgeht, hat am Ende einmal alles angefasst — und
jeder Schritt hat die Daten, die der nächste braucht.

Die rechte Spalte ist für dich: ein Haken, wenn es stimmt, sonst in zwei
Worten was anders soll. Was da steht, wird zum nächsten Block.

**Mach das in der Test-App** (eigenes Symbol „BeeBrain Test"). Sie hat in
„Mehr" ganz oben einen Knopf, der alles löscht — du kannst also mit
erfundenen Völkern und Rechnungen arbeiten und danach aufräumen, ohne an
deine echten Daten zu kommen.

---

## Fang hier an (das Neue aus Build 42–47)

Wenn du nur eine halbe Stunde hast, sind das die zwölf Sachen:

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Ort umbenennen zieht überall mit** | Volk → Standort antippen → am „Hausstand" den Stift → „Hausstand 1" → der Satz sagt vorher, was es trifft. Danach: steht das Volk am neuen Namen? Der Eimer im Keller auch? Ein gedrucktes Schild noch gültig? | |
| 2 | **Löschen ist gesperrt, solange etwas darauf steht** | Im selben Dialog den Mülleimer an einem Ort, an dem ein Volk steht → es muss stehenbleiben und sagen, wo der Name noch steht. | |
| 3 | **Lagerplatz = Ort + Platznummer** | Eimer → Lagerplatz → den Ort aus der Auswahl wählen (z. B. „Keller Regal") und als Platznummer `1` tippen → oben muss „Keller Regal · 1" stehen. Scanner und Ort-Blatt müssen den Eimer unter beidem finden. | |
| 4 | **Honigzukauf mit Preis** | Eimer anlegen, Herkunft „Gekauft", Imker, Gesamtpreis **oder** €/kg eintippen — das andere rechnet sich. Dann Auswertung → Abschnitt „Honig" → Zukauf in Euro und je kg. | |
| 5 | **Brief speichern** | Briefe → neuer Brief → Empfänger, Text, Faltmarken aus → speichern → zurück → wieder aufmachen: Text **und** Faltmarken-Einstellung müssen dastehen. (War vorher kaputt.) | |
| 6 | **Wärmeschrank am Start-Bildschirm** | Eimer in den Schrank, Timer starten → Start-Bildschirm: Zeile „Wärmeschrank: 1 Eimer drin, um 14:30 durch", antippen führt ins Honiglager. | |
| 7 | **Dateiauswahl und Drucken** | Mehr → Dateien → Datei hinterlegen (PDF und ein Foto) → drucken. Geht die Auswahl auf? Kommt der Drucker? Was passiert bei einer Datei, die nicht druckbar ist? | |
| 8 | **Chip beschreiben** | Am Eimer, am Volk und auf dem Ort-Blatt je einen Chip beschreiben und wieder scannen. | |
| 9 | **Lieferung eintragen (neu in 45)** | Lager → oben der Lastwagen → Lieferant, Betrag brutto, 19 %, zwei Posten mit Menge und Preis → speichern. Danach: liegt die Ware im Lager? Kam die Frage „Preis im Lager mitziehen?" und steht danach der **Netto**-Preis am Posten? In der Auswertung der neue Abschnitt „Ausgaben"? | |
| 10 | **Die Nummer zählt je Stand (neu in 46)** | Völker → neues Volk → Standort „Zuhause", Aufstellungsort „Wirtschaftsstand": im Feld „Nr." muss die nächste freie Nummer **an diesem Stand** stehen. Aufstellungsort wechseln → die Nummer zählt neu von 1. Eine selbst getippte Zahl bleibt stehen. | |
| 11 | **Name „1 WS Zuhause" (neu in 46)** | Am Volk ins Feld „Kürzel" „WS" tippen → unter dem Namensfeld steht `Heißt „1 WS Zuhause"`. Ohne Kürzel steht der Aufstellungsort ausgeschrieben da. Das Kürzel gilt für **alle** Völker an diesem Aufstellungsort — prüf das an einem zweiten Volk dort. | |
| 12 | **Jede Auswahl zeigt nur ihre eigenen Orte (neu in 46)** | Am Volk darf unter „Standort" kein Lagerort („Keller Regal") auftauchen und unter „Aufstellungsort" kein Standort; am Eimer unter „Ort" darf kein Bienenstand auftauchen. Standort und Aufstellungsort kommen von den Völkern, die Lagerorte sind die eigene Liste „Orte". | |

---

## Ganz neu (Build 66) — große Schrift auf allen Bildschirmen

Build 53 und 55 haben das Honiglager und den Posten-Bildschirm für große
Schrift gerichtet. Dieser Build macht die **restlichen 22** nach.

**Stell die Schrift zuerst groß**, sonst prüfst du nichts: Android →
Einstellungen → Anzeige → **Schriftgröße** auf die größte Stufe. Findest du
dort nur drei Stufen, geh über Bedienungshilfen → Anzeige → Schriftgröße,
dort geht es weiter. Lass sie die ganze Prüfung über groß — und stell sie am
Ende zurück, sonst prüfst du den nächsten Build mit großer Schrift.

Drei Dinge gingen vorher kaputt, und nach allen drei suchst du:

1. Der **Schwebeknopf** unten rechts legte sich auf die letzte Zeile der
   Liste. Die letzte Zeile ist meist die, zu der du gescrollt hast.
2. Eine **Überschrift neben einem Symbol** lief rechts aus dem Bild.
3. Zwei **Chips** nebeneinander paßten nicht mehr in eine Zeile.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Die letzte Zeile ist erreichbar — Rechnungen** | Rechnungen → ganz nach unten wischen. Die **unterste** Rechnung muß vollständig lesbar sein, nicht halb unter dem Knopf „Neu" liegen. Das war auch bei normaler Schrift schon so und ist jetzt beides gerichtet. | |
| 2 | **Dasselbe auf den übrigen Listen** | Nach unten wischen und hinsehen, ob die letzte Zeile frei liegt: **Völker**, **Briefe**, **Bestellungen**, **Einkauf**, **Artikel**, **Lager**, **Dateien**, **Orte**, **Vorlagen**, **Startbildschirm** (unterste Kachel). Zehn Bildschirme, zehnmal nach unten wischen — mehr ist es nicht. | |
| 3 | **Der Startbildschirm** | Startbildschirm → nach unten. Die unterste Kachel muß frei neben dem Knopf „Scannen" liegen. Vorher lag sie darunter. | |
| 4 | **Vorlagen: der lange Knopf** | Mehr → Rechnungsvorlagen. Der Knopf heißt „Aktuelles Design speichern" und wird bei großer Schrift breit. Nach unten wischen: die Karte „Eigene Vorlage erstellen" muß ganz zu sehen sein. | |
| 5 | **Überschriften neben einem Symbol** | Bei großer Schrift darf **kein** Text rechts abgeschnitten sein. Sieh nach bei: Vorlagen („DIN 5008 Standard", „Eigene Vorlage erstellen"), Orte (die orange Karte „Aus den alten Lagerorten gemacht"), Schild drucken (3D) („Bevor du druckst"). Alle müssen umbrechen statt auszulaufen. | |
| 6 | **Chips brechen um** | Bestellungen → oben die zwei Chips „offen (n)" und „alle (n)". Bei großer Schrift muß der zweite **unter** den ersten rutschen, nicht halb aus dem Bild stehen. Dasselbe im **Einkauf** bei „Alle" / „Offen". | |
| 7 | **Der Eimer-Code bleibt ganz** | Honiglager → einen Eimer öffnen. Oben unter „Das steht auf dem Eimer" steht der Code groß. Bei großer Schrift wird er **kleiner geschrieben**, aber nie abgeschnitten und nie auf zwei Zeilen verteilt — ein halber Code ist keiner. Dasselbe im Honiglager, wenn du einen Eimer lange drückst (Schnellmenü). | |
| 8 | **Die Volksnummer im Kreis** | Völker → die Liste. Links an jedem Volk ein runder Kasten mit der Nummer. Bei großer Schrift muß die Nummer **ganz** im Kreis stehen, nicht angeschnitten. | |
| 9 | **Preise werden kleiner, nicht halbiert** | Startbildschirm → die Liste der letzten Rechnungen, und Mehr → Artikel. Der Betrag rechts muß vollständig dastehen („1.234,56 €"), eher kleiner geschrieben als abgeschnitten oder umgebrochen. | |
| 10 | **Zähler „x von y Völkern"** | Bienenjahr → eine Maßnahme öffnen. Oben „3 von 12 Völkern" und rechts „abgeschlossen". Bei großer Schrift darf der linke Text umbrechen, aber nicht in das Wort rechts hineinlaufen. Dasselbe in der Saison-Liste bei „n offen". | |
| 11 | **„Gebucht wird" und der Knopf daneben** | Einen Aufkleber scannen, der eine Buchung macht → im Bildschirm steht links „Gebucht wird" und rechts der Knopf „Regeln ändern". Beide müssen lesbar bleiben. | |
| 12 | **Berichte** | Mehr → Rückmeldungen. In jeder Zeile steht „Datum · Build #66 · n Bild(er)". Bei großer Schrift muß das umbrechen, nicht auslaufen. | |
| 13 | **Rechnung schreiben: „Artikel wählen"** | Rechnung neu → „Artikel hinzufügen". Die Überschrift „Artikel wählen" muß ganz dastehen, und der blaue Kreis mit „+2" darf nicht aus seinem Rand treten. | |
| 14 | **App-Information** | Mehr → App-Information. Links die Bezeichnung, rechts der Wert — bei großer Schrift darf **keine** Seite abgeschnitten sein, beide dürfen umbrechen. | |
| 15 | **Die Zahlen unten** | Mehr → App-Information: **Build #66**, **Datenbankversion 28**. | |

**Was dieser Build noch nicht kann** — damit du am Gerät nicht danach
suchst:

* **Geprüft ist das nach Augenmaß, nicht gemessen.** Ein Test sichert, daß der
  Platz unter den Listen mit der Schrift mitwächst, und einer, daß die
  Schild-Seite bei dreifacher Schrift nicht überläuft. Die übrigen
  Bildschirme sind von Hand durchgesehen — darum steht diese Liste hier.
* **Die Schrift wird nicht größer, als Android sie stellt.** In der App gibt
  es keinen eigenen Schieber dafür, und es soll auch keinen geben: eine
  Einstellung an einer Stelle.
* **Tabellen bleiben Tabellen.** Wo Zahlen in Spalten stehen (Auswertung,
  Vorjahresvergleich), wird bei großer Schrift gescrollt, nicht umgebrochen.
* **Dialoge und Popups sind nicht Teil dieses Builds.** Fällt dir dort etwas
  auf, schreib es in die Notizspalte — das wird dann ein eigener Build.

---

## Ganz neu (Build 65) — Schilder zum 3D-Drucken

Papier hält nicht lange genug: am Stand im Regen, am Eimer im Kühlraum, am
Wärmeschrank unter dem Honig. Dieser Build macht aus einem Volk, einem
Eimer oder einem Ort eine **STL-Datei**, die du am Rechner druckst.

Der Weg zum Bildschirm: **Mehr → Schild drucken (3D)** (gleich unter
„Aufkleber machen").

**Dafür brauchst du den Rechner.** Die App erzeugt die Datei und teilt sie;
gedruckt wird im Slicer. Es reicht, wenn du hier prüfst, dass die Datei
herauskommt und im Slicer **ohne Reparatur** aufgeht — ein krummes Netz
meldet der Slicer sofort („nicht wasserdicht", „Löcher gefunden").

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Weg dorthin** | Mehr → ganz unten bei „Scannen"/„Aufkleber machen" der Knopf **„Schild drucken (3D)"**. Darüber steht der Satz, warum: Papier hält am Stand, am Eimer im Kühlraum und am Wärmeschrank nicht. | |
| 2 | **Der Hinweis steht zuerst da** | Oben die Karte **„Bevor du druckst"**: Der QR-Code steht erhaben, einfarbig gedruckt liest ihn kein Handy, und darunter, dass die App nur die Datei macht. Lies das einmal — es ist der Grund, warum ein Schild misslingen kann. | |
| 3 | **Ort-Schild mit Code** | Vorlage **„Ort"** → „Was draufsteht" antippen → „Wärmeschrank" wählen. In der Zeile muss der Name stehen und darunter **„QR-Code: …"** mit einer Nummer. Ist am Wärmeschrank schon ein Aufkleber, muss **dieselbe** Nummer dastehen wie dort — zwei verschiedene wären zwei verschiedene Orte. | |
| 4 | **Stand-Schild ohne Code** | Vorlage **„Stand"** → einen Bienenstand wählen → darunter muss **„ohne QR-Code"** stehen. Das ist Absicht: Ein Standschild sagt, wo man ist, dafür braucht es kein Handy. | |
| 5 | **Volk und Eimer** | Vorlage **„Volk"** → ein Volk aus der Liste → oben steht die Bezeichnung („#7 · Hausstand"), der Code ist derselbe wie auf der Stockkarte. Dasselbe mit **„Eimer"**: Code groß, darunter Sorte und Jahr — wie auf dem Aufkleber. | |
| 6 | **Platzhalter: freier Text** | Vorlage **„Platzhalter"** → es erscheint ein **Textfeld**. Tipp `PLATZ 4` ein. Kein Code, nur Text — für einen Platz, auf dem noch nichts steht. | |
| 7 | **Ein Zeichen, das die Schrift nicht kann** | Im Platzhalter-Feld `PLATZ @ 4` tippen → der Knopf unten wird **grau**, und in Rot steht: „Diese Zeichen kann die Schrift nicht: @". Nimm das `@` weg → der Knopf wird wieder frei. Die Schrift kann A–Z, Umlaute, ß, Zahlen und `- . , : · / + # ( )`. | |
| 8 | **„So wird es aufgeteilt"** | Sobald etwas gewählt ist, steht die Karte da: ob ein QR-Feld links sitzt und wie groß, und die Schrifthöhe. Mit Code muss „QR-Feld … mm links" stehen, beim Platzhalter „Kein QR-Code". Bei **Eimer** (Code groß, Sorte und Jahr klein) muss zusätzlich „zweite Zeile … mm" dastehen — beim **Platzhalter**, der nur eine Zeile hat, darf das **nicht** dastehen. | |
| 9 | **Lange Namen werden kleiner geschrieben** | Platzhalter → `WAERMESCHRANK IM KELLER HINTEN` → in der Karte steht in Orange, dass die Schrift kleiner gemacht wurde, damit sie aufs Schild paßt. Kurzer Text → der Satz ist weg. | |
| 10 | **Die vier Befestigungen schalten die Felder um** | „Zwei Löcher" → das Feld **„Durchmesser der Löcher"**. „Magnet" → **„Magnet, Maß"** und **„Magnet, Dicke"**. „Klemme" → **„Wanddicke der Zarge"** und **„Lippe hinten"**. „Nur Platte" → keines davon. Unter den Knöpfen steht jedes Mal, wie das Teil gedruckt wird (ohne Stützen / Rückseite nach oben / braucht Stützen). | |
| 11 | **Maße leer lassen schadet nicht** | Mach das Feld „Breite" leer → der Knopf bleibt **frei**, und die Aufteilung steht weiter da. Ein leeres Feld heißt nicht „null Millimeter", sondern „nimm den Wert der Vorlage". | |
| 12 | **Datei teilen** | „STL-Datei teilen" → der Teilen-Dialog kommt, die Datei heißt z. B. `Schild-Ort-Wärmeschrank.stl`. Schick sie dir selbst (Mail, Cloud) und öffne sie am Rechner. | |
| 13 | **Am Rechner: geht sie ohne Reparatur auf?** | Datei in den Slicer ziehen. Es darf **keine** Warnung „nicht wasserdicht" / „Netz reparieren" kommen. Die Platte muß so groß sein wie eingetippt (Breite × Höhe), Schrift und Code stehen erhaben darauf. | |
| 14 | **Zwei Schraublöcher, nicht eines** | Befestigung „Zwei Löcher", teilen, im Slicer ansehen: **links und rechts** je ein Loch, mittig in der Höhe. | |
| 15 | **Der Magnet paßt in die Tasche** | Befestigung „Magnet", Maß auf dein Magnetmaß stellen (z. B. 10), teilen. Im Slicer: hinten ein **Rahmen**, kein Loch durch die Platte — der Code auf der Vorderseite bleibt ganz. | |
| 16 | **Die Klemme greift um die Zarge** | Befestigung „Klemme", „Wanddicke der Zarge" auf deine Zarge stellen (meist 20–24), teilen. Im Slicer: oben eine Brücke nach hinten und dahinter eine Lippe nach unten — eine umgedrehte Klammer. Setz die Lippe mal auf 60 bei einem 40 hohen Schild → die App muß das **abweisen** und sagen, warum. | |
| 17 | **Einmal wirklich drucken** | Ein Ort-Schild mit Code, 0,8 mm Relief. Beim Filamentwechsel die Farbe tauschen, sobald die Platte durch ist — oder hinterher mit einem Stift nachziehen. Dann: **liest dein Handy den Code?** Und öffnet der Scan das richtige Ort-Blatt? | |
| 18 | **Die Zahlen unten** | Mehr → App-Information: **Build #66**, **Datenbankversion 28**. | |

**Was dieser Build noch nicht kann** — damit du am Gerät nicht danach
suchst:

* **Kein Vorschaubild.** Du siehst die Maße und die Aufteilung als Text, aber
  nicht das Schild. Wie es aussieht, zeigt der Slicer.
* **Nur ein Schild je Datei.** Kein Bogen mit zehn Völkern auf einmal, wie
  beim Papier-Aufkleber.
* **Nur Großbuchstaben.** Die Strichschrift kennt keine Kleinbuchstaben —
  aus „keller regal" wird „KELLER REGAL". Auf drei Meter liest sich das
  besser, gewollt ist es trotzdem zu wissen.
* **Die App druckt nicht.** Sie teilt die Datei; der Rest läuft über den
  Slicer am Rechner.
* **Der Code wird nicht geprüft.** Ob das gedruckte Schild lesbar ist,
  entscheidet der Kontrast — und den macht der Drucker, nicht die App.

---

## Ganz neu (Build 64) — Material liegt an Orten, ein Bestand je Ort

Bisher zählte das Lager je Posten: „1 200 Gläser 500 g", und wo die lagen,
wusste nur du. Jetzt trägt **jede Lagerbuchung ihren Ort**, und daraus
rechnet die App den Bestand **je Ort**: 1 000 im Keller, 200 am Abfülltisch.
Gespeichert ist dabei keine zweite Zahl — der Ortsbestand ist die Summe der
Buchungen dieses Ortes, so wie der Gesamtbestand die Summe aller ist.

Dazu kommt der **Mindestbestand je Ort**. Das ist eine andere Frage als der
Mindestbestand am Posten: der sagt „nachkaufen", der am Ort sagt
„nachlegen" — es kann genug im Haus sein und am Abfülltisch trotzdem
fehlen.

Zum Prüfen brauchst du einen Posten mit Bestand (z. B. „Gläser 500 g") und
zwei Orte, an denen etwas liegen kann (Mehr → Orte, z. B. „Keller Regal"
und „Abfülltisch"). Alte Bestände stehen nach dem Update als **„ohne Ort"**
da — das ist richtig so, nichts ist verloren, und Nummer 4 bringt sie an
ihren Platz.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Einen Ort am Posten eintragen** | Mehr → Gläser und Material → Posten antippen → Abschnitt **„Orte"** → „Ort hinzufügen" → „Keller Regal" wählen, Fach `1` tippen, **„Mindestbestand hier"** `200` → Übernehmen. Danach steht die Zeile „Keller Regal · 1" mit einer Menge da. | |
| 2 | **Denselben Ort zweimal geht nicht** | Noch einmal „Ort hinzufügen" → wieder „Keller Regal" → es muss stehen: **„Der Posten wird in „Keller Regal" schon geführt. Ändere dort den Mindestbestand…"** — und **keine** zweite Zeile entstehen. | |
| 3 | **Am Abfüllplatz liegt nichts** | „Ort hinzufügen" → einen Ort wählen, der in Mehr → Orte den Haken „hier liegt etwas" **nicht** hat (z. B. der Abfüllplatz) → Absage: „Am Abfüllplatz liegt nichts: Dort wird gearbeitet." Steht der Ort gar nicht in der Auswahl, ist es auch richtig. | |
| 4 | **„ohne Ort" verorten** | Hat der Posten Bestand aus der Zeit davor, steht unter den Orten eine Zeile **„ohne Ort"** mit Knopf **„Verorten"** → antippen → Menge und „Wohin" wählen → Übernehmen. Danach: die Zahl ist beim Ort, „ohne Ort" ist kleiner oder weg, und der **Gesamtbestand oben hat sich nicht geändert**. | |
| 5 | **Umlagern** | Am Ort „Keller Regal" das Menü (drei Punkte) → **„Umlagern"** → 50 → Ziel „Abfülltisch" → Übernehmen. Danach: Keller 50 weniger, Abfülltisch 50 mehr, **Gesamt gleich**. Im Verlauf unten zwei Zeilen „Umlagerung" („umgelagert nach …" und „umgelagert aus …"). | |
| 6 | **Mehr umlagern, als dort liegt, geht nicht** | Noch einmal „Umlagern" am Keller, aber eine viel zu große Zahl (z. B. 99 999) → es muss stehen: **„In „Keller Regal" liegen nur … ."** und **nichts** gebucht werden. | |
| 7 | **Eine Umlagerung geht ganz zurück** | Im Verlauf eine der beiden Umlagerungszeilen lange drücken bzw. löschen → die Rückfrage heißt **„Umlagerung zurücknehmen"** und sagt, dass **beide** Buchungen weggehen. Bestätigen → beide Zeilen sind weg, die Verteilung ist wieder wie vorher. | |
| 8 | **Ort wegnehmen, solange etwas dort liegt** | Am Ort mit Bestand das Menü → „Ort wegnehmen" → bestätigen → Absage: **„In „…" liegen noch … . Erst umlagern oder ausbuchen…"**. Danach alles von dort wegräumen (Nr. 5) und noch einmal — jetzt geht es, und die **Buchungen bleiben** im Verlauf stehen. | |
| 9 | **Buchen mit Ort** | Am Posten „Abgang" (oder „Zugang") → in der Auswahl **„Grund"** darf **„Umlagerung"** nicht stehen (die entsteht nur paarweise) → darunter das Feld **„Ort"** → einen wählen → buchen. Die Buchung im Verlauf sagt „in <Ort>", und nur der Bestand dieses Ortes ändert sich. | |
| 10 | **Im Lager steht, wo es liegt** | Mehr → Gläser und Material: unter der Menge jeder Zeile steht die Verteilung, z. B. „Keller Regal · 1 1 000 · Abfülltisch 200 · *ohne Ort 20*". Ein Ort unter seinem Mindestbestand steht dort in **Pfirsich**. | |
| 11 | **Filter „Nachlegen"** | Setz an einem Ort einen Mindestbestand, der höher ist als die Menge dort (Menü → „Fach und Mindestbestand"). Dann im Lager oben der Chip **„Nachlegen (1)"** → antippen zeigt nur diesen Posten. Ist nichts knapp, ist der Chip **nicht da**. | |
| 12 | **„Nachlegen" auf dem Start-Bildschirm** | Start-Bildschirm neu laden → Abschnitt **„Nachlegen"** mit dem Posten, dem Ort und „… nachlegen" in Pfirsich. Antippen führt an den Posten. Ist nichts knapp, fehlt der Abschnitt ganz. | |
| 13 | **Wohin die Lieferung kommt** | Lager → Lastwagen (oder Mehr → Einkäufe → neu) → oben bei den Posten das Feld **„Wohin geliefert"** → „Keller Regal" → zwei Zeilen eintragen → speichern. Danach liegt **beides** im Keller. Lieferung wieder aufmachen: der Ort steht noch da. | |
| 14 | **Am Regal zählt der Ort** | Schild/Chip eines Regals scannen (Ablauf „Regal") → Abschnitt **„Material"** zeigt nur, was **hier** geführt wird, mit dem Bestand **dieses Ortes**; liegt woanders auch etwas, steht „im Haus …" dabei. Antippen → im Dialog „Hier: … · im Haus: …" → 5 entnehmen → der **Ortsbestand** sinkt um 5. | |
| 15 | **Anderes Material entnehmen** | Am selben Regal unten **„Anderes Material entnehmen"** → einen Posten wählen, der hier nicht geführt wird → der Dialog sagt, dass der Ort mit der Entnahme an den Posten kommt → entnehmen → danach steht der Posten in „Material" dieses Regals. | |
| 16 | **Die Ortsseite zeigt Material** | Mehr → Orte → „Keller Regal" antippen (oder das Ortsschild scannen) → neben Eimern und Völkern ein Abschnitt **„Material"** mit Bestand, Fach und „nachlegen: …", wenn es knapp ist. Antippen führt an den Posten. | |
| 17 | **Fachnummern über alles** | Trag am Posten Fach `1` am „Keller Regal" ein. Dann an einem **Eimer** denselben Ort wählen: unter dem Feld muss stehen, dass Fach 1 schon belegt ist (gezählt werden Eimer **und** Material). Vorgeschlagen wird weiter **nichts**. | |
| 18 | **Ort umbenennen zieht Material mit** | Mehr → Orte → am „Keller Regal" den Stift → „Keller Regal 2" → der Satz vorher nennt jetzt auch **Lagerposten** und **Lagerbuchungen**. Danach: am Posten steht der neue Name, der Bestand dort ist unverändert. | |
| 19 | **Zwei Orte zusammenlegen addiert die Grenzen** | Zwei Orte, an denen derselbe Posten liegt (Mindestbestand 200 und 100) → den einen auf den Namen des anderen umbenennen → am Posten steht **eine** Zeile, Mindestbestand **300**, und der Bestand ist die Summe. | |
| 20 | **Ort löschen bleibt gesperrt** | In Mehr → Orte den Mülleimer an einem Ort, an dem ein Posten geführt wird → „Hier liegt noch etwas: …" und der Ort bleibt stehen. | |

**Was dieser Build noch nicht kann** — damit du am Gerät nicht danach
suchst:

* **Das Fach teilt den Bestand nicht.** Gezählt wird je **Ort**; die
  Fachnummer sagt, wo der Karton dort steht. Ein Schild an Fach 3 öffnet
  denselben Bestand wie das Schild am ganzen Regal. Wer Fach 1 und Fach 3
  getrennt zählen will, legt zwei Orte an.
* **Eine Lieferung kommt an genau einen Ort.** Verteilt wird danach am
  Posten über „Umlagern" — nicht Zeile für Zeile im Beleg.
* **Der Mindestbestand am Ort wird nie vorgeschlagen**, wie die Platznummer
  auch nicht.
* **Die Inventur zählt den Posten, nicht den Ort.** Ein gezählter Stand
  landet ohne Ort; was er betrifft, bringst du mit „Verorten" an seinen
  Platz.

---

## Ganz neu (Build 63) — Orte sind eine eigene Liste

Bisher war ein Lagerort ein Freitext am Eimer: „Keller" und daneben „Regal
1", und wer sich vertippte, hatte zwei Keller. Jetzt ist ein Ort eine
**Zeile in einer Liste** (Mehr → „Orte" → **Orte pflegen**), und am Eimer
wird der Ort nur noch **gewählt**. Die Fachnummer ist eine **Zahl** daneben
— „Keller Regal" ist der Ort, die **1** das Fach darin. Sie fängt in jedem
Ort wieder bei 1 an und wird **immer selbst getippt**: vorgeschlagen wird
nichts.

Und was an einem Ort getan wird (Wärmeschrank, Melitherm, Abfüllplatz,
Regal), steht jetzt **am Ort** und nicht mehr am Aufkleber. Kleben zwei
Schilder am Wärmeschrank, können sie nicht länger zwei verschiedene Dinge
behaupten. Das Wort „Rolle" gibt es in der App nicht mehr.

Beim ersten Start wandert alles, was dasteht, in die neue Liste: aus
„Keller" + „Regal 1" wird der Ort **„Keller Regal"** mit der Nummer **1**,
Schreibweisen desselben Ortes werden zusammengelegt (es gewinnt die
häufigste), und der Ablauf wandert vom Aufkleber an den Ort. Steht die Zahl
nicht am Ende („Regal 1 oben"), wird **nichts geraten** — dann heißt der Ort
so und die Nummer bleibt leer.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Die Nachlese nach dem Umstieg** | Mehr → Abschnitt „Orte" → **Orte pflegen**. Hattest du in der Test-App schon Eimer mit Lagerplatz, steht oben die Karte **„Aus den alten Lagerorten gemacht"** mit je einer Zeile, was aus was wurde („Keller" + „Regal 1" → „Keller Regal"). Lies sie durch, sieh in der Liste nach, ob die Orte stimmen → **Abgehakt**. Die Karte muss weg sein und nach Verlassen und Wiederkommen **weg bleiben**. (Keine Karte = es war nichts zu wandern, das ist in Ordnung.) | |
| 2 | **Einen Ort anlegen** | Knopf **„+ Ort"** → Name `Keller Regal`, Haken **„Hier liegt was"** an, bei „Hier wird gearbeitet" **nichts** → Anlegen. In der Liste: „Keller Regal", darunter in Pfirsich **„hier liegt was · unbenutzt"**. | |
| 3 | **Ein Ort, an dem auch gearbeitet wird** | Noch ein Ort: `Wärmeschrank`, Haken an, Chip **„Wärmeschrank"** → Anlegen. Die Zeile sagt **„hier liegt was · Wärmeschrank · unbenutzt"**, und das Sinnbild links ist der Thermostat, nicht der Bienenkorb. | |
| 4 | **Am Abfüllplatz liegt nichts** | Noch ein Ort: `Abfüllplatz`, Chip **„Abfüllplatz"** → der Haken „Hier liegt was" geht **von selbst aus**. Schalt ihn wieder an und speichere → es muss dastehen: **„Am Abfüllplatz liegt nichts: Dort wird gearbeitet, und der Eimer steht woanders."** Haken aus → Anlegen geht. | |
| 5 | **Ein Ort ohne beides geht nicht** | Neuer Ort `Nichts`, Haken **aus**, Chip **„nichts"** → Anlegen → **„Ein Ort, an dem nichts liegt und nichts getan wird, wäre eine Zeile, die nirgends erscheint. Setz einen der beiden Haken."** | |
| 6 | **Derselbe Name zweimal** | Neuer Ort `keller regal` (klein) → **„Den Ort „Keller Regal" gibt es schon."** Groß und klein ist derselbe Ort. | |
| 7 | **Die Reihenfolge bestimmst du** | Am Griff links eine Zeile nach oben ziehen → Bildschirm verlassen, wiederkommen: die Reihenfolge steht noch. Danach am Eimer die Ortsauswahl aufmachen — **dieselbe** Reihenfolge, nicht das Alphabet. | |
| 8 | **Einlagern: Ort wählen, Nummer tippen** | Eimer → **Lagerplatz**. In der Auswahl **„Ort"** stehen „Keller Regal" und „Wärmeschrank", der **Abfüllplatz nicht**. „Keller Regal" wählen, Platznummer `1` → Übernehmen → oben am Eimer steht **„Keller Regal · 1"**. Im Verlauf eine Zeile „Lagerplatz" mit demselben Text. | |
| 9 | **Nummer ohne Ort, und die Null** | Dieselbe Maske: Ort auf **„— nirgends —"**, Nummer `2` → **„Zur Nummer gehört ein Ort."**, „Übernehmen" ist grau. Nummer `0` → **„Gezählt wird ab 1."** Ort wieder wählen → der Knopf geht. Beides leer bleibt erlaubt: das heißt „steht nirgends". | |
| 10 | **Belegte Fächer werden gezeigt, nicht vorgeschlagen** | Zweiten Eimer → Lagerplatz → „Keller Regal" wählen: unter dem Nummernfeld steht **„Belegt in „Keller Regal": 1"**. Das Feld selbst bleibt **leer** — es wird nichts vorgeschlagen. Tipp `2`. | |
| 11 | **Umbenennen zieht überall mit** | Orte → „Keller Regal" antippen → Name auf `Keller Regal links` → Speichern. Am Eimer muss **„Keller Regal links · 1"** stehen, und die **alte Verlaufszeile** nennt jetzt auch den neuen Namen. Ein gedrucktes Ort-Schild muss weiter führen. | |
| 12 | **Zwei Orte zusammenlegen (die Tippfehler-Reparatur)** | Neuer Ort `Keler Regal`, einen dritten Eimer dort einlagern. Dann diesen Ort umbenennen auf `Keller Regal links` → der Dialog sagt vorher, dass die beiden **zusammengelegt** werden. Danach: nur **ein** Ort in der Liste, und alle drei Eimer stehen dort. | |
| 13 | **Den Haken wegnehmen ist gesperrt, solange was liegt** | An „Keller Regal links" den Haken „Hier liegt was" ausschalten → **„Hier liegt noch etwas: 3 Eimer. Erst wegstellen, dann den Haken wegnehmen."** | |
| 14 | **Löschen ist gesperrt, solange was liegt** | Im selben Dialog **Löschen** → **„Hier liegt noch etwas: 3 Eimer. Erst wegstellen, dann löschen."** Alle drei Eimer wegstellen (Lagerplatz → „— nirgends —") → Löschen fragt jetzt und sagt dabei, dass die Schilder mitgehen und die Verlaufszeilen bleiben. Lösch den Ort und sieh im Verlauf eines Eimers nach: die Zeile steht noch da. | |
| 15 | **Ein Schild auf einen Ort** | Scannen → einen neuen Code (`ort-keller-3`) → „Wozu gehört diese Nummer?" → **Ort** → der Dialog **„Worauf zeigt dieses Schild?"**; oben darin steht **„Was an diesem Ziel getan wird, steht am Ort selbst – zu ändern auf dem Bildschirm „Orte"."** In der Auswahl **„Ziel"** stehen zuerst die Orte (jeder mit dem Sinnbild seines Ablaufs), darunter die **Bienenstände** mit dem Bienenkorb. Wähle einen Lagerort, Feld **„Fach (freiwillig)"** `3` → Übernehmen. Denselben Code wieder scannen → die Ortsseite, Überschrift mit **„· 3"**. | |
| 16 | **Der Ablauf kommt vom Ort — ohne neu zu kleben** | Denselben Code auf den „Wärmeschrank" umhängen (Ortsseite → Karte „Aufkleber und Chips" → Code antippen → „Wohin führt …?"). Scannen → der **Wärmeschrank-Bildschirm**. Jetzt in **Orte** am „Wärmeschrank" den Ablauf auf **„nichts"** setzen → denselben Code scannen → jetzt die **Ortsseite**. Das Schild wurde nicht angefasst. | |
| 17 | **Zwei Schilder, ein Ablauf** | Ein zweites Schild ebenfalls auf „Wärmeschrank" → **beide** führen in denselben Ablauf. Zwei verschiedene Dinge behaupten geht nicht mehr. | |
| 18 | **Ein Fach gibt es nur am Ort** | Im Schild-Dialog als Ziel einen **Bienenstand** wählen → das Feld „Fach" ist **weg** (an einem Stand gibt es keins). Wieder einen Ort wählen → es ist zurück. | |
| 19 | **Die alten Auswahllisten sind weg** | Mehr → **Auswahllisten anpassen**: **„Lagerort"** und **„Platz am Ort"** dürfen **nicht** mehr dastehen — Orte werden auf ihrem eigenen Bildschirm gepflegt. „Standort" und „Aufstellungsort" (die Bienenstände) bleiben. | |
| 20 | **Die Zahlen unten** | Mehr → App-Information: **Build #66**, **Datenbankversion 28**. | |

**Was dieser Build noch nicht kann** — damit du am Gerät nicht danach
suchst:

* **Bienenstände sind noch keine Orte.** Sie kommen weiter von den Völkern
  und werden dort gepflegt; auf dem Ortsbildschirm steht das auch so. Ort
  und Nummer für die Stände kommen später.
* **Die Platznummer wird nie vorgeschlagen.** Das ist Absicht: ein Eimer,
  der nach einem Vorschlag im falschen Fach steht, ist schlimmer als keine
  Nummer.
* **Für einen Ort mit Ablauf druckt die App kein Etikett** (wie bisher).
  „Etikett drucken" und „Chip beschreiben" sitzen auf der Ortsseite.

---

## Ganz neu (Build 62) — was das Volk vor einem Jahr wog

Build 61 hat das Stockgewicht eingeführt; jetzt sagt es auch, **wie es
damals war**. Am Volk steht unter der Zeile eine zweite, grau: „Vor einem
Jahr am 18.09.2025 waren es 19 kg · 2 kg mehr". Und die Auswertung hat
einen eigenen Abschnitt „Stockgewicht" je Jahr: wieviele Völker gewogen
wurden, das mittlere Gewicht, wieviele am Ziel und wieviele darunter waren,
und darunter jedes Volk einzeln.

Verglichen wird **nicht** über das Kalenderdatum, sondern über den Tag, der
der letzten Wiegung minus ein Jahr am nächsten liegt — niemand wiegt zwei
Jahre lang am gleichen Datum. Liegt die nächste Wiegung mehr als **45 Tage**
daneben, steht keine Vergleichszeile da: eine Maiwiegung gegen eine vom
September wäre kein Vergleich, sondern ein Zufall. Und die Vergleichswiegung
muss aus einem **früheren Jahr** sein — wer am 20.12. wiegt, bekommt nicht
den 15.01. desselben Jahres als „vor einem Jahr" vorgesetzt.

Gespeichert wird dafür **nichts** — kein neues Feld, keine neue
Datenbankversion. Alles kommt aus den Wiegungen, die schon dastehen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Vorbereiten** | Einstellungen → „Völker" → Zielgewicht `20` → speichern. Ein Volk aufmachen. | |
| 2 | **Eine Wiegung aus dem Vorjahr nachtragen** | Maßnahme „Wiegen", Menge `19`, Datum **18.09.2025** (im Datumsfeld das Jahr zurückstellen) → speichern. Die Karte oben zeigt „Zuletzt 19 kg am 18.09.2025 …". Eine zweite Zeile darf **noch nicht** dastehen — es gibt noch kein Vorjahr dazu. | |
| 3 | **Die Wiegung von heute dazu** | Noch eine Wiegung, `21` kg, Datum **20.09.2026**. Jetzt steht unter der ersten Zeile grau: **„Vor einem Jahr am 18.09.2025 waren es 19 kg · 2 kg mehr"**. | |
| 4 | **Weniger wird als weniger benannt** | Die 21er-Wiegung öffnen und auf `17` ändern → die Zeile muss **„2 kg weniger"** sagen. Nicht „-2 kg". | |
| 5 | **Gleich schwer steht auch da** | Auf `19` ändern → **„gleich schwer"**. (Eine leere Stelle sähe wie ein Fehler aus.) | |
| 6 | **Zu weit weg heißt: kein Vergleich** | Eine dritte Wiegung, `14` kg, Datum **10.05.2026** → sie ist jetzt die jüngste, und zum 10.05.2025 gibt es keine Wiegung. Die zweite Zeile muss **weg** sein. Die 19er vom September ist über 45 Tage entfernt und wird nicht herangezogen. | |
| 7 | **Der Abschnitt in der Auswertung** | Die 10.05.-Wiegung wieder löschen. Auswertung → Jahr **2026** → Abschnitt **„Stockgewicht"**: „1 Volk gewogen" und „19 kg im Schnitt", darunter „von 19 kg bis 19 kg", „am Ziel 0", „unter dem Ziel 1". | |
| 8 | **Je Volk steht die Zahl mit Ziel** | Im selben Abschnitt unten: **„19 kg · Ziel 20 kg · 1 kg fehlen"** neben dem Namen des Volkes, in Rot. | |
| 9 | **Das Vorjahr hat seinen eigenen Stand** | In der Jahresleiste oben auf **2025** → derselbe Abschnitt zeigt jetzt die 19 kg vom 18.09.2025. Das Jahr **muss in der Leiste stehen**, auch wenn 2025 keine Rechnung und keinen Eimer hat. | |
| 10 | **Ein zweites Volk ohne Wiegung** | Zweites Volk anlegen, nicht wiegen → Auswertung: unter den Zahlen steht **„1 Volk kam in diesem Jahr nicht auf die Waage."**, und in „Je Volk" steht bei ihm **„nicht gewogen"**. Das mittlere Gewicht darf sich **nicht** geändert haben. | |
| 11 | **Die schwersten zuerst** | Das zweite Volk mit `25` kg wiegen → es steht in „Je Volk" **über** dem ersten. Ungewogene stehen immer ganz unten. | |
| 12 | **Ohne Ziel wird kein Ziel verfehlt** | Einstellungen → Zielgewicht **leeren** → speichern → Auswertung: „am Ziel 0", „unter dem Ziel 0", und dazu der Satz **„Für 2 gewogene Völker steht kein Ziel."** Neben den Völkern steht nur noch die Zahl in kg. | |
| 13 | **Ein Jahr ohne Wiegung sagt das** | In der Jahresleiste ein Jahr wählen, in dem nichts gewogen wurde → **„In diesem Jahr ist kein Volk gewogen."** Keine Nullen, kein leerer Kasten. | |

**Was dieser Build noch nicht kann:** Kein Vergleich über **zwei** Jahre
zurück (nur das direkte Vorjahr) und keine Kurve über die Saison. Kein
eigenes Ziel für ein **einzelnes** Volk (weiter nur allgemein und je Art).
Und **keine Meldung**, wenn ein Volk unter dem Ziel bleibt: du siehst es an
der Karte und in der Auswertung, das Handy sagt nichts.

---

## Ganz neu (Build 61) — das Stockgewicht: was draufsteht und was fehlt

Im Herbst ist die Frage am Stand immer dieselbe: Hat das Volk genug drauf?
Dafür gibt es jetzt zwei Sachen. Die Maßnahme **„Wiegen"** (in kg) hält
fest, was die Kofferwaage zeigt. Und in den Einstellungen steht unter dem
neuen Abschnitt **„Völker"** das **Zielgewicht**. Am Volk rechnet die App
daraus die Zeile: „Zuletzt 17,5 kg am 12.09.2026 · Ziel 20 kg · 2,5 kg
fehlen".

Das Zielgewicht ist **ein** Feld, kein Feld je Art: `20, Ableger:12,
MiniPlus:6`. Die Zahl **ohne** Art gilt für jedes Volk, zu dessen Art
nichts eigenes dasteht — auch für Völker ohne eingetragene Art. Werkseitig
steht dort **nichts**: was ein Volk braucht, hängt an Beute und Wabenmaß,
und eine erfundene Zahl sähe aus wie deine.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Ohne Ziel und ohne Wiegung steht keine Karte da** | Test-App: ein Volk anlegen und aufmachen → über „Stammdaten" darf **keine** Karte „Stockgewicht" stehen. (Eine Zeile „noch nichts" wäre keine Auskunft.) | |
| 2 | **Das Zielgewicht eintragen** | Mehr → Einstellungen → runter zu **„Völker"** → ins Feld `20` tippen. **Noch während du tippst** muss darunter stehen: „Gelesen wird: alle → 20 kg." → Speichern, Meldung „✓ Zielgewicht gespeichert". | |
| 3 | **Jetzt sagt das Volk, dass noch nicht gewogen wurde** | Zurück zum Volk → die Karte „Stockgewicht" steht da: **„Ziel 20 kg · noch nicht gewogen"**, in Grau. | |
| 4 | **Wiegen eintragen** | Am Volk unten bei den Maßnahmen der neue Chip **„Wiegen"** (Waage-Symbol) → Menge `17,5`, die Einheit muss schon **kg** sein → speichern. Die Karte oben: **„Zuletzt 17,5 kg am <heute> · Ziel 20 kg · 2,5 kg fehlen"**, in Rot. | |
| 5 | **Die Karte ist der kurze Weg zum Wiegen** | Die Karte „Stockgewicht" antippen → es geht direkt eine neue Maßnahme „Wiegen" auf. | |
| 6 | **Erreicht ist grün** | Noch eine Wiegung, `21` kg, Datum **nach** der ersten → die Karte: „Zuletzt 21 kg … · Ziel 20 kg · **erreicht**", in Grün. Die 17,5 darf nicht mehr in der Karte stehen (nur noch im Verlauf). | |
| 7 | **Nachgetragen zählt der Wiegetag** | Eine dritte Wiegung mit `10` kg und einem Datum **vor** der 21er → die Karte muss weiter die **21** zeigen. (Wer die Wiegung von letzter Woche heute nachträgt, hat nicht heute gewogen.) | |
| 8 | **Ein eigenes Ziel je Art** | Einstellungen → Feld auf `20, Ableger:12` → speichern. Ein Volk mit Art **„Ableger"** anlegen und `12,5` kg wiegen → „Ziel 12 kg · erreicht". Beim Volk ohne Art bleibt es bei 20. | |
| 9 | **Ohne allgemeine Zahl sagt es das** | Feld auf **nur** `Ableger:12` → unter dem Feld muss stehen: „Völker anderer Art bekommen kein Ziel." Am Volk ohne Art steht dann nur die Wiegung, ohne Ziel. | |
| 10 | **Ein Tippfehler wird benannt** | Ins Feld `ziemlich schwer` tippen → darunter: „Daraus lässt sich kein Zielgewicht lesen – erlaubt sind 0,5 bis 100 kg." Nichts wird stillschweigend gelesen. | |
| 11 | **Leeren heißt: kein Ziel** | Feld leeren und speichern → darunter: „Leer heißt: kein Ziel." Am Volk steht dann nur noch, was gewogen wurde — und am Volk ohne Wiegung wieder **keine** Karte. | |
| 12 | **Eine Wiegung bewegt kein Lager** | Nach dem Wiegen ins Lager sehen: es darf **keine** Buchung dazugekommen sein und keine Rückfrage „Posten anlegen" gekommen sein. Eine Wiegung verbraucht nichts. | |

**Was dieser Build noch nicht kann:** Kein **Vergleich mit den Vorjahren** —
„im letzten Jahr war es am 20. September 19 kg" kommt im nächsten Build. Kein
eigenes Ziel für ein **einzelnes** Volk (nur allgemein und je Art). Und
**keine Meldung**, wenn ein Volk unter dem Ziel bleibt: du siehst es an der
Karte, das Handy sagt nichts.

---

## Ganz neu (Build 60) — ein leerer Eimer steht nicht mehr im Wärmeschrank

Gemeldet aus Build 59: Auf dem Start-Bildschirm stand „Wärmeschrank: 1 Eimer
drin, FR-26-005 ist durch" — für einen Eimer, der längst abgefüllt war. Die
Uhr lief weiter, weil nur „Schrank aus" sie beendete. Jetzt endet sie, sobald
der Eimer leer wird, egal auf welchem Weg: abgefüllt, entnommen, Rest
gebucht oder von Hand auf „leer" gesetzt. Im Verlauf steht dann die Zeile
„aus dem Wärmeschrank" mit der Notiz **„Eimer ist leer"**, und die Weckzeiten
sind vom Handy weg.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Die alte Zeile ist weg** | In der **echten** App (nicht der Test-App) den Start-Bildschirm ansehen: Die Zeile zu **FR-26-005** darf nicht mehr dastehen. Steht sie noch da, prüf am Eimer, ob wirklich 0 kg drin sind. | |
| 2 | **Abgefüllt heißt aus dem Schrank** | Test-App: Eimer anlegen (25 kg) → „In den Wärmeschrank", Dauer übernehmen → Start-Bildschirm: „1 Eimer drin, … durch". Zurück zum Eimer → abfüllen, alles (50 Gläser à 500 g) → Start-Bildschirm: **die Zeile ist weg**. | |
| 3 | **Und es steht im Verlauf, warum** | Am selben Eimer der Verlauf: unter der Abfüllung die Zeile „aus dem Wärmeschrank" mit **„Eimer ist leer"**. Oben am Eimer darf nicht mehr stehen, dass er im Schrank ist. | |
| 4 | **Entnehmen genauso** | Zweiter Eimer → in den Schrank → „Honig entnehmen" über die ganze Einwaage → Zeile weg, „Eimer ist leer" im Verlauf. | |
| 5 | **Rest buchen genauso** | Dritter Eimer → in den Schrank → etwas abfüllen, dann „Leer buchen" → Zeile weg. | |
| 6 | **Teilweise ist nicht leer** | Vierter Eimer → in den Schrank → nur 5 kg entnehmen → die Zeile am Start-Bildschirm muss **bleiben**, und am Eimer läuft die Uhr weiter. | |
| 7 | **Keine Meldung mehr** (zwei Minuten) | Eimer in den Schrank → am Eimer eine Maßnahmen-Uhr „umrühren" über **2 Minuten** anhängen → sofort den Eimer leer buchen → in den nächsten zwei Minuten darf **keine** Meldung kommen. (Zum Gegenprobe: dasselbe ohne Leerbuchen — dann kommt sie.) | |
| 8 | **Rückgängig stellt die Uhr nicht wieder her** | Am leer gebuchten Eimer im Verlauf die Abfüllung rückgängig machen → der Honig ist wieder drin und der Zustand ist nicht mehr „leer", aber die Wärmeschrank-Zeile bleibt **weg**. Steht er wirklich wieder im Schrank, drück „In den Wärmeschrank". | |

**Was dieser Build noch nicht kann:** Der **Stecker** geht beim Leerwerden
nicht von allein aus — das macht nur „Schrank aus" am Eimer. Wird also ein
Eimer im laufenden Schrank leer gebucht, heizt der Schrank weiter; schalt ihn
über „Schrank aus" oder Mehr → Stecker ab. Und Rückgängig öffnet die Uhr mit
Absicht nicht wieder: wo der Eimer danach steht, weiß die App nicht.

---

## Ganz neu (Build 59) — am Melitherm steht der Takt schon da

Beim ersten Melitherm-Lauf waren die beiden Felder leer, und „Anhängen" blieb
grau, bis du zwei Zahlen eingetippt hattest. Jetzt steht der übliche Takt
schon drin: **alle 30 min, 7 ×**. Darunter steht, dass das der übliche Takt
ist und keine gemessene Zahl — und ab dem zweiten Lauf an einem Eimer dieser
Größe steht dort wieder dein eigener letzter Lauf.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Beim ersten Mal stehen 30 und 7 da** | Den Melitherm-Code scannen → „Eimer anhängen" → einen **25er** wählen, an dem noch kein Lauf war: „alle wie viele Minuten?" muss **30** zeigen, „wie oft" **7**. | |
| 2 | **Dabei steht, woher die Zahlen kommen** | Unter den Feldern: „Noch kein Melitherm-Lauf an einem Eimer 25 kg – darum steht hier der übliche Takt: alle 30 min, 7 ×. Ändere ihn, wenn du anders arbeitest; ab dem nächsten Mal steht hier dein letzter Lauf." | |
| 3 | **„Anhängen" ist gleich schwarz** | Du musst nichts eintippen — der Knopf ist von Anfang an drückbar und nicht grau. | |
| 4 | **Ändern geht trotzdem** | Die 30 durch **1** ersetzen, „wie oft" auf **2** → „Anhängen". Die Rückmeldung muss „alle 1 min, 2 ×" sagen, nicht 30/7. (Kurzer Takt, damit du die Meldungen gleich siehst.) | |
| 5 | **Ab dem zweiten Mal zählt dein Lauf** | Den Lauf abschließen („durch", Platz eintragen) → wieder „Eimer anhängen" → einen **anderen 25er** wählen: jetzt müssen **1** und **2** dastehen, und darunter „Vom letzten Lauf an einem Eimer 25 kg: alle 1 min, 2 ×." Der Satz über den üblichen Takt darf **nicht** mehr kommen. | |
| 6 | **Je Größe eigen** | Einen **12,5er** wählen, an dem noch nichts lief → dort stehen wieder **30** und **7**, nicht die 1/2 vom 25er. | |
| 7 | **Eimer ohne Größenangabe** | Einen Eimer ohne Gebindegröße wählen → auch dort 30 und 7, und der Satz sagt „an einem Eimer ohne Größenangabe". | |

**Was dieser Build noch nicht kann:** Die 30 und die 7 stehen fest im
Programm — es gibt keine Stelle in den Einstellungen, an der du sie änderst.
Arbeitest du dauerhaft anders, zählt ab dem zweiten Lauf ohnehin dein eigener
letzter; sag Bescheid, wenn der Startwert selbst ein anderer sein soll.

---

## Ganz neu (Build 58) — eine leere Liste sagt jetzt, ob sie wirklich leer ist

Bisher gab die App bei einem Lesefehler eine **leere Liste** zurück — und
„leer" sah am Gerät genauso aus wie „es ist nichts da". Hatte eine einzige
Eimerzeile einen Schaden, war das **ganze** Honiglager leer, und nirgends
stand, warum. Jetzt gilt: Was sich lesen lässt, kommt durch; was nicht, wird
vermerkt, und auf dem Start-Bildschirm steht ein Streifen.

Einen echten Lesefehler kannst du am Handy nicht herbeiführen. Darum hat die
**Test-App** einen Knopf dafür: Mehr → ganz oben die Karte „Test-App" →
**„Lesefehler vortäuschen"**. Er legt einen Vermerk an, so wie ein echter
Fehler es täte, und ändert an den Daten nichts.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Ohne Fehler kein Streifen** | Start-Bildschirm ansehen, bevor du etwas antippst: Oben darf **kein** roter Streifen stehen. (Ein Streifen ohne Anlass ist ein falscher Alarm — danach glaubt man ihm nicht mehr.) | |
| 2 | **Der Knopf ist da** | Mehr → Karte „Test-App" → unter „Alles löschen" steht der Satz über den vorgetäuschten Lesefehler und darunter **„Lesefehler vortäuschen"**. Antippen → unten die Meldung „Vermerkt. Auf dem Start-Bildschirm steht jetzt der Streifen." | |
| 3 | **Der Streifen steht da** | Zurück auf Start: Oben ein roter Streifen „Beim Lesen aus der Datenbank ist etwas schiefgegangen. Eine Liste ist darum vielleicht nicht vollständig." | |
| 4 | **Zweimal zählt** | Noch einmal „Lesefehler vortäuschen" (er erzeugt jedes Mal eine andere Zeile) → der Streifen sagt jetzt „ist **2 Mal** etwas schiefgegangen". | |
| 5 | **Die Einzelheiten** | Den Streifen antippen → Seite „Beim Lesen schiefgegangen". Je Vermerk muss dastehen: „Eine Zeile in ‚honey_buckets'", die **Kennung der Zeile**, „Beim Lesen in: getAllHoneyBuckets", die Uhrzeit und der Meldungstext. | |
| 6 | **Fehler melden von dort** | Auf derselben Seite unten **„Fehler melden"** → der gewohnte Berichtsdialog geht auf. Abbrechen genügt. | |
| 7 | **Abhaken** | Oben rechts **„Abhaken"** → zurück auf Start, der Streifen ist weg. Er darf **nicht** sofort wieder auftauchen. | |
| 8 | **Nichts mehr vermerkt** | Noch einmal den Weg über den Streifen gibt es jetzt nicht (er ist weg) — das ist richtig. Prüf dafür: „Lesefehler vortäuschen", Streifen antippen, **ohne** abzuhaken zurück → der Streifen steht weiter da. | |
| 9 | **Eine kaputte Zeile nimmt nicht alles mit** | Das kannst du nur indirekt prüfen: Leg zwei Eimer an, geh ins Honiglager — beide müssen dastehen. (Dass bei **einer** kaputten Zeile die anderen durchkommen, prüfen die Tests; am Gerät gibt es keine kaputte Zeile zu erzeugen.) | |
| 10 | **Die Nummernvergabe** | Neues Volk anlegen: Die vorgeschlagene Nummer muss die nächste freie am Stand sein, wie bisher. Dasselbe beim Eimer. (Neu ist nur: Könnte die App die höchste Nummer nicht lesen, würde sie das jetzt melden statt stillschweigend wieder bei 1 anzufangen.) | |

**Was dieser Build noch nicht kann:** Er *behebt* keine kaputte Zeile — er
sagt nur, dass es eine gibt, und welche. Repariert wird sie, wenn wir wissen,
woran es liegt; dafür ist der Knopf „Fehler melden" auf der Seite da. Der
Streifen steht nur auf dem **Start-Bildschirm**, nicht auf jeder Liste.

---

## Ganz neu (Build 57) — Aufkleber selbst machen

Bisher gab es den Aufkleber für den Wärmeschrank nur auf dem Ort-Blatt zu
drucken — und aufs Ort-Blatt kam man nur, indem man einen Code **scannte**.
Wer noch keinen hatte, kam nicht los. Jetzt gibt es in **Mehr → Aufkleber
machen** einen Weg ohne Kamera: Name sagen, Ziel wählen, drucken.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Weg ist da** | Mehr → runter zum Abschnitt „Scannen" → unter „Scannen" steht der Knopf **„Aufkleber machen"**. Antippen. | |
| 2 | **Leer sagt, was zu tun ist** | Hast du noch keinen Ort-Aufkleber, steht dort „Noch kein Aufkleber. Mit ‚Neuer Aufkleber' unten entsteht der erste — du brauchst dafür nichts zu scannen." | |
| 3 | **Einen anlegen** | Unten **„Neuer Aufkleber"** → der Dialog „Worauf soll der Aufkleber zeigen?": unter **„Ziel"** stehen die Orte mit dem Sinnbild ihres Ablaufs und darunter die Bienenstände. Wähle den Ort **„Wärmeschrank"** (Ablauf „Wärmeschrank"), Fach leer lassen. | |
| 4 | **Nummer von Hand** | Danach kommt „Nummer von Hand?". **Leer lassen** und „Weiter" → der Druck-Dialog geht auf, auf dem Etikett steht ein QR-Code und darunter „Wärmeschrank". Drucken oder abbrechen. | |
| 5 | **Der Aufkleber steht in der Liste** | Zurück auf der Seite steht die Zeile „Wärmeschrank", darunter „Wärmeschrank · ort-…" und links der Thermostat als Symbol. | |
| 6 | **Und er funktioniert** | Das gedruckte Etikett (oder den Bildschirm mit dem QR darauf) mit Start → Scannen scannen: Es muss **direkt der Wärmeschrank-Ablauf** aufgehen, nicht die Rückfrage „Was ist das?". | |
| 7 | **Eine vorhandene Nummer übernehmen** | Noch einen anlegen, Name „Keller", Ziel „Regal", und bei „Nummer von Hand?" eine eigene eintippen (z. B. `REGAL-1`). Danach muss in der Liste `Regal · REGAL-1` stehen – das ist der Ablauf des Ortes. | |
| 8 | **Eine Nummer wird nicht gestohlen** | Dasselbe noch einmal mit einer Nummer, die schon auf **einen Eimer** zeigt (nimm den Code eines Eimers, z. B. `SO-26-042`). Es muss die Meldung kommen „Die Nummer … zeigt schon auf etwas anderes" — und der Eimer darf seinen Aufkleber behalten. | |
| 9 | **Mehrere auf ein Blatt** | Bei zwei Zeilen beide Haken setzen → **„Ausgewählte drucken"**: Auf dem Bogen müssen **beide** Etiketten stehen, nicht zwei Blätter mit je einem. Ohne Haken muss „Hak erst an, welche Aufkleber auf den Bogen sollen" kommen. | |
| 10 | **Ziel nachträglich ändern** | An einer Zeile das Schieber-Symbol → Dialog „Wohin führt …?" → Ziel „Abfüllplatz" wählen. In der Zeile muss jetzt „Abfüllplatz" stehen, und ein Scan desselben Codes muss den Abfüllplatz öffnen. | |
| 11 | **Lösen nimmt Ort und Platznummer nicht mit** | An einer Zeile das Kettensymbol → „Lösen". Der Aufkleber ist weg, aber der **Ort** und die **Platznummer** bleiben: Steht dort ein Eimer, ist er weiter unter diesem Ort und dieser Nummer zu finden. | |
| 12 | **Antippen führt aufs Ort-Blatt** | Auf den Namen einer Zeile tippen → das Blatt „Was hier steht" mit Etikett drucken, Teilen und „Chip beschreiben". | |

**Was dieser Build noch nicht kann:** Aufkleber aus **Papier** gibt es nur für
**Orte**. Für Eimer und Völker druckst du weiter an dem Eimer bzw. am Volk —
die tragen ihre Kennung selbst. Und einen NFC-Chip beschreibt man nach wie
vor auf dem Ort-Blatt, nicht hier. Ein **gedrucktes Schild** gibt es seit
Build 65 für alles vier: Mehr → Schild drucken (3D).

---

## Ganz neu (Build 56) — beim Abgang steht, an wen die Ware geht

Ein Kasten Gläser an den Hofladen, zwei Eimer an den Kollegen: Bisher ging
das nur als Abgang ohne Beleg, und wer es war, musste in die Notiz. Jetzt
steht im Abgang ein Knopf für den Kunden, und die Buchung zeigt hinterher
„an Hofladen Meier". Der **Name** wird nicht mitgespeichert, nur der Kunde
selbst — benennst du ihn um, zieht die Buchung mit.

Geh in **Lager → ein Posten mit Bestand** (z. B. „Glas 500 g").

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Knopf ist im Abgang** | Auf „Abgang" tippen. Im Dialog muss unter Grund und Menge ein Knopf **„Kunde (optional)"** stehen. | |
| 2 | **Im Zugang gibt es ihn nicht** | Abbrechen, dann auf „Zugang" tippen: Dort darf **kein** Kundenknopf sein (ein Zugang kommt von einem Lieferanten, und der steht am Einkauf). | |
| 3 | **Kunde wählen und wieder loswerden** | „Abgang" → „Kunde (optional)" → einen Kunden antippen. Auf dem Knopf muss jetzt sein **Name** stehen, darunter erscheint „Kunde entfernen". Darauf tippen → der Knopf heißt wieder „Kunde (optional)". | |
| 4 | **Die Buchung sagt es** | Kunde wieder wählen, Menge 6, speichern. In der Liste „Buchungen" muss bei der neuen Zeile **„an <Name>"** stehen — in derselben Zeile wie Datum und Grund. | |
| 5 | **Umbenennen zieht mit** | Unten im Reiter **„Kunden"** diesen Kunden aufmachen und umbenennen (z. B. „Hofladen Meier" → „Hofladen Meier GmbH"), speichern. Zurück zum Posten: In der Buchung muss der **neue** Name stehen. | |
| 6 | **Kunde löschen lässt nichts Krummes stehen** | Im Reiter „Kunden" einen eigens dafür angelegten Kunden an einen Abgang hängen und ihn dann löschen. Zurück zum Posten: Bei der Buchung darf **nichts** mehr stehen, wo vorher „an …" war — kein Rest, keine Kennung, kein leeres „an". | |
| 7 | **Ohne Kunde bleibt es wie vorher** | Noch einen Abgang buchen, Grund „Schwund", keinen Kunden wählen: Die Zeile sieht aus wie immer, ohne „an …". | |

**Was dieser Build noch nicht kann:** Der Kunde steht nur am Abgang und
wird nirgends ausgewertet — es gibt noch keine Liste „was ging dieses Jahr
an wen". Und beim **Zugang** gibt es keine Lieferantenwahl; dafür ist die
Lieferung (der Lastwagen oben im Lager) da.

---

## Ganz neu (Build 55) — der Posten-Bildschirm bei großer Schrift

Build 53 hat sieben Bildschirme für die vergrößerte Systemschrift umgebaut;
der Posten im Lager war nicht dabei. Dort stand die Herkunft einer Buchung
nach drei Wörtern abgeschnitten da („aus Maßnahme · Direktv…"), die drei
Knöpfe über den Buchungen drückten sich gegenseitig aus der Zeile, und der
Schwebeknopf „Speichern" deckte die unterste Buchung zu.

**Stell dazu die Schrift am Handy groß** (Einstellungen → Anzeige →
Schriftgröße, auf die größte Stufe) und geh in **Lager → ein Posten mit
Buchungen** (z. B. „Glas 500 g").

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Die Herkunft steht ganz da** | Unter „Buchungen" bei einer Zeile, die aus einer Maßnahme oder einem Verkauf kommt: Da muss der **ganze** Satz stehen — Datum, „aus Maßnahme" und die Notiz —, notfalls über zwei oder drei Zeilen. Nirgends ein „…" am Ende. | |
| 2 | **Menge und Knopf rutschen mit** | Wird die Zeile gestapelt, steht die Menge („−24 Stk") links unter dem Text und das Symbol rechts daneben — nicht übereinander und nicht am Rand abgeschnitten. | |
| 3 | **Die drei Knöpfe stapeln sich** | Über den Buchungen stehen „Zugang", „Abgang" und die Inventur. Bei großer Schrift untereinander, jeder über die volle Breite — und die **Inventur hat jetzt ihre Beschriftung**, nicht nur das Symbol. Bei gewöhnlicher Schrift stehen sie weiter nebeneinander. | |
| 4 | **„es fehlen …" wird nicht gedrückt** | Bei einem Posten unter seinem Mindestbestand steht die rote Zeile „es fehlen N Stk" bei großer Schrift **unter** der großen Zahl, nicht gequetscht daneben. | |
| 5 | **„Speichern" deckt nichts zu** | Bis ganz nach unten scrollen: die unterste Buchung muss vollständig zu sehen sein, auch mit dem Schwebeknopf im Bild. | |
| 6 | **Bei gewöhnlicher Schrift bleibt alles, wie es war** | Schrift zurückstellen: Die Buchungszeilen stehen wieder einzeilig nebeneinander, die drei Knöpfe in einer Reihe. | |

**Was dieser Build noch nicht kann:** Dieselbe Falle steht noch auf anderen
Bildschirmen — am dichtesten im **Start-Bildschirm**, dazu Lager,
Auswertung, Bestellungen und Buchungsregeln. Die kommen im nächsten Build.
Findest du bei großer Schrift anderswo etwas Abgeschnittenes, schreib
daneben, wo.

---

## Ganz neu (Build 54) — eine Datei, die den ganzen Betrieb sichert

Bisher liegen alle Daten an einer einzigen Stelle: auf diesem Handy. Fällt
es im Schleuderraum herunter oder geht es verloren, ist die Saison weg —
Völker, Maßnahmen, Eimer, Rechnungen, alles. Eine Sicherung gab es nicht.

Jetzt gibt es einen Knopf, der alles in **eine** Datei schreibt. Die Datei
ist wenige hundert Kilobyte groß und geht durch jedes Mailfach. Ein zweiter
Knopf liest sie wieder ein. Nach dem Schleudertag die Datei an dich selbst
mailen, dann hast du den Stand gesichert.

**Prüfe das in der Test-App („BeeBrain Test"), nicht in der echten.**
Zurücklesen ersetzt, was gerade in der App steht. In der echten App würde
der Stand von heute durch den aus der Datei ersetzt.

Zehn Zeilen, fünfzehn Minuten.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Weg dorthin** | Mehr (Einstellungen) → Knopf „Sichern und zurücklesen", direkt unter „Daten aus dem Rechnungsgenerator übernehmen". Oben steht „Sicherung", darunter zwei Karten: „Daten sichern" und „Sicherung zurücklesen". | |
| 2 | **Die Zahlen stimmen** | Auf der Karte „Daten sichern" steht „Jetzt in der App: …" mit Völkern, Eimern, Rechnungen und so weiter. Zähle deine Völker in der Völkerliste nach: die Zahl muss stimmen. Steht da „1 Volk" (nicht „1 Völker"), ist die Einzahl richtig. | |
| 3 | **Sichern** | Knopf „Daten sichern und weitergeben" → der Teilen-Dialog von Android geht auf. Schick die Datei an dich selbst per Mail oder leg sie in Drive. Danach steht auf dem Bildschirm grün: „Sicherung geschrieben · N KB. Leg sie an einen Ort, der nicht dieses Handy ist." | |
| 4 | **Der Dateiname trägt das Datum** | Die Datei heißt `BeeBrain-Sicherung-2026-12-04.json`, mit dem heutigen Datum. So liegen im Mailfach nicht zehnmal dieselbe. | |
| 5 | **Die Rückfrage nennt beide Seiten** | „Datei aussuchen" → die gerade gesicherte Datei. Es kommt die Rückfrage „Bestand ersetzen?". Darin müssen **zwei** Zahlenzeilen stehen: „Jetzt in der App: …" und „In der Sicherung (vom …, Build #54): …". Weil du gerade gesichert hast, müssen beide gleich sein. Erst auf **Abbrechen** tippen: danach darf sich nichts geändert haben. | |
| 6 | **Zurücklesen bringt es wieder** | Jetzt etwas kaputt machen: ein Volk löschen (oder einen Kunden anlegen). Dann wieder „Datei aussuchen" → dieselbe Datei → diesmal „Ersetzen". Es muss dastehen „N Zeilen eingespielt." und das gelöschte Volk muss wieder in der Liste sein. Der angelegte Kunde muss weg sein — zurückgelesen wird **ersetzt**, nicht zusammengeführt. | |
| 7 | **Eine fremde Datei wird abgewiesen** | „Datei aussuchen" → irgendein PDF oder Foto. Es muss rot dastehen „Diese Datei ist keine BeeBrain-Sicherung." und **keine** Rückfrage kommen. Nichts darf sich geändert haben. | |
| 8 | **Der Stecker bleibt verbunden** | Der Zugang zum Tapo-Stecker am Wärmeschrank ist mit Absicht **nicht** in der Datei: Eine Sicherung geht per Mail, und dorthin gehört er nicht. Nach dem Zurücklesen muss der Stecker trotzdem noch gehen: Mehr → Stecker → Verbindung prüfen. In der Rückfrage (Nr. 5) steht der Satz dazu auch. | |
| 9 | **Die Wärmeschrank-Uhr kommt mit** | Einen Eimer in den Wärmeschrank stellen. Auf dem Start-Bildschirm steht jetzt „1 Eimer drin, … durch". Sichern. Dann den Eimer herausnehmen — die Zeile ist weg. Jetzt zurücklesen: die Zeile muss **wieder** dastehen, und am Eimer steht wieder, dass er im Schrank ist. Umgekehrt muss nach dem Zurücklesen einer Sicherung **ohne** laufende Uhr die Zeile verschwinden. (Die Meldung selbst kommt erst, wenn die Uhr durch ist — die ist hier nicht in zwei Minuten zu prüfen. Prüfbar ist die Zeile.) | |
| 10 | **Fotos fehlen — und das steht dabei** | Ein Volk mit Foto: sichern, das Volk löschen, zurücklesen. Die Zeile ist wieder da, das **Foto nicht**. Das ist beabsichtigt, und nach dem Einspielen steht es auch da: „Fotos sind in dieser Sicherung nicht enthalten — Bilder zu eingespielten Zeilen können fehlen." | |

**Was dieser Build noch nicht kann:** Fotos und hinterlegte Dateien gehen
nicht mit. Eine Sicherung **mit** Bildern kann hunderte Megabyte groß werden
und braucht ein anderes Dateiformat; das wird ein eigener Build. Zusammenführen
gibt es nicht, nur Ersetzen. Die Sicherung läuft nicht von selbst — du musst
den Knopf drücken, am besten nach jedem Schleudertag. Eine Sicherung aus einer
**neueren** App-Fassung wird abgewiesen (erst die App aktualisieren). Eine
**ältere** wird eingespielt; Felder, die es damals nicht gab, bleiben leer.

---

## Ganz neu (Build 53) — große Schrift, und trotzdem alles zu sehen

Du hast die Schrift am Handy größer gestellt, und das Honiglager hat damit
nicht mitgespielt: Der Eimercode brach mitten durch („SO-26-01" und darunter
eine einsame „1"), der Zustand daneben war nach drei Wörtern abgeschnitten,
und die Zustands-Chips liefen rechts aus dem Bild. Das ist repariert — im
Honiglager und an sechs weiteren Chip-Leisten.

**Stell dafür am Handy die Schrift groß:** Einstellungen → Anzeige →
Schriftgröße auf die größte oder vorletzte Stufe. Danach die App aufmachen
und die Zeilen unten durchgehen. Zum Schluss wieder zurückstellen, wenn du
magst — die App muss beides können.

Sieben Zeilen, zehn Minuten.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Eimercode steht auf einer Zeile** | Honiglager aufmachen. Bei jedem Eimer muss der Code (`SO-26-011`) **ganz** auf einer Zeile stehen. Keine abgebrochene Ziffer darunter. Bei sehr großer Schrift darf er einen Hauch kleiner gesetzt sein als der Rest — abgeschnitten oder umgebrochen darf er nie sein. | |
| 2 | **Der Zustand steht vollständig da** | Bei großer Schrift ordnet sich jede Zeile um: Code und Kilo oben, darunter die Sorte, darunter der Zustand — und der Zustand steht **ganz** da, mit Ort: „geschleudert / Melitherm · Keller 3". Kein „…" mehr am Ende. Bei kleiner Schrift steht wieder alles nebeneinander wie bisher. | |
| 3 | **Alle Zustands-Chips sind im Bild** | Im Honiglager die Chipleiste über der Liste: „Zu tun", „Leere zeigen", „Alle" und **jeder** vorkommende Zustand müssen zu sehen sein — notfalls in zwei oder drei Zeilen untereinander. Vorher musste man seitwärts wischen, und was rechts lag, hat man nicht gefunden. Tipp einen Zustand aus der **zweiten** Zeile an: er muss filtern. | |
| 4 | **Der Knopf „Eimer" deckt nichts zu** | Im Honiglager ganz nach unten scrollen. Der letzte Eimer der Liste muss vollständig lesbar sein — der runde Knopf „+ Eimer" darf nicht darauf liegen. | |
| 5 | **Der Titel ist nicht mehr abgeschnitten** | Oben muss **„Honiglager"** stehen, nicht „Honigl…". Die vier Sinnbilder daneben (Sucher, Kamera, Tastatur, Etikett) bleiben alle da. | |
| 6 | **Dieselben Leisten anderswo** | Je einmal antippen und nachsehen, dass nichts rechts aus dem Bild läuft: **Lager** (Kategorien — der senkrechte Strich hinter „Knapp" ist absichtlich weg), **Völker** (aktiv/alle/abgegeben/eingegangen), **Rechnungen** (Status), **Volk bearbeiten** (Schnellzugriff auf Arbeiten), **Auswertung** (Jahreszahlen), **Einkäufe** (Jahreszahlen). | |
| 7 | **Sanftmut 1–5** | Volk → Maßnahme eintragen → bis „Sanftmut". Die fünf Zahlen müssen alle zu sehen und antippbar sein, notfalls in zwei Zeilen. Der Satz „1 = stechlustig · 5 = sanft" steht jetzt **darunter** (rechtsbündig), nicht mehr daneben — nebeneinander haben sich Zahlen und Satz gegenseitig verdrängt. | |

**Was dieser Build noch nicht kann:** Umgestellt sind das Honiglager und die
sechs Filterleisten. Andere Bildschirme — Volkdetails, Rechnung schreiben,
Einstellungen — sind bei sehr großer Schrift noch nicht durchgesehen. Wenn
dir dort etwas abgeschnitten auffällt, schreib mir **welcher Bildschirm**;
das kommt dann in einen eigenen Block.

---

## Ganz neu (Build 52) — das Regal am Aufkleber

Ein Aufkleber am Regal, und du musst den Eimer nicht mehr suchen: antippen,
und er steht dort. Dasselbe rückwärts, wenn er wieder herausgeht. Material
(Gläser, Deckel, Etiketten) wird hier **entnommen** — hereingekommen ist es
über „Lieferung eintragen", mit Beleg und Preis.

**Zum Kleben:** Das Blatt mit den sechs fertigen Codes (Melitherm,
Wärmeschrank, Abfüllplatz, Regal 1, Regal 2, Keller) hast du im Chat als PDF
bekommen. Ausdrucken, ausschneiden, in eine Klarsichthülle.

Sieben Zeilen, eine Viertelstunde.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Unter jedem Ablauf steht jetzt, was er tut** | Mehr → Abschnitt „Orte" → **Orte pflegen** → „Regal 2" anlegen oder antippen → Chips → **Regal** antippen: unter den Chips steht der Satz zum Ablauf Regal. Jeder Ablauf hat sein eigenes Sinnbild — vorher trugen alle den Thermostat. | |
| 2 | **Der Regal-Bildschirm** | Denselben Aufkleber noch einmal scannen → oben steht „Regal", darunter der Name „Regal 2", darunter „Hinstellen, wegnehmen, Material entnehmen — ohne den Eimer erst zu suchen." Zwei Abschnitte: **Eimer (n)** und **Material (n)**. | |
| 3 | **Eimer hierher stellen** | Knopf „Eimer hierher stellen" → die Auswahl zeigt **alle** Eimer, die nicht hier stehen, und neben jedem, wo er gerade steht („steht: Keller Regal · 1" oder „steht nirgends"). Einen wählen → Meldung `SO-26-042: Keller Regal · 1 → Regal · 2`. Danach steht er oben in der Liste. **Dann den Eimer selbst aufmachen:** Als Lagerplatz muss „Regal · 2" dastehen — und der frühere Platz („Keller Regal · 1") ist **weg**, nicht daneben. Der Aufkleber kennt einen Namen, keinen zweiten darunter. Im Verlauf des Eimers steht eine Zeile „Lagerplatz". | |
| 4 | **Eimer wegnehmen** | Einen Eimer in der Liste antippen → Rückfrage „… wegnehmen?" mit dem Satz, dass er danach nirgends steht → **Wegnehmen** → Meldung „… steht jetzt nirgends." Er ist aus der Liste raus. Am Eimer selbst darf kein Lagerplatz mehr stehen. **Der Pfeil rechts** an der Zeile öffnet dagegen den Eimer, ohne ihn wegzunehmen — prüf beides. | |
| 5 | **Material entnehmen** | Im Abschnitt „Material" einen Posten antippen (z. B. „Glas 500 g") → der Dialog zeigt „Im Lager: 120 Stk" und ein Feld mit vorbelegter **1** → auf 12 ändern → „Entnehmen" → Meldung „12 Stk Glas 500 g entnommen", und die Zeile zeigt sofort 108. Dann Lager → derselbe Posten → im Verlauf eine Buchung **Verbrauch** mit der Notiz „Entnahme am Regal Regal 2". **Und zweimal das, was nicht geht:** Feld auf **0** → „Eine Entnahme über 0 ist keine Entnahme."; Feld auf **abc** → „‚abc' ist keine Menge." Beide Male darf **nichts** gebucht werden. | |
| 6 | **Kein Zugang am Regal** | Unter dem Material steht genau **ein** Knopf: „Lieferung eintragen" — und darunter der Satz, warum: hier noch einmal gebucht, stünde die Ware doppelt im Bestand. Es darf **keinen** Knopf „Zugang" geben. Den Knopf antippen → die Lieferung geht auf, dieselbe wie aus dem Lager. | |
| 7 | **Ziel nachträglich setzen** | Scann einen Ort-Code, dessen Ort den Ablauf „nichts" hat → Ortsseite → Karte „Aufkleber und Chips" → den Code antippen → „Wohin führt …?" → in der Liste muss jetzt der Ort mit dem Ablauf **Regal** stehen (z. B. „Regal 2") → wählen → denselben Code noch einmal scannen → er führt ans Regal. Zurückstellen auf einen Ort mit Ablauf „nichts" muss genauso gehen. | |

**Was dieser Build noch nicht kann** — damit du am Gerät nicht danach
suchst:

* **Das Lager zählt je Posten, nicht je Regal.** Eine Entnahme hier mindert
  den Gesamtbestand; einen eigenen Bestand „12 Gläser im Regal 2" führt die
  App nicht. Der Satz steht auch so auf dem Bildschirm.
* **Die App druckt für einen Ort mit Ablauf kein Etikett.** „Etikett drucken"
  und „Chip beschreiben" sitzen nur auf der Ortsseite, und dorthin kommst du
  nur über einen Code **ohne** Ablauf. Darum das Blatt aus dem Chat. Der Weg
  über Nr. 7 (Code erst ohne Ablauf anlegen, Etikett drucken, dann das Ziel
  setzen) funktioniert — er ist nur umständlich.

---

## Ganz neu (Build 51) — die fünf Stellen aus deinen Rückmeldungen

Das ist kein neues Stück App, sondern ein Durchgang durch die fünf Stellen,
die du nach 42–47 genannt hast: **Dateiauswahl, Drucken, Start-Bildschirm,
leere Eimer im Honiglager, Chip beschreiben.** Vier Sachen waren objektiv
falsch — die sind berichtigt. Bei den anderen stand die Mechanik schon, und
was dich daran gestört hat, weiß ich nicht. Darum steht hier jetzt für jede
Stelle der **Weg**: Wenn etwas klemmt, schreib in die Notizspalte einen
Satz, was du getan hast und was passiert ist. Daraus wird dann ein gezielter
Build statt einer Suche.

Acht Zeilen, eine Viertelstunde.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Leere Eimer: der Satz nennt jetzt den Grund** | Honiglager → buche jeden Eimer leer (Test-App!), bis keiner mehr Inhalt hat. Die Liste steht leer, und es muss dort stehen: „Alle Eimer sind leer. Sie stehen als Nachweis weiter da – ‚Leere zeigen‘ holt sie auf den Schirm." Darunter ein Knopf **„Leere zeigen"** → antippen → die Eimer sind wieder da. Vorher stand da „Kein Eimer in diesem Zustand", obwohl gar kein Zustand gewählt war. | |
| 2 | **Die Zahl heißt jetzt „Eimer mit Inhalt"** | Oben im Honiglager, erste Karte, mittlere Zahl. Mit „Leere zeigen" an stehen mehr Zeilen in der Liste als die Zahl sagt — und darum steht jetzt dabei, was sie zählt. | |
| 3 | **Ziehen zum Neuladen: Honiglager** | Die Liste von oben nach unten ziehen und loslassen → der Ring dreht, **die Liste bleibt stehen**. Vorher nahm ein Spinner den ganzen Bildschirm weg, und es sah aus wie ein Absturz. | |
| 4 | **Ziehen zum Neuladen: Start-Bildschirm** | Hak eine Bestellung ab, geh zurück auf Start, zieh von oben nach unten → der Ring bleibt, **bis** die neuen Zahlen da sind, und „Bestellungen offen" ist danach eine kleiner. Vorher schnappte der Ring sofort zurück, während noch gerechnet wurde. | |
| 5 | **Der Satz über hinterlegte Dateien sagt jetzt die Wahrheit** | Mehr → beim Abschnitt „Ablage" und in „Dateien" selbst (wenn noch nichts drin liegt): Es muss dort stehen „… wird die App gelöscht und neu installiert, sind die Kopien weg." Vorher stand „eine Neuinstallation nimmt sie mit" — das liest sich wie das Gegenteil. **Das heißt auch:** hinterlegte Dateien sind nirgends gesichert. | |
| 6 | **Dateiauswahl** | Mehr → Dateien → Knopf „Datei" → der Wähler von Android geht auf. Nimm **zwei** Sachen auf einmal (ein PDF und ein Foto) → Mappe wählen → Rückmeldung „✓ 2 Dateien in ‚…' hinterlegt", beide stehen in der Liste. **Und:** Im Wähler auf Zurück → es darf **keine** Meldung kommen, Abbrechen ist kein Fehler. | |
| 7 | **Drucken** | Am PDF „Drucken" → der Druck-Dialog von Android (dort ist auch „Als PDF speichern" ein Ziel). Am Foto dasselbe → es kommt mittig und unverzerrt auf eine A4-Seite. An einer Datei, die keines von beiden ist (etwa .docx): Es gibt **keinen** Drucken-Knopf, sondern den Satz „Eine DOCX-Datei kann diese App nicht drucken …" und „Öffnen / Teilen". | |
| 8 | **Chip beschreiben an allen drei Stellen** | Je einen Chip am **Eimer**, am **Volk** und auf dem **Ort-Blatt** beschreiben, dann jeden wieder scannen → er muss dorthin führen. Beim Ort gilt: Der Chip geht auch dann, wenn es für den Ort noch keinen Code gab — er entsteht beim Antippen. Lässt sich ein Chip nicht beschreiben → „Nummer merken" → danach führt derselbe Chip genauso zum Ziel. | |

**Was du am Gerät nicht erzwingen kannst** — und wo darum nichts zu tun ist:
der Satz „Die Kennung ließ sich nicht anlegen" am Chip-Knopf. Er kommt nur,
wenn die Datenbank beim Anlegen des Codes klemmt. Vorher blieb es in diesem
Fall **still**: Der Knopf hörte auf zu drehen und sagte nichts. Jetzt steht
da ein Satz. Siehst du ihn doch einmal, schreib ihn ab und melde ihn.

**Was auf dem Start-Bildschirm noch fehlt** — damit du am Gerät nicht danach
suchst: Klemmt das Neuladen, stehen weiter die alten Zahlen da, und **nichts**
sagt es dir. Berichtigt ist nur der Ring (Zeile 4). Eine Meldung wäre hier ein
leeres Versprechen, denn die App verschluckt jeden Lesefehler an rund 65
Stellen und liefert still eine 0 oder eine leere Liste — eine falsche Zahl
sieht genauso aus wie eine richtige. Das sauber zu machen ist ein eigener
Build; ich lege ihn dir vor.

Was Build 51 **nicht** anfasst: die Dateiauswahl und das Drucken selbst waren
in Ordnung — dort ist nur der Prüfweg dazugekommen. Und es gibt noch **keine
Datensicherung**: Zeile 5 sagt, dass eine Neuinstallation die hinterlegten
Dateien löscht, und für die Daten gilt dasselbe. Das wäre der nächste Build,
wenn du ihn willst.

---

## Ganz neu (Build 50) — Abfüllen am Aufkleber

Neun Zeilen. Du brauchst einen Eimer mit Honig, einen Aufkleber oder Chip am
Abfüllplatz und zehn Minuten. Der Abfüll-Dialog selbst ist derselbe wie am
Eimer — er steht jetzt nur an einer Stelle im Programm, und darum muss er an
beiden Wegen gleich aussehen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Aufkleber zeigt auf den Abfüllplatz** | Neuen Code am Abfüllplatz scannen → „Wozu gehört diese Nummer?" → Ort → bei „Worauf zeigt dieses Schild?" muss unter „Ziel" **jetzt neu** neben „Wärmeschrank" und „Melitherm" auch der Ort „Abfüllplatz" stehen (mit dem Ablauf „Abfüllplatz") → auswählen. | |
| 2 | **Ein alter Aufkleber lässt sich umstellen** | Klebt dort schon ein Code: Ort-Blatt → Karte „Darauf zeigen" → Schieber-Symbol → „Abfüllplatz". Danach muss die Zeile unter dem Code „führt zu: Abfüllplatz" sagen. | |
| 3 | **Scannen führt zum Abfüllen** | Denselben Code scannen → nicht die Ortsliste, sondern ein Bildschirm „Abfüllen" mit dem Ortsnamen und darunter „Antippen öffnet das Abfüllen. N Eimer haben noch Inhalt." | |
| 4 | **Nur Eimer, aus denen etwas zu holen ist** | Stell vorher einen Eimer auf „Futterhonig" und buche einen zweiten leer. Beide dürfen in der Liste **nicht** stehen — ein Antippen, das nur erklärt, warum nicht, ist hier kein Angebot. | |
| 5 | **Der Eimer am Abfüllplatz steht oben** | Bei einem Eimer den Lagerplatz auf den Ort „Abfüllplatz" setzen → er steht in der Liste **ganz oben**, und seine Zeile endet mit „· hier". Bei den anderen steht dort „· steht: Keller Regal · 1". | |
| 6 | **Antippen füllt ab — derselbe Dialog wie am Eimer** | Eine Zeile antippen → der Abfüll-Dialog: Glasgrößen als Chips, „kg = Gläser", die Liste „Gebucht wird" mit Leergut und Etiketten, „Vorgabe ändern", das Datum. Bestätigen → Rückmeldung „✓ N Gläser im Lager · … Abgänge gebucht", und die Zeile zeigt danach weniger kg (oder ist weg, wenn der Eimer leer ist). | |
| 7 | **Weniger als ein Glas sagt jetzt die Kilo** | Im Dialog 0,3 kg bei 500-g-Gläsern eintippen → der Knopf heißt „Abfüllen" ohne Glaszahl → bestätigen → es muss „✓ 0,3 kg heraus, kein volles Glas" dastehen. Vorher stand da „0 Gläser im Lager · 3 ohne Posten", und beides war falsch. | |
| 8 | **Der Pfeil rechts führt in den Eimer** | Am Ende der Zeile das Pfeil-Symbol → der Eimer-Bildschirm. Zurück → die Liste ist neu gelesen (abgefüllte Menge stimmt). | |
| 9 | **Die Kamera-Lesung weist ab, was nicht in Gläser geht** | Im Honiglager den Code des Futterhonig-Eimers **mit der Kamera** scannen → im Blatt „Abfüllen" antippen → es darf **kein** Dialog aufgehen, sondern es muss dastehen „Futterhonig: dieser Honig geht nicht in Gläser. Buche eine Entnahme, oder stelle ihn zurück in die Kette." Dasselbe beim leeren Eimer mit „Der Eimer ist leer". | |

Was Build 50 **nicht** kann: das **Regal mit Eingang und Ausgang**. Dafür
muss erst klar sein, was gemeint ist — Eimer, die auf das Regal gestellt und
wieder heruntergenommen werden, oder Gläser und Material, die dort ein- und
ausgebucht werden. Das Erste geht heute schon über den Lagerplatz, das
Zweite wäre neu. Sag, welches von beiden du meinst, dann kommt es als
nächstes.

---

## Ganz neu (Build 49) — das Melitherm am Aufkleber

Elf Zeilen. Du brauchst einen Eimer mit festem Honig, einen Aufkleber oder
Chip am Melitherm und vier Minuten für zwei Meldungen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Aufkleber zeigt aufs Melitherm** | Neuen Code am Melitherm scannen → „Wozu gehört diese Nummer?" → Ort → bei „Worauf zeigt dieses Schild?" muss unter „Ziel" **jetzt neu** neben „Wärmeschrank" auch der Ort „Melitherm" (mit dem Ablauf „Melitherm") stehen → auswählen. | |
| 2 | **Ein alter Aufkleber lässt sich umstellen** | Klebt dort schon ein Code: Ort-Blatt → Karte „Darauf zeigen" → Schieber-Symbol → „Melitherm". Danach muss die Zeile unter dem Code „führt zu: Melitherm" sagen. | |
| 3 | **Scannen führt ans Melitherm** | Denselben Code scannen → nicht die Ortsliste und **nicht** der Wärmeschrank, sondern ein Bildschirm „Melitherm" mit dem Ortsnamen und „Es hängt nichts dran." | |
| 4 | **Beim ersten Mal steht der übliche Takt da** (berichtigt in 59) | „Eimer anhängen" → einen 25er wählen → in den Feldern „alle wie viele Minuten?" und „wie oft" stehen **30** und **7**, darunter der Satz über den üblichen Takt. Siehe Build 59 Nr. 1–3. Leerst du ein Feld von Hand, wird „Anhängen" grau. | |
| 5 | **Anhängen mit kurzem Takt** | **1** Minute, wie oft **2** → „Anhängen". Die Rückmeldung muss „Hängt am Melitherm – alle 1 min, 2 ×, durch …" sagen und wie viele Meldungen kommen. Danach steht eine Karte mit dem Eimer-Code und der Restzeit da. | |
| 6 | **Der Eimer steht am Melitherm** | Am Eimer nachsehen (Karte → „Eimer ansehen"): Der Ort ist der Name des Melitherms, eine Platznummer steht nicht mehr dabei. | |
| 7 | **Die Meldungen kommen im Takt** | Nach 1 und nach 2 Minuten je eine Meldung mit dem Eimer-Code („1 von 2", „2 von 2"). Danach wird die Zeile auf der Karte rot: „Der Takt ist abgelaufen – schließ den Lauf ab, wenn der Honig durch ist." Die Uhr hält den Lauf **nicht** an; sie erinnert nur. | |
| 8 | **Der Vorschlag kommt vom letzten Lauf** | Noch einen 25er anhängen → in den Feldern stehen jetzt **1** und **2**, darunter „Vom letzten Lauf an einem Eimer 25 kg: alle 1 min, 2 ×." Bei einem Eimer **anderer** Größe (12,5 kg) müssen die Felder wieder leer sein — ein Takt von einer anderen Menge wäre geraten. | |
| 9 | **„durch" fragt nach Ort und Platznummer und löst den Honig** | Auf der Karte „durch" → „Wohin kommt Eimer …?" mit Ort und Platznummer → Ort „Keller Regal", Platznummer `1` → Rückmeldung „Melitherm-Lauf ist zu. Steht jetzt: Keller Regal · 1. Durch das Melitherm – wieder …". Am Eimer: erster Haken wieder frei, die Angabe „kandiert/fest" ist weg, Lagerplatz „Keller Regal · 1". Die Karte ist vom Melitherm-Bildschirm verschwunden. | |
| 10 | **„Lauf abbrechen" sagt, dass am Honig nichts geschieht** | Neu anhängen → „Lauf abbrechen" → die Frage muss ausdrücklich sagen, dass am Honig nichts geändert wird → „Abbrechen". Danach: Uhr weg, Rückmeldung „Abgebrochen – am Honig ändert sich nichts", Eimer steht weiter am Melitherm, Zustand und „fest" unverändert. **Und ab jetzt kommt keine Meldung mehr** — dafür vor der zweiten Meldung abbrechen. | |
| 11 | **Nummer ohne Ort geht nicht mehr** (gilt auch am Wärmeschrank) | In „Wohin kommt Eimer …?" nur die Platznummer `1` eintragen und den Ort auf „— nirgends —" lassen → „Übernehmen" ist grau und es steht da „Zur Nummer gehört ein Ort." Ort wählen → der Knopf geht wieder. Beides leer bleibt erlaubt: das heißt „steht nirgends mehr". | |

Dazu zwei Dinge, die nicht am Melitherm hängen:

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 12 | **Ein halbes Paket wird nicht mehr installiert** | Mehr → „Nach neuer Fassung sehen" → „Herunterladen und installieren" → **mitten im Laden** den Flugmodus einschalten. Es muss ein Fehler kommen, und der Installer darf **nicht** aufgehen. Flugmodus aus, noch einmal tippen: es wird wieder von vorn geladen (der Balken fängt bei 0 an), nicht das halbe Paket weitergegeben. Das war der Grund für „App wurde nicht installiert". | |
| 13 | **„Do 09:00" steht überall gleich** | Am Wärmeschrank und am Melitherm müssen Zeitpunkte dasselbe Format haben: Wochentag und Uhrzeit, kein Datum. | |

Was Build 49 **nicht** konnte: Abfüllen am Aufkleber — das steht seit
Build 50, siehe den Block darüber. Ein Melitherm-Lauf hängt immer an
**einem** Eimer; zwei Eimer gleichzeitig anzuhängen geht nur, indem du es
zweimal machst (der Takt hängt an der Menge im Eimer).

---

## Build 48 — der Wärmeschrank am Aufkleber

Zehn Zeilen. Dafür brauchst du einen Eimer, einen Aufkleber oder Chip am
Schrank und ein paar Minuten Geduld für eine Meldung.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Der Aufkleber zeigt auf den Schrank** | Neuen Code am Schrank scannen → „Wozu gehört diese Nummer?" → Ort → im Dialog „Worauf zeigt dieses Schild?" → Ziel „Wärmeschrank" wählen. | |
| 2 | **Ein alter Aufkleber auch** | Klebt dort schon ein Code: Ort-Blatt öffnen → Karte „Darauf zeigen" → unter dem Code steht „führt zu: " mit dem Namen des Ortes → Schieber-Symbol → Ziel „Wärmeschrank". Danach muss die Zeile den neuen Namen sagen. | |
| 3 | **Scannen führt in den Schrank** | Denselben Code scannen → nicht mehr die Ortsliste („Was steht hier?"), sondern der Schrank-Bildschirm. Ein Ort **ohne** Ablauf muss weiter die Ortsliste zeigen. | |
| 4 | **Mehrere Eimer, je eigene Dauer** | „Eimer hineinstellen" → Haken bei zwei Eimern → in jedem Feld steht ein Stunden-Vorschlag (beim ersten Mal lang, beim zweiten kurz) → bei einem auf 2 ändern → hineinstellen. Danach stehen beide als Karte da, jede mit ihrer Dauer. | |
| 5 | **Maßnahme zwischendurch** | Im selben Blatt „Maßnahmen zwischendurch" → hinzufügen → „Eimer drehen", **2** Minuten, wie oft **2** → hineinstellen. Nach 2 und nach 4 Minuten muss je eine Meldung kommen („1 von 2", „2 von 2"). Auf der Karte steht „Eimer drehen – noch 2 min (1 von 2)". | |
| 6 | **Der Eimer steht am Schrank** | Nach dem Hineinstellen am Eimer nachsehen: Der Ort ist der Name des Schranks. | |
| 7 | **Die Uhr läuft weiter** | Bildschirm verlassen, wiederkommen: dieselbe Restzeit, und sie springt von allein weiter (eine Minute abwarten). | |
| 8 | **Herausnehmen fragt zweimal** | „herausnehmen" → erst „Wohin kommt Eimer … ?" (Ort und Platznummer) → dann „Und danach?" mit „nichts", „durch das Melitherm" und den Zuständen. Abbrechen in beiden Fragen muss den Eimer drin lassen, mit laufender Uhr. | |
| 9 | **Danach ist Ruhe** | Nach dem Herausnehmen darf **keine** Meldung mehr kommen — auch keine von den Maßnahmen. Dafür in Nr. 5 vor der zweiten Meldung herausnehmen. | |
| 10 | **Der Stecker** | Mit eingerichtetem Tapo: Hineinstellen schaltet ein und schreibt die Abschaltzeit hinein, Herausnehmen schaltet aus. Ohne Stecker darf der Satz nichts vom Schrank behaupten. | |

Das Melitherm am Aufkleber, das hier noch fehlte, steht seit Build 49 —
siehe den Block darüber. Abfüllen am Aufkleber steht seit Build 50; zur
Auswahl stehen jetzt die drei Abläufe „Wärmeschrank", „Melitherm" und
„Abfüllplatz".

---

**Beim ersten Start von Build 46 nummeriert die App die vorhandenen Völker
neu** — jeder Stand fängt wieder bei 1 an, die Reihenfolge am Stand bleibt.
Gedruckte Schilder mit einer Volknummer gehören danach neu gedruckt; Chips
und QR-Codes hängen an der Kennung und bleiben richtig.

---

# Teil A — Einrichten

Das macht man einmal, bevor die erste Rechnung rausgeht.

## A1 · Die Test-App selbst

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Nebeneinander | „BeeBrain" und „BeeBrain Test" liegen beide auf dem Handy und stören sich nicht. | |
| Eigene Daten | In der Test-App ist nichts von deinen echten Daten zu sehen. | |
| Zurücksetzen | Mehr → ganz oben „Alles löschen" → Rückfrage → danach ist die App wie frisch installiert: keine Völker, keine Eimer, keine Rechnungen, keine Einstellungen. | |
| Echte App unberührt | Nach dem Zurücksetzen die echte App öffnen: alles muss noch da sein. | |

## A2 · Firma und Rechnungsnummern

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Firmendaten | Mehr → Firmendaten: Name, Anschrift, Steuernummer, Bankverbindung. Ohne sie sagt die App vorher, dass eine Rechnung unvollständig wäre. | |
| Rechnungsnummern-Format | Mehr → Rechnungsnummern: Format ändern, Vorschau ansehen, speichern. Ein unbekannter Platzhalter muss gemeckert werden. | |
| Nächste Nummer | Stimmt die Nummer, die die erste Rechnung später bekommt? | |

## A3 · Verzeichnisse und Einstellungen

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Auswahllisten anpassen | Mehr → Verzeichnisse: eine Beschriftung ändern, einen Eintrag anlegen. Die Kennung bleibt, die Beschriftung ändert sich überall. | |
| Wärmeschrank-Dauer | Erste und weitere Dauer, „zu lange drin ab" — wird später an der Uhr am Eimer geprüft. | |
| Tapo-Stecker | Stecker einrichten, „Verbindung prüfen". Das Passwort wird nicht im Klartext gespeichert. | |
| Wann ein Eimer leer ist | Restmenge setzen (z.B. 0,3 kg) — wird beim Abfüllen geprüft. | |
| Bestellungen: Frist | Frist setzen, nach der „Rechnung fehlt" rot wird. | |
| Gläser je Karton | Je Glasgröße die Kartongröße; eine Größe ohne Zahl zeigt später nur Gläser. | |
| Zielgewicht der Völker (neu in 61) | Abschnitt „Völker": `20, Ableger:12` eintragen. Der Hinweis darunter muss beim Tippen mitlaufen. Leer heißt: kein Ziel, und am Volk steht dann nur, was gewogen wurde. | |

## A4 · Daten übernehmen, Design, Stammdaten

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Daten aus dem Rechnungsgenerator | Zwei Wege: Datensatz in die Zwischenablage, dann Mehr → „Daten übernehmen" → „Aus Zwischenablage einfügen". Oder die Datei aufs Handy schicken und dort „Datei aussuchen" (neu in 47) — nur so kommen **Logo und Briefkopf** mit. Abbrechen im Dateiwähler darf keine Fehlermeldung geben. | |
| Sichern und zurücklesen (neu in 54) | Mehr → „Sichern und zurücklesen"; eine Datei schreiben und weitergeben, eine Datei zurücklesen. Fotos gehen nicht mit. Abbrechen im Dateiwähler darf keine Fehlermeldung geben. | |
| Design anpassen | Vorlagen → Design anpassen: Logo, Kopfbild, Texte, Felder verschieben, „Layout zurücksetzen". | |
| Vorlage speichern/anwenden | Aktuelles Design als Vorlage sichern, eine andere anwenden, Unterschied im PDF ansehen. | |
| Artikel | Beschreibung, Menge, Einheit, Preis, MwSt.; suchen; löschen. | |
| Kunden | Adressbuch: anlegen, bearbeiten, löschen. Name ist Pflicht. | |

## A5 · Lager einrichten

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Posten anlegen | Mehr → Gläser und Material → „Posten": Name, Warengruppe, Einheit, Mindestbestand, Preis je Einheit. | |
| Glasgröße | Bei Gläsern das Füllgewicht wählen, „andere Größe…" für das 80-g-Glas. | |
| Zugang buchen | Erstbestand buchen — der Bestand ist die Summe der Buchungen, kein Feld. | |
| Inventur | Zählstand eintragen; die Differenz wird als Buchung sichtbar. | |
| Kunde am Abgang (neu in 56) | Am Posten „Abgang" → Knopf „Kunde (optional)" → Kunden wählen → speichern. In der Buchung muss „an <Name>" stehen. Im **Zugang** darf der Knopf nicht sein. | |
| Posten bei großer Schrift (neu in 55) | Am Posten mit Buchungen: Die Herkunft einer Buchung steht ganz da (kein „…"), die drei Knöpfe stapeln sich untereinander, die Inventur hat dabei ihre Beschriftung, und „Speichern" deckt die unterste Buchung nicht zu. | |
| Orte am Posten (neu in 64) | Am Posten Abschnitt „Orte": Ort hinzufügen, Fach und Mindestbestand ändern, Ort wegnehmen. Je Ort steht sein eigener Bestand da. | |
| Umlagern (neu in 64) | Am Ort das Menü → „Umlagern": Menge und Ziel. Danach ist der Gesamtbestand oben **unverändert**, nur die Verteilung anders. | |
| „ohne Ort" (neu in 64) | Was ohne Ort gebucht wurde, steht als eigene Zeile mit „Verorten". Steht dort eine **negative** Zahl, erklärt ein roter Satz, dass am Ort mehr abgebucht wurde als insgesamt da ist. | |
| Nachlegen (neu in 64) | Im Lager der Chip „Nachlegen (n)" und auf dem Start-Bildschirm der Abschnitt „Nachlegen" — beides nur, wenn ein Ort unter **seinem** Mindestbestand ist. | |
| Kennzahlen | Oben: Anzahl Posten, knappe Posten, Lagerwert — stimmen sie? | |
| Buchungsregeln | Mehr → Lager → Regeln: was bei einer Handlung herausgeht und hereinkommt, je Glasgröße. | |

## A6 · Einkauf: so kommt Ware ins Lager (neu in Build 45)

Zwei Wege hinein: im Lager oben der Lastwagen, oder Mehr → Einkäufe.

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Lieferung anlegen | Lieferant (Auswahl wie beim Ort), Rechnungsnummer, Datum, Betrag **brutto**, Steuersatz 19 / 7 / 0 / nicht angegeben, Haken „bezahlt", Notiz. | |
| Vorsteuer | Unter dem Betrag steht „darin … Vorsteuer" — bei 452,20 € und 19 % sind das 72,20 €, nicht 85,92 €. | |
| Belegfoto | Beleg fotografieren, anderes Foto, entfernen — und nach dem Wiederaufmachen ist es noch da. | |
| Posten eintragen | „Zeile dazu": Posten aus dem Lager, Menge in seiner Einheit, Preis je Einheit brutto, Notiz. Zwei Zeilen eintragen. | |
| Wohin geliefert (neu in 64) | Über den Zeilen das Feld „Wohin geliefert" — **ein** Ort für die ganze Lieferung. Nach dem Speichern liegt jede Zeile dort; beim Wiederaufmachen steht der Ort noch da. Verteilt wird danach am Posten über „Umlagern". | |
| Zeilen gegen Rechnung | Unten steht „Zeilen … · Rechnung …" und bei Unterschied ein Hinweis (Versand oder Rabatt). Beides darf auseinanderlaufen — Zwang gibt es keinen. | |
| Ohne Posten | Eine Lieferung nur mit Betrag (Porto, Kursgebühr) muss sich speichern lassen. | |
| Ware im Lager | Nach dem Speichern bei „Gläser und Material" nachsehen: Bestand gestiegen, Buchung mit Grund „Zugang" und Einkaufspreis. | |
| Zweimal speichern | Dieselbe Lieferung aufmachen, Menge ändern, wieder speichern: der Bestand darf sich **nicht** verdoppeln. | |
| Preis mitziehen | Die Rückfrage „Preis im Lager mitziehen?" zeigt alt → neu je Posten, Haken je Zeile. Übernommen wird **netto**: 0,4522 € brutto bei 19 % werden 0,38 € am Posten. | |
| Löschen | Lieferung löschen — die Rückfrage sagt vorher, wie viele Lagerbuchungen mitgehen; danach ist der Bestand wieder wie vorher. | |
| Liste und Jahr | Mehr → Einkäufe: Jahr-Chips, oben Eingekauft / Vorsteuer / Offen, Filter „alle / offen", der Punkt an der Zeile für unbezahlt. | |
| Lieferant umbenennen | In der Auswahl den Stift: der neue Name steht an allen Einkäufen. Der Mülleimer bleibt zu, solange ein Einkauf darauf steht. | |

# Teil B — Das Bienenjahr

## B1 · Völker

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Volk anlegen | Völker → „Erstes Volk anlegen": Nummer, Name, Art (Chips, „Andere…" öffnet die Auswahl). | |
| Nummer je Stand | Die Nummer kommt von der App und zählt je Standort **und** Aufstellungsort. Zwei Völker am selben Stand: 1 und 2. Ein Volk am nächsten Stand: wieder 1. | |
| Standort und Aufstellungsort | Beide über die Auswahl — tippen, wählen, später umbenennen (siehe Fang-hier-an Nr. 1). Dieselbe Auswahl zeigt keine Lagerorte. | |
| Kürzel am Aufstellungsort | Feld „Kürzel" („WS"): es gehört dem Aufstellungsort, nicht dem Volk. Ändere es an einem Volk und sieh in der Liste nach, ob alle Völker dort mitgezogen sind. | |
| Name wird gebildet | Leer gelassen heißt das Volk „1 WS Zuhause" und zieht beim Umziehen mit. Ein eigener Name hat Vorrang und bleibt stehen; Feld wieder leeren holt den gebildeten zurück. | |
| Königin | Jahr und Herkunft eintragen, speichern, wieder aufmachen. | |
| Zustand | Aktiv / Abgegeben / Eingegangen — fällt das Volk aus den Zahlen am Start-Bildschirm? | |
| Stockkarte als PDF | Teilen-Knopf am Volk → PDF mit Volk und seinen Maßnahmen. | |
| Schild und Chip | QR-Schild drucken oder teilen, Chip beschreiben — beides führt später zum selben Volk. | |
| Stockgewicht (neu in 61) | Über „Stammdaten": „Zuletzt … kg am … · Ziel … kg · … fehlen". Rot heißt, es fehlt etwas; grün heißt erreicht; grau heißt, es ist noch nicht gewogen. Ohne Ziel und ohne Wiegung steht die Karte nicht da. Antippen legt eine Wiegung an. | |
| Vorjahresvergleich (neu in 62) | Grau unter der Gewichtszeile: „Vor einem Jahr am … waren es … kg · … mehr/weniger" oder „gleich schwer". Liegt die nächste Wiegung aus dem Vorjahr mehr als 45 Tage von der Jahreszeit weg, steht die Zeile **nicht** da. | |
| Volk löschen | Mit Rückfrage; die Maßnahmen gehen mit. | |

## B2 · Maßnahmen und Saison

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Maßnahme erfassen | Art, Datum, Notiz; Haken „Königin gesehen" und „Schwarmzellen gefunden". | |
| Wiegen (neu in 61) | Eigene Art, Menge in **kg** vorbelegt, keine Wabenzählung, kein Präparat, keine Lagerbuchung. Steht auch als Chip im Schnellzugriff an den Maßnahmen. | |
| Fotos | Foto aufnehmen **und** aus der Galerie wählen, danach wieder ansehen. | |
| Präparat und Menge | Präparat über die Auswahl (nicht mehr frei tippen). | |
| Lagerbuchung aus der Regel | Maßnahme mit Regel speichern → Rückfrage mit den Buchungen: einmal buchen, einmal „Nicht buchen", danach im Lager nachsehen. | |
| Fehlender Posten | Verlangt eine Regel einen Posten, den es nicht gibt: „Posten anlegen" direkt aus der Rückfrage. | |
| Saison-Liste | Völker → Saison: was jetzt ansteht, „X von Y Völkern erledigt". | |
| Saison-Aufgabe | Packliste abhaken, offene Völker ansehen, eines erledigen → Zähler muss springen. | |

## B3 · Von der Ernte zum Eimer

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Ernte eintragen | Maßnahme „Ernte" mit Menge speichern. | |
| „Eimer anlegen?" | Die App bietet an, daraus einen Eimer zu machen — Sorte, Menge und Datum stehen schon drin. | |
| Code am Eimer | Der vergebene Code steht groß oben, mit dem Hinweis, was auf den Eimer zu schreiben ist. | |
| Eimer von Hand | Honiglager → Eimer anlegen: Sorte, Herkunft, Einwaage, Datum, Lagerplatz. | |
| Zukauf mit Preis | Herkunft „Gekauft": Imker, Kaufdatum, Gesamtpreis **oder** €/kg. | |

# Teil C — Honig

## C1 · Der einzelne Eimer

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Zustände durchschalten | „Weiter zu …" bis abfüllfertig; jeder Schritt steht danach im Verlauf. | |
| Melitherm von Hand | „Durch das Melitherm" buchen → der Eimer ist wieder flüssig (Zustand), und die Zeile steht im Verlauf. Zweimal durch: zwei Zeilen. Das bleibt der kurze Weg ohne Uhr; der Lauf mit Takt und Meldungen geht über den Aufkleber (Build 49). | |
| Melitherm-Takt vorbelegt (neu in 59) | Am Melitherm-Aufkleber „Eimer anhängen": War an einem Eimer dieser Größe noch kein Lauf, stehen 30 und 7 da; war schon einer, seine Zahlen. Siehe Build 59 Nr. 1–7. | |
| Kristallisation | Grob und fest setzen, wieder wegnehmen; der Zustand steht oben am Eimer. | |
| Wärmeschrank: Uhr starten | „In den Wärmeschrank" → der Satz nennt Stunden und Fertigzeitpunkt mit Wochentag („fertig Do 09:00") und sagt, ob er sich melden kann. | |
| Wärmeschrank: die Dauer | Beim **ersten** Mal die lange, beim **zweiten** die kurze Dauer (siehe A3). Im Verlauf steht die Dauer an der Zeile („48 h"). | |
| Wärmeschrank: Meldung | Zum Ausprobieren in A3 die Dauer auf 1 h stellen und warten — oder in Build 48 eine Maßnahme über 2 Minuten nehmen. Die Meldung muss den Eimer-Code nennen. | |
| Wärmeschrank: zu lange | Steht er über die Grenze aus A3 hinaus drin, wird die Zeit rot und ein Satz über den HMF steht darunter. | |
| Wärmeschrank: herausnehmen | „Schrank aus" → die Uhr ist weg, der Verlauf hat die Zeile, und es kommt keine Meldung mehr. | |
| Wärmeschrank: leer endet die Uhr (neu in 60) | Eimer im Schrank ganz abfüllen, entnehmen oder leer buchen → die Zeile am Start-Bildschirm ist weg, im Verlauf steht „aus dem Wärmeschrank · Eimer ist leer", und es kommt keine Meldung mehr. Siehe Build 60 Nr. 2–7. | |
| Mit Tapo | Mit eingerichtetem Stecker: Schrank geht mit an und von allein wieder aus — auch wenn das Handy aus ist. Ohne Stecker darf der Satz nichts vom Schrank behaupten. | |
| Lagerplatz | Ort wählen und Platznummer tippen → „Keller Regal · 1". Eine Nummer **ohne** Ort lässt sich seit Build 49 nicht übernehmen. | |
| Etikett fotografieren | Foto aufnehmen/wählen und wieder ansehen. | |
| Chip am Eimer | Beschreiben, danach scannen → der Eimer geht auf. | |
| Eimer löschen | Mit Rückfrage; der Verlauf geht mit. | |

## C2 · Abfüllen und Korrigieren

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Abfüllen | Gläser **oder** kg eintippen — das andere rechnet sich. Seit Build 50 ist das derselbe Dialog wie am Abfüllplatz-Aufkleber: was hier stimmt, muss dort auch stimmen. | |
| Gläser ins Lager | Nach dem Abfüllen im Lager nachsehen: die Gläser müssen als Zugang dastehen. | |
| Weniger als ein Glas (neu in 50) | 0,3 kg bei 500-g-Gläsern abfüllen → die Rückmeldung muss „✓ 0,3 kg heraus, kein volles Glas" sagen und nicht „0 Gläser im Lager". | |
| Rest und „Eimer ist leer" | Bleibt weniger als die eingestellte Restmenge, ist der Haken schon gesetzt; der Rest zählt nie als abgefüllt. | |
| Entnahme buchen | „Herausgenommen" mit Menge und Grund (Met, Futter, Probe). | |
| Berichtigung | Einwaage nachträglich korrigieren → bei einem Zukauf muss €/kg mitziehen. | |
| Zurücknehmen | Die letzte Buchung zurücknehmen — Bestand und Verlauf müssen wieder stimmen. | |

## C3 · Das Honiglager als Liste

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| „Zu tun (N)" | Oben die Eimer, die etwas brauchen; Chips je Zustand, „Alle". | |
| Leere Eimer | Chip „Leere zeigen" → sind sie da, wo du sie suchst? | |
| Eimer suchen | Suchfeld und „Code eingeben": ein falscher Code muss „Meinst du diesen?" bringen. | |
| Etiketten drucken | Mehrere Eimer wählen → „Etiketten drucken" / „Teilen" → Bogen mit QR-Schildern. | |

# Teil D — Verkaufen

## D1 · Bestellungen

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Merkzettel anlegen | Kunde, Zeilen („Zeile dazu"), Liefertermin, Notiz — kein Preis, keine Nummer. | |
| Deckung aus dem Lager | Reicht der Bestand? Fehlmengen müssen am Zettel stehen. | |
| Mehr versprochen als da | Mehr Gläser bestellen als im Lager liegen → Warnung am Start-Bildschirm. | |
| Abhaken und buchen | Ausgeliefert mit Lagerbuchung — danach im Lager prüfen. | |
| Nur abhaken | „nur abhaken, nichts buchen" für den Direktverkauf. | |
| „Rechnung fehlt" | Ausgeliefert ohne Rechnung bleibt offen und färbt sich nach der Frist. | |

## D2 · Rechnungen und Angebote

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Rechnung aus der Bestellung | Aus dem Merkzettel „Rechnung daraus" — Preise und Nummer kommen dazu. | |
| Rechnung neu schreiben | Vier Reiter: Design, Absender, Empfänger, Rechnung. | |
| Posten und Summen | Zeilen dazu, Menge, Preis, Rabatt; Summen unten. | |
| Netto/Brutto | Umschalten und nachrechnen: 119 € brutto bei 19 % sind 100 € netto. | |
| Steuersatz, Zahlungsziel | Vorgabe 19 % und 14 Tage, beides änderbar. | |
| Kunde ins Adressbuch | Neuer Empfänger wird beim Speichern übernommen. | |
| Lagerbuchung anbieten | Rechnung mit Gläsern speichern → Rückfrage „aus dem Lager buchen?": einmal ja, einmal „Nicht buchen". | |
| PDF-Vorschau und senden | Vorschau durchblättern, „Speichern & senden" (Mail, WhatsApp, Drucker). | |
| Angebot → Rechnung | Umschalter „Angebote", dann umwandeln — neue Nummer. | |
| Status und Filter | Entwurf / Gesendet / Bezahlt; über eine Dashboard-Kachel öffnen. | |
| Löschen | Mit Rückfrage. | |

## D3 · Briefe

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Brief schreiben | Empfänger aus dem Adressbuch, Ort im Briefkopf (Auswahl), Text. | |
| Briefform | Form A (Behörden) / Form B (Standard), DIN-Lang-Fenster, Faltmarken, Lochmarke — je einmal umschalten und im PDF ansehen. | |
| Speichern | Zurück und wieder aufmachen: Text **und** Einstellungen müssen dastehen. | |
| Teilen/drucken | PDF erzeugen und weitergeben. | |

# Teil E — Nachsehen

## E1 · Start-Bildschirm

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Übersichts-Board | Honig in kg, Eimer, Gläser, Völker — gegen Honiglager und Lager prüfen. | |
| Honig je Sorte | Ist das wirklich, was in den Eimern liegt? | |
| Saison-Abschnitt | „X offen" je Aufgabe, antippen führt hinein. | |
| „Eimer warten auf dich" | Eimer, die gerührt oder abgefüllt werden wollen. | |
| Wärmeschrank-Zeile | Siehe Fang-hier-an Nr. 6; ohne laufende Uhr darf sie ganz fehlen. | |
| Knappe Lagerposten | Posten unter Mindestbestand, antippen führt zum Posten. | |
| Offene Bestellungen | Dringendste oben. | |
| Letzte Belege | Angebot direkt von hier umwandeln. | |
| Schnellwege | „Honiglager öffnen", „Bestellungen öffnen", „Lager öffnen", Scannen. | |

## E2 · Auswertung

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Jahr wählen | Jahre aus Rechnungen, Kasse **und** Eimern. | |
| Summen | Gestellt, bezahlt, offen, überfällig — gegen die Rechnungsliste. | |
| Monatsbalken | Balken je Monat. | |
| Top Kunden | Fünf größte aus den Rechnungen; Direktverkäufe stehen dort nicht. | |
| Honig | kg zusammen, je Herkunft, je Sorte, abgefüllt, noch im Eimer, „neben den Gläsern weg", Zukauf in Euro und je Imker. | |
| Stockgewicht (neu in 62) | Je Jahr: wieviele Völker gewogen, mittleres Gewicht, von/bis, am Ziel, unter dem Ziel, dazu jedes Volk mit Zahl und Ziel (schwerste zuerst, ungewogene zuletzt). Ohne Wiegung: „In diesem Jahr ist kein Volk gewogen." Ein Jahr, in dem nur gewogen wurde, steht trotzdem in der Jahresleiste. | |
| Ausgaben (neu in 45) | Eingekauft, darin Vorsteuer, noch offen, dazu je Lieferant mit Anzahl Rechnungen. Der Honigzukauf steht **nicht** in der Summe, sondern als Hinweiszeile — sonst zählte er doppelt. Der Knopf „Einkäufe" führt in die Liste. | |
| Kasse | Einnahme mit Datum, Betrag, Quelle (Chips) und Notiz (Auswahl) eintragen, ändern, löschen. | |

## E3 · Scannen und Ablage

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Sucher | Kamera auf einen QR-Code halten → rastet ein → Volk, Eimer oder Ort-Blatt. | |
| Foto | Ein Foto eines QR-Codes auswerten. | |
| Chip | Chip an die Rückseite halten. | |
| Unbekannte Nummer | Leeren Chip scannen → „Wozu gehört diese Nummer?" → einmal zuordnen, danach führt er direkt hin. | |
| Ort-Blatt | Ort scannen → „Was steht hier?" mit Völkern und Eimern an Ort **und** Platznummer, seit 64 auch mit **Material** (Bestand dieses Ortes, Fach, „nachlegen: …"). | |
| Regal zählt je Ort (neu in 64) | Regal-Code scannen → „Material" zeigt nur, was hier geführt wird, mit dem Bestand dieses Ortes; „im Haus …" steht nur dabei, wenn woanders auch etwas liegt. Eine Entnahme mindert den **Ortsbestand**. „Anderes Material entnehmen" holt einen Posten, der hier noch nicht geführt wird. | |
| Ort mit Ablauf (48, erweitert in 49, 50 und 52) | Ein Ort-Code führt je nach Ablauf des Ortes: „Wärmeschrank" in den Schrank-Ablauf, „Melitherm" ans Melitherm, „Abfüllplatz" zum Abfüllen, „Regal" ans Regal. Ohne Ablauf bleibt es die Ortsliste. Siehe Build 48 Nr. 1–3, Build 49 Nr. 1–3, Build 50 Nr. 1–3 und Build 52 Nr. 1–7. | |
| Aufkleber machen (neu in 57) | Mehr → „Aufkleber machen" → „Neuer Aufkleber": Name, dann „Worauf soll der Aufkleber zeigen?" (Ziel und Fach), Nummer leer lassen → der Bogen geht zum Drucker. Der Aufkleber steht danach in der Liste, der Scan führt in seinen Ablauf. Zwei Haken setzen → ein Bogen mit beiden. Siehe Build 57 Nr. 1–12. | |
| Schild drucken (3D) (neu in 65) | Mehr → „Schild drucken (3D)": Vorlage (Volk, Eimer, Stand, Ort, Platzhalter), Inhalt wählen, Befestigung (Nur Platte, Zwei Löcher, Magnet, Klemme), Maße in Millimeter → „STL-Datei teilen". Die Datei muß im Slicer ohne Reparatur aufgehen. Siehe Build 65 Nr. 1–18. | |
| Datei hinterlegen | Mehr → Dateien: PDF, Bild, etwas anderes. | |
| Mappen | „Andere Mappe …" öffnet die Auswahl; wechseln, umbenennen. | |
| Drucken und teilen | Druckbare Datei → Drucker; nicht druckbare → Satz mit dem Grund und ein anderer Weg. | |
| Umbenennen, Notiz, löschen | Je einmal. | |

# Teil F — Pflege

| Funktion | So prüfst du sie | Notiz |
|---|---|---|
| Fehler melden | Wenn etwas schiefgeht: melden, dann Mehr → Abgelegte Berichte → der Bericht muss dastehen; erneut senden, teilen, kopieren, löschen. | |
| Lesefehler sichtbar (neu in 58) | Beim Lesen aus der Datenbank schiefgegangen → roter Streifen oben auf dem Start-Bildschirm, antippen führt auf „Beim Lesen schiefgegangen" mit Tabelle, Zeilenkennung und Meldung; „Abhaken" nimmt den Streifen weg. In der Test-App auslösbar über „Lesefehler vortäuschen". Siehe Build 58 Nr. 1–10. | |
| App-Information (neu in 47) | Muss „BeeBrain" heißen (in der Test-App „BeeBrain Test"), Version 1.0.0, Build #66 und Datenbankversion 28. Die Zeilen „API-Version" und „Status" sind weg. | |
| Keine Synchronisierung mehr (neu in 47) | In „Mehr" darf es den Abschnitt „Synchronisierung" samt Knopf nicht mehr geben; beim Verbindungsstatus steht im Flugmodus „Alles liegt auf diesem Gerät …" statt des alten Versprechens. | |
| Aktualisierung | „Nach neuer Fassung sehen" → entweder „alles aktuell" oder „Herunterladen und installieren". Bricht das Laden ab, darf der Installer nicht aufgehen — siehe Build 49 Nr. 12. | |
| Verbindungsstatus | Flugmodus an/aus → Punkt und Text schalten um. | |
| Daten bleiben | App schließen, neu öffnen: alles von oben noch da? | |
| Zurücksetzen | Zum Schluss in der Test-App alles löschen — und prüfen, dass die echte App unberührt ist. | |
