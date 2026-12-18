# BeeBrain am Gerät prüfen

Stand: Build 83 · 18. Dezember 2026

**Dieses Blatt ist ein Betrieb, kein Inhaltsverzeichnis.** Du fängst mit
einer leeren App an, richtest fünf Bienenstände ein, stellst sieben Völker
hinein und gehst von da an das Jahr durch — und noch ein zweites hinterher,
weil manches erst mit einem Vorjahr dasteht. Jede Prüfzeile steht da, wo
die Arbeit anfällt: die Rechnung nach dem Markt, die Einkaufsliste im
Dezember, der Wärmeschrank bei der Ernte. **Nichts steht hinten als
Anhang**, weil im Jahr auch nichts hinten passiert.

Wer von oben nach unten durchgeht, hat am Ende jede Stelle der App einmal
angefasst, und jeder Schritt hat die Daten, die der nächste braucht.

Die rechte Spalte ist für dich: ein Haken, wenn es stimmt, sonst in zwei
Worten, was anders soll. Was da steht, wird zum nächsten Build.

## Der Betrieb, mit dem geprüft wird

Die Namen sind ein Vorschlag — **berichtige sie**, dann prüfst du mit
deinen eigenen. Die Verteilung ist so gewählt, dass jede Stand-Art einmal
vorkommt und die Nummernvergabe an jeder davon etwas anderes tun muss.

| Stand | Art | Am Anfang | Am Jahresende |
|---|---|---|---|
| **Zuhause** | Wirtschaftsstand, Reihe 1 mit **10 Plätzen** (Nr. 1–10) | 3 Wirtschaftsvölker (1, 2, 3) | dazu ein Fegling |
| **Heidkamp** | zweiter Wirtschaftsstand | 1 Wirtschaftsvolk (1) | unverändert |
| **Erlenbruch** | Ablegerstand | **leer** | 3 Ableger |
| **Moorrand** | Mischstand (Ableger *und* Wirtschaftsvölker) | 1 gekaufter Ableger (1) | dazu ein Schwarm |
| **Garten** | MiniPlus-Stand | 2 MiniPlus (1, 2) | unverändert |

**Sieben Völker am Anfang** (4 Wirtschaftsvölker, 1 Ableger, 2 MiniPlus),
**zwölf im Lauf des Jahres**, davon eines eingegangen und eines abgegeben —
am Jahresende stehen **zehn aktive** da. Die Plätze werden an jedem Stand
**von links nach rechts** durchgezählt; wechselt ein Volk den Stand, ändert
sich sein Name mit.

## So prüfst du

**Mach das in der Test-App** (eigenes Symbol „BeeBrain Test“). Sie hat in
„Mehr“ ganz oben einen Knopf, der alles löscht — du kannst also mit
erfundenen Völkern und Rechnungen arbeiten und danach aufräumen, ohne an
deine echten Daten zu kommen.

**Stell die Schrift einmal groß** und lass sie es die ganze Prüfung über:
Android → Einstellungen → Anzeige → Schriftgröße auf die größte Stufe
(findest du dort nur drei Stufen, geh über Bedienungshilfen → Anzeige →
Schriftgröße). Dann prüfst du die große Schrift beim Durchgehen mit, ohne
einen zweiten Durchlauf. Drei Dinge gingen damit früher kaputt, und nach
allen dreien suchst du **überall**:

* der runde Schwebeknopf darf die letzte Zeile einer Liste nicht zudecken;
* keine Überschrift darf rechts aus dem Bild laufen — sie muss umbrechen;
* Chip-Reihen (Filter, Art, Zustand) müssen in die nächste Zeile rutschen,
  nicht gestaucht oder abgeschnitten werden;
* Codes und Beträge (`SO-042`, Rechnungssummen, Lagerwert) werden
  notfalls kleiner, aber nie abgeschnitten.

Am Ende stellst du die Schrift zurück (Nr. 341).

## Neu in dieser Fassung

Damit du zuerst prüfen kannst, was sich geändert hat — die Zeilen stehen
trotzdem an ihrer Stelle im Jahr und nicht noch einmal hier.

* **Neu in Build 83** (Ablegerarten, mehrere Spendervölker): Nr. 136–165, 336
* **Neu in Build 82** (Bienenstände als eigene Liste): Nr. 9–22, 46–49,
  57–58, 291–294
* **Neu in Build 81** (Widget): Nr. 260–274
* **Neu in Build 79** (Blühkalender): Nr. 112–133, 332
* **Neu in Build 78** (Diktieren): Nr. 85–89
* **Neu in Build 77** (eigene Schritte, Stichtag): Nr. 72–77, 326–327
* **Neu in Build 76** (Aktualisieren geht wieder): Nr. 1–6

---

# Teil A — Bevor die Bienen kommen

Der Winter vor dem ersten Jahr. Ohne das stehen später die Rechnungen ohne
Absender und die Eimer ohne Ort da.

## Die App auf den neuesten Stand bringen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 1 | **Zuerst, bevor du irgendwas von Hand lädst:** Mehr → **Nach Aktualisierung suchen**, mit der Fassung, die gerade drauf ist | Der neueste Build wird **angeboten** — mit Buildnummer, Größe (~72 MB) und den Neuigkeiten. **Nicht** der Satz „Der neuesten Veröffentlichung hängt kein installierbares Paket an.“ Kommt doch der alte Satz, schreib mir, welche Buildnummer unter App-Information steht. | |
| 2 | **Laden und installieren** antippen | Der Download läuft (über WLAN), danach fragt Android, ob installiert werden soll. Zustimmen → die App ersetzt sich selbst, **die Daten sind alle noch da**. Nichts von Hand, nichts über den Browser. | |
| 3 | Noch einmal **Nach Aktualisierung suchen** | **„Du bist auf dem neuesten Stand.“** | |
| 4 | In der **Test-App** dasselbe | Sie bietet ausschließlich ihr eigenes Paket an (`-Test-` im Namen), nie das echte. Umgekehrt genauso. | |
| 5 | Auf GitHub die neueste Veröffentlichung öffnen | **Zwei** Dateien, nicht drei: `BeeBrain-build-N.apk` (~72 MB) und `BeeBrain-Test-build-N.apk`. Kein `BeeBrain-64bit-…` — das kleine Paket gibt es nicht mehr. | |
| 6 | Mehr → **App-Information** | Name **BeeBrain** (in der Test-App „BeeBrain Test“), Version **1.0.0**, **Build #83**, **Datenbankversion 38**, dazu eine Zeile **Gerät** mit `arm64 · 64-Bit` oder `arm · 32-Bit` — Klartext, kein `android…`-Kürzel. Die Zeilen „API-Version“ und „Status“ gibt es nicht mehr. **Schreib mir, was bei „Gerät“ steht:** steht dort `arm64`, kann das kleine 42-MB-Paket wieder das einzige werden. | |

## Den Betrieb eintragen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 7 | **Alles löschen** | Mehr → ganz oben der Knopf, der alles löscht (nur in der Test-App) → bestätigen. Danach: alle Listen leer, Start-Bildschirm ohne Karten. | |
| 8 | **Firmendaten** | Mehr → Firmendaten: Name, Mail, Telefon, Website, Adresse, Steuernummer, Bank, PayPal eintragen → speichern → wieder aufmachen: steht alles noch da? | |

## Die fünf Bienenstände

Ein Stand ist eine **eigene Zeile** mit Adresse,
Koordinaten, Grundstückseigentümer und Notiz — nicht mehr nur ein Wort am
Volk.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 9 | Mehr → **Bienenstände** | Die Liste ist leer. Unten die Fußnote **„Lagerorte stehen nicht hier: Keller, Wärmeschrank und Abfüllplatz sind unter „Orte“.“** | |
| 10 | Auf **+** → Name **Zuhause**, sonst nichts → speichern | Der Stand steht in der Liste. **Ohne Adresse, ohne Koordinaten** — nur der Name ist Pflicht. | |
| 11 | **Zuhause** antippen → Adresse eintragen, Koordinaten **`52.9876, 9.8432`**, Eigentümer **eigenes Grundstück**, Notiz → speichern | Alles steht am Stand. Die Koordinaten erscheinen als **52.987600, 9.843200** (sechs Stellen). | |
| 12 | Noch einmal öffnen, die Koordinaten auf **`52,9876 9,8432`** ändern (Dezimalkommas, Leerzeichen statt Komma) → speichern | **Dieselben** Koordinaten wie vorher. Die App liest beide Schreibweisen — so, wie das Handy sie zeigt und wie Google sie kopiert. | |
| 13 | Koordinaten auf **`etwa hinterm Schuppen`** ändern → speichern | **Es wird nicht gespeichert.** Darunter steht: **„Die Koordinaten lese ich nicht. Zwei Zahlen, so wie das Handy sie zeigt: 52.1234, 9.5678. Geraten wird daran nichts.“** Keine erfundene Zahl, keine Null. | |
| 14 | Koordinaten **`95.0, 9.5`** eintragen (Breite über 90) → speichern | Dieselbe Meldung. Eine Breite über 90 gibt es nicht. | |
| 15 | Das Koordinatenfeld **leeren** → speichern | Die Koordinaten sind weg, Adresse und Eigentümer bleiben. Auf der Standseite steht die Karte **ohne** Koordinatenzeile. Danach wieder eintragen. | |
| 16 | Auf der Standseite **„In der Karte öffnen“** | Deine Karten-App geht auf und zeigt **genau diesen Punkt**. (Hast du keine Karten-App, kommt eine Meldung — kein stiller Fehlschlag.) | |
| 17 | Auf der Standseite **„Kopieren“** | Kurze Rückmeldung, und in einer Nachricht eingefügt stehen die **Koordinaten als Text** — zum Weiterschicken. | |
| 18 | Die vier anderen Stände anlegen: **Heidkamp** (Eigentümer *Forstamt*, Absprache „mündlich, jährlich“), **Erlenbruch**, **Moorrand**, **Garten** | Fünf Stände in der Liste. Bei Heidkamp steht der Eigentümer und die Absprache auf der Standseite. | |
| 19 | In der Liste einen Stand mit dem Griff rechts **ziehen** | Die Reihenfolge bleibt, auch nach dem Schließen und Neuöffnen — die Auswahl beim Volk kommt später in derselben Reihenfolge. Sortier sie so, wie du hinfährst. | |
| 20 | Mehr → **Auswahllisten anpassen** aufmachen | **„Standort“ steht dort nicht.** Die Stände werden auf ihrem eigenen Bildschirm gepflegt — ein Feld, eine Stelle. **„Aufstellungsort“** steht dort (das ist „Reihe 1“, „WS“, „Begattungsstand“ und so). | |
| 21 | Mehr → **Orte** aufmachen und unten nachsehen | Dort steht **„Bienenstände stehen nicht hier: die haben ihre eigene Liste unter „Mehr → Bienenstände“.“** — die beiden Listen verweisen aufeinander, keine Namen doppelt. | |
| 22 | Einen sechsten Stand **Probestand** anlegen und gleich wieder **löschen** | Löschen geht glatt, solange nichts darauf steht. (Mit Völkern darauf geht es nicht — das prüfst du in Nr. 293.) | |

## Orte, Artikel, Lager, Kunden

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 23 | **Orte anlegen** | Mehr → Orte → anlegen: **„Keller Regal“** (hier liegt was), **„Wärmeschrank“** (hier wird gearbeitet → Wärmeschrank), **„Abfüllplatz“** (hier wird gearbeitet → abfüllen). Je Ort eine Notiz. **Keinen Bienenstand** — die stehen in ihrer eigenen Liste. | |
| 24 | **Jede Auswahl zeigt nur ihre eigenen Orte** | Am Volk darf unter „Standort“ **kein** Lagerort („Keller Regal“) auftauchen; am Eimer unter „Ort“ **kein** Bienenstand. | |
| 25 | **Ort umbenennen zieht überall mit** | An „Keller Regal“ den Stift → „Keller Regal links“: Der Satz muss **vorher sagen**, was es trifft. Danach nachsehen, ob der Eimer und das Material am neuen Namen stehen. | |
| 26 | **Löschen ist gesperrt, solange etwas darauf steht** | Der Mülleimer an einem Ort, an dem ein Eimer oder Material steht → er muss **stehenbleiben** und sagen, wo der Name noch steht. (Prüf das, sobald in Nr. 29 etwas eingebucht ist.) | |
| 27 | **Artikel anlegen** | Reiter Artikel → vier anlegen: **„Glas 500 g“** (Menge `1`, Einheit `Stk`, Preis `5,50`, Steuer `7`), **„Glas 250 g“** (`3,20`, 7 %), **„Karton Honig“** (Menge `12`, Einheit `Stk`, Preis `60,00`, Steuer `7`) und **„Kerze“** (19 %). Die Karton-Zeile braucht die Schnellrechnung in Nr. 218. | |
| 28 | **Lagerposten anlegen** | Mehr → Lager → anlegen: ein Glas-Posten mit **Füllgewicht 500 g**, Sorte, Etikett, Verschluss (daran hängt später das Leergut beim Abfüllen), einer mit **250 g**, dazu „Mittelwände“, „Futtersirup“, „Ameisensäure 60 %“, „Oxalsäure“, „Beuten“. Mindestbestand setzen. | |
| 29 | **Bestand auf einen Ort buchen** | Am 500-g-Glas-Posten → Zugang 200 Stück, Grund, **Ort „Keller Regal“** → der Bestand muss **am Ort** stehen, nicht nur als Gesamtzahl. Bei „Beuten“ 10 Stück buchen, Mindestbestand `8` — die braucht Nr. 295. | |
| 30 | **Kartonposten** | Neuer Posten → Warengruppe **„Kartons“** → die Abschnittsüberschrift muss **„Für welche Gläser?“** heißen (nicht „Welches Glas?“) und der Satz darunter von Kartons sprechen. Füllgewicht `500 g`, Einheit Stk, Name „Karton 500 g“ → speichern, dann **10 Stück** zugehen lassen. | |
| 31 | **Mittelwände knapp halten** | Am Posten „Mittelwände“ nur **5 Stück** einbuchen. Bei sieben Völkern werden im Frühjahr 4 je Volk gebraucht — das muss in Nr. 67 als Fehlmenge auffallen. | |
| 32 | **Kunden anlegen** | Reiter Kunden → zwei anlegen, einen **mit** E-Mail-Adresse und einen **ohne**. Die Kundennummer vergibt die App — prüf, dass die zweite weiterzählt. | |
| 33 | **Vorlage wählen** | Reiter Vorlagen → „DIN 5008 Standard“ anwenden. Dann einmal **Eigene Vorlage erstellen** aufmachen: Logo, Kopfbild, Farben, Schriftgrößen, Felder auf der Vorschau mit dem Finger verschieben. | |
| 34 | **Daten aus dem Rechnungsgenerator** | Mehr → Daten übernehmen: Absender, Bankdaten, Farben. Das Logo geht nur über eine Datei. | |
| 35 | **Zielgewicht je Stockgröße** | Mehr → Völker → Zielgewicht in kg eintragen (z. B. Zander 10er: 35 kg). Das braucht der November (Nr. 288) und der Futterbedarf (Nr. 281). | |
| 36 | **Sichern** | Mehr → Sichern: eine Datei schreiben und wegschicken. Mach das **jetzt**, wo wenig drinsteht — dann kannst du ganz am Ende das Zurücklesen prüfen, ohne den Durchgang zu verlieren. | |

---

# Teil B — Das erste Jahr

Ab hier geht es der Reihe nach durchs Jahr. Das Geschäft steht an der
Stelle, wo es anfällt, und nicht hinten.

## Februar / März — Die Völker kommen

Sieben gekaufte Völker: vier Wirtschaftsvölker, ein Ableger, zwei MiniPlus.
Sie kommen auf vier der fünf Stände — der Erlenbruch bleibt leer, dort
stehen im Mai die eigenen Ableger.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 37 | **Die Nummer zählt je Stand** | Völker → Neues Volk → Standort **Zuhause**, Aufstellungsort **Reihe 1**: Im Feld „Nr.“ steht die nächste freie Nummer **an diesem Platz**, also `1`. Aufstellungsort wechseln → die Zählung fängt neu bei `1` an. Eine selbst getippte Zahl bleibt stehen. | |
| 38 | **Der Name entsteht** | Ins Feld „Kürzel“ `WS` tippen → unter dem Namensfeld steht `Heißt „1 WS Zuhause“`. Ohne Kürzel steht der Aufstellungsort ausgeschrieben da. Das Kürzel gilt für **alle** Völker an diesem Aufstellungsort — prüf es am zweiten Volk dort. | |
| 39 | **Die vier Art-Chips** | Im selben Blatt: Es müssen **vier** Chips stehen — Wirtschaftsvolk, Ableger, **Schwarm**, MiniPlus, in dieser Reihenfolge. | |
| 40 | **Beim ersten Volk kein leeres Dropdown** | Abschnitt **Abstammung**: Dort darf **kein** Auswahlfeld stehen, sondern der Satz „Das erste Volk hat kein Muttervolk…“. Ein Knopf, der nichts anbietet, wäre ein falsches Versprechen. | |
| 41 | **Drei Wirtschaftsvölker nach Zuhause** | Art „Wirtschaftsvolk“, Stockgröße setzen, Königin mit Jahrgang und Herkunft, Standort **Zuhause** / **Reihe 1**, Nummern `1`, `2`, `3`. Alle drei speichern. | |
| 42 | **Gebildet aus: die Auswahl** | Das zweite Volk wieder aufmachen → Abstammung → „Gebildet aus“ → erster Eintrag muss **„nicht von hier“** sein, danach die anderen Völker. Das Volk selbst darf **nicht** in seiner eigenen Liste stehen. Alle vier gekauften bleiben auf **„nicht von hier“** — so steht ein Zukauf da. | |
| 43 | **Ein Wirtschaftsvolk nach Heidkamp** | Standort **Heidkamp**, Aufstellungsort **Reihe 1**, Nummer `1`. Die Nummer fängt an diesem Stand wieder bei 1 an, obwohl es zu Hause schon eine 1 gibt. | |
| 44 | **Der gekaufte Ableger nach Moorrand** | Art **Ableger**, Standort **Moorrand**, Nummer `1`, Abstammung „nicht von hier“. Königin-Jahrgang leer lassen — bei einem gekauften Ableger weißt du es oft nicht, und die App soll nichts erfinden. | |
| 45 | **Zwei MiniPlus in den Garten** | Art **MiniPlus**, Standort **Garten**, Aufstellungsort **Begattungsstand**, Nummern `1` und `2`. | |
| 46 | **Zehn Plätze in Reihe 1** | Mehr → Bienenstände → **Zuhause** → **Am Stand**: Unter **Reihe 1** stehen die drei Völker mit ihren Nummern. **„Frei: …“** zählt nur die **Lücken zwischen** den vergebenen Nummern — hinter der 3 behauptet die App **nichts**, weil sie nicht weiß, dass dort zehn Plätze sind. Trag die Zehn in die **Notiz** am Stand, dann steht sie da, wo du sie liest. | |
| 47 | **Eine Lücke sichtbar machen** | Volk `3` vorübergehend auf Platz `6` stellen → unter Reihe 1 steht **„Frei: 2“** (die Plätze 4 und 5). Die Lücke steht da, das Volk auf 6 auch. Danach wieder auf `3` zurückstellen. | |
| 48 | **Doppelte Nummer steht rot** | Ein Volk mit Nummer `2` an **Reihe 1 / Zuhause** anlegen → die **2 steht rot** da, zwei Völker auf demselben Platz. Die App ändert nichts von selbst, sie zeigt es dir. Danach das Volk wieder löschen. | |
| 49 | **Auf der Standseite auf ein Volk tippen** | Du landest direkt beim Volk. Zurück führt wieder auf die Standseite. | |
| 50 | **Die Liste filtert** | Völker → Chips alle / aktiv / abgegeben / eingegangen. Setz das MiniPlus 2 auf **„eingegangen“** und prüf, dass es aus „aktiv“ verschwindet, aber nicht aus „alle“. Danach wieder aktiv setzen — es stirbt erst im Winter (Nr. 212). | |

## Dasselbe Volk wiederfinden — Schild, Code, Chip

Das machst du einmal am Anfang: Wenn im Mai zwölf Völker dastehen, willst
du nicht mehr überlegen, welches gerade vor dir steht.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 51 | **QR-Code und Stockkarte** | An „1 WS Zuhause“: QR-Code und Stockkarte als PDF ansehen, Etikett drucken. | |
| 52 | **Aufkleber** | Mehr → Aufkleber → für dieses Volk einen anlegen und drucken. Dann für einen **Ort**, einen **Eimer** (sobald es einen gibt) und ein **Regal**; Nummer von Hand oder automatisch. Ausgewählte drucken oder teilen, einen Aufkleber wieder **lösen**. | |
| 53 | **Der Stand steht mit zur Wahl** | Beim Anlegen eines Aufklebers unter „Worauf zeigt das Schild?“: Auch der **Erlenbruch** steht da, obwohl noch kein Volk darauf steht. (Früher kamen die Stände von den Völkern — ein leerer Stand fehlte dort.) | |
| 54 | **Chip beschreiben** | Mehr → Scannen → **NFC-Chip** beschreiben und wieder einlesen: Er muss zum Volk führen. Brich einmal mitten im Beschreiben ab → es muss eine **Meldung** kommen, nicht still schiefgehen. Ein Chip ohne Nummer darf nicht erfunden werden. | |
| 55 | **Scannen, alle drei Wege** | Mehr → Scannen: **Sucher** (Kamera), **QR-Code vom Foto**, **NFC-Chip**. Eine **unbekannte** Nummer muss beim ersten Mal zuzuordnen sein (Volk, Eimer oder Ort) und danach immer dorthin führen. | |
| 56 | **Schild drucken (3D)** | Mehr → Schild drucken (3D): Vorlage **Stand** → Inhalt „Zuhause“ → Befestigung (Nur Platte, Zwei Löcher, Magnet, Klemme), Maße in Millimeter → **STL-Datei teilen**. Die Datei muss im Slicer **ohne Reparatur** aufgehen. Dasselbe einmal mit Vorlage **Volk**. | |
| 57 | **Ein Schild bleibt gültig** | Den Stand **Zuhause** umbenennen (→ „Zuhause Nord“) → das gedruckte Schild zeigt weiter auf denselben Stand, und die Völker heißen sofort nach dem neuen Namen. Danach zurückbenennen. | |
| 58 | **Zwei Stände zusammenlegen** | Einen Stand auf den Namen eines **anderen** umbenennen (Probestand neu anlegen, Volk `3` vorübergehend daraufstellen, dann in „Zuhause“ umbenennen) → Vorher kommt eine **Rückfrage**: die beiden werden **zusammengelegt**. Haben beide denselben Aufstellungsort, warnt sie dazu, dass dort Nummern doppelt werden können. Danach gibt es **einen** Stand und alle Völker stehen darauf — Volk `3` wieder mit dabei. | |
| 59 | **Dateien** | Mehr → Dateien: eine Mappe „Stände“ anlegen, das Schild-PDF und ein Foto vom Heidkamp hinterlegen → drucken, öffnen, teilen, umbenennen, Notiz, Mappe wechseln, löschen. Eine hinterlegte Datei ist eine **Kopie** — das Original bleibt, wo es war. Prüf auch, was bei einer Datei passiert, die nicht druckbar ist. | |

## März / April — Auswinterung, Wabentausch, Schiede

Im Frühjahr fährt man nicht viermal zum Stand: Auswintern, Waben tauschen,
Schiede setzen und Honigraum geben passiert mit demselben Anhänger. Darum
steht das in der Saison als **ein Gang** mit **einer Packliste** — und
**Erledigtes fällt heraus**: Ist der Wabentausch durch, kommen die
Mittelwände nicht mehr mit.

**Prüfst du das außerhalb von März bis Mai**, steht der Gang unter
**„Vorher besorgen“** statt unter „In einem Gang“ — dann ist die Packliste
eine Einkaufsliste für den ganzen Bestand und die Arbeiten haben keinen
Pfeil. Beides steht unten. Am schnellsten siehst du den laufenden Gang,
wenn du am Handy das Datum einmal auf den **15. März** stellst (Android →
Einstellungen → System → Datum und Uhrzeit, „Automatisch“ aus) und danach
zurückstellst.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 60 | **Jetzt im Bienenjahr** | Start-Bildschirm → Karte „Jetzt im Bienenjahr“: Für März/April müssen **Auswinterung**, **Alte Waben austauschen** und **Schiede setzen** dastehen, darunter „Als Nächstes“ die zwei Folgemonate. | |
| 61 | **Nichts steht doppelt** | Saison-Liste genau ansehen: Was in einem Gang steckt (Auswinterung, Wabentausch, Schiede, Honigraum), steht **nicht** zusätzlich einzeln unter „Jetzt dran“ oder „Als Nächstes“. Dasselbe im Sommer für Honigernte und Varroa, im Herbst für Einfütterung und Wintervorbereitung. | |
| 62 | **Der Gang** | Saison-Liste → ganz oben **„In einem Gang (1)“** mit der Karte **„Frühjahrsvorbereitung“**. An der Karte ein **Fortschrittsbalken**, **„0 von 〈4 × 7〉 Handgriffen“** und rechts **„7 Völker offen“**. Vor März steht sie stattdessen unter **„Vorher besorgen“**, ohne Balken, mit **„ab März“** und **„Packliste für alle 7 Völker“**. | |
| 63 | **Die Karte antippen** | Oben die Fortschrittskarte **„0 von 28 Handgriffen“**, darunter **„4 Arbeiten × 7 Völker“**. Im Vorlauf steht dort stattdessen: **„Das steht noch nicht an – die Liste ist zum Besorgen. Gerechnet wird mit allen 7 Völkern, weil der neue Durchgang bei null anfängt; was im letzten Jahr gemacht wurde, zählt hier nicht.“** | |
| 64 | **Die Packliste** | Darüber **„Für 28 offene Arbeiten · Erledigtes ist nicht dabei“** (im Vorlauf: „Für alle 4 Arbeiten an 7 Völkern“). Darunter **zehn** Posten mit Kästchen: Stockmeißel, Smoker + Rauchmaterial, Futterteig, Ersatzwaben, Mittelwände, Schiede, Honigraum-Zarge, Absperrgitter, Rähmchen, Drohnenrahmen. | |
| 65 | **Die Mengen** | Je Volk: Futterteig **1 kg**, Ersatzwaben **2 Stk**, Mittelwände **4 Stk**, Schiede **2 Stk**, Zarge **1 Stk**, Gitter **1 Stk**, Rähmchen **10 Stk**, Drohnenrahmen **1 Stk** — bei 7 Völkern also 7 kg, 14, 28, 14, 7, 7, 70, 7. Beim **Stockmeißel** und beim **Smoker** steht **keine Menge**: Werkzeug kommt einmal mit. | |
| 66 | **Der Stockmeißel steht einmal da** | Er gehört zu **drei** der vier Arbeiten — auf der Liste steht er trotzdem nur **einmal**. Genau das ist der Sinn des Gangs. | |
| 67 | **Die Fehlmenge** | Die Zeile **Mittelwände** (aus Nr. 31 liegen 5 im Lager, gebraucht werden 28): klein darunter in Rot **„5 Stk im Lager · 23 Stk fehlen“**, die Menge rechts **rot** mit Warndreieck, und unter der Liste ein roter Kasten **„Das reicht nicht:“** mit **„Mittelwände: 23 Stk“**. | |
| 68 | **Vom roten Kasten ins Lager** | Im roten Kasten auf **„Mittelwände“** tippen → der Lagerposten öffnet sich. Bestand auf 40 hochbuchen, zurück → die Zeile ist **grün/grau** statt rot, und der rote Kasten ist weg. | |
| 69 | **Kaputtes zählt nicht mit** | Am Posten „Mittelwände“ einen Schaden melden (Nr. 296 beschreibt das Fenster) → in der Packliste steht dann **„40 Stk im Lager · 〈m〉 Stk kaputt“**, und **gerechnet wird ohne das Kaputte** — eine kaputte Mittelwand kann man nicht einsetzen. | |
| 70 | **Unbekannt ist keine Fehlmenge** | Bei **Smoker + Rauchmaterial** (den führst du nicht als Lagerposten) steht **keine** Unterzeile. Die App weiß darüber nichts und behauptet nichts. | |
| 71 | **Ein Kästchen abhaken** | Der Posten wird **durchgestrichen** und grau. Zurück und wieder hinein → der Haken ist **weg**. So soll es sein: die Haken sind für den einen Gang, nicht für die Ewigkeit. | |
| 72 | **Der Stichtag** | Im Gang die Zeile **„Stichtag setzen“** (darunter „Kein Tag gesetzt – es gilt der Zeitraum der Arbeiten“) → antippen → **15. März** wählen. Oben steht jetzt **15. März** und darunter **„in N Tagen“**; unten die Meldung „Steht jetzt im Gang. Eine Meldung schickt die App dazu noch nicht.“ Zurück zur Liste: auf der Karte eine Zeile mit Kalendersymbol **15. März · in N Tagen**. | |
| 73 | **Eigene Schritte** | Abschnitt **Eigene Schritte (0)** mit dem Hinweis „Noch keine. Trag ein, was du bei diesem Gang sonst noch machst – Beuten reinigen, Futter bestellen, Wasserstelle einrichten.“ und darunter **Schritt hinzufügen**. | |
| 74 | **Drei Schritte anlegen** | „Mittelwände bestellen“ (Hinweis „30 Stück, Imkerei Müller“), „Beuten reinigen“, „Wasserstelle einrichten“ → **Eigene Schritte (3)**, in der Reihenfolge, in der du sie eingetragen hast — nicht alphabetisch, nicht umgekehrt. Je Zeile ein Haken links, der Hinweis klein darunter, ein Bleistift rechts. | |
| 75 | **Haken halten** | Bei „Mittelwände bestellen“ den Haken setzen → durchgestrichen und blass. Zurück und wieder hinein → der Haken ist **noch da**. Auf der Saison-Karte steht rechts unten **2 Schritte offen**. | |
| 76 | **Ändern und löschen** | Beim Bleistift von „Beuten reinigen“ den Titel auf „Beuten desinfizieren“ ändern — die Zeile heißt so, der Haken und die Stelle bleiben. Bei „Wasserstelle einrichten“ auf **Löschen** → **Eigene Schritte (2)**. | |
| 77 | **Ohne Text kein Schritt** | Einen Schritt mit **leerem** Titel anlegen wollen → unten **„Ohne Text kein Schritt“**, nichts wird angelegt. | |
| 78 | **Die vier Arbeiten** | Abschnitt **Arbeiten (4)** in dieser Reihenfolge: **Auswinterung / Frühjahrsdurchsicht**, **Alte Waben austauschen**, **Schiede setzen**, **Honigraum aufsetzen**. Im laufenden Gang hat jede einen **Pfeil**; im Vorlauf steht nur ihr Zeitraum („März – Mai“) und **kein Pfeil** — antippen tut dort nichts, weil der Stand des neuen Durchgangs noch nicht existiert. | |
| 79 | **Eine Aufgabe aufmachen** | **„Auswinterung“** antippen: Es müssen **alle sieben Völker mit ihrem Stand** dastehen, dazu die **Packliste** dieser einen Arbeit (Stockmeißel, Smoker, Futterteig 1 kg je Volk, Ersatzwaben 2 Stk je Volk) und **„Das fehlt im Lager“** mit dem Weg dorthin. | |
| 80 | **Schiede sind ein eigener Schritt** | **„Schiede setzen“** antippen (März–Mai): **„Den Sitz auf die Volksstärke einengen: Schiede neben die besetzten Waben, Leerwaben heraus.“**, Material **Schiede 2 Stk je Volk** und **Stockmeißel**. Beim **Wabentausch** stehen die Schiede **nicht** im Material — sonst wären sie doppelt gezählt. | |
| 81 | **Noch offen je Volk** | Bei allen Völkern der Auswinterung abhaken, zurück in den Gang: Der Balken rückt, und es erscheint **„Noch offen je Volk“** — je Volk eine Zeile mit Name, darunter die restlichen Arbeiten mit **„ · “** verbunden (z.B. **„Alte Waben austauschen · Schiede setzen · Honigraum aufsetzen“**), rechts die Anzahl. **Wer am meisten vor sich hat, steht oben**; bei gleichem Stand nach Name. Im Vorlauf gibt es diesen Abschnitt **nicht**. | |
| 82 | **Erledigtes fällt aus der Packliste** | Beim **Wabentausch** alle Völker abhaken → in der Packliste sind die **Mittelwände weg**. Der **Stockmeißel bleibt** — die Schiede brauchen ihn noch. | |
| 83 | **Der Gang ist durch** | Alles abhaken → oben grün **„abgeschlossen“**, der Balken voll, die Packliste sagt **„Nichts mehr offen – es muss nichts mit.“**, unten steht **„Bei allen Völkern ist alles erledigt“**. In der Saisonliste rutscht die Karte **unter** die offenen. | |

### Die Arbeit am Volk eintragen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 84 | **Durchsicht eintragen** | An „1 WS Zuhause“ → Maßnahme → Art **„Durchsicht“** → Brutwaben `4`, besetzte Waben `7`, Sanftmut `4`, Königin gesehen ✓, Schwarmzellen aus, Foto anhängen, Notiz → speichern. Im Verlauf muss die Zeile mit allen Zahlen dastehen. | |
| 85 | **Diktieren** | Bei derselben Maßnahme unter **Notiz** der Knopf mit Mikrofon und dem Wort **Diktieren**. Antippen → Androids Spracheingabe-Fenster, oben steht **„Beobachtungen zur Maßnahme“**. Sagen: „Zwei Waben Brut, Königin gesehen“ → das Fenster geht zu, der Satz steht im Feld. | |
| 86 | **Diktat ersetzt nichts** | **Noch einmal** diktieren: „Keine Schwarmzellen“ → der zweite Satz kommt **hinten dazu**, der erste bleibt: „Zwei Waben Brut, Königin gesehen. Keine Schwarmzellen“. Auch erst Getipptes bleibt stehen, wenn du danach diktierst. | |
| 87 | **Abbrechen ist kein Fehler** | **Diktieren** antippen und das Fenster mit Zurück **abbrechen** → das Feld bleibt genau wie es war, und es kommt **keine** Meldung. | |
| 88 | **Ohne Netz** | Flugmodus an, dann diktieren. Mit dem geladenen deutschen Sprachpaket (Android → Einstellungen → System → Sprachen und Eingabe → Spracheingabe → **Deutsch herunterladen**) geht es **ohne Netz**. Geht es nicht, sagt das Fenster es selbst — **schreib mir, was dastand**. Steht gar kein Knopf da, hat das Handy keine Spracheingabe: dann ist kein Knopf richtig, nicht ein Knopf, der nichts tut. | |
| 89 | **Der Knopf steht an zehn Feldern** | Prüf ihn noch an einem zweiten: Volk bearbeiten → **Notizen / Auffälligkeiten** (im Fenster steht „Notiz zum Volk“). Die übrigen acht: Eimer anlegen und Eimer öffnen → Notiz · Ort → Notiz · Lagerposten → Notiz · Lagerposten → Schaden melden → „Was ist kaputt?“ · Bestellung → Notiz · Einkauf → Notiz · Rechnung → Zusatzinformationen. | |
| 90 | **Wabentausch mit Lagerabgang** | Maßnahme → Art **„Wabenerneuerung“** → speichern: Die App muss fragen, ob sie **Mittelwände** abbuchen soll. Ja → im Lager müssen sie fehlen. | |
| 91 | **Wabentausch und Schiede getrennt halten** | Eine **frei eingetragene** Wabenmaßnahme hakt Wabentausch *und* Schiede ab — beides ist Arbeit an den Waben, und ohne Zuordnung kann die App sie nicht trennen. Trag die beiden **aus der Saison-Ansicht heraus** ein, dann bleiben sie getrennt. Prüf beides einmal. | |
| 92 | **Maßnahmen am Volk sind deine Liste** | Mehr → Verzeichnisse → **„Maßnahmen am Volk“**: umbenennen, umsortieren, Farbe, eigener Eintrag, ausblenden, **auf Werk zurücksetzen**. Blende eine Art aus → am Maßnahmen-Bildschirm ist der Chip weg. | |

### Honig zukaufen und Material bestellen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 93 | **Die Lieferung** | Mehr → Lager → oben der Lastwagen → neue Lieferung. Oben im **Kopf** das Feld **„Wohin geliefert“** mit dem Satz „Ein Ort für die ganze Lieferung – Posten wie Eimer.“ → **Keller Regal**. Zwischen „Beleg“ und „Posten“ die Karte **„Honig zugekauft“** mit dem Satz „Aus jeder Zeile werden Eimer im Honiglager, jeder mit eigenem Code. Imker und Kaufdatum kommen von oben.“ | |
| 94 | **Honig mit Beleg eintragen** | Lieferant `Imkerei Degen`, Datum heute, Betrag brutto `340`, 7 %, **Beleg fotografieren** → **„Honig zugekauft“**: Sorte **Sommerblüte**, Eimer `4`, kg je Eimer `24,8`, Preis je Eimer `85`. Unter der Zeile erscheint **„4 Eimer, zusammen 99,2 kg · 340,00 €“**. | |
| 95 | **Die Zeilensumme zählt den Honig mit** | Unten bei den Posten steht **„Zeilen 340,00 € · Rechnung 340,00 €“**. Trag noch einen Lagerposten mit Preis dazu — die Zeilensumme muss um dessen Betrag wachsen. **Kein Gleichzwang:** der Unterschied darf stehenbleiben (Versand, Rabatt). | |
| 96 | **Speichern macht Eimer** | Speichern → Mehr → Honiglager: **vier** Eimer, Sorte Sommerblüte, jeder **24,8 kg**, jeder mit **eigenem Code**, Herkunft **„Gekauft“**, Imker **Imkerei Degen**, Lagerplatz **Keller Regal**. | |
| 97 | **Der Preis steht je Eimer** | Einen aufmachen: Unter „Honig“ steht **85,00 €** — nicht 340 €. Vier mal 85 ist die Lieferung, 85 ist der Eimer. Der Zustand ist **„Geschleudert“**, also der Anfang der Kette: Was der Kollege schon gemacht hat, weiß die App nicht und rät sie nicht. | |
| 98 | **Die Spur zur Lieferung** | An demselben Eimer, unter den Stammdaten: **„Aus der Lieferung von Imkerei Degen vom …“** mit Lastwagen-Symbol. Antippen → die Lieferung geht auf. Zurück → der Eimer steht wieder da. | |
| 99 | **Die Lieferung zeigt ihre Eimer** | Die Lieferung wieder aufmachen: In der Karte „Honig zugekauft“ steht **„Daraus sind 4 Eimer geworden, 99,2 kg:“**, darunter die vier Codes mit Sorte, Kilo und Preis, und der Satz, dass ein Eimer im Honiglager geändert wird, nicht hier. Die **Eingabezeile ist leer** — sie kommt nicht zurück. | |
| 100 | **Zweimal speichern legt dazu, nicht drüber** | In derselben Lieferung noch eine Honigzeile: **1** Eimer, `25` kg, **ohne Preis** → speichern → wieder aufmachen: Jetzt stehen **fünf** Eimer da, die ersten vier mit **denselben Codes**. (Anders als die Lagerposten, die beim zweiten Speichern ersetzt werden — an einem Eimer hängt der Code auf dem Deckel.) | |
| 101 | **Ohne Preis bleibt ohne Preis** | Der fünfte Eimer steht in der Liste mit **„ohne Preis“**, und im Honiglager steht an ihm **kein** Preis — keine 0,00 €. | |
| 102 | **Eine leere Zeile macht keinen Eimer** | Neue Lieferung → „Honig zugekauft“ → Zeile dazu, aber **Anzahl oder kg leer lassen** → speichern: Es entsteht **kein** Eimer. | |
| 103 | **Honig zukaufen — ohne Beleg** | Für den Honig, zu dem es keine Rechnung gibt: Mehr → Honiglager → Eimer anlegen → Herkunft **„Gekauft“**, Imker eintragen, **Gesamtpreis oder €/kg** eintippen — das andere rechnet sich. Dieser Eimer hat **keine** Lieferungs-Zeile; es gibt keinen Beleg, und die App erfindet keinen. | |
| 104 | **Der Beleg geht, der Honig bleibt** | Eine Lieferung mit Honig **löschen**: Die Frage muss sagen, dass die **zugekauften Eimer im Honiglager bleiben, nur ohne Lieferung dahinter**. Löschen → die Eimer sind **noch da**, die Lieferungs-Zeile an ihnen ist **weg**. | |
| 105 | **Material liefern lassen** | Dieselbe Maske, diesmal nur **Lagerposten**: Rechnungsnummer, 19 %, Haken „bezahlt“ **aus**, zwei Zeilen mit Posten, Menge und Preis → speichern. Liegt die Ware im Lager, am angegebenen **Ort**? Kam die Frage **„Preis im Lager mitziehen?“**, und steht danach der **Netto**-Preis am Posten? | |
| 106 | **Ein Brief** | Reiter Briefe → neuer Brief an den Honiglieferanten: Empfänger, Zusatzzeile, Betreff, Anrede, Text, Gruß, Faltmarken **aus** → speichern → zurück → wieder aufmachen: Text **und** die Faltmarken-Einstellung müssen dastehen. Dann drucken oder als PDF senden. | |
| 107 | **Eine andere Absenderanschrift** | Mehr → Einstellungen → Firma → **„Absenderanschriften“** → unten rechts **„Absender“** → Name `Hofladen Degen`, Straße `Dorfstraße 4`, PLZ `26197`, Ort `Großenkneten` → speichern. Die Zeile zeigt **„Dorfstraße 4 · 26197 Großenkneten“** und **„auf 0 Belegen“**. | |
| 108 | **Eine halbe Anschrift geht nicht** | Noch einen anlegen, die PLZ **leer** lassen → speichern: Eine Meldung sagt, dass alle vier Felder gebraucht werden. Nichts wird angelegt. | |
| 109 | **Am Brief wählbar** | Im Brief über dem Empfänger der Abschnitt **„Absender“** mit der Auswahl und der Zeile, die zeigt, was gedruckt wird. `Hofladen Degen` wählen → speichern → PDF: dieselbe Anschrift oben. | |

## April / Mai — Honigraum, Drohnenrahmen, Blühkalender

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 110 | **Honigraum aufsetzen** | Im Frühjahrsgang → **„Honigraum aufsetzen“**: Die Beschreibung endet mit **„Dabei kommt der Drohnenrahmen in den Brutraum – beides in einem Griff, sonst muss man das Volk zweimal öffnen.“** Im Material **Honigraum-Zarge, Absperrgitter, 10 Rähmchen und 1 Drohnenrahmen je Volk**. Dann je Volk eine Maßnahme eintragen. | |
| 111 | **Drohnenrahmen ausschneiden** | Ab **Mai** steht in der Saison-Liste **„Drohnenrahmen ausschneiden“** (Mai–Juli) — **nicht** „Drohnenrahmen geben“. Antippen: **„Den verdeckelten Baurahmen alle drei Wochen ausschneiden – sonst schlüpfen die Milben wieder aus.“**, Material **Stockmeißel** und **Eimer für Drohnenbrut**. Das Einsetzen gehört zum Honigraum, das Ausschneiden ist die Arbeit, die sich wiederholt. | |

### Der Blühkalender

**Die App bringt keine Blütezeiten mit.** In Soltau blüht der Raps Wochen
nach dem am Oberrhein, und eine mitgelieferte Zahl wäre an jedem zweiten
Stand falsch. Du trägst zwei Dinge ein, und daraus rechnet die App: einen
**Zeitraum von Hand** (so, wie du es aus Erfahrung weißt) und einzelne
**Beobachtungen** (was du draußen siehst). **Die Beobachtung schlägt die
Handeingabe**, sobald es eine gibt; ab zwei wird gemittelt, und der
Kalender berichtigt sich über die Jahre selbst.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 112 | **Der Kalender ist leer** | Mehr → Abschnitt **Blühkalender** → **Blühkalender öffnen**: „Noch keine Pflanze. Leg eine an – dann steht sie hier mit ihrem Balken im Jahr.“ Darüber die Karte **„Heute, 〈Datum〉“** mit „Nach deinen Einträgen blüht heute nichts.“ Keine mitgelieferte Pflanze, kein Raps, keine Linde. | |
| 113 | **Eine Pflanze aufnehmen** | Unten rechts **+ Pflanze** → ein Blatt „Pflanze aufnehmen“: Feld **Trachtpflanze** (Auswahlliste, noch leer — keine Vorschläge), Feld **Stand (darf leer bleiben)**, zwei Knöpfe **blüht ab …** / **blüht bis …**, Notizfeld mit **Diktieren**. | |
| 114 | **Raps am Hausstand** | Trachtpflanze **Raps** · Stand **Zuhause** · **blüht ab …** → ein Datumswähler mit der Überschrift **„Erster Blühtag – das Jahr zählt nicht“** → **28. April**. Der Knopf heißt danach **28. April**. Dann **blüht bis …** → **20. Mai** → **Speichern**. | |
| 115 | **Die Zeile im Kalender** | Links **Raps** und darunter der Stand, in der Mitte ein **Balken** über das Jahr (Monatsbuchstaben J F M A M J J A S O N D darüber), rechts z.B. **„blüht in 137 Tagen“**. Eine **weiße Linie** im Balken steht auf heute. | |
| 116 | **Die Pflanzenseite** | Die Zeile antippen: **Raps**, darunter **„28. April bis 20. Mai“** und die Herkunft **„von dir eingetragen“**. Darunter die Knöpfe **Zeitraum** und **Gesehen**, der Abschnitt **Beobachtungen** („Noch keine…“) und unten **Pflanze aus dem Kalender nehmen**. | |
| 117 | **Eine Beobachtung schlägt den Eintrag** | **Gesehen** → Chip **blüht an** bleibt gewählt → **1. Mai dieses Jahres** → Speichern. Zurück im Kalender: die Raps-Zeile beginnt jetzt am **1. Mai** statt am 28. April — der Balken ist nach rechts gerutscht. Auf der Pflanzenseite: **„1. Mai bis 20. Mai“**, Herkunft **„beobachtet, Eintrag als Grundlage“**, darunter **„Beginn aus 1 Beobachtung“** und in der Liste **„blüht an am 1.5.〈Jahr〉 · Zuhause“**. Das **Ende** kommt weiter aus deinem Eintrag — nur den Beginn hast du gesehen. | |
| 118 | **Ab zwei wird gemittelt** | **Gesehen** noch einmal, **blüht an**, **11. Mai** → der Beginn steht nun auf **6. Mai**, dem Mittel. Auf der Pflanzenseite: **„Beginn aus 2 Beobachtungen, 10 Tage Streuung“**. | |
| 119 | **Auch das Ende** | **Gesehen**, Art **verblüht**, **22. Mai** → jetzt sind beide Tage beobachtet: **„6. Mai bis 22. Mai“**, und darunter stehen Beginn *und* Ende mit ihren Zahlen. | |
| 120 | **Was noch nicht war, hast du nicht gesehen** | Im Datumswähler bei **Gesehen** nach vorn blättern: Tage **nach heute** lassen sich nicht wählen. | |
| 121 | **Zu weit auseinander wird nicht gemittelt** | **Gesehen**, **blüht an**, ein Datum **im Oktober** → der Kalender rechnet den Beginn **nicht** mehr: **„Beobachtungen liegen zu weit auseinander — es gilt dein eingetragener Zeitraum“**, und die Zeile beginnt wieder am 28. April. Eine Blüte dauert keine fünf Monate. Die Oktober-Zeile über das **×** löschen, dann stimmt es wieder. | |
| 122 | **Ein Winterblüher** | **+ Pflanze** → **Haselnuss**, Stand **leer**, ab **20. Dezember**, bis **20. Februar** → der Balken ist in **zwei Stücken**: rechts bis zum Jahresende, links vom Jahresanfang. Links steht nur **Haselnuss**, ohne Stand. | |
| 123 | **Ohne Stand gilt überall** | **+ Pflanze** → **Linde**, Stand **leer**, ab **20. Juni**, bis **10. Juli**. Ihr Zeitraum zählt an **jedem** Stand, an dem du für die Linde nichts eigenes eingetragen hast — die Linde für jeden Stand neu einzutragen ist nicht nötig. | |
| 124 | **Die Stand-Chips** | Über der Heute-Karte eine Chip-Leiste: **alle Stände**, Zuhause, Heidkamp, Erlenbruch, Moorrand, Garten. Sie **bricht um** und wird nicht seitwärts geschoben — bei großer Schrift siehst du alle Chips. | |
| 125 | **Der Chip filtert richtig** | Chip **Heidkamp** antippen → die Liste zeigt Haselnuss und Linde (die für alle gelten), aber **Raps nicht** — den hast du nur für Zuhause eingetragen. | |
| 126 | **Der eigene Eintrag gilt** | **Linde** antippen → **Zeitraum** → Stand auf **Heidkamp** stellen, ab **25. Juni**, bis **15. Juli** → Speichern. Jetzt gibt es die Linde **zweimal**: allgemein (20.6.–10.7.) und für Heidkamp (25.6.–15.7.). Beim Chip „Heidkamp“ steht sie **einmal** da, mit **25. Juni**. | |
| 127 | **Kein zweiter Zeitraum fürs selbe Paar** | Dieselbe Heidkamp-Linde → **Zeitraum** → Stand wieder **leer** machen → Speichern. Es bleibt **eine** Linde ohne Stand übrig, mit **25. Juni**. Zwei Zeiträume für dasselbe Paar gäbe es nicht — welcher dann gälte, wäre Zufall. | |
| 128 | **Was heute blüht** | Eine Pflanze so anlegen, dass sie **heute** blüht (ab gestern, bis in zwei Wochen) → die Heute-Karte ist **grün umrandet** und nennt die Pflanze mit **„blüht seit 1 Tag“**. Die Zeile in der Liste hat einen **grünen** Pflanzennamen. | |
| 129 | **Im Saisonplan** | Saison-Liste öffnen: Unter der Aufgabe, bei der noch Völker offen sind, eine **grüne Zeile mit Blüten-Symbol**: **„Zuhause: 〈Pflanze〉 blüht seit 1 Tag“**. Blüht nichts oder steht für den Stand nichts im Kalender, ist dort **keine** Zeile — kein Satz „nichts blüht“. | |
| 130 | **Am Stand nachsehen** | Mehr → Bienenstände → **Zuhause** → die Karte **„Blüht hier gerade“**: Was an **diesem** Stand gerade blüht. Am **Erlenbruch**, wo du nichts eingetragen hast, steht es leer da — keine mitgelieferte Blütezeit. | |
| 131 | **Die Pflanzenliste** | Mehr → **Auswahllisten anpassen** → neue Liste **Trachtpflanze** mit deinen Pflanzen. Benenn **Raps** in **Winterraps** um: der Kalender zeigt danach Winterraps, Zeitraum und Beobachtungen hängen weiter dran. | |
| 132 | **Gebrauchte Namen gehen nicht weg** | In derselben Liste **Winterraps löschen** versuchen → es wird **abgelehnt**, mit der Zahl: solange eine Blütezeit oder eine Beobachtung darauf steht, geht der Name nicht weg. | |
| 133 | **Eine Pflanze herausnehmen** | Eine Pflanze antippen → **Pflanze aus dem Kalender nehmen** → eine Rückfrage, die die Zahl nennt: „Der Zeitraum und **2 Beobachtungen** gehen mit. Das lässt sich nicht zurücknehmen.“ Nach **Löschen** ist sie weg — samt Beobachtungen, nicht nur der Zeitraum. | |
| 134 | **Material kommt vor der Ernte** | Mehr → Lager → Lieferung eintragen (wie Nr. 105), diesmal 500-g-Gläser und Kartons. Prüf, dass der Bestand am **Ort** ankommt, den du angibst, und dass die Gläser danach am Start-Bildschirm nicht mehr unter „Unter Mindestbestand“ stehen. | |

## Mai / Juni — Schwarmkontrolle, Ableger, Königinnen, Schwärme

Das Herz des Jahres. Hier entstehen die fünf Völker, mit denen der Betrieb
auf zwölf wächst — und zwar auf **vier verschiedene Arten**, damit jede
einmal geprüft ist.

Beim Bilden wählst du die **Art** (acht Chips, erweiterbar unter
Verzeichnisse), nimmst bei Bedarf **mehrere Spendervölker** dazu, trägst je
Volk seine **Wabenzahl** ein und setzt den Ableger auf **einen beliebigen
Stand**. Die Schwächung steht je **Spendervolk in dessen eigenem Verlauf** —
dort suchst du sie beim nächsten Griff ins Volk. Am Ableger steht unter
Abstammung, woraus er gemacht wurde.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 135 | **Schwarmkontrolle** | Saison-Liste → **„Schwarmkontrolle“** (alle 7–9 Tage): Packliste mit Ablegerkasten. Dann an „1 WS Zuhause“ eine Maßnahme → Art **„Schwarmkontrolle“** → **Schwarmzellen ✓** → speichern. Im Verlauf steht „Schwarmzellen“. Mach das an drei Völkern — die brauchst du gleich als Spender. | |
| 136 | **Der Dialog** | Volk aufmachen → Abstammung → **„Ableger bilden“**: Der Dialog hat **vier Teile** untereinander — **Art** (Chips), **Aus diesem Volk** (das Volk mit einem Feld „Waben“), **Wohin er kommt** (Standort, Aufstellungsort, darunter „Er bekommt Nummer N – die nächste freie an diesem Platz.“) und das **Datum**. | |
| 137 | **Die acht Arten** | Unter „Art“ stehen acht Chips in dieser Reihenfolge: **Brutableger, Sammelbrutableger, Fegling (Kunstschwarm), Flugling, Brutling, Schröpfableger, Zwischenableger, Begattungskästchen**. | |
| 138 | **Art abwählen geht** | Einen Chip antippen → markiert. Nochmal antippen → wieder frei. Es muss **keine** Art gewählt werden. | |
| 139 | **Ohne Art bilden** | Keinen Chip wählen, 3 Waben, **Bilden** → am Spendervolk steht die Maßnahme „Ableger gebildet“ mit „3 Waben abgegeben“, und **keine Art** daneben. Es wird keine erfunden. Diesen Ableger danach wieder löschen. | |
| 140 | **① Brutableger aus einem Volk** | An „1 WS Zuhause“ → **„Ableger bilden“** → Chip **Brutableger**, Waben `3`, Standort **Erlenbruch** → der Satz darunter nennt die nächste freie Nummer **dort** (`1`) → **Bilden**. Die App springt in den neuen Ableger. | |
| 141 | **Der Ableger kam richtig an** | Im neu geöffneten Volk: Art **„Ableger“**, Standort **Erlenbruch**, Nummer `1`, und unter Abstammung **„Brutableger vom 〈Datum〉“** mit **„1 WS Zuhause · 3 Waben“** und Pfeil nach oben. Königin-Jahrgang und Herkunft müssen **leer** sein — die der Mutter zu übernehmen wäre geraten. | |
| 142 | **Die Schwächung steht am Spendervolk** | Zurück zu „1 WS Zuhause“ → Verlauf: Maßnahme **„Ableger gebildet“** mit **„Brutableger · 3 Waben abgegeben“** und der Notiz mit dem Namen des Ablegers. Am **Ableger** steht diese Zeile *nicht* im Verlauf — die Waben sind beim Spender weg, nicht beim Ableger da; dort stehen sie unter **Abstammung**. | |
| 143 | **Daraus gebildet** | „1 WS Zuhause“ → Abstammung: unter **„Daraus gebildet:“** steht der Ableger mit Pfeil nach unten und seiner Art. Antippen → der Ableger geht auf. Im Ableger die Zeile mit dem Spender antippen → das Volk geht auf. | |
| 144 | **② Ableger mit nur einer Wabe** | An „1 WS Heidkamp“ → **„Ableger bilden“** → Art **Brutableger**, Waben `1`, Standort **Erlenbruch** → Nummer `2` → Bilden. Am Spender steht **„1 Wabe abgegeben“** (Einzahl, nicht „1 Waben“), am Ableger **„· 1 Wabe“**. | |
| 145 | **③ Sammelbrutableger aus mehreren Völkern** | An „2 WS Zuhause“ → **„Ableger bilden“** → Art **Sammelbrutableger** → **„Volk dazu“** → die Liste der anderen **aktiven** Völker (abgegebene und eingegangene nicht) → **„3 WS Zuhause“** wählen. Es steht als zweite Zeile da, mit eigenem Waben-Feld, und die Überschrift heißt jetzt **„Aus diesen 2 Völkern“**. | |
| 146 | **Dasselbe Volk nicht zweimal** | Nochmal „Volk dazu“ → das eben gewählte darf **nicht** mehr in der Liste stehen. | |
| 147 | **Das erste Volk bleibt** | In der ersten Zeile (das Volk, an dem du den Knopf gedrückt hast) gibt es **kein ×** zum Herausnehmen. In den weiteren schon — eines herausnehmen, die Überschrift zählt zurück. Danach wieder dazunehmen. | |
| 148 | **Je Volk seine Waben** | Bei „2 WS Zuhause“ `2`, bei „3 WS Zuhause“ `2` → Standort **Erlenbruch** → Nummer `3` → **Bilden**. Im Verlauf von **beiden** Spendern steht **„Sammelbrutableger · 2 Waben abgegeben“**. Nicht 4 bei einem und nichts beim anderen. | |
| 149 | **Beide zeigen auf denselben Ableger** | Die Notiz beider Maßnahmen nennt **denselben** Ablegernamen. | |
| 150 | **Die Herkunftskarte** | Den Ableger aufmachen → Abstammung: oben **„Sammelbrutableger vom 〈Datum〉“**, darunter **„aus 2 Völkern:“** und zwei Zeilen — je Spender eine, mit Pfeil nach oben und **„· 2 Waben“**. Beide Zeilen führen beim Antippen zu ihrem Volk. | |
| 151 | **Das Muttervolk fürs Abstammungsfeld** | Beim Ableger aus zwei Völkern steht unter „Gebildet aus“ das **erste** Volk (das, von dem aus du gebildet hast). Der Dialog sagt das vorher: „Für die Abstammung gilt das erste Volk als Muttervolk.“ | |
| 152 | **④ Fegling (Kunstschwarm)** | An „1 WS Zuhause“ → **„Ableger bilden“** → Art **Fegling (Kunstschwarm)** → Wabenfeld **leer** lassen (beim Fegling gehen keine Waben mit, nur Bienen) → Standort **Zuhause**, Reihe 1 → der Satz nennt die nächste freie Nummer `4` → Bilden. Am Ableger steht nur der Volksname **ohne „· 0 Waben“**, und am Spender steht in der Maßnahme **keine Wabenzahl**. | |
| 153 | **Anderer Aufstellungsort** | Noch einen Ableger bilden, diesmal unter **Aufstellungsort** „Reihe 2“ eintragen → der Satz darunter ändert sich auf die nächste freie Nummer **dort** (also `1`) — die Nummer zählt je Stand **und** Aufstellungsort. Danach wieder abbrechen oder löschen. | |
| 154 | **Stand leer lassen** | Standort und Aufstellungsort im Dialog **leeren** → der Satz nennt die nächste freie Nummer der Völker **ohne Ort** → Bilden → der Ableger steht ohne Stand da. Kein erfundener Stand. Danach löschen. | |
| 155 | **Kein Kreis** | Im **Ableger** unter „Gebildet aus“ steht das Spendervolk (richtig), der Ableger selbst nicht. In **„1 WS Zuhause“** darf der **Ableger nicht** zur Auswahl stehen — sonst wären beide gegenseitig ihre Mutter. Bilde einen Ableger **vom Ableger** und prüf, dass auch dieser Enkel dort nicht auftaucht. Danach löschen. | |
| 156 | **Zurück auf „nicht von hier“** | Im Ableger „Gebildet aus“ auf **„nicht von hier“** stellen → speichern → wieder aufmachen: Die Abstammungszeile ist weg. Danach wieder zurückstellen. | |
| 157 | **Das Verzeichnis der Arten** | Mehr → **Verzeichnisse** → **„Ablegerarten“**: alle acht stehen da, lassen sich umbenennen, umsortieren und ausblenden, und du kannst eigene anlegen („Ableger mit Weiselzelle“). Blende **Zwischenableger** aus → beim Bilden ist der Chip weg. | |
| 158 | **Eigene Art durchprüfen** | Eine eigene Art anlegen → beim Bilden wählen → am Spendervolk steht dein Name in der Maßnahmenzeile und am Ableger in der Überschrift. | |
| 159 | **Umbenennen bricht nichts** | Eine Art, die schon an einer Maßnahme hängt, umbenennen → in der alten Maßnahme steht danach der **neue** Name. Kein nackter Schlüssel wie „brutableger“. | |
| 160 | **Art nachtragen im Verlauf** | Eine Maßnahme „Ableger gebildet“ im Verlauf antippen → Abschnitt **„Ableger“** mit denselben Art-Chips und dem Feld „Waben aus dem Muttervolk“. Eine Art wählen → speichern → wieder aufmachen: sie steht noch da. Bei jeder **anderen** Maßnahmenart darf dieser Abschnitt **nicht** da sein. | |
| 161 | **Bearbeiten verliert die Herkunft nicht** | Am Spendervolk die Maßnahme öffnen, nur die **Notiz** ändern → speichern → am Ableger unter Abstammung muss die Zeile dieses Spendervolks **noch da** sein. | |
| 162 | **Auf andere Art umstellen löst die Verbindung** | Dieselbe Maßnahme auf Art **„Durchsicht“** umstellen → speichern → am Ableger ist diese Spenderzeile weg, und das ist richtig: Es ist keine Ablegerbildung mehr. Danach zurückstellen. | |
| 163 | **Ableger löschen** | **Nicht an den Betriebsvölkern prüfen:** Leg zwei Wegwerf-Völker an, bilde daraus einen Ableger und lösch **ihn** → die Maßnahmen an **beiden** Spendervölkern bleiben stehen, mit ihren Wabenzahlen. Die Waben sind ja wirklich hinausgegangen. | |
| 164 | **Muttervolk löschen nimmt den Ableger nicht mit** | Mit denselben Wegwerf-Völkern: noch einen Ableger bilden, dann das **Spendervolk** löschen → der Ableger steht **noch da**, mit derselben Nummer und demselben Stand, nur ohne Abstammung. Ein Ableger ist ein Volk, das am Stand steht. Danach die Wegwerf-Völker alle löschen. | |
| 165 | **Am Stand zählen** | Mehr → Bienenstände → **Erlenbruch** → **Am Stand**: drei Ableger mit den Nummern 1, 2, 3, keine Lücke. Am **Moorrand** stehen jetzt der gekaufte Ableger und — nach Nr. 177 — der Schwarm. | |

### Königinnen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 166 | **Die acht Schritte** | An einem Ableger → Maßnahme → Art **„Königin“** → Abschnitt **„Was ist passiert“** mit acht Chips: Zelle gegeben, geschlüpft, zugesetzt, begattet, gezeichnet, weiselrichtig gesehen, umgeweiselt, weisellos. Einen antippen → er färbt sich. **Nochmal antippen → die Wahl ist wieder weg.** Bei jeder anderen Maßnahmenart darf der Abschnitt **nicht** da sein. | |
| 167 | **Jahrgang und Herkunft nur beim Zusetzen** | Bei **„zugesetzt“** und **„umgeweiselt“** erscheinen darunter die Felder **Jahrgang** und **Herkunft**. Bei „begattet“, „gezeichnet“ oder „geschlüpft“ dürfen sie **nicht** erscheinen — da sitzt dieselbe Königin schon im Volk. | |
| 168 | **Der ganze Weg am Ableger** | An „1 Erlenbruch“ die Schritte der Reihe nach als **je eine Maßnahme „Königin“** eintragen, mit Datum ein paar Tage auseinander: **Zelle gegeben** → **geschlüpft** → **begattet** → **gezeichnet** → **weiselrichtig gesehen**. Danach im Verlauf: Alle fünf stehen untereinander, jede mit ihrem Schritt im Text, die neueste oben. So liest du am Stand ab, wie weit sie ist. | |
| 169 | **Die Rückfrage nach dem Speichern** | An einem Wirtschaftsvolk mit Königin „Jahrgang 2025“ → Maßnahme „Königin“ → **„zugesetzt“** → Jahrgang `2026`, Herkunft „Eigenzucht“ → **Speichern**: Es muss fragen **„Königin am Volk nachziehen?“** — mit dem, was heute dasteht, und dem, was neu dastehen soll. | |
| 170 | **„Nein, so lassen“ lässt es so** | Dieselbe Rückfrage mit **„Nein, so lassen“** beenden → am Volk steht weiter **Jahrgang 2025**. Die Maßnahme bleibt trotzdem gespeichert. | |
| 171 | **„Nachziehen“ zieht nach** | Noch eine Maßnahme, diesmal **„Nachziehen“** → Meldung „✓ Königin am Volk nachgezogen“ → am Volk steht **Jahrgang 2026 · Eigenzucht**. | |
| 172 | **Keine Frage ohne Anlass** | Maßnahme „Königin“ → **„begattet“** → speichern: **keine** Rückfrage. Ebenso wenn du bei „zugesetzt“ Jahrgang und Herkunft leer lässt, und ebenso, wenn genau das schon am Volk steht. | |
| 173 | **Eine alte Maßnahme ändern fragt nicht** | Die Maßnahme aus Nr. 171 wieder aufmachen, Notiz ändern, speichern → **keine** Rückfrage. Wer eine alte Maßnahme berichtigt, will nicht die heutige Königin überschreiben. | |
| 174 | **Umweiseln am MiniPlus** | Am MiniPlus 1 eine Maßnahme „Königin“ → **zugesetzt** mit Jahrgang und Herkunft → nachziehen lassen. An einem Wirtschaftsvolk eine → **umgeweiselt** mit neuem Jahrgang → nachziehen lassen. Beide Male steht danach am Volk die **neue** Königin. | |
| 175 | **Weisellos** | An einem Volk Maßnahme „Königin“ → **weisellos** → speichern: keine Rückfrage, und am Volk ändert sich die Königin **nicht**. Im Verlauf steht „weisellos“ — das ist die Angabe, mit der du wiederkommst. | |
| 176 | **Die Schritte sind deine Liste** | Mehr → Verzeichnisse → **„Schritte an der Königin“**: alle acht stehen da, lassen sich umbenennen, umsortieren, ausblenden, und du kannst eigene anlegen. Blende „Zelle gegeben“ aus → am Maßnahmen-Bildschirm ist der Chip weg. **Aber:** Jahrgang und Herkunft zieht die App nur bei „zugesetzt“ und „umgeweiselt“ nach, nicht bei einem selbst angelegten Schritt — das hängt daran, was der Schritt bedeutet, nicht wie er heißt. | |

### Ein Schwarm

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 177 | **Einen fremden Schwarm einlogieren** | Völker → Neues Volk → Art **„Schwarm“**, Standort **Moorrand**, Nummer `2`, Abstammung auf **„nicht von hier“** lassen — ein eingefangener Schwarm vom Nachbarn. | |
| 178 | **Ein eigener Schwarm** | Noch einen Schwarm anlegen, diesmal unter Abstammung **„1 WS Zuhause“** eintragen → am Muttervolk muss er unter **„Daraus gebildet“** stehen, und dort steht jetzt **„Daraus gebildet (3):“**. Danach wieder löschen — einen Schwarm hattest du dieses Jahr nur einen. | |
| 179 | **Die Völkerliste zählt** | Völker → Chip **aktiv**: Es müssen jetzt **zwölf** dastehen (7 gekaufte + 4 Ableger + 1 Schwarm). Am Start-Bildschirm zählt die Karte oben sie nach Art — prüf, dass die Ableger unter **„Ableger“** stehen und der Schwarm unter **„Schwarm“**. | |

## Juni — Die Frühtracht ernten

Die erste von zwei Ernten. Sorte: **Rapshonig**. Die zweite kommt im August
mit der Sommertracht — daran prüfst du dann, ob die Auswertung die beiden
Sorten auseinanderhält.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 180 | **Der Gang „Abräumen und behandeln“** | Saison-Liste ab Juni: **„Abräumen und behandeln“** (Honigernte + Sommerbehandlung). Vor Juni ist er nicht zu finden — das ist richtig, nicht kaputt. | |
| 181 | **Ernte eintragen** | Am Volk → Maßnahme → Art **„Honigernte“** → Menge `18`, Einheit kg → speichern. Die App muss fragen, ob sie den Honig **gleich als Eimer anlegen** soll. Ja. | |
| 182 | **Der Eimer** | Im angelegten Eimer: Die App hat den **Code** vergeben (z. B. `RA-001`) — der wird auf den Deckel geschrieben. Sorte **Rapshonig**, Einwaage oder Gebinde, Wassergehalt, Zustand prüfen und ergänzen. | |
| 183 | **Lagerplatz = Ort + Platznummer** | Am Eimer → Lagerplatz → Ort **„Keller Regal“** aus der Auswahl, Platznummer `1` → oben muss **„Keller Regal · 1“** stehen. Scanner und Ort-Blatt müssen den Eimer unter **beidem** finden. | |
| 184 | **Code lesen statt tippen** | Honiglager → Code eingeben: alle Wege einmal — **tippen**, **aus dem Kamerabild lesen** (die App erkennt die Handschrift auf dem Deckel), **abfotografieren**. | |
| 185 | **Etiketten drucken** | Honiglager → Etiketten drucken: zehn auf einen Bogen, Code groß im Klartext. | |
| 186 | **Zustand abhaken** | Am Eimer: geschleudert → Melitherm durch → Wärmeschrank ein → aus → zurück in die Kette. Jeder Haken muss sich **zurücknehmen** lassen. Im Verlauf steht jeder Schritt mit Datum. | |
| 187 | **Die Zustände sind deine Liste** | Mehr → Verzeichnisse → **Zustände** und **Honigsorten**: umbenennen, umsortieren, Farbe, eigener Eintrag, ausblenden, **auf Werk zurücksetzen**. | |
| 188 | **Der Stecker am Wärmeschrank** | Mehr → Stecker am Wärmeschrank: Adresse und Konto eintragen, **Verbindung prüfen**. Das Passwort wird **nicht** auf dem Handy gespeichert — prüf, dass nach dem Verlassen des Bildschirms nichts davon dasteht. Ohne Stecker kommt **keine** Meldung; andere Meldungen gibt es in der App nur noch für Zahlungen. | |
| 189 | **Wärmeschrank** | Eimer hineinstellen: Stunden (erstes Mal, danach als Vorschlag), und was danach geschieht (nichts oder durchs Melitherm). Dann **Start-Bildschirm**: Zeile „Wärmeschrank: 1 Eimer drin, um 14:30 durch“, antippen führt ins Honiglager. | |
| 190 | **Maßnahmen im Schrank** | Am Eimer im Schrank: „drehen“ oder „tauschen“ nach x Stunden, y-mal. Die Erinnerung läuft über den Stecker. | |
| 191 | **Melitherm** | Einen kandierten Eimer markieren → Melitherm → Takt in Minuten und wie oft → starten. Der Takt **erinnert nur**, er hält den Lauf nicht an. Lauf einmal abbrechen und einmal durchlaufen lassen. | |
| 192 | **Leerer Eimer steht nicht im Schrank** | Einen Eimer im Schrank ganz abfüllen oder leer buchen → die Zeile am Start-Bildschirm ist weg, im Verlauf steht „aus dem Wärmeschrank · Eimer ist leer“, und es kommt **keine** Meldung mehr. | |
| 193 | **Zwei Kanäle** | Android → Einstellungen → Apps → BeeBrain → Benachrichtigungen: Es gibt **zwei** Kanäle, **„Wärmeschrank“** und **„Zahlungen“**. Du kannst den einen abschalten und den anderen behalten. | |
| 194 | **Abfüllen** | Am Eimer → Abfüllen: Entnahme buchen → die **Gläser gehen ins Lager**, das **Leergut geht ab** (dafür braucht der Posten das Füllgewicht aus Nr. 28). Dann die Abfüllung **rückgängig** machen und prüfen, dass beide Buchungen weg sind. | |
| 195 | **Wann ein Eimer leer ist** | Mehr → Einstellungen → **Wann ein Eimer leer ist** (Tara in Gramm) und **Wärmeschrank** (Stunden erstes Mal, Stunden danach, ab wann „zu lange drin“). Ändern und am Eimer nachsehen, ob es greift. | |
| 196 | **Leere Eimer sind ausgeblendet** | Honiglager: Ein leer gebuchter Eimer darf nicht in der Liste stehen, bis du leere Eimer einschaltest. Der Satz über der Liste muss sagen, dass welche ausgeblendet sind — **und wie viele**. | |

## Juli / August — Behandeln, Sommertracht, verkaufen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 197 | **Varroabehandlung** | Saison-Liste → **„Varroabehandlung (Sommer)“** → Packliste (Ameisensäure 200 ml je Volk, Schwammtuch, Schutzbrille, Bodenschieber). Dann am Volk Maßnahme → Art **„Varroabehandlung“** → Mittel „Ameisensäure 60 %“, Menge `200`, Einheit ml → speichern → die App muss fragen, ob sie das Mittel **abbuchen** soll. | |
| 198 | **Die zweite Ernte** | Am Volk → Maßnahme → **„Honigernte“** → Menge `12` kg → Eimer anlegen lassen → Sorte **Sommerblüte** (nicht Raps). Jetzt liegen zwei Sorten im Keller, und Nr. 311 prüft, ob die Auswertung sie trennt. | |

### Verkaufen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 199 | **Ein Angebot** | Reiter Rechng. → Neu → **Angebot** → Kunde, zwei Positionen aus den Artikeln → Vorschau aufziehen → speichern. Steht es unter „Angebote“? Lässt es sich vom Start-Bildschirm aus **in eine Rechnung umwandeln**, und gehen Kunde und Positionen mit? | |
| 200 | **Am Angebot kein Barhaken** | Im Angebot → Reiter „Absender“: Der Schalter **„Bar bezahlt“ darf dort nicht stehen**. Ein Angebot wird nicht bezahlt. | |
| 201 | **Eine Rechnung schreiben** | Reiter Rechng. → Neu → **Rechnung** → Kunde aus dem Adressbuch, zwei Positionen aus den Artikeln → die **Vorschau läuft mit** → aufziehen → speichern, als Mail senden, teilen, drucken. Die App muss fragen, ob sie die **Gläser gleich abbuchen** soll. | |
| 202 | **Keine doppelten Firmenfelder** | In derselben Rechnung → Reiter **„Absender“**: Es darf **kein** Eingabefeld für Firmenname, Straße, PLZ, Ort, Steuernummer, IBAN, BIC oder PayPal mehr geben — nur die **Anzeige** der Firmendaten und den Knopf „Firmendaten ändern“. | |
| 203 | **Die Absenderanschrift am Beleg** | Oben die Karte **„So steht es auf dem Beleg“**, darunter die Auswahl **„Von welcher Anschrift“** — vorbelegt mit **„Betriebsanschrift“**, in der Liste auch `Hofladen Degen` aus Nr. 107. Wählen → Reiter **„Design“**: In der Vorschau stehen oben und in der Rücksendezeile **Hofladen Degen, Dorfstraße 4, 26197 Großenkneten**. | |
| 204 | **Konto und Steuernummer bleiben die der Firma** | Dieselbe Vorschau weiter unten: **IBAN, BIC, PayPal und Steuernummer** sind die **des Betriebs**. Geld geht auf dein Konto, auch wenn der Umschlag von anderswo kommt. | |
| 205 | **Im PDF steht es genauso** | Das PDF aufmachen: Kopfzeile, die kleine Zeile über der Empfängeranschrift **und** die Fußzeile zeigen `Hofladen Degen`, die Bankzeile deine IBAN. | |
| 206 | **Die Zählung stimmt** | Mehr → Einstellungen → Absenderanschriften: Bei `Hofladen Degen` steht jetzt **„auf 2 Belegen“** (eine Rechnung, ein Brief). | |
| 207 | **Löschen nimmt keinen Beleg mit** | `Hofladen Degen` antippen → löschen: Die Frage muss **die 2 Belege nennen** und sagen, dass sie wieder mit der Betriebsanschrift kommen. Löschen → die Rechnung aufmachen: Reiter „Absender“ steht wieder auf **Betriebsanschrift**, und das PDF zeigt den Betrieb. Die Rechnung selbst ist **unverändert** da. | |
| 208 | **Bar bezahlt** | Neue Rechnung, Kunde und ein Posten über `48,00` → Reiter „Absender“ → Schalter **„Bar bezahlt“** an → speichern. In der Liste steht die Rechnung auf **bezahlt**, nicht auf Entwurf. Im PDF rechts oben **„Bezahlt: bar“** statt „Zahlbar bis: …“, und unten statt der Bankverbindung ein Kasten **„Bar bezahlt — Der Betrag ist bar beglichen. Vielen Dank.“** Keine IBAN, kein Zahlungsziel. In der Vorschau (Reiter „Design“) steht unten **„Bar bezahlt. Vielen Dank.“** | |
| 209 | **Zurücknehmen geht in beide Richtungen** | In der Liste die Rechnung auf **„offen“** stellen → wieder aufmachen: Der Schalter **„Bar bezahlt“ ist aus**. Umgekehrt: anmachen und speichern → der Stand springt auf **bezahlt**. | |
| 210 | **E-Mail beim Kunden** | Neue Rechnung → Reiter „Empfänger“: Unter Ort das Feld **„E-Mail“** mit dem Hinweis, dass die Adresse beim Verschicken im Empfängerfeld steht. Eine Adresse eintragen, speichern. Mehr → Kunden → denselben Kunden aufmachen: Die E-Mail steht da. Und falls dort früher eine **Telefonnummer** stand: Sie muss **noch da** sein. | |
| 211 | **Verschicken geht in die Mail-App** | Die Rechnung in der Liste → **Verschicken**: Die **Mail-App** geht auf, mit der Adresse des Kunden im Empfängerfeld, Betreff und PDF als Anhang. Unten die Meldung **„Als Mail an …“**. | |
| 212 | **Ohne Adresse das Teilen-Blatt** | Eine Rechnung an den Kunden **ohne** E-Mail verschicken: Es kommt das **Teilen-Blatt** und die Meldung **„Zum Teilen gegeben – beim Kunden steht keine E-Mail-Adresse“**. Kein Knopf, der nichts tut. | |
| 213 | **Ohne Firmendaten kein Beleg** | Nur in der Test-App nach einem Alles-Löschen: Rechnung anlegen und speichern wollen, **ohne** Firmendaten → **„Firmendaten fehlen – erst in den Einstellungen anlegen“**. Früher stand dann „Meine Imkerei“ auf dem Beleg. **Mach das nicht jetzt, sondern zusammen mit Nr. 338** — wenn du ohnehin löschst, wirfst du den Durchgang nicht weg. | |
| 214 | **Status weiterschalten** | Rechnungen → Chips alle / Entwurf / versandt / bezahlt. Eine Rechnung von Entwurf bis bezahlt durchschalten — auch vom Start-Bildschirm aus. | |

### Die Schnellrechnung

Am Hoftor steht jemand mit dem Geld in der Hand. **Welche Posten die
üblichen sind, pflegst du nicht** — es wird aus deinen Rechnungen
abgelesen: was du oft verkauft hast, steht vorn, und was **dieser** Kunde
schon gekauft hat, ganz vorn. **Der Preis ist der aus der Artikelliste**;
weicht der zuletzt wirklich verkaufte davon ab, steht er klein darunter.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 215 | **Der Einstieg** | Den **Plus-Knopf** unten antippen → im Blatt steht **„Schnellrechnung“** als **erster** Eintrag, darunter klein „Kunde, die üblichen Posten antippen, fertig“. | |
| 216 | **Kunde zuerst** | Antippen → der Dialog **„Kunde auswählen“** kommt **sofort**. Ganz oben ein **Suchfeld**, darunter **„ZULETZT ABGERECHNET“** mit dem Kunden aus Nr. 201, dann **„ALLE KUNDEN“**. Zwei Buchstaben tippen → nur noch die Treffer, **eine** Liste ohne die Überschriften; das Kreuz rechts leert die Suche. | |
| 217 | **Der Bildschirm** | Einen Kunden wählen → **„Schnellrechnung“**: Oben eine Karte mit dem Namen, darunter **PLZ und Ort**, rechts **„Ändern“**. Darunter **„Die üblichen Posten – 〈Kundenname〉 zuerst“** und der Satz „Antippen legt dazu. Was hier steht, kommt aus den vergangenen Rechnungen und aus der Artikelliste.“ Die verkauften Posten stehen **vor** den nie verkauften. | |
| 218 | **Die Menge je Tipp** | Die Zeile **Karton Honig**: darunter **„60,00 € je Stk · ein Tipp: 12 Stk“**. Bei **Glas 500 g** steht nur **„5,50 € je Stk“** — ein Tipp ist eines, und das muss nicht dastehen. | |
| 219 | **Antippen legt dazu** | **Glas 500 g** antippen → die Zeile wird **grün**, rechts ein **Minus**, die Menge **„1 Stk“** und ein Plus. Unten links **„5,50 €“** und **„1 Posten · Preise brutto“**. Noch zweimal antippen → **„3 Stk“**, unten **„16,50 €“**. Dann **Karton Honig** einmal → **„12 Stk“**, unten **„76,50 €“** und **„2 Posten“**. | |
| 220 | **Minus bis null** | Beim Glas auf **Minus** → „2 Stk“, Summe „71,00 €“. Weiter bis **0**: Menge und Minus sind weg, die Zeile ist **nicht mehr grün**, unten steht wieder **„1 Posten“**. | |
| 221 | **Bar bezahlt** | Haken **„Bar bezahlt“** setzen → darunter „Dann steht die Rechnung gleich auf „bezahlt“ und trägt keine Zahlungsfrist.“ | |
| 222 | **Rechnung anlegen** | **„Rechnung anlegen“** → passt ein Posten zu einem Lagerposten, kommt die gewohnte Frage **„Aus dem Lager abbuchen?“** mit Haken je Zeile. Danach unten **„✓ Rechnung 〈Nummer〉 · 〈Betrag〉“** mit dem Knopf **„Öffnen“**. Du bist wieder, wo du vorher warst. | |
| 223 | **Öffnen** | Auf **„Öffnen“** → der Rechnungs-Editor mit dieser Rechnung: Nummer, heutiges Datum, der Kunde, die Posten mit den Mengen von eben. Der Haken **„bar bezahlt“** ist gesetzt, der Stand ist **bezahlt**. | |
| 224 | **Der Schnellweg lernt mit** | Noch einmal Schnellrechnung, **derselbe** Kunde: Die eben verkauften Posten stehen jetzt **vorn** — ohne dass du etwas gepflegt hast. Beim **anderen** Kunden stehen dessen Posten vorn; hat er noch nichts gekauft, gilt die allgemeine Reihenfolge (häufigster zuerst, bei Gleichstand der jüngste). | |
| 225 | **Der gepflegte Preis gilt** | Artikelliste: **Glas 500 g** auf `6,00` ändern → in der Schnellrechnung steht **„6,00 € je Stk“** und klein darunter in Orange **„zuletzt verkauft zu 5,50 €“**. Gerechnet wird mit **6,00 €** — aber du siehst den Unterschied. | |
| 226 | **Ohne Posten keine Rechnung** | Nichts antippen → **„Rechnung anlegen“** ist **grau** und tut nichts. | |
| 227 | **Kunde wechseln verliert nichts** | Den Kunden über **„Ändern“** wechseln → die gewählten Mengen **bleiben** stehen. Nur die Reihenfolge der Posten richtet sich neu. | |
| 228 | **Das Kundenkürzel in der Nummer** | Mehr → Einstellungen → **Rechnungsnummern** → Format auf `RE-{KUNDE:3}-{JAHR}-{NR:3}` → Schnellrechnung anlegen → die Nummer trägt das Kürzel, z.B. `RE-MEY-2026-001`. Im gewohnten Editor steht dort `XXX`, weil dort die Nummer vor der Kundenwahl entsteht. Danach das Format zurückstellen. | |
| 229 | **Ohne Vergangenheit** | **Auch das gehört zu Nr. 338**, nicht hierher. In einer frisch geleerten Test-App: Statt der Liste steht **„Noch keine üblichen Posten“** mit der Erklärung und dem Knopf **„Zur Artikelliste“**. Der Knopf „Rechnung anlegen“ fehlt, solange es nichts zum Antippen gibt. | |

### Bestellungen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 230 | **Gläser je Karton** | Mehr → Einstellungen → Abschnitt **Bestellungen** → Feld **„Gläser je Karton“**: Es steht `250:20, 500:12, 1000:6` da. Lass es so und speichere. (Tipp einmal Unsinn hinein — der Hinweis darunter muss sagen, was davon gelesen wird.) Dazu das Feld, nach wie vielen Tagen „Rechnung fehlt“ angezeigt wird. | |
| 231 | **Eine Bestellung anlegen** | Mehr → Bestellungen → anlegen: Kunde, Zeilen mit Sorte und Gläsern je Größe (**12 Gläser à 500 g**), Wunschtermin (spätestens), geplanter Liefertermin, Notiz. | |
| 232 | **Versprochen und frei** | Mehr bestellen, als im Lager liegt → am Start-Bildschirm **„Mehr versprochen als da“**, und an der Bestellung die Warnung „Versprochen und frei“. | |
| 233 | **Das Blatt zeigt die Kartons** | Die Bestellung erst auf **„ausgeliefert“** (den Weg gibt es nur an einer gelieferten Bestellung), dann Knopf **„wartet auf Barzahlung“**. Im Blatt steht: „Aus dem Lager gehen 12 Gläser und 1 Karton“, darunter die Glaszeile **und** „500 g · 1 Karton für 12 Gläser“. | |
| 234 | **Aufgerundet, nicht abgeschnitten** | Dieselbe Bestellung auf **13 Gläser** ändern → wieder „wartet auf Barzahlung“: **2 Kartons**. Dreizehn Gläser passen nicht in einen, und ein halb leerer zweiter wird trotzdem vom Stapel genommen. | |
| 235 | **Gebucht wird beides** | Im Blatt **„Ausbuchen und auf Geld warten“** → die Meldung nennt Gläser **und** Kartons. Mehr → Lager: Der Glas-Posten ist um 13 kleiner, der Karton-Posten um 2. | |
| 236 | **Der Zettel bleibt offen** | Bestellliste, Filter **„offen“**: Die Bestellung steht **noch da**, mit der Marke **„wartet auf Bargeld“** und **„Bargeld fehlt – seit heute“**. Sie darf **nicht** unter „erledigt“ stehen. | |
| 237 | **Nicht zweimal drängen** | An derselben Karte: Die Marke **„Rechnung fehlt“** darf **nicht** zusätzlich dastehen, und der Satz „Rechnung fehlt seit …“ auch nicht. Es fehlt Geld, nicht ein Beleg. Am Start-Bildschirm taucht sie ebenfalls nicht unter „Rechnung fehlt“ auf. | |
| 238 | **Zweimal setzen verdoppelt nichts** | Noch einmal „wartet auf Barzahlung“ → ausbuchen: Der Lagerbestand ist **derselbe** wie nach Nr. 235, und der Satz sagt weiter „seit heute“ — er fängt nicht von vorn an. | |
| 239 | **Bar bezahlt** | An der Karte **„bar bezahlt“** → sie geht nach „erledigt“, Marke **„erledigt“**. Im Lager bleiben die Buchungen **stehen** — die Gläser sind weg, das Geld ist jetzt auch da. | |
| 240 | **Zurücknehmen holt beides zurück** | Noch eine Bestellung auf denselben Weg bringen → **„zurücknehmen“**: Die Meldung nennt Gläser **und** Kartons getrennt („12 Gläser und 1 Karton kommen zurück“), nicht eine Zahl daraus. Danach steht die Bestellung wieder ganz offen, und beide Lagerbestände sind wie vorher. | |
| 241 | **Ohne Karton-Posten wird keiner erfunden** | Bestellung über **250-g-Gläser** (dafür gibt es keinen Karton-Posten) → „wartet auf Barzahlung“: Eine Zeile sagt, dass für **250 g** kein Karton gebucht wird, und im Lager bewegt sich kein Karton-Posten. Dasselbe, wenn du in Nr. 230 die Zeile `500:12` löschst. | |
| 242 | **Der andere Weg bucht auch** | An einer weiteren Bestellung **„ohne Rechnung erledigt“** → die Kartons stehen genauso da und werden mitgebucht. Das „nur abhaken, nichts buchen“ darunter bucht weiter nichts. | |
| 243 | **Rechnung aus der Bestellung** | An einer Bestellung → **Rechnung daraus machen**: Kunde und Zeilen gehen mit. **Achtung:** Dieser Weg bucht nur die **Gläser** — die Kartons gehen hier **nicht** mit ab und stehen auch nicht als Posten auf der Rechnung. | |
| 244 | **Den ganzen Stand durchschalten** | An einer Bestellung: geplant → nicht geliefert → ausgeliefert → abgerechnet → erledigt. | |

### Mahnen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 245 | **Eine überfällige Rechnung bauen** | Rechnung → Datum **drei Wochen zurück**, Zahlungsziel `14` Tage, Kunde **mit** E-Mail, speichern, Stand auf **gestellt**. Dann ist sie 7 Tage überfällig. | |
| 246 | **Rot an der Karte** | Rechnungen, Chip **alle**: eine **rote Zeile** mit Uhr-Symbol **„überfällig seit 7 Tagen · noch nichts verschickt“** mit Pfeil rechts, und unten an der Karte ein Knopf **„Zahlungserinnerung“**. | |
| 247 | **Rot am Start-Bildschirm** | Unter „Rechnungen gestellt“ eine **rote Zeile „Rechnungen überfällig 1“**. Antippen führt in die Rechnungsliste. Steht keine Rechnung überfällig, ist die Zeile **gar nicht da** — keine rote Null. | |
| 248 | **Der Verlauf** | Die rote Zeile antippen → ein Fenster: **„Fällig war sie am 〈Datum〉 – überfällig seit 7 Tagen.“**, darunter **„Noch nichts verschickt.“** und unten **„Zahlungserinnerung steht ab 〈Fälligkeit + 7 Tage〉 an.“** | |
| 249 | **Der Text steht schon da** | Knopf **„Zahlungserinnerung“** → der Text steht da, **mit eingesetzten Werten**: Rechnungsnummer, Rechnungsdatum, Betrag, Fälligkeitstag und `7` als Tageszahl — keine geschweiften Klammern mehr. Darunter die Wahl **„Verschicken“ / „Von Hand“** und ein Feld **„Notiz (kommt nicht mit hinaus)“**. | |
| 250 | **Von Hand vermerken** | Auf **„Von Hand“** stellen → der Satz wechselt zu **„Angerufen, am Stand angesprochen – die Stufe wird nur vermerkt, es geht nichts hinaus.“**, der Knopf heißt **„Vermerken“**. Notiz `am Telefon zugesagt für Freitag` → **Vermerken** → Meldung **„Zahlungserinnerung vermerkt“**. Die rote Zeile heißt jetzt **„… · Zahlungserinnerung verschickt“**, der Knopf unten **„1. Mahnung“**. | |
| 251 | **Im Verlauf** | Die rote Zeile wieder antippen: **„Zahlungserinnerung · 〈heute〉 · von Hand“** und darunter deine Notiz. Unten: **„1. Mahnung steht ab 〈heute + 10 Tage〉 an.“** | |
| 252 | **Zurücknehmen** | Im Verlauf den **Rückgängig-Pfeil** → Rückfrage **„Zahlungserinnerung zurücknehmen“** mit dem Datum und dem Satz, dass eine verschickte Mail dadurch nicht zurückkommt. **Zurücknehmen** → die Karte steht wieder auf **„noch nichts verschickt“**, der Knopf wieder auf „Zahlungserinnerung“. | |
| 253 | **Als Mail verschicken** | Noch einmal **„Zahlungserinnerung“**, diesmal **Verschicken**: Oben **„Als Mail an 〈Adresse〉, die Rechnung im Anhang.“** Antippen → das Mail-Programm öffnet sich, Betreff **„Zahlungserinnerung zur Rechnung 〈Nummer〉“**, dein Text im Rumpf, **die Rechnung als PDF im Anhang**. Zurück in BeeBrain: die Stufe ist vermerkt, im Verlauf steht **„als Mail“**. | |
| 254 | **Ohne Adresse geteilt** | Eine zweite überfällige Rechnung beim Kunden **ohne** E-Mail: Im Mahn-Fenster steht **„Beim Kunden steht keine E-Mail-Adresse – es geht über das Teilen-Blatt, die Rechnung liegt im Anhang.“** Verschicken → das Teilen-Blatt kommt, im Verlauf steht **„geteilt“**. | |
| 255 | **Alle drei Stufen** | Durch **1. Mahnung** und **2. Mahnung** gehen. Nach der 2. Mahnung ist der Knopf **weg**, der Verlauf bleibt. Danach ist in der App Schluss — ein Mahnbescheid ist ein Verfahren, keine Funktion. | |
| 256 | **Bezahlt räumt alles weg** | Die Rechnung auf **bezahlt** schalten → rote Zeile weg, Mahn-Knopf weg, die Zeile am Start-Bildschirm weg oder eins weniger. Zurück auf **gestellt** → alles wieder da, **mit dem Verlauf von vorher**. | |
| 257 | **Die Einstellungen** | Mehr → Einstellungen → Abschnitt **Mahnwesen**: **„Erinnern ab Fälligkeit“ 7 Tage** und **„Abstand zur nächsten Stufe“ 10 Tage**, darunter die drei Texte auf **„Vorgabe“** und die Zeile mit den Platzhaltern. | |
| 258 | **Die Grenzen** | „Erinnern ab Fälligkeit“ → `0` wird angenommen (am Fälligkeitstag selbst), `400` nicht: **„Zwischen 0 und 365 Tage, bitte als ganze Zahl“**. „Abstand zur nächsten Stufe“ → `0` wird **nicht** angenommen: **„Zwischen 1 und 365 Tage…“** — zwei Stufen am selben Tag gibt es nicht. Wieder auf 7 und 10 stellen. | |
| 259 | **Eigener Text** | **„1. Mahnung“** in der Textliste antippen → der Standardtext steht im Feld, darunter die Platzhalter mit Erklärung. Hänge `Viele Grüße, {kunde}` an → speichern: Die Zeile sagt **„eigener Text“**, und beim nächsten Mahnen steht dein Satz da, mit dem Kundennamen eingesetzt. Dann das Feld **ganz leer** machen → **„1. Mahnung: wieder die Vorgabe“**, die Zeile steht wieder auf **„Vorgabe“**. | |

### Das Widget auf dem Startbildschirm

Das Widget liest die Datenbank **nicht** selbst (Android malt es, wenn die
App nicht läuft). Die App legt die Zahlen ab, sobald sich an einer Rechnung
etwas ändert. Darum: **nach dem Aufhängen BeeBrain einmal öffnen.**

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 260 | **Das Widget finden** | Auf den Startbildschirm lange tippen → **Widgets** → ein Eintrag **BeeBrain** mit **„Offene Rechnungen und Schnellknöpfe für die üblichen Kunden.“** In der Test-App steht er unter **BeeBrain Test** — beide Fassungen haben ihr eigenes. | |
| 261 | **Ohne Zahlen** | Das Widget aufhängen, **ohne** die App vorher zu öffnen → es erscheint mit **„—“** und **„BeeBrain einmal öffnen, dann stehen die Zahlen hier.“** Keine Null, keine erfundene Summe. | |
| 262 | **Mit Zahlen** | BeeBrain öffnen, zurück zum Startbildschirm: **„N offene Rechnungen“** (bei einer: „1 offene Rechnung“), darunter die **Summe** in Euro, darunter **„davon N Entwürfe“** — oder **„Alle gestellt.“** | |
| 263 | **Alles bezahlt** | Alle Rechnungen auf **bezahlt** setzen → **„0 offene Rechnungen“**, Summe **0,00 €**, darunter **„Alles bezahlt.“** Keine Namen mehr. | |
| 264 | **Ohne Zutun wieder da** | Eine Rechnung wieder auf **gestellt** setzen → das Widget zeigt sie **von selbst**: die Zahl steht auf 1, der **Name des Kunden** darunter. Du musst nichts antippen und nichts auffrischen. | |
| 265 | **Drei Namen, der jüngste zuerst** | Drei Rechnungen an **drei verschiedene** Kunden offen lassen → **drei Namen**, der mit der **jüngsten** Rechnung zuerst. Mehr als drei werden nicht gezeigt — die Zahl oben zählt aber alle. Bei **einem** Kunden **zwei** offene Rechnungen: sein Name steht **einmal** da, die Zahl oben zählt **beide**. | |
| 266 | **Unbekannter Kunde** | Eine Rechnung ohne gültigen Kunden ansehen → in der Zeile steht **„Unbekannter Kunde“** — nicht die Kennung und nicht leer. | |
| 267 | **Die Schnellknöpfe** | Unten bis zu vier Knöpfe, je **Kundenname** und darunter z.B. **„12 × Sommerblüte 500 g“**. **Je Kunde höchstens einer** — vier Knöpfe für denselben Kunden wären drei verschenkt. | |
| 268 | **Ein Knopf legt nichts an** | Einen Schnellknopf **antippen** → BeeBrain öffnet die **Schnellrechnung**, der **Kunde steht schon** und beim Posten steht die **Menge** aus dem Knopf. **Es ist noch keine Rechnung angelegt** — in der Rechnungsliste steht nichts Neues, bis du unten anlegst. | |
| 269 | **Der Tipp wird nicht verbraucht** | In der Schnellrechnung **zurück** gehen, ohne anzulegen → nichts ist entstanden. Den Knopf noch einmal antippen → sie geht wieder vorbelegt auf. | |
| 270 | **Wirklich anlegen** | Rechnung aus dem Knopf anlegen, zurück zum Startbildschirm: Steht sie auf „gestellt“, zählt das Widget sie mit und nennt den Kunden. Bar bezahlt → sie zählt **nicht** mit. Eine offene Rechnung **löschen** → das Widget zählt sie **nicht mehr** mit, ohne dass du es anfasst. | |
| 271 | **Die Fläche oben** | Das Widget antippen, aber **nicht** auf einem Knopf → BeeBrain öffnet normal auf dem Start-Bildschirm. Keine Schnellrechnung. | |
| 272 | **Alles ist zu sehen** | Mit drei offenen Rechnungen und vier Knöpfen: In der Größe, in der das Widget gelandet ist, müssen **Zahl, Summe, Entwurfszeile, drei Namen und vier Knöpfe** zu sehen sein. Steht etwas halb da oder fehlt eine Zeile, zieh es an den Rändern **größer** und schreib mir, bei welcher Größe es passte. | |
| 273 | **Neustart** | Handy **neu starten** → das Widget zeigt dieselben Zahlen wie vorher; sie liegen auf dem Gerät, nicht im Arbeitsspeicher. | |
| 274 | **Dieselben Zahlen in der App** | Mehr → **Start-Bildschirm**, Abschnitt **Offene Rechnungen**: Dieselben Zahlen wie im Widget. Weichen sie ab, schreib mir beide. | |

### Die Barkasse

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 275 | **Einnahme eintragen** | Reiter Stats → **Einnahme eintragen**: Betrag, woher (Markt, Hofverkauf, PayPal), Notiz. Trag für **zwei Monate je zwei** Einnahmen ein. | |
| 276 | **Die Monatsübersicht** | Unter „Zusammen“: Die Monatsübersicht zeigt Rechnungen **und** Kasse, und die beiden Monate trennen richtig. | |

## August / September — Einfüttern

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 277 | **Der Gang „Einwintern“** | Saison-Liste ab August: **„Einwintern“** (Einfütterung + Wintervorbereitung) mit seiner Packliste. Vor August ist er nicht zu finden. | |
| 278 | **Einfütterung** | Maßnahme → Art **„Fütterung“** → Menge `15`, Einheit kg → abbuchen lassen. Prüf im Lager, dass der Futtersirup fehlt. | |
| 279 | **Futterausbeute** | Mehr → **Futterausbeute** (unter Zielgewicht): Feld **„Futterausbeute in kg Gewicht je kg Futter“** mit Beispiel `0,75`. Trag `0,5` ein → der Hinweis sagt **„Gelesen wird 0,5 — für 10 kg Gewicht sind das 20 kg Futter.“** Speichern. | |
| 280 | **Die Grenzen** | `2` eintragen → **„Daraus lässt sich keine Ausbeute lesen – erlaubt sind 0,1 bis 1.“** Dasselbe bei Buchstaben. Leeren → **„Leer heißt: Im Futterbedarf steht nur das fehlende Stockgewicht in kg, keine Futtermenge – die wird nicht geraten.“** Danach wieder `0,5`. | |
| 281 | **Futterbedarf** | Mehr → Lager → oben das **Rechner-Symbol** (oder Mehr → **„Futter und Einkauf“**) → zwei Reiter: **„Futterbedarf“** und **„Einkaufsliste“**. Im Futterbedarf oben drei Zahlen: **Völker**, **brauchen Futter**, **am Ziel**; darunter **„Es fehlen 〈x〉 kg Gewicht“** und in Pfirsich **„Dafür etwa 〈doppelt so viel〉 kg Futter“**. | |
| 282 | **Ohne Ausbeute keine Kilo-Zahl** | Die Futterausbeute noch einmal leeren → statt der Futtermenge steht ein grauer Kasten: **„Wieviel Futter das ist, steht erst da, wenn in den Einstellungen unter „Futterausbeute“ eingetragen ist, wieviel Gewicht ein Kilo deines Futters bringt.“** Keine erfundene Kilo-Zahl. Danach wieder `0,5`. | |
| 283 | **Die Völkerliste** | Nach **Stand** gruppiert, je Stand „Zusammen 〈x〉 kg“. Je Volk der Name, **„Zuletzt 〈x〉 kg am 〈Datum〉 · Ziel 〈y〉 kg · 〈z〉 kg fehlen“** und rechts die fehlenden Kilo. Völker **ohne Stand** stehen **am Ende** unter „Ohne Stand“. | |
| 284 | **Füttern ändert die Zahl nicht** | Am Volk nach der Wiegung füttern (Maßnahme „Fütterung“, `10` kg) und zurück → an der Volkszeile eine **grüne** Zeile **„seit dem Wiegen 10 kg gegeben“**. Die fehlenden Kilo bleiben **unverändert** — ein Kilo Sirup ist kein Kilo Stockgewicht, das sagt nur die Waage. Nach dem Füttern also noch einmal wiegen. | |
| 285 | **Ohne Zahl** | Ganz unten der Abschnitt **„Ohne Zahl (n)“** mit dem Grund: **„noch nicht gewogen“** bzw. **„kein Zielgewicht“** — bei beidem mit „ · “ verbunden. Antippen führt ans Volk; zurück sind die Zahlen **neu gerechnet**. | |

## Oktober / November — Wintervorbereitung und Inventur

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 286 | **Wintervorbereitung** | Saison-Liste → **„Wintervorbereitung“** → Packliste (Mäusegitter, Spanngurt je Volk) → je Volk eine Maßnahme „Sonstiges“ mit Notiz. | |
| 287 | **Wiegen** | Am Volk → Maßnahme → Art **„Wiegen“** → Gewicht eintragen. Mach das an allen Völkern, **eines absichtlich ohne**. | |
| 288 | **Stockgewicht in der Auswertung** | Reiter Stats → **Stockgewicht**: je Volk am Jahresende, wer **am Ziel** ist und wer **darunter** (Ziel aus Nr. 35), und welche Völker **nicht gewogen** wurden — das Volk aus Nr. 287 muss dort stehen. | |
| 289 | **Ein Volk geht ein** | Setz das MiniPlus 2 auf **„eingegangen“** und eines der Wirtschaftsvölker auf **„abgegeben“**. Völker → Chip **aktiv**: jetzt **zehn**. Chip **alle**: weiterhin **zwölf**. Die beiden stehen unter ihren eigenen Chips. | |
| 290 | **Abgegebene zählen nicht mit** | Im Futterbedarf und in der Packliste des nächsten Gangs tauchen die beiden **nicht** mehr auf. Beim **Ableger bilden** stehen sie **nicht** in der Liste „Volk dazu“. | |
| 291 | **Am Bienenstand nachsehen** | Mehr → **Bienenstände** → **Zuhause** → **Am Stand**: Adresse und Koordinaten (mit „In der Karte öffnen“ und „Kopieren“), wem das Land gehört, die Absprache, die Notiz, was hier gerade blüht, und wer hier steht — je Aufstellungsort mit den Nummern, den **Lücken** dazwischen und doppelten Nummern in **rot**. | |
| 292 | **Ein Volk umsetzen** | Ein Volk vom **Heidkamp** nach **Zuhause / Reihe 1** umsetzen (Volk → Standort ändern → speichern): Sein **Name** ändert sich sofort (aus „1 WS Heidkamp“ wird „1 WS Zuhause“). Die **Nummer bleibt** die alte — ist sie dort schon vergeben, steht sie **rot**; umnummerieren musst du von Hand. **Setz es danach zurück zum Heidkamp** — Nr. 293 braucht dort ein Volk. | |
| 293 | **Einen Stand löschen, auf dem Völker stehen** | Mehr → Bienenstände → **Heidkamp** löschen, solange noch ein Volk darauf steht → **geht nicht**, mit dem Satz, dass noch etwas darauf steht. Kein Volk verliert seinen Stand. | |
| 294 | **Erst leer, dann weg** | Die Völker wegnehmen (umsetzen oder abgeben), dann löschen → jetzt geht es, und der Name ist auch aus der Auswahl verschwunden. **Leg den Heidkamp danach wieder an** — Jahr 2 braucht ihn. | |
| 295 | **Reparaturbedürftig** | Mehr → Lager → Posten **„Beuten“** öffnen → Abschnitt **„Reparaturbedürftig“** unter den Orten, darin **„Alles in Ordnung.“** und ein Knopf **„Schaden melden“**. | |
| 296 | **Schaden melden** | **„Schaden melden“** → ein Fenster: Menge (steht auf `1`), **„Was ist kaputt?“** mit blassem Beispiel „Boden morsch“, **„Wo?“** (nur wenn der Posten Orte hat) und Notiz. Menge `3`, „Boden morsch“, Ort wählen, melden → oben rot **„3 Stk nicht einsatzbereit — 7 Stk nutzbar“**, darunter **„3 Stk · Boden morsch“** mit **„Heute gemeldet“** und dem Ort, dazu ein Haken- und ein Papierkorb-Symbol. | |
| 297 | **Mehr als da ist** | `20` melden wollen → rot am Mengenfeld **„Mehr als da ist: Bestand 10 Stk, davon schon 3 Stk gemeldet.“** Und „Was ist kaputt?“ leer lassen → rot **„Was ist kaputt?“** — ohne Schaden geht keine Meldung durch. | |
| 298 | **In der Liste** | Zurück ins Lager: An der Zeile „Beuten“ eine **rote Zeile „3 Stk in Reparatur · 7 Stk nutzbar“**. Oben in der Filterleiste ein roter Chip **„Reparatur (1)“** — antippen → nur Posten mit offenen Schäden; noch einmal → alle wieder da. | |
| 299 | **Der Mindestbestand rechnet mit dem Nutzbaren** | Der Mindestbestand war `8`, nutzbar sind `7` → der Posten steht **unter Mindestbestand** (rot, „es fehlen 1 Stk“), obwohl 10 im Regal liegen. Genau so soll es sein: 3 davon sind kaputt. | |
| 300 | **Geflickt bucht nichts** | Am Posten den **Haken** am Schaden antippen → Fenster „Erledigt“: **„Was ist mit 3 Stk „Boden morsch“ passiert?“** mit **„Ausgemustert“** (rot) und **„Geflickt“** (grün). **„Geflickt“** → „✓ Als geflickt abgehakt“, der Abschnitt zeigt wieder „Alles in Ordnung.“ und darunter **„1 Schaden erledigt“**. Der **Bestand bleibt 10**. | |
| 301 | **Ausgemustert bucht ab** | Noch einen Schaden melden (`2`, „Deckel verzogen“) und diesmal **„Ausgemustert“** → „✓ Ausgemustert und abgebucht“. Der **Bestand sinkt auf 8**, und in den Buchungen steht ein Abgang mit Grund **Schwund** und der Notiz **„Ausgemustert: Deckel verzogen“**. | |
| 302 | **Der Papierkorb ist nicht der Haken** | Einen Schaden melden und den **Papierkorb** antippen → **„Die Meldung verschwindet ganz — für ein geflicktes Teil ist der Haken richtig, nicht das Löschen.“** Nach dem Löschen ist die Zeile weg und der Bestand **unverändert**. | |
| 303 | **Inventur** | Mehr → Lager → an einem Posten **Inventur**: gezählten Bestand eintragen → die App bucht die **Differenz**. Die Buchung muss sich zurücknehmen lassen. | |
| 304 | **Buchungsgründe** | Mehr → Verzeichnisse → **Buchungsgründe**: umbenennen, umsortieren, eigener Eintrag, ausblenden, auf Werk zurücksetzen. | |
| 305 | **Umlagern** | Einen Posten von „Keller Regal“ an einen anderen Ort umlagern → beide Orte müssen danach stimmen. Ein Posten darf an **mehreren** Orten liegen. | |
| 306 | **Am Ort nachsehen** | Mehr → Orte → „Keller Regal“ → **Am Ort**: welche Eimer hier stehen, welches Material hier liegt, welche Völker hier sind — alles gerechnet aus den Buchungen. Mit Etikett zum Drucken. | |
| 307 | **Handlung ausführen** | Mehr → **Buchungsregeln** ansehen: welche Posten abgehen, welche entstehen, Menge je Stück, je Glasgröße getrennt. Dann Mehr → **Handlung ausführen** → Wachs einschmelzen oder Kerzen ziehen: Stückzahl, Größe, Sorte → gebucht wird, was die Regel vorgibt. | |
| 308 | **Die Handlungen sind deine Liste** | Mehr → Verzeichnisse → **Handlungen am Lager** und **Lager-Kategorien**: dasselbe wie bei den anderen Verzeichnissen. | |

## Dezember / Januar — Restentmilbung und Jahresabschluss

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 309 | **Restentmilbung** | Saison-Liste → **„Restentmilbung“** (brutfreie Zeit, **nur einmal je Winter**) → Packliste (Oxalsäure 50 ml je Volk) → je Volk eine Maßnahme „Varroabehandlung“ → abbuchen lassen. Sie steht **einzeln**, nicht in einem Gang — sie fällt mit keiner anderen Arbeit zusammen. | |
| 310 | **Die Auswertung im Ganzen** | Reiter Stats von oben nach unten: **Zusammen** (Rechnungen und Kasse, Monate), **Honig**, **Stockgewicht**, **Ausgaben**. Die Jahresliste oben muss alle Jahre zeigen, in denen etwas passiert ist. | |
| 311 | **Honig je Sorte** | Im Abschnitt **Honig**: **Rapshonig** und **Sommerblüte** stehen **getrennt** da — je Sorte abgefüllt und im Eimer, dazu der Zukauf in Euro **und je kg**, der Durchschnitt und die Top-Kunden. | |
| 312 | **Ausgaben** | Im Abschnitt **Ausgaben**: Einkäufe des Jahres, je Lieferant, Vorsteuer, noch offen. Dazu **zwei** Honig-Zeilen: **„darin Honigzukauf: …“** für den Honig an einer Lieferung (er steckt schon in der Summe) und **„dazu Honigzukauf: …“** für Eimer ohne Lieferung (der kommt obendrauf). Nach Nr. 104 hängt ein Teil an keiner Lieferung mehr — prüf, dass beide Zeilen stimmen. | |
| 313 | **Wie oft eine Rechnung kommt** | Unter „Rechnungen“ die Karte **„Wie oft eine Rechnung kommt“**: Mit weniger als drei Rechnungen in zwölf Monaten steht dort der Satz, dass es **drei Rechnungen über mindestens einen Monat** braucht — keine erfundene Zahl. Mit genug Rechnungen: **„Rechnungen 3“**, **„etwa alle N Tage eine“** und **„je Rechnung 〈Betrag〉“**. Rechne einmal selbst nach: N ist der Abstand erste bis letzte geteilt durch zwei. | |
| 314 | **Die nächsten zwölf Monate** | Darunter der zweite Teil: Ohne voriges Jahr in der App steht dort, dass **ein Vorjahr fehlt**. (Mit Vorjahr prüfst du das in Nr. 329.) | |
| 315 | **Einkaufsliste fürs nächste Jahr** | Mehr → **Futter und Einkauf** → Reiter **Einkaufsliste**: Oben der Satz, auf dem alles beruht: **„Aus 〈Jahr〉 · 10 Völker heute · geplant 〈n〉“**, darunter zwei Felder: **„Verbrauch aus“** (Jahr) und **„Völker geplant“**. | |
| 316 | **Die Posten** | Je Posten: der Name, darunter klein **„18 kg · 1,5 kg je Volk“** (Verbrauch des Jahres und je Volk), darunter **„Brauchen 24 kg · 6 kg da · 18 kg kaufen“**. Rechts die Kaufmenge und, wenn ein Preis hinterlegt ist, der Betrag. | |
| 317 | **Was reicht** | Bei einem Posten, der reicht, steht grün **„reicht“** und rechts keine Menge. Zu kaufende Posten stehen **oben**, darin das Teuerste zuerst. | |
| 318 | **Kaputtes rechnet nicht mit** | Melde am Posten „Beuten“ noch einen Schaden (2 Stk) und lass ihn offen: In der Zeile steht zusätzlich **„〈x〉 in Reparatur“**, und die Kaufmenge rechnet **ohne** das Kaputte. | |
| 319 | **Geplante Völker** | **„Völker geplant“** auf `14` setzen und Eingabe abschließen → die ganze Liste rechnet neu. `0` oder Buchstaben werden **nicht** übernommen (eine Liste für null Völker wäre überall 0). | |
| 320 | **Das Basisjahr** | **„Verbrauch aus“** auf ein anderes Jahr stellen → die Liste rechnet aus dem Verbrauch dieses Jahres. Angeboten werden nur Jahre, in denen **wirklich** etwas verbraucht wurde. | |
| 321 | **Die Summe** | Über der Liste **„〈n〉 Posten nachkaufen“** und darunter **„Zusammen 〈Betrag〉“**. Hat ein zu kaufender Posten **keinen Preis**, steht dahinter **„〈n〉 davon ohne Preis — nicht darin enthalten“**. Keine Summe, die stillschweigend die Hälfte auslässt. | |
| 322 | **Verkauftes steht nicht drauf** | Die Gläser, die du über Rechnungen verkauft hast (Grund **Verkauf**), erscheinen **nicht** auf der Einkaufsliste. Gezählt wird nur, was an die Völker geht: Verbrauch, Eigenbedarf, Schwund. | |
| 323 | **Eine Postenzeile antippen** | Der Lagerposten öffnet sich. Zurück → die Liste ist neu gerechnet. | |
| 324 | **Offene Posten und Nachlegen** | Start-Bildschirm: **Offene Rechnungen, Bestellungen, Angebote** — Status mit einem Tipp weiterschalten. Außerdem **Nachlegen** und **Unter Mindestbestand** (dafür einen Posten unter den Mindestbestand buchen). | |
| 325 | **Fehlerberichte** | Mehr → Fehlerberichte: abgelegte Berichte kopieren, per Mail schicken, löschen. Erscheint am Start-Bildschirm **„Beim Lesen schiefgegangen“**, muss dort stehen, **welche Daten** es waren. | |

---

# Teil C — Das zweite Jahr

Manches steht erst da, wenn es ein Vorjahr gibt: der Vergleich beim
Stockgewicht, die Prognose, die Einkaufsliste aus echtem Verbrauch, und der
Blühkalender, der über die Jahre mittelt. Dafür brauchst du nicht noch
einmal alles zu tippen — **stell am Handy das Datum auf den 15. März des
nächsten Jahres** (Android → Einstellungen → System → Datum und Uhrzeit,
„Automatisch“ aus) und geh diese Liste durch. Danach zurückstellen.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 326 | **Die Saison fängt von vorn an** | Saison-Liste → der Gang **„Frühjahrsvorbereitung“** steht wieder **offen** da, mit **„0 von 40 Handgriffen“** (10 Völker × 4 Arbeiten). Auch die **eigenen Schritte** aus Nr. 74 stehen wieder **offen** — ein Haken gilt für eine Saison, und „Beuten desinfizieren“ macht man jedes Jahr neu. | |
| 327 | **Der Stichtag ist noch da** | Der Stichtag aus Nr. 72 steht weiter am Gang (15. März), jetzt mit **„heute“** oder „in N Tagen“ fürs neue Jahr. Eine Meldung kommt weiterhin **nicht** — das steht auch so dabei. | |
| 328 | **Vorjahresvergleich beim Stockgewicht** | Reiter Stats → **Stockgewicht**: Jetzt erscheint der **Vergleich zum Vorjahr** — je Volk, was es im letzten Jahr wog und was jetzt. Völker, die es im Vorjahr noch nicht gab (die Ableger), dürfen dort **keine** Vorjahreszahl haben. | |
| 329 | **Die nächsten zwölf Monate** | Stats → Rechnungen → **„Die nächsten zwölf Monate“**: Jetzt stehen **„zu erwarten N Rechnungen“**, **„zusammen 〈Betrag〉“**, der Hinweis **„für X von 12 Monaten“** und die nächsten drei Monate einzeln. Die Prognose rechnet **nur mit Rechnungen** — Bestellungen und Barkasse zählt sie nicht mit. | |
| 330 | **Die Einkaufsliste aus echtem Verbrauch** | Mehr → Futter und Einkauf → Einkaufsliste → **„Verbrauch aus“** auf das **Vorjahr** stellen: Jetzt steht echter Verbrauch da (Mittelwände, Futtersirup, Ameisensäure, Oxalsäure), je Posten **„〈Menge〉 · 〈Menge〉 je Volk“**. **Kein Mittelwert über mehrere Jahre** — ein Jahr ist die Grundlage, du wählst welches. | |
| 331 | **Die Völkerzahl, mit der gerechnet wird** | Über der Liste steht **„〈n〉 Völker heute“**. Mit wie vielen Völkern das Basisjahr lief, steht nirgends — darum steht die Zahl, mit der gerechnet wird, oben dran. | |
| 332 | **Der Blühkalender mittelt über die Jahre** | Mehr → Blühkalender → **Winterraps** → **Gesehen** → **blüht an**, ein Datum **im neuen Jahr** (z.B. 4. Mai) → jetzt steht **„Beginn aus 3 Beobachtungen“** mit der Streuung, und der Balken rückt. So berichtigt sich der Kalender über die Jahre selbst — **Wetter und Vorjahresvergleich kennt er nicht**, er mittelt nur deine Tage, und ein milder und ein kalter Frühling mitteln sich gegenseitig weg. | |
| 333 | **Die Rechnungsnummer im neuen Jahr** | Eine Rechnung anlegen → die Nummer trägt die **neue Jahreszahl** und zählt wieder bei `001` an (wenn dein Format `{JAHR}` und `{NR}` enthält). | |
| 334 | **Die Jahresliste** | Stats → die Jahresliste oben zeigt jetzt **beide** Jahre. Auf das Vorjahr stellen → alle Abschnitte zeigen die Zahlen von damals, und das neue Jahr steht leer bzw. am Anfang da. | |
| 335 | **Ein zweiter Ablegerjahrgang** | Im Mai des zweiten Jahres noch einen Ableger bilden, diesmal aus einem Volk, das selbst ein **Ableger** aus Jahr 1 ist: Unter seiner Abstammung steht sein eigener Spender nach oben und der neue Ableger nach unten — zwei Stufen, beide lesbar. | |
| 336 | **Alte Ableger bleiben lesbar** | Ein Ableger, den du gebildet hattest, **bevor es die Ablegerarten gab** (falls du solche Daten noch hast): Unter Abstammung steht weiter „aus 〈Volk〉“ wie bisher. Die App trägt **keine Art nach** und erfindet keine Spenderliste — nachtragen hieße raten. | |

---

# Teil D — Zum Schluss

Zwei Dinge, die den Durchgang beenden. **Mach sie wirklich zuletzt** — die
Sicherung wirft alles weg, was du bis hierher eingetragen hast.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 337 | **Noch einmal sichern** | Mehr → Sichern: eine zweite Datei schreiben, diesmal mit dem vollen Durchgang. Die brauchst du, falls beim Zurücklesen etwas fehlt — dann kannst du vergleichen. | |
| 338 | **Alles löschen räumt deine Daten weg** | Mehr → **Alles löschen** → danach: Lager, Futterbedarf und Einkaufsliste stehen leer da, **mit dem Satz** „Noch kein Verbrauch“ bzw. „Noch keine Völker“, nicht mit einer leeren Seite. Die **eigenen Schritte** am Saisongang sind weg (sie gehören zu deinen Daten), die **Gänge selbst** stehen wieder da. Der **Mahnverlauf** ist weg: Rechnung neu anlegen, überfällig machen → „noch nichts verschickt“. Der Stichtag ist weg. **Hol jetzt Nr. 213 und Nr. 229 nach** — beide brauchen eine leere App. | |
| 339 | **Zurücklesen** | Mehr → Zurücklesen → die Datei aus Nr. 337: Es muss **vorher fragen**, dass der Bestand ersetzt wird. Danach ist alles wieder da — Völker, Stände, Rechnungen, Eimer, und der **Blühkalender** mit Zeiträumen **und** Beobachtungen. Das ist die Probe, dass die Sicherung trägt. | |
| 340 | **Die Sicherung aus Teil A** | Dann noch einmal zurücklesen, diesmal die Datei aus **Nr. 36**: Die App steht wieder im Stand von Teil A — leer bis auf den eingerichteten Betrieb. So fängt der nächste Durchgang an. | |
| 341 | **Schrift zurückstellen** | Android → Einstellungen → Anzeige → Schriftgröße zurück auf normal. Sonst prüfst du den nächsten Build wieder mit großer Schrift. | |

---

## Was die App (noch) nicht kann

Damit du am Gerät nicht danach suchst:

* **Ablegerbildung und Königinnenzucht stehen nicht im Bienenjahr.** Die
  Saison-Liste kennt elf Aufgaben (Auswinterung, Wabentausch, Schiede
  setzen, Drohnenrahmen ausschneiden, Honigraum, Schwarmkontrolle,
  Honigernte, Varroa Sommer, Einfütterung, Wintervorbereitung,
  Restentmilbung) — Ableger und Zucht gehen über das Volk.
* **Drei Gänge.** Frühjahrsvorbereitung (März–Mai), Abräumen und behandeln
  (Juni–September), Einwintern (August–November). Drohnenrahmen,
  Schwarmkontrolle und Restentmilbung stehen einzeln — sie fallen nicht mit
  einer anderen Arbeit zusammen.
* **Aus der Ablegerart rechnet die App nichts.** Sie schreibt nicht vor, wie
  viele Völker ein Sammelbrutableger braucht, und prüft nicht, ob die
  Wabenzahlen zusammenpassen. Zu einem schon gebildeten Ableger lassen sich
  **nachträglich keine** Spendervölker dazunehmen; eine von Hand
  eingetragene Maßnahme am weiteren Spender taucht **nicht** in der
  Herkunftsliste des Ablegers auf.
* **Beim Ableger bilden wandert die Nummer nicht mit.** Setzt du ihn auf
  einen anderen Stand, bekommt er dort die nächste freie Nummer — ziehst du
  ihn **später** um, bleibt seine alte Nummer stehen, bis du sie änderst.
* **Die App weiß nicht, wie viele Plätze ein Aufstellungsort hat.** „Frei:
  3“ meint nur die **Lücken zwischen** den vergebenen Nummern; hinter der
  höchsten kann noch Platz sein oder auch nicht. Schreib die Zahl in die
  Notiz am Stand.
* **Zum Stichtag kommt keine Meldung.** Er steht in der App, erinnert aber
  nicht. Android-Meldungen gibt es nur für den **Wärmeschrank** (über den
  Stecker) und für **Zahlungen** — und die Zahlungsmeldung kommt nur, wenn
  die App zwischendurch einmal offen war.
* **Keine Zuchtserie.** Jeder Schritt an der Königin steht am Volk, an dem
  er passiert ist. „Zehn Zellen aus Volk 3“ gibt es als eigene Liste nicht.
* **Kein Kalender.** „Jetzt im Bienenjahr“ geht nach Monat, nicht nach
  Termin. Einen Termin für den 12. Mai kann man nicht setzen.
* **Diktieren gibt es nur an Freitextfeldern.** Zehn Stellen, alle unter dem
  Feld mit einem Knopf „Diktieren“ — Zahlen, Auswahllisten und Datumsfelder
  bleiben zum Tippen. Mitgeschrieben wird nicht, während du sprichst, und
  die Sprache ist fest Deutsch.
* **Der Blühkalender bringt keine Pflanzen mit** und meldet nichts aufs
  Handy. Ein Zeitraum je Pflanze und Stand; zwei Rapsfelder am selben Stand
  mit zwei Blühzeiten gehen nicht, dann nimm zwei Namen. Eine Beobachtung
  ohne Stand gibt es nicht.
* **Keine Verbindung vom Kalender zum Honig.** Welche Tracht in welchem
  Eimer steckt, schließt die App nicht aus dem Kalender. Die Sorte trägst du
  am Eimer selbst ein.
* **Die Schnellrechnung kann nur Rechnungen** — keine Angebote, keine
  Bestellungen, keinen Posten von Hand, keine Menge zum Eintippen, keinen
  Rabatt und keinen freien Preis. Der Beleg wird dort nicht verschickt und
  nicht gedruckt; dafür ist der Editor da, über „Öffnen“. Eine halb
  getippte Schnellrechnung wird nicht gemerkt.
* **Die Widget-Knöpfe lassen sich nicht selbst festlegen**, und ein Knopf
  legt nichts an und schickt nichts — er öffnet die Schnellrechnung
  vorbelegt. Keine Völker, kein Lager, kein Wetter im Widget, kein Widget
  für die Saisonarbeiten, kein iOS.
* **Keine Mahngebühr, keine Verzugszinsen, keine Teilzahlung.** Eine
  Rechnung ist offen oder bezahlt; „500 € von 800 € sind da“ lässt sich
  nicht eintragen. Nach der 2. Mahnung ist Schluss.
* **Die Kartons gehen über „Rechnung daraus machen“ nicht mit ab.** Nur
  über „ohne Rechnung erledigt“ und „wartet auf Barzahlung“.
* **Eine Absenderanschrift hat kein eigenes Logo**, keine eigene
  Telefonnummer und keine eigene Steuernummer — nur Name und Anschrift
  werden ersetzt. Der Barhaken sitzt an der Rechnung, nicht an einem Datum.
* **Eine Zeile zugekauften Honigs lässt sich nach dem Speichern nicht mehr
  ändern** — die Eimer sind entstanden und werden im Honiglager geändert,
  einzeln. Zugekaufter Honig hat keine eigene Warengruppe im Lager.
* **Der Futterbedarf zieht Fütterungen nicht ab.** Er zeigt sie daneben an;
  wieviel von einem Kilo Sirup als Gewicht ankommt, weiß nur die Waage.
* **Reparaturen haben keinen Termin und keine Erinnerung**, und der
  **Lagerwert zählt Kaputtes mit** — eine Beute mit Loch ist nach dem
  Flicken wieder eine Beute.
* **Die Haken an der Packliste werden nicht gespeichert**, es gibt keinen
  Zettel zum Ausdrucken und kein Teilen der Packliste. Die eigenen Schritte
  haben kein Material und lassen sich nicht in der Reihenfolge ziehen.
* **Kein Auslesen von Bestellungen aus WhatsApp oder Mail** — alles
  offline, alles von Hand.
* **Der Download ist 72 MB** und lässt sich nicht fortsetzen, wenn er
  abbricht. Lad ihn über WLAN. Ein kleineres Paket gibt es nicht; es kommt
  erst wieder, wenn die Zeile **Gerät** aus Nr. 6 belegt, dass dein Handy
  ohne die 32-Bit-Teile auskommt — und dann als einziges.
