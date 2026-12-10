# BeeBrain am Gerät prüfen

Stand: Build 67 · 10. Dezember 2026

**Dieses Blatt geht von null durch ein ganzes Bienenjahr.** Du fängst mit
einer leeren App an, richtest den Betrieb ein, legst Völker an — von jeder
Art mindestens eines — und gehst dann das Jahr durch: Auswinterung,
Wabentausch, Honigraum, Schwarmkontrolle, Ableger bilden, Königinnen
ziehen, Schwärme fangen, ernten, behandeln, einfüttern, einwintern.

**Das Geschäft läuft mit**, an der Stelle im Jahr, wo es anfällt: Honig
zukaufen im Frühjahr, Material bestellen vor der Ernte, Rechnungen nach dem
Markt, die Barkasse am Monatsende, Briefe und Angebote dazwischen. Es steht
nicht hinten als Anhang, weil es im Jahr auch nicht hinten passiert.

Wer von oben nach unten durchgeht, hat am Ende einmal alles angefasst — und
jeder Schritt hat die Daten, die der nächste braucht.

Die rechte Spalte ist für dich: ein Haken, wenn es stimmt, sonst in zwei
Worten, was anders soll. Was da steht, wird zum nächsten Build.

**Mach das in der Test-App** (eigenes Symbol „BeeBrain Test"). Sie hat in
„Mehr" ganz oben einen Knopf, der alles löscht — du kannst also mit
erfundenen Völkern und Rechnungen arbeiten und danach aufräumen, ohne an
deine echten Daten zu kommen.

**Stell die Schrift einmal groß** und lass sie es die ganze Prüfung über:
Android → Einstellungen → Anzeige → Schriftgröße auf die größte Stufe
(findest du dort nur drei Stufen, geh über Bedienungshilfen → Anzeige →
Schriftgröße). Dann prüfst du beim Durchgehen die große Schrift mit, ohne
einen zweiten Durchlauf. Am Ende zurückstellen.

---

## Ganz neu (Build 67) — Ableger mit Spur, Schwarm, Königin mit Schritten

Bis Build 66 war ein Ableger ein Volk wie jedes andere: Du hast es von Hand
angelegt, und woher es kam, stand höchstens in der Notiz. Jetzt zeigt die
App die **Abstammung** — nach oben das Muttervolk, nach unten, was daraus
geworden ist. Dazu zwei Dinge, die vorher nur in der Notiz standen: **wie
viele Waben** aus dem Muttervolk gegangen sind, und **welcher Schritt** an
der Königin dran war.

Prüf das zuerst — es ist das, was sich geändert hat. Die Nummern 1–11
brauchen zwei Völker; leg sie notfalls schnell über Völker → „Neues Volk"
an (Teil 2 macht es gründlich).

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Beim ersten Volk kein leeres Dropdown** | Lösch alles (Mehr → ganz oben) → Völker → Neues Volk → Abschnitt **Abstammung**: Dort darf **kein** Auswahlfeld stehen, sondern der Satz „Das erste Volk hat kein Muttervolk…". Ein Knopf, der nichts anbietet, wäre ein falsches Versprechen. | |
| 2 | **Gebildet aus: die Auswahl** | Zweites Volk anlegen und speichern → wieder aufmachen → Abstammung → „Gebildet aus" → erster Eintrag muss **„nicht von hier"** sein, danach die anderen Völker. Das Volk selbst darf **nicht** in seiner eigenen Liste stehen. | |
| 3 | **Ableger bilden** | Volk 1 aufmachen → Abstammung → Knopf **„Ableger bilden"** → im Dialog steht die Nummer, die der Ableger bekommt, und dass er an denselben Stand kommt → „Waben aus dem Muttervolk" `3` → Datum stehen lassen → **Bilden**. Die App springt in den neuen Ableger. | |
| 4 | **Der Ableger kam richtig an** | Im neu geöffneten Volk: Art steht auf **„Ableger"**, Standort und Aufstellungsort sind die der Mutter, Nummer ist die aus dem Dialog, und unter Abstammung steht **„aus <Volk 1>"** mit Pfeil nach oben. Königin-Jahrgang und Herkunft müssen **leer** sein — die der Mutter zu übernehmen wäre geraten. | |
| 5 | **Die Schwächung steht am Muttervolk** | Zurück zu Volk 1 → Verlauf: Es muss eine Maßnahme **„Ableger gebildet"** dastehen, in der Zeile **„3 Waben abgegeben"** und die Notiz mit dem Namen des Ablegers. Am **Ableger** darf diese Zeile *nicht* stehen — die Waben sind beim Muttervolk weg, nicht beim Ableger da. | |
| 6 | **Daraus gebildet** | Volk 1 → Abstammung: unter „Daraus gebildet:" steht der Ableger mit Pfeil nach unten und seiner Art. Bilde einen zweiten Ableger → danach muss dort **„Daraus gebildet (2):"** stehen. | |
| 7 | **Antippen führt hin** | In Volk 1 die Zeile „Daraus gebildet" antippen → der Ableger geht auf. Zurück → im Ableger die Zeile „aus <Volk 1>" antippen → Volk 1 geht auf. | |
| 8 | **Kein Kreis** | Im **Ableger** unter „Gebildet aus" nachsehen: Volk 1 steht drin (das ist richtig), aber der Ableger selbst nicht. Dann in **Volk 1** nachsehen: der **Ableger darf dort nicht** zur Auswahl stehen — sonst wären beide gegenseitig ihre Mutter. Bilde einen Ableger **vom Ableger** und prüf in Volk 1, dass auch dieser Enkel nicht auftaucht. | |
| 9 | **Zurück auf „nicht von hier"** | Im Ableger „Gebildet aus" auf **„nicht von hier"** stellen → speichern → wieder aufmachen: Die Abstammungszeile ist weg. (Vorher ging das Wegnehmen gar nicht.) | |
| 10 | **Muttervolk löschen nimmt den Ableger nicht mit** | Volk 1 löschen → der Ableger muss **noch dastehen**, mit derselben Nummer und demselben Stand, nur ohne Abstammung. Ein Ableger ist ein Volk, das am Stand steht — dass seine Mutter weg ist, ist kein Grund, ihn mitzunehmen. | |
| 11 | **Art „Schwarm"** | Neues Volk → Art: Es müssen **vier** Chips stehen — Wirtschaftsvolk, Ableger, **Schwarm**, MiniPlus, in dieser Reihenfolge. Beim eigenen Schwarm zusätzlich unter Abstammung das Volk eintragen, aus dem er kam; beim fremden Schwarm auf „nicht von hier" lassen. | |
| 12 | **Königin: die Schritte** | An einem Volk → Maßnahme → Art **„Königin"** → es erscheint der Abschnitt **„Was ist passiert"** mit acht Chips: Zelle gegeben, geschlüpft, zugesetzt, begattet, gezeichnet, weiselrichtig gesehen, umgeweiselt, weisellos. Einen antippen → er färbt sich. **Nochmal antippen → die Wahl ist wieder weg.** | |
| 13 | **Jahrgang und Herkunft nur beim Zusetzen** | Im selben Abschnitt: Bei **„zugesetzt"** und **„umgeweiselt"** erscheinen darunter die Felder **Jahrgang** und **Herkunft**. Bei „begattet", „gezeichnet" oder „geschlüpft" dürfen sie **nicht** erscheinen — da sitzt dieselbe Königin schon im Volk. | |
| 14 | **Die Rückfrage nach dem Speichern** | Volk mit Königin „Jahrgang 2025" → Maßnahme „Königin" → „zugesetzt" → Jahrgang `2026`, Herkunft „Eigenzucht" → **Speichern**. Es muss fragen: **„Königin am Volk nachziehen?"** — mit dem, was heute dasteht, und dem, was neu dastehen soll. | |
| 15 | **„Nein, so lassen" lässt es so** | Dieselbe Rückfrage mit **„Nein, so lassen"** beenden → am Volk steht weiter **Jahrgang 2025**. Die Maßnahme bleibt trotzdem gespeichert. | |
| 16 | **„Nachziehen" zieht nach** | Noch eine Maßnahme, diesmal **„Nachziehen"** → Meldung „✓ Königin am Volk nachgezogen" → am Volk steht **Jahrgang 2026 · Eigenzucht**. | |
| 17 | **Keine Frage ohne Anlass** | Maßnahme „Königin" → „begattet" → speichern: Es darf **keine** Rückfrage kommen. Ebenso wenn du bei „zugesetzt" Jahrgang und Herkunft leer lässt, und ebenso, wenn genau das schon am Volk steht. | |
| 18 | **Eine alte Maßnahme ändern fragt nicht** | Die Maßnahme aus Nr. 16 wieder aufmachen, Notiz ändern, speichern → **keine** Rückfrage. Wer eine alte Maßnahme berichtigt, will nicht die heutige Königin überschreiben. | |
| 19 | **Waben nur beim Ableger** | Maßnahme → Art **„Ableger gebildet"** → Abschnitt **„Waben"** mit „Waben aus dem Muttervolk". Bei jeder anderen Art darf er **nicht** da sein. Umgekehrt: „Was ist passiert" gibt es nur bei Art „Königin". | |
| 20 | **Die Schritte sind deine Liste** | Mehr → Verzeichnisse → **„Schritte an der Königin"**: alle acht stehen da, lassen sich umbenennen, umsortieren, ausblenden, und du kannst eigene anlegen. Blende „Zelle gegeben" aus → am Maßnahmen-Bildschirm ist der Chip weg. **Aber:** Jahrgang und Herkunft zieht die App nur bei „zugesetzt" und „umgeweiselt" nach, nicht bei einem selbst angelegten Schritt — das hängt daran, was der Schritt bedeutet, nicht wie er heißt. | |
| 21 | **Die Zahlen unten** | Mehr → App-Information: **Build #67**, **Datenbankversion 29**. | |

**Das kann dieser Build noch nicht:** Ablegerbildung und Königinnenzucht
stehen **nicht** in „Jetzt im Bienenjahr" — die Saison-Liste kennt sie noch
nicht, du gehst über das Volk. Eine Zuchtserie („zehn Zellen aus Volk 3")
gibt es nicht; jeder Schritt steht am Volk, an dem er passiert ist. Und
beim Ableger bilden geht die App davon aus, dass er **an denselben Stand**
kommt — steht er woanders, stell den Standort danach im Ableger um.

---

## Noch offen aus Build 66 — große Schrift

Steht hier, bis du es abgehakt hast. Mit der groß gestellten Schrift aus dem
Kopf dieses Blattes prüfst du es beim Durchgehen sowieso mit. Drei Dinge
gingen vorher kaputt, und nach allen drei suchst du überall:

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 22 | **Der Schwebeknopf deckt nichts zu** | In jeder Liste (Völker, Rechnungen, Kunden, Artikel, Briefe, Honiglager, Lager, Einkäufe, Bestellungen, Dateien, Orte) **ganz nach unten** scrollen: Die letzte Zeile muss **lesbar und antippbar** bleiben, nicht unter dem runden Knopf liegen. | |
| 23 | **Keine Überschrift läuft aus dem Bild** | Auf jedem Bildschirm oben und bei jeder Karte mit Symbol: Der Text muss umbrechen, nicht rechts abgeschnitten sein. | |
| 24 | **Chips brechen um** | Filterleisten (Zustand, Status, Art) und die Chip-Reihen in den Formularen: Sie müssen in die nächste Zeile rutschen, nicht gestaucht oder abgeschnitten werden. | |
| 25 | **Codes und Beträge werden kleiner, nicht abgeschnitten** | Eimer-Code (`SO-042`), Rechnungsbeträge, Lagerwert: Sie müssen vollständig dastehen, notfalls etwas kleiner. | |

---

# Teil 1 — Von null anfangen

Das Fundament. Ohne das stehen später die Rechnungen ohne Absender und die
Eimer ohne Ort da.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 26 | **Alles löschen** | Mehr → ganz oben der Knopf, der alles löscht (nur in der Test-App) → bestätigen. Danach: alle Listen leer, Start-Bildschirm ohne Karten. | |
| 27 | **Firmendaten** | Mehr → Firmendaten: Name, Mail, Telefon, Website, Adresse, Steuernummer, Bank, PayPal eintragen → speichern → wieder aufmachen: steht alles noch da? | |
| 28 | **Rechnungsnummern** | Mehr → Rechnungsnummern: Vorlage festlegen → unten muss die **Vorschau der nächsten Nummer** stehen. | |
| 29 | **Orte anlegen** | Mehr → Orte → anlegen: **„Hausstand"** (nur Bienenstand), **„Keller Regal"** (hier liegt was), **„Wärmeschrank"** (hier wird gearbeitet → Wärmeschrank), **„Abfüllplatz"** (hier wird gearbeitet → abfüllen). Je Ort eine Notiz dazu. | |
| 30 | **Jede Auswahl zeigt nur ihre eigenen Orte** | Am Volk darf unter „Standort" **kein** Lagerort („Keller Regal") auftauchen; am Eimer unter „Ort" **kein** Bienenstand. Standort und Aufstellungsort kommen von den Völkern, die Lagerorte sind die Liste „Orte". | |
| 31 | **Ort umbenennen zieht überall mit** | An „Hausstand" den Stift → „Hausstand 1": Der Satz muss **vorher sagen**, was es trifft. Danach: Steht das Volk am neuen Namen? Der Eimer im Keller auch? Ein gedrucktes Schild noch gültig? | |
| 32 | **Löschen ist gesperrt, solange etwas darauf steht** | Im selben Dialog der Mülleimer an einem Ort, an dem ein Volk oder ein Eimer steht → er muss **stehenbleiben** und sagen, wo der Name noch steht. | |
| 33 | **Artikel anlegen** | Reiter Artikel → drei anlegen: „Honig 500 g Glas", „Honig 250 g Glas", „Kerze" — mit Preis, Einheit und MwSt.-Satz. | |
| 34 | **Lagerposten anlegen** | Mehr → Lager → anlegen: ein Glas-Posten mit **Füllgewicht 500 g**, Sorte, Etikett, Verschluss (daran hängt später das Leergut beim Abfüllen), dazu „Mittelwände", „Futtersirup", „Ameisensäure 60 %". Mindestbestand setzen. | |
| 35 | **Bestand auf einen Ort buchen** | Am Glas-Posten → Zugang 200 Stück, Grund, **Ort „Keller Regal"** → der Bestand muss **am Ort** stehen, nicht nur als Gesamtzahl. | |
| 36 | **Kunden anlegen** | Reiter Kunden → zwei anlegen. Die Kundennummer vergibt die App — prüf, dass die zweite weiterzählt. | |
| 37 | **Vorlage wählen** | Reiter Vorlagen → „DIN 5008 Standard" anwenden. Dann einmal **Eigene Vorlage erstellen** aufmachen: Logo, Kopfbild, Farben, Schriftgrößen, Felder auf der Vorschau mit dem Finger verschieben. | |
| 38 | **Zielgewicht je Stockgröße** | Mehr → Völker → Zielgewicht in kg eintragen (z. B. Zander 10er: 35 kg). Das braucht Teil 3 am Jahresende. | |
| 39 | **Sichern** | Mehr → Sichern: eine Datei schreiben und wegschicken. Mach das **jetzt**, wo wenig drinsteht — dann kannst du am Ende das Zurücklesen prüfen, ohne den Durchgang zu verlieren. | |

---

# Teil 2 — Die Völker anlegen

Von jeder Art mindestens eines. Gern mehrere Wirtschaftsvölker — die Liste
und die Saison-Aufgaben zeigen erst mit mehreren, ob sie stimmen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 40 | **Die Nummer zählt je Stand** | Völker → Neues Volk → Standort „Zuhause", Aufstellungsort „Wirtschaftsstand": Im Feld „Nr." steht die nächste freie Nummer **an diesem Stand**. Aufstellungsort wechseln → die Zählung fängt neu bei 1 an. Eine selbst getippte Zahl bleibt stehen. | |
| 41 | **Der Name entsteht** | Ins Feld „Kürzel" `WS` tippen → unter dem Namensfeld steht `Heißt „1 WS Zuhause"`. Ohne Kürzel steht der Aufstellungsort ausgeschrieben da. Das Kürzel gilt für **alle** Völker an diesem Aufstellungsort — prüf es am zweiten Volk dort. | |
| 42 | **Drei Wirtschaftsvölker** | Art „Wirtschaftsvolk", Stockgröße setzen, Königin mit Jahrgang und Herkunft, Standort „Zuhause"/„Wirtschaftsstand". Alle drei speichern. | |
| 43 | **Ein MiniPlus** | Art „MiniPlus", eigener Aufstellungsort („Begattungsstand"). | |
| 44 | **Ein zugekauftes Volk** | Art „Wirtschaftsvolk", Abstammung auf **„nicht von hier"** — so steht ein Zukauf da. | |
| 45 | **Ableger und Schwarm kommen im Jahr** | Ableger in Nr. 59, Schwarm in Nr. 63. Hier nur nachsehen, dass alle vier Art-Chips da sind. | |
| 46 | **QR-Code und Stockkarte** | An einem Volk: QR-Code und Stockkarte als PDF ansehen, Etikett drucken. | |
| 47 | **Aufkleber und Chip** | Mehr → Aufkleber → für ein Volk einen anlegen und drucken. Dann Mehr → Scannen → **NFC-Chip** beschreiben und wieder einlesen: Er muss zum Volk führen. | |
| 48 | **Die Liste filtert** | Völker → Chips alle / aktiv / abgegeben / eingegangen. Setz ein Volk auf „abgegeben" und prüf, dass es aus „aktiv" verschwindet, aber nicht aus „alle". | |

---

# Teil 3 — Das Bienenjahr

Ab hier geht es der Reihe nach durchs Jahr. Das Geschäft steht an der
Stelle, wo es anfällt.

## März / April — Auswinterung und Wabentausch

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 49 | **Jetzt im Bienenjahr** | Start-Bildschirm → Karte „Jetzt im Bienenjahr": Für März/April müssen **Auswinterung** und **Alte Waben austauschen** dastehen, darunter „Als Nächstes" die zwei Folgemonate. Steht gerade ein anderer Monat an, tippe die Aufgabe über die Saison-Liste an. | |
| 50 | **Eine Aufgabe aufmachen** | „Auswinterung" antippen: Es müssen **alle Völker mit ihrem Stand** dastehen, dazu die **Packliste** (Stockmeißel, Smoker, Futterteig 1 kg je Volk, Ersatzwaben 2 Stück je Volk) und **„Das fehlt im Lager"** mit dem Weg dorthin. | |
| 51 | **Durchsicht eintragen** | An einem Volk → Maßnahme → Art **„Durchsicht"** → Brutwaben `4`, besetzte Waben `7`, Sanftmut `4`, Königin gesehen ✓, Schwarmzellen aus, Foto anhängen, Notiz → speichern. Im Verlauf muss die Zeile mit allen Zahlen dastehen. | |
| 52 | **Wabentausch mit Lagerabgang** | Maßnahme → Art **„Wabenerneuerung"** → speichern: Die App muss fragen, ob sie **Mittelwände** abbuchen soll. Ja → im Lager müssen sie fehlen. | |
| 53 | **Honig zukaufen** | Mehr → Honiglager → Eimer anlegen → Herkunft **„Gekauft"**, Imker eintragen, **Gesamtpreis oder €/kg** eintippen — das andere rechnet sich. Danach Reiter Stats → Abschnitt „Honig": Der Zukauf muss in Euro **und je kg** dastehen. | |
| 54 | **Die Lieferung dazu eintragen** | Mehr → Lager → oben der Lastwagen → Lieferant, Rechnungsnummer, Betrag brutto, 19 %, Haken „bezahlt" aus, **Beleg fotografieren**, zwei Zeilen mit Posten, Menge, Preis und Ort → speichern. Dann: Liegt die Ware im Lager? Kam die Frage **„Preis im Lager mitziehen?"**, und steht danach der **Netto**-Preis am Posten? | |
| 55 | **Ein Brief** | Reiter Briefe → neuer Brief an den Honiglieferanten: Empfänger, Zusatzzeile, Betreff, Anrede, Text, Gruß, Faltmarken **aus** → speichern → zurück → wieder aufmachen: Text **und** die Faltmarken-Einstellung müssen dastehen. Dann drucken oder als PDF senden. | |

## April / Mai — Drohnenrahmen und Honigraum

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 56 | **Drohnenrahmen und Honigraum** | Saison-Liste → „Drohnenrahmen einsetzen" und „Honigraum aufsetzen": Packliste prüfen (Drohnenrahmen 1 je Volk; Honigraum-Zarge, Absperrgitter, 10 Rähmchen je Volk). Dann je Volk eine Maßnahme eintragen. | |
| 57 | **Material kommt vor der Ernte** | Mehr → Lager → Lieferung eintragen (wie Nr. 54), diesmal 500 g-Gläser und Kartons. Prüf, dass der Bestand am **Ort** ankommt, den du angibst, und dass die Gläser danach am Start-Bildschirm nicht mehr unter „Unter Mindestbestand" stehen. | |

## Mai / Juni — Schwarmkontrolle, Ableger, Königinnen, Schwärme

Das Herz des Jahres — und das, was Build 67 neu kann.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 58 | **Schwarmkontrolle** | Saison-Liste → „Schwarmkontrolle" (alle 7–9 Tage): Packliste mit Ablegerkasten. Dann an einem Volk Maßnahme → Art **„Schwarmkontrolle"** → **Schwarmzellen ✓** → speichern. Im Verlauf muss „Schwarmzellen" dastehen. | |
| 59 | **Ableger bilden** | Am Volk mit Schwarmzellen → Abstammung → **„Ableger bilden"** → 3 Waben, Datum → Bilden. Das ist Nr. 3–7 des neuen Blocks; wenn du die schon abgehakt hast, nur noch: Steht der Ableger in der Völkerliste, und zählt die Karte oben am Start-Bildschirm ihn unter „Ableger"? | |
| 60 | **Königin ziehen — der ganze Weg** | An dem Ableger die Schritte der Reihe nach als **je eine Maßnahme „Königin"** eintragen, mit Datum ein paar Tage auseinander: **Zelle gegeben** → **geschlüpft** → **begattet** → **gezeichnet** → **weiselrichtig gesehen**. Danach im Verlauf: Alle fünf stehen untereinander, jede mit ihrem Schritt im Text, die neueste oben. So liest du am Stand ab, wie weit die Königin ist. | |
| 61 | **Königin zusetzen und umweiseln** | Am MiniPlus eine Maßnahme „Königin" → **zugesetzt** mit Jahrgang und Herkunft → nachziehen lassen. An einem Wirtschaftsvolk eine → **umgeweiselt** mit neuem Jahrgang → nachziehen lassen. Beide Male muss am Volk danach die **neue** Königin stehen. | |
| 62 | **Weisellos** | An einem Volk Maßnahme „Königin" → **weisellos** → speichern: keine Rückfrage, und am Volk ändert sich die Königin **nicht**. Im Verlauf steht „weisellos" — das ist die Angabe, mit der du wiederkommst. | |
| 63 | **Einen Schwarm einlogieren** | Völker → Neues Volk → Art **„Schwarm"**, Stand eintragen. **Eigener Schwarm:** unter Abstammung das Volk eintragen, aus dem er kam → am Muttervolk muss er dann unter „Daraus gebildet" stehen. **Fremder Schwarm:** auf „nicht von hier" lassen. | |
| 64 | **Ein Angebot schreiben** | Reiter Rechng. → Neu → **Angebot** → Kunde, zwei Positionen aus den Artikeln → Vorschau aufziehen → speichern. Danach: Steht es unter „Angebote"? Lässt es sich vom Start-Bildschirm aus **in eine Rechnung umwandeln**, und gehen Kunde und Positionen mit? | |

## Juni bis August — Honigernte

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 65 | **Ernte eintragen** | Am Volk → Maßnahme → Art **„Honigernte"** → Menge `18`, Einheit kg → speichern. Die App muss fragen, ob sie den Honig **gleich als Eimer anlegen** soll. Ja. | |
| 66 | **Der Eimer** | Im angelegten Eimer: Die App hat den **Code** vergeben (z. B. `SO-042`) — der wird auf den Deckel geschrieben. Sorte, Einwaage oder Gebinde, Wassergehalt, Zustand prüfen und ergänzen. | |
| 67 | **Lagerplatz = Ort + Platznummer** | Am Eimer → Lagerplatz → Ort **„Keller Regal"** aus der Auswahl, Platznummer `1` → oben muss **„Keller Regal · 1"** stehen. Scanner und Ort-Blatt müssen den Eimer unter beidem finden. | |
| 68 | **Code lesen statt tippen** | Honiglager → Code eingeben: alle Wege einmal — **tippen**, **aus dem Kamerabild lesen** (die App erkennt die Handschrift auf dem Deckel), **abfotografieren**. | |
| 69 | **Etiketten drucken** | Honiglager → Etiketten drucken: zehn auf einen Bogen, Code groß im Klartext. | |
| 70 | **Zustand abhaken** | Am Eimer: geschleudert → Melitherm durch → Wärmeschrank ein → aus → zurück in die Kette. Jeder Haken muss sich **zurücknehmen** lassen. Im Verlauf steht jeder Schritt mit Datum. | |
| 71 | **Wärmeschrank** | Eimer hineinstellen: Stunden (erstes Mal, danach als Vorschlag), und was danach geschieht (nichts oder durchs Melitherm). Dann **Start-Bildschirm**: Zeile „Wärmeschrank: 1 Eimer drin, um 14:30 durch", antippen führt ins Honiglager. | |
| 72 | **Maßnahmen im Schrank** | Am Eimer im Schrank: „drehen" oder „tauschen" nach x Stunden, y-mal. Die Erinnerung läuft über den Stecker — siehe Nr. 94. | |
| 73 | **Melitherm** | Einen kandierten Eimer markieren → Melitherm → Takt in Minuten und wie oft → starten. Der Takt **erinnert nur**, er hält den Lauf nicht an. Lauf abbrechen und einmal durchlaufen lassen. | |
| 74 | **Leerer Eimer steht nicht im Schrank** | Einen Eimer im Schrank ganz abfüllen oder leer buchen → die Zeile am Start-Bildschirm ist weg, im Verlauf steht „aus dem Wärmeschrank · Eimer ist leer", und es kommt **keine** Meldung mehr. | |
| 75 | **Abfüllen** | Am Eimer → Abfüllen: Entnahme buchen → die **Gläser gehen ins Lager**, das **Leergut geht ab** (dafür braucht der Posten das Füllgewicht aus Nr. 34). Dann die Abfüllung **rückgängig** machen und prüfen, dass beide Buchungen weg sind. | |
| 76 | **Leere Eimer sind ausgeblendet** | Honiglager: Ein leer gebuchter Eimer darf nicht in der Liste stehen, bis du leere Eimer einschaltest. Der Satz über der Liste muss sagen, dass welche ausgeblendet sind — und wie viele. | |

## Juli bis September — Behandeln, einfüttern, verkaufen

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 77 | **Varroabehandlung** | Saison-Liste → „Varroabehandlung (Sommer)" → Packliste (Ameisensäure 200 ml je Volk, Schwammtuch, Schutzbrille, Bodenschieber). Dann am Volk Maßnahme → Art **„Varroabehandlung"** → Mittel „Ameisensäure 60 %", Menge `200`, Einheit ml → speichern → die App muss fragen, ob sie das Mittel **abbuchen** soll. | |
| 78 | **Einfütterung** | Maßnahme → Art **„Fütterung"** → Menge `15`, Einheit kg → abbuchen lassen. Prüf im Lager, dass der Futtersirup fehlt. | |
| 79 | **Rechnungen schreiben** | Reiter Rechng. → Neu → **Rechnung** → Kunde aus dem Adressbuch, zwei Positionen aus den Artikeln → die **Vorschau läuft mit** → aufziehen → speichern, als Mail senden, teilen, drucken. Die App muss fragen, ob sie die **Gläser gleich abbuchen** soll. | |
| 80 | **Status weiterschalten** | Rechnungen → Chips alle / Entwurf / versandt / bezahlt. Eine Rechnung von Entwurf bis bezahlt durchschalten — auch vom Start-Bildschirm aus. | |
| 81 | **Bestellungen (Kundenwünsche)** | Mehr → Bestellungen → anlegen: Kunde, Zeilen mit Sorte und Gläsern je Größe, Wunschtermin (spätestens), geplanter Liefertermin, Notiz. Dann den Stand durchschalten: geplant → nicht geliefert → ausgeliefert → abgerechnet → erledigt. | |
| 82 | **Versprochen und frei** | Mehr bestellen, als im Lager liegt → am Start-Bildschirm muss **„Mehr versprochen als da"** erscheinen, und an der Bestellung die Warnung „Versprochen und frei". | |
| 83 | **Rechnung aus der Bestellung** | An einer Bestellung → **Rechnung daraus machen**: Kunde und Zeilen gehen mit. An einer anderen → **ohne Rechnung erledigen** (Geld ging in die Hand), einmal **mit** und einmal **ohne** Lagerbuchung. | |
| 84 | **Die Barkasse am Monatsende** | Reiter Stats → **Einnahme eintragen**: Betrag, woher (Markt, Hofverkauf, PayPal), Notiz. Dann unter „Zusammen": Die **Monatsübersicht** muss Rechnungen **und** Kasse zeigen. Trag für zwei Monate je zwei Einnahmen ein und prüf, dass die Monate richtig trennen. | |

## Oktober / November — Wintervorbereitung und Inventur

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 85 | **Wintervorbereitung** | Saison-Liste → „Wintervorbereitung" → Packliste (Mäusegitter, Spanngurt je Volk) → je Volk eine Maßnahme „Sonstiges" mit Notiz. | |
| 86 | **Wiegen** | Am Volk → Maßnahme → Art **„Wiegen"** → Gewicht eintragen. Mach das an allen Völkern, eines absichtlich **ohne**. | |
| 87 | **Stockgewicht in der Auswertung** | Reiter Stats → **Stockgewicht**: je Volk am Jahresende, wer **am Ziel** ist und wer **darunter** (Ziel aus Nr. 38), und welche Völker **nicht gewogen** wurden — das Volk aus Nr. 86 muss dort stehen. | |
| 88 | **Vorjahresvergleich** | Trag an einem Volk eine Wiegung mit einem Datum **im Vorjahr** ein → im Stockgewicht muss der Vergleich zum Vorjahr erscheinen. | |
| 89 | **Handlung ausführen** | Mehr → **Buchungsregeln** ansehen: welche Posten abgehen, welche entstehen, Menge je Stück, je Glasgröße getrennt. Dann Mehr → **Handlung ausführen** → Wachs einschmelzen oder Kerzen ziehen: Stückzahl, Größe, Sorte → gebucht wird, was die Regel vorgibt. | |
| 90 | **Inventur** | Mehr → Lager → an einem Posten **Inventur**: gezählten Bestand eintragen → die App bucht die **Differenz**. Die Buchung muss sich zurücknehmen lassen. | |
| 91 | **Umlagern** | Einen Posten von „Keller Regal" an einen anderen Ort umlagern → beide Orte müssen danach stimmen. Ein Posten darf an **mehreren** Orten liegen. | |
| 92 | **Am Ort nachsehen** | Mehr → Orte → „Keller Regal" → **Am Ort**: welche Eimer hier stehen, welches Material hier liegt, welche Völker hier sind — alles gerechnet aus den Buchungen. Mit Etikett zum Drucken. | |

## Dezember / Januar — Restentmilbung und Jahresabschluss

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 93 | **Restentmilbung** | Saison-Liste → „Restentmilbung" (brutfreie Zeit, **nur einmal je Winter**) → Packliste (Oxalsäure 50 ml je Volk) → je Volk eine Maßnahme „Varroabehandlung" → abbuchen lassen. | |
| 94 | **Die Auswertung im Ganzen** | Reiter Stats von oben nach unten: **Zusammen** (Rechnungen und Kasse, Monate), **Honig** (je Sorte abgefüllt und im Eimer, Zukauf, Durchschnitt, Top-Kunden), **Stockgewicht**, **Ausgaben** (Einkäufe des Jahres, je Lieferant, Vorsteuer, noch offen). Die Jahresliste oben muss alle Jahre zeigen, in denen etwas passiert ist. | |
| 95 | **Offene Posten und Nachlegen** | Start-Bildschirm: **Offene Rechnungen, Bestellungen, Angebote** — Status mit einem Tipp weiterschalten. Außerdem **Nachlegen** und **Unter Mindestbestand** (dafür einen Posten unter den Mindestbestand buchen). | |

---

# Teil 4 — Werkzeuge, Ablage, Einstellungen

Das, was nicht an einem Monat hängt. Geh es am Ende durch.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 96 | **Stecker am Wärmeschrank (Tapo)** | Mehr → Stecker am Wärmeschrank: Adresse und Konto eintragen, **Verbindung prüfen**. Das Passwort wird **nicht** auf dem Handy gespeichert — prüf, dass nach dem Verlassen des Bildschirms nichts davon dasteht. | |
| 97 | **Scannen, alle drei Wege** | Mehr → Scannen: **Sucher** (Kamera), **QR-Code vom Foto**, **NFC-Chip**. Eine **unbekannte** Nummer muss beim ersten Mal zuzuordnen sein (Volk, Eimer oder Ort) und danach immer dorthin führen. | |
| 98 | **Aufkleber** | Mehr → Aufkleber: für Ort, Volk, Eimer, Regal; Nummer von Hand oder automatisch. Ausgewählte drucken oder teilen, einen Aufkleber wieder **lösen**. | |
| 99 | **Chip beschreiben** | Am Eimer, am Volk und auf dem Ort-Blatt je einen Chip beschreiben und wieder scannen. Brich einmal mitten im Beschreiben ab → es muss eine **Meldung** kommen, nicht still schiefgehen. Und ein Chip ohne Nummer darf nicht erfunden werden. | |
| 100 | **Schild drucken (3D)** | Mehr → Schild drucken (3D): Vorlage (Volk, Eimer, Stand, Ort, Platzhalter), Inhalt wählen, Befestigung (Nur Platte, Zwei Löcher, Magnet, Klemme), Maße in Millimeter → **STL-Datei teilen**. Die Datei muss im Slicer **ohne Reparatur** aufgehen. | |
| 101 | **Dateien** | Mehr → Dateien: eine Mappe anlegen, ein PDF und ein Foto hinterlegen → drucken, öffnen, teilen, umbenennen, Notiz, Mappe wechseln, löschen. Eine hinterlegte Datei ist eine **Kopie** — das Original bleibt, wo es war. Prüf auch, was bei einer Datei passiert, die nicht druckbar ist. | |
| 102 | **Verzeichnisse** | Mehr → Verzeichnisse: Zustände, Honigsorten, Lager-Kategorien, Buchungsgründe, **Maßnahmen am Volk**, **Schritte an der Königin**, Handlungen am Lager. Je Verzeichnis: umbenennen, umsortieren, Farbe, eigener Eintrag, ausblenden, **auf Werk zurücksetzen**. | |
| 103 | **Weitere Einstellungen** | Mehr: **Wann ein Eimer leer ist** (Tara in Gramm), **Wärmeschrank** (Stunden erstes Mal, Stunden danach, ab wann „zu lange drin"), **Bestellungen** (nach wie vielen Tagen „Rechnung fehlt", Gläser je Karton). | |
| 104 | **Fehlerberichte** | Mehr → Fehlerberichte: abgelegte Berichte kopieren, per Mail schicken, löschen. Erscheint am Start-Bildschirm **„Beim Lesen schiefgegangen"**, muss dort stehen, welche Daten es waren. | |
| 105 | **Daten aus dem Rechnungsgenerator** | Mehr → Daten übernehmen: Absender, Bankdaten, Farben. Das Logo geht nur über eine Datei. | |
| 106 | **Aktualisierung** | Mehr → Aktualisierung: nach einer neuen Fassung suchen. Sie darf sich **nur auf Knopfdruck** installieren, nie von allein. | |
| 107 | **Die Zahlen am Ende** | Mehr → App-Information: Name **BeeBrain** (in der Test-App „BeeBrain Test"), Version **1.0.0**, Build **#67**, Datenbankversion **29**. Die Zeilen „API-Version" und „Status" sind weg. | |
| 108 | **Zurücklesen** | Mehr → Zurücklesen → die Datei aus Nr. 39: Es muss **vorher fragen**, dass der Bestand ersetzt wird. Danach ist die App im Stand von Teil 1 — das ist die Probe, dass die Sicherung trägt. **Mach das zuletzt**, es wirft diesen Durchgang weg. | |
| 109 | **Schrift zurückstellen** | Android → Einstellungen → Anzeige → Schriftgröße zurück auf normal. Sonst prüfst du den nächsten Build mit großer Schrift. | |

---

## Was die App (noch) nicht kann

Damit du am Gerät nicht danach suchst:

* **Ablegerbildung und Königinnenzucht stehen nicht im Bienenjahr.** Die
  Saison-Liste kennt zehn Aufgaben (Auswinterung, Wabentausch,
  Drohnenrahmen, Honigraum, Schwarmkontrolle, Honigernte, Varroa Sommer,
  Einfütterung, Wintervorbereitung, Restentmilbung) — Ableger und Zucht
  gehen über das Volk.
* **Keine Zuchtserie.** Jeder Schritt an der Königin steht am Volk, an dem
  er passiert ist. „Zehn Zellen aus Volk 3" gibt es als eigene Liste nicht.
* **Kein Kalender.** „Jetzt im Bienenjahr" geht nach Monat, nicht nach
  Termin. Einen Termin für den 12. Mai kann man nicht setzen.
* **Keine Spracheingabe**, kein Blühkalender, kein Auslesen von Bestellungen
  aus WhatsApp oder Mail — alles offline, alles von Hand.
* **Meldungen** gibt es nur für den Wärmeschrank, über den Stecker. Ohne
  Stecker kommt keine.
* **Ableger kommen an denselben Stand.** Steht er woanders, stell den
  Standort danach im Ableger um.
