# BeeBrain am Gerät prüfen

Stand: Build 83 · 18. Dezember 2026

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

**Auf Build 83 kommst du über den Knopf in der App** — egal, welche Fassung
gerade drauf ist. Jede Fassung draußen verlangt **genau ein** passendes
Paket; von Build 71 bis 75 hingen **zwei** an jeder Veröffentlichung (das
universale und ein kleineres 64-Bit-Paket), darum sagte der Knopf „Der
neuesten Veröffentlichung hängt kein installierbares Paket an." Seit Build
76 hängt nur noch **eines** — damit stimmt es für alle. Also: Mehr → **Nach
Aktualisierung suchen**.

Von Hand geht es natürlich weiter:

> github.com/Flai331/Programmieren/releases → neuestes `build-N` →
> `BeeBrain-build-N.apk` (~72 MB), für die Prüfung die Datei mit `-Test-`
> im Namen. Ein `-64bit-`-Paket gibt es ab Build 76 nicht mehr.

**Stell die Schrift einmal groß** und lass sie es die ganze Prüfung über:
Android → Einstellungen → Anzeige → Schriftgröße auf die größte Stufe
(findest du dort nur drei Stufen, geh über Bedienungshilfen → Anzeige →
Schriftgröße). Dann prüfst du beim Durchgehen die große Schrift mit, ohne
einen zweiten Durchlauf. Am Ende zurückstellen.

---

## Ganz neu (Build 83) — Ablegerarten und mehrere Spendervölker

Bis Build 82 kannte die Ablegerbildung **eine** Zahl: Waben aus dem
Muttervolk. Der Ableger kam immer an denselben Stand, und wie er gebildet
wurde, stand nirgends. Jetzt wählst du beim Bilden die **Art**
(Brutableger, Sammelbrutableger, Fegling, Flugling, Brutling,
Schröpfableger, Zwischenableger, Begattungskästchen — erweiterbar unter
Verzeichnisse), nimmst **mehrere Spendervölker** dazu, trägst je Volk seine
Wabenzahl ein und setzt den Ableger auf **einen beliebigen Stand**.

Die Schwächung steht weiter **je Spendervolk in dessen eigenem Verlauf** —
dort suchst du sie beim nächsten Griff ins Volk. Am Ableger steht unter
Abstammung, woraus er gemacht wurde: Art, Datum und jedes Spendervolk mit
seinen Waben.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| Z1 | Mehr → App-Information | **Build #83**, Datenbankversion **38**. | |
| Z2 | Volk aufmachen → Abstammung → **„Ableger bilden"** | Der Dialog hat jetzt vier Teile untereinander: **Art** (Chips), **Aus diesem Volk** (das Volk mit einem Feld „Waben"), **Wohin er kommt** (Standort, Aufstellungsort, darunter „Er bekommt Nummer N …"), und das **Datum**. | |
| Z3 | **Die acht Arten** | Unter „Art" stehen acht Chips in dieser Reihenfolge: Brutableger, Sammelbrutableger, Fegling (Kunstschwarm), Flugling, Brutling, Schröpfableger, Zwischenableger, Begattungskästchen. | |
| Z4 | **Art abwählen geht** | Einen Chip antippen → er ist markiert. Nochmal antippen → er ist wieder frei. Es muss **keine** Art gewählt werden. | |
| Z5 | **Ohne Art bilden** | Keinen Chip wählen, 3 Waben, **Bilden** → am Muttervolk steht die Maßnahme „Ableger gebildet" mit „3 Waben abgegeben", und **keine Art** daneben. Es wird keine erfunden. | |
| Z6 | **Mit Art bilden** | Neu bilden, Chip **Brutableger**, 4 Waben → am Muttervolk steht in der Maßnahmenzeile **„Brutableger · 4 Waben abgegeben"**. | |
| Z7 | **Volk dazunehmen** | Beim Bilden auf **„Volk dazu"** → Liste der anderen aktiven Völker (abgegebene und eingegangene nicht) → eines wählen → es steht als zweite Zeile da, mit eigenem Waben-Feld, und die Überschrift heißt jetzt **„Aus diesen 2 Völkern"**. | |
| Z8 | **Dasselbe Volk nicht zweimal** | Nochmal „Volk dazu" → das eben gewählte darf **nicht** mehr in der Liste stehen. | |
| Z9 | **Das erste Volk bleibt** | In der ersten Zeile (das Volk, an dem du den Knopf gedrückt hast) gibt es **kein** × zum Herausnehmen. In den weiteren Zeilen schon — eines herausnehmen, die Überschrift zählt zurück. | |
| Z10 | **Je Volk seine Waben** | Zwei Spender: bei Volk A `3`, bei Volk B `2` → **Bilden** → im Verlauf von **Volk A** steht „3 Waben abgegeben", im Verlauf von **Volk B** „2 Waben abgegeben". Nicht 5 bei einem und nichts beim anderen. | |
| Z11 | **Beide zeigen auf denselben Ableger** | Die Notiz beider Maßnahmen nennt **denselben** Ablegernamen. | |
| Z12 | **Am Ableger steht die Herkunft** | Den Ableger aufmachen → Abstammung: oben **„Brutableger vom <Datum>"**, darunter **„aus 2 Völkern:"** und zwei Zeilen — je Spendervolk eine, mit Pfeil nach oben und **„· 3 Waben"** bzw. **„· 2 Waben"**. Beide Zeilen führen beim Antippen zu ihrem Volk. | |
| Z13 | **Ohne Wabenzahl keine Null** | Noch einen Ableger bilden, Wabenfeld **leer** lassen → am Ableger steht nur der Volksname ohne „· 0 Waben", und am Spendervolk steht in der Maßnahme keine Wabenzahl. | |
| Z14 | **Das Muttervolk fürs Abstammungsfeld** | Beim Ableger aus zwei Völkern: unter „Gebildet aus" steht das **erste** Volk (das, von dem aus du gebildet hast). Der Dialog sagt das vorher: „Für die Abstammung gilt das erste Volk als Muttervolk." | |
| Z15 | **Anderer Stand** | Einen Ableger bilden und im Dialog unter **Standort** einen anderen Bienenstand wählen → der Satz darunter ändert sich auf die nächste freie Nummer **dort** → Bilden → der Ableger steht an diesem Stand, mit dieser Nummer. | |
| Z16 | **Anderer Aufstellungsort** | Dasselbe mit **Aufstellungsort** („Reihe 2") → auch hier zählt die Nummer je Stand **und** Aufstellungsort, der Satz muss sich mitändern. | |
| Z17 | **Stand leer lassen** | Standort und Aufstellungsort im Dialog leeren → der Satz nennt die nächste freie Nummer der Völker ohne Ort → Bilden → der Ableger steht ohne Stand da. Kein erfundener Stand. | |
| Z18 | **Das Verzeichnis** | Mehr → **Verzeichnisse** → **„Ablegerarten"**: alle acht stehen da, lassen sich umbenennen, umsortieren und ausblenden, und du kannst eigene anlegen („Ableger mit Weiselzelle"). Blende „Zwischenableger" aus → beim Bilden ist der Chip weg. | |
| Z19 | **Eigene Art durchprüfen** | Eine eigene Art anlegen → beim Bilden wählen → am Spendervolk steht dein Name in der Maßnahmenzeile und am Ableger in der Überschrift. | |
| Z20 | **Umbenennen bricht nichts** | Eine Art, die schon an einer Maßnahme hängt, unter Verzeichnisse umbenennen → in der alten Maßnahme steht danach der **neue** Name. Kein nackter Schlüssel wie „brutableger". | |
| Z21 | **Ableger löschen** | Einen Ableger aus zwei Völkern löschen → die Maßnahmen an **beiden** Spendervölkern bleiben stehen, mit ihren Wabenzahlen. Die Waben sind ja wirklich hinausgegangen. | |
| Z22 | **Art nachtragen im Verlauf** | Eine Maßnahme „Ableger gebildet" im Verlauf antippen → Abschnitt **„Ableger"** mit denselben Art-Chips und dem Wabenfeld. Eine Art wählen → speichern → wieder aufmachen: sie steht noch da. | |
| Z23 | **Bearbeiten verliert die Herkunft nicht** | Am Spendervolk die Maßnahme öffnen, nur die **Notiz** ändern → speichern → am Ableger unter Abstammung muss die Zeile dieses Spendervolks **noch da** sein. (Davor wäre sie verschwunden.) | |
| Z24 | **Auf andere Art umstellen löst die Verbindung** | Dieselbe Maßnahme auf Art **„Durchsicht"** umstellen → speichern → am Ableger ist diese Spenderzeile weg, und das ist richtig: Es ist keine Ablegerbildung mehr. | |
| Z25 | **Alte Ableger bleiben lesbar** | Ein Ableger, den du **vor** diesem Build gebildet hast: Unter Abstammung steht weiter „aus <Volk>" wie bisher. Die App trägt keine Art nach und erfindet keine Spenderliste — nachtragen hieße raten. | |

**Das kann dieser Build noch nicht:** Die App rechnet aus der Art nichts —
sie schreibt dir nicht vor, wie viele Völker ein Sammelbrutableger braucht,
und prüft auch nicht, ob die Wabenzahlen zusammenpassen. Zu einem schon
gebildeten Ableger lassen sich **nachträglich keine** Spendervölker
dazunehmen; dafür trägst du von Hand eine Maßnahme „Ableger gebildet" am
weiteren Spendervolk ein — die taucht dann aber **nicht** in der
Herkunftsliste des Ablegers auf. Und die Ablegerbildung steht weiter nicht
in „Jetzt im Bienenjahr".

---

## Ganz neu (Build 82) — Die Bienenstände bekommen eine eigene Liste

Aus der Idee: *„Stände mit Adresse, Koordinaten und Grundstückseigentümer."*

Bis Build 81 war ein Stand nur ein **Wort am Volk**. Stand er an zehn
Völkern, stand er zehnmal da; wer ihn tippte, konnte ihn auch vertippen,
und mehr als den Namen konnte er nicht tragen. Jetzt ist er eine **eigene
Zeile** mit Adresse, Koordinaten, Grundstückseigentümer und Notiz — unter
**Mehr → Bienenstände**.

**Deine vorhandenen Stände sind schon drin.** Beim ersten Start nach dem
Update liest die App die Standnamen von den Völkern und aus dem
Blühkalender und legt für jeden eine Zeile an. Steht derselbe Stand in zwei
Schreibweisen da („Zuhause" und „zuhause"), gewinnt die **häufigere**. An
den Völkern wird dabei **nichts** geändert.

**Was dieser Build noch nicht kann:** Die App weiß **nicht**, wie viele
Plätze ein Aufstellungsort insgesamt hat. „Frei: 3" meint darum nur die
**Lücken zwischen** den vergebenen Nummern — hinter der höchsten Nummer
kann noch Platz sein oder auch nicht, und geraten wird daran nichts. Und:
Setzt du ein **bestehendes** Volk auf einen anderen Stand, ändert sich sein
**Name** sofort (er wird aus Stand und Kürzel gebildet), die **Nummer**
bleibt aber die alte. Ist sie am neuen Stand schon vergeben, steht sie dort
**rot** — umnummerieren musst du von Hand.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| Y1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| Y2 | Mehr → **Bienenstände** | Die Liste deiner Stände — **jeder Stand, der an einem Volk steht, ist schon da**. Keiner doppelt, keiner in zwei Schreibweisen. Unten die Fußnote **„Lagerorte stehen nicht hier: Keller, Wärmeschrank und Abfüllplatz sind unter „Orte"."** | |
| Y3 | Mehr → **Orte** aufmachen und unten nachsehen | Dort steht **„Bienenstände stehen nicht hier: die haben ihre eigene Liste unter „Mehr → Bienenstände"."** — die beiden Listen verweisen aufeinander, keine Namen doppelt. | |
| Y4 | In den Bienenständen auf **+** → Name **Waldstand**, sonst nichts → speichern | Der Stand steht in der Liste. **Ohne Adresse, ohne Koordinaten** — nur der Name ist Pflicht. | |
| Y5 | **Waldstand** antippen → Adresse eintragen, Koordinaten **`52.1234, 9.5678`**, Eigentümer **Forstamt Soltau**, Absprache **„mündlich, jährlich"**, Notiz → speichern | Alles steht am Stand. Die Koordinaten erscheinen als **52.123400, 9.567800** (sechs Stellen). | |
| Y6 | Noch einmal öffnen, die Koordinaten auf **`52,1234 9,5678`** ändern (Dezimalkommas, Leerzeichen statt Komma) → speichern | **Dieselben** Koordinaten wie vorher. Die App liest beide Schreibweisen — so, wie das Handy sie zeigt und wie Google sie kopiert. | |
| Y7 | Koordinaten auf **`etwa beim Waldrand`** ändern → speichern | **Es wird nicht gespeichert.** Darunter steht: **„Die Koordinaten lese ich nicht. Zwei Zahlen, so wie das Handy sie zeigt: 52.1234, 9.5678. Geraten wird daran nichts."** Keine erfundene Zahl, keine Null. | |
| Y8 | Koordinaten **`95.0, 9.5`** eintragen (Breite über 90) → speichern | Dieselbe Meldung. Eine Breite über 90 gibt es nicht. | |
| Y9 | Das Koordinatenfeld **leeren** → speichern | Die Koordinaten sind weg, Adresse und Eigentümer bleiben. Auf der Standseite steht die Karte **ohne** Koordinatenzeile. | |
| Y10 | Koordinaten wieder eintragen, dann auf der Standseite **„In der Karte öffnen"** | Deine Karten-App geht auf und zeigt **genau diesen Punkt**. (Hast du keine Karten-App, kommt eine Meldung — kein stiller Fehlschlag.) | |
| Y11 | Auf der Standseite **„Kopieren"** | Kurze Rückmeldung, und in einer Nachricht eingefügt stehen die **Koordinaten als Text** — zum Weiterschicken. | |
| Y12 | Ein **Volk** anlegen (Völker → +), beim **Standort** tippen | Es kommt die **Stände-Auswahl** mit deinen Ständen, je mit **Adresse und Koordinaten** als Untertitel. Tippst du einen Namen, den es noch nicht gibt, steht da **„Stand „X" anlegen"** — und nach dem Tippen ist er sofort in der Liste unter Mehr → Bienenstände. | |
| Y13 | Mehr → **Auswahllisten anpassen** aufmachen | **„Standort" steht dort nicht mehr.** Die Stände werden auf ihrem eigenen Bildschirm gepflegt — ein Feld, eine Stelle. **„Aufstellungsort"** steht weiter da (das ist „WS", „Reihe 2" und so). | |
| Y14 | Am Stand **Waldstand**: drei Völker anlegen, alle mit Aufstellungsort **Reihe 1**, Nummern **1, 2, 4** | Auf der Standseite steht unter **Reihe 1**: die drei Völker und dahinter **„Frei: 3"** — die Lücke. Hinter der 4 wird **nichts** als frei behauptet. | |
| Y15 | Ein viertes Volk mit **Nummer 2** am selben Aufstellungsort anlegen | Die **2 steht rot** da — zwei Völker auf demselben Platz. Die App ändert nichts von selbst, sie zeigt es dir. | |
| Y16 | Ein Volk auf einen **anderen Stand** umsetzen (Volk → Standort ändern → speichern) | Sein **Name** ändert sich sofort auf den neuen Stand (z.B. aus „1 WS Zuhause" wird „1 WS Waldstand"). Die **Nummer bleibt** die alte — ist sie dort schon vergeben, steht sie rot (siehe oben). | |
| Y17 | Auf der Standseite auf ein **Volk** tippen | Du landest direkt beim Volk. Zurück führt wieder auf die Standseite. | |
| Y18 | Einen Stand **umbenennen** (Waldstand → **Waldstand Nord**) | Die Völker heißen sofort nach dem neuen Stand. Im **Blühkalender** steht der neue Name an den Zeiträumen und Beobachtungen, und ein **Schild**, das auf den Stand zeigt, zeigt weiter — nichts bleibt auf dem alten Namen hängen. | |
| Y19 | Einen Stand auf den Namen eines **anderen** umbenennen (Waldstand Nord → **Zuhause**) | Vorher kommt eine **Rückfrage**: die beiden werden **zusammengelegt**. Haben beide denselben Aufstellungsort, warnt sie dazu, dass dort Nummern doppelt werden können. Danach gibt es **einen** Stand und alle Völker stehen darauf. | |
| Y20 | Einen Stand **löschen**, auf dem noch Völker stehen | **Geht nicht** — mit dem Satz, dass noch etwas darauf steht. Kein Volk verliert seinen Stand. | |
| Y21 | Die Völker wegnehmen (umsetzen oder abgeben), dann löschen | Jetzt geht es. Der Name ist auch aus der Auswahl verschwunden. | |
| Y22 | In der Liste einen Stand mit dem Griff rechts **ziehen** | Die Reihenfolge bleibt, auch nach dem Schließen und Neuöffnen — die Auswahl beim Volk kommt in derselben Reihenfolge. | |
| Y23 | Einen **neuen** Stand anlegen (noch kein Volk darauf), dann einen **Aufkleber** anlegen (Mehr → Aufkleber → +) und bei „Worauf zeigt das Schild?" nachsehen | Der neue Stand steht **mit zur Wahl**, obwohl noch kein Volk darauf steht. (Bis Build 81 kamen die Stände von den Völkern — ein leerer Stand fehlte dort.) | |
| Y24 | Auf der Standseite die Karte **„Blüht hier gerade"** ansehen | Was an **diesem** Stand gerade blüht (aus dem Blühkalender). Hast du dort nichts eingetragen, steht es leer da — keine mitgelieferte Blütezeit. | |

---

## Ganz neu (Build 81) — Das Widget auf dem Startbildschirm

Aus den Ideen: *„Homescreen-Widget mit den offenen Rechnungen"* und
*„Schnellknöpfe für die üblichen Kunden"*.

**Build 80 wird übersprungen.** Er soll Bestellungen aus Nachrichten
auslesen, und dafür muss erst ein Sprachmodell und sein Preis abgesprochen
sein. Darum springt die Buildnummer von 79 auf **81** — eine Lücke, kein
Fehler.

Auf dem Startbildschirm des Handys liegt jetzt ein BeeBrain-Widget:

* **oben die Zahlen** — wie viele Rechnungen offen sind, was sie zusammen
  ausmachen, und wie viele davon noch nicht heraus sind;
* **darunter bis zu drei Namen** — wer noch zahlen muss, die jüngste
  Rechnung zuerst;
* **unten bis zu vier Schnellknöpfe** — Kunde und Posten, abgelesen aus
  deinen vergangenen Rechnungen. Nichts davon ist gepflegt: Wer öfter
  kauft, steht vorn.

**Ein Tipp auf einen Knopf legt noch keine Rechnung an.** Er öffnet die
Schnellrechnung mit Kunde und Posten schon darauf, und du legst sie dort an
— wie bisher. So geht nichts an einen Kunden heraus, das du nicht gesehen
hast.

Das Widget liest die Datenbank **nicht** selbst (Android malt es, wenn die
App nicht läuft). Die App legt die Zahlen ab, sobald sich an einer Rechnung
etwas ändert. Darum: **nach dem Aufhängen BeeBrain einmal öffnen**, sonst
steht dort „BeeBrain einmal öffnen, dann stehen die Zahlen hier."

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| X1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| X2 | Auf den Startbildschirm lange tippen → **Widgets** → **BeeBrain** suchen | Ein Eintrag **BeeBrain** mit der Beschreibung **„Offene Rechnungen und Schnellknöpfe für die üblichen Kunden."** In der Test-App steht er unter **BeeBrain Test** — beide Fassungen haben ihr eigenes Widget. | |
| X3 | Das Widget auf den Startbildschirm ziehen, **ohne** die App vorher zu öffnen | Es erscheint mit **„—"** und dem Satz **„BeeBrain einmal öffnen, dann stehen die Zahlen hier."** Keine Null, keine erfundene Summe. | |
| X4 | BeeBrain öffnen, wieder auf den Startbildschirm | Jetzt stehen die Zahlen: **„N offene Rechnungen"** (bei einer: **„1 offene Rechnung"**), darunter die **Summe** in Euro, darunter **„davon N Entwürfe"** — oder **„Alle gestellt."**, wenn keiner mehr Entwurf ist. | |
| X5 | Alle Rechnungen in der App auf **bezahlt** setzen, zurück zum Startbildschirm | **„0 offene Rechnungen"**, Summe **0,00 €**, und darunter **„Alles bezahlt."** Keine Namen mehr. | |
| X6 | Eine Rechnung wieder auf **gestellt** setzen | Das Widget zeigt sie **ohne Zutun** wieder: die Zahl steht auf 1, und der **Name des Kunden** steht darunter. Du musst das Widget nicht antippen und nichts auffrischen. | |
| X7 | Drei Rechnungen an **drei verschiedene** Kunden offen lassen | Es stehen **drei Namen** da, der mit der **jüngsten** Rechnung zuerst. Mehr als drei werden nicht gezeigt — die Zahl oben zählt aber alle. | |
| X8 | Bei **einem** Kunden **zwei** offene Rechnungen anlegen | Sein Name steht **einmal** da, nicht zweimal. Die Zahl oben zählt **beide**. | |
| X9 | Einen Kunden mit offener Rechnung in der App **löschen** (falls möglich), oder eine Rechnung ohne gültigen Kunden ansehen | In der Zeile steht **„Unbekannter Kunde"** — nicht die Kennung und nicht leer. | |
| X10 | Die Schnellknöpfe unten ansehen | Bis zu vier Knöpfe, je **Kundenname** und darunter z.B. **„12 × Sommerblüte 500 g"**. **Je Kunde höchstens einer** — vier Knöpfe für denselben Kunden wären drei verschenkt. | |
| X11 | Einen Schnellknopf **antippen** | BeeBrain öffnet die **Schnellrechnung**. Der **Kunde steht schon** (keine Kundenfrage), und beim Posten steht die **Menge** aus dem Knopf. **Es ist noch keine Rechnung angelegt** — in der Rechnungsliste steht nichts Neues, bis du unten **anlegst**. | |
| X12 | In der Schnellrechnung **zurück** gehen, ohne anzulegen | Nichts ist entstanden. Den Knopf noch einmal antippen: Die Schnellrechnung geht wieder vorbelegt auf — der Tipp wird also nicht „verbraucht", er ist einfach jedes Mal dieselbe Vorbelegung. | |
| X13 | Rechnung aus dem Knopf wirklich **anlegen**, zurück zum Startbildschirm | Steht sie auf „gestellt", zählt das Widget sie mit und nennt den Kunden. Bar bezahlt → sie zählt **nicht** mit. | |
| X14 | Das Widget antippen, aber **nicht** auf einem Knopf (die Fläche oben) | BeeBrain öffnet normal auf dem Start-Bildschirm. Keine Schnellrechnung. | |
| X15 | Mit drei offenen Rechnungen und vier Knöpfen: das Widget in der Größe ansehen, in der es gelandet ist | **Alles ist zu sehen** — die Zahl, die Summe, die Entwurfszeile, drei Namen und vier Knöpfe. Steht etwas halb da oder fehlt eine Zeile, zieh das Widget an den Rändern **größer** und schreib mir, bei welcher Größe es passte. | |
| X16 | Eine Rechnung **löschen**, die offen war | Das Widget zählt sie **nicht mehr** mit, ohne dass du es anfasst. | |
| X17 | Handy **neu starten**, dann auf den Startbildschirm | Das Widget zeigt dieselben Zahlen wie vorher — sie liegen auf dem Gerät, nicht im Arbeitsspeicher. | |
| X18 | Mehr → **Start-Bildschirm** in der App, Abschnitt **Offene Rechnungen** | Dieselben Zahlen wie im Widget. Weichen sie ab, schreib mir beide. | |

**Das kann dieser Build noch nicht:**

* **Kein Verschicken vom Startbildschirm.** Ein Knopf legt nichts an und
  schickt nichts; er öffnet die Schnellrechnung vorbelegt. (So war es
  abgesprochen: nichts geht ohne deinen Blick heraus.)
* **Die Knöpfe lassen sich nicht selbst festlegen.** Welche vier
  draufstehen, kommt aus den Rechnungen. Eine gepflegte Liste wäre eine
  zweite Wahrheit, die beim ersten Preiswechsel falsch dasteht.
* **Keine Völker, kein Lager, kein Wetter im Widget.** Nur die Rechnungen.
* **Kein Widget für die Saisonarbeiten.** Was heute ansteht, steht in der
  App.
* **Kein iOS.** Android.

---

## Ganz neu (Build 79) — Der Blühkalender

Aus der Idee: *„Persönlicher Blühkalender — Ort und Blütezeit der Pflanze."*

**Die App bringt keine Blütezeiten mit.** In Soltau blüht der Raps Wochen
nach dem am Oberrhein, und eine mitgelieferte Zahl wäre an jedem zweiten
Stand falsch. Darum ist der Kalender beim ersten Öffnen leer. Du trägst
zwei Dinge ein, und daraus rechnet die App:

* einen **Zeitraum von Hand** („Raps blüht ab 28. April bis 20. Mai") — die
  Grundlage, so wie du es aus Erfahrung weißt;
* einzelne **Beobachtungen** („Raps blüht an — heute") — was du draußen
  siehst.

**Die Beobachtung schlägt die Handeingabe**, sobald es eine gibt: Was du im
Mai gesehen hast, ist näher an der Wahrheit als die Zahl, die du im Winter
getippt hast. Ab zwei Beobachtungen wird gemittelt, und der Kalender
berichtigt sich über die Jahre selbst. Beides bleibt sichtbar — unter jeder
Pflanze steht, woher der Zeitraum kommt.

Zu finden unter **Mehr → Blühkalender → Blühkalender öffnen**.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| W1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| W2 | Mehr → Abschnitt **Blühkalender** → **Blühkalender öffnen** | Der Kalender ist **leer**: „Noch keine Pflanze. Leg eine an – dann steht sie hier mit ihrem Balken im Jahr." Darüber die Karte **„Heute, <heutiges Datum>"** mit „Nach deinen Einträgen blüht heute nichts." Keine mitgelieferte Pflanze, kein Raps, keine Linde. | |
| W3 | Unten rechts **+ Pflanze** | Ein Blatt „Pflanze aufnehmen": Feld **Trachtpflanze** (Auswahlliste, noch leer — keine Vorschläge), Feld **Stand (darf leer bleiben)**, zwei Knöpfe **blüht ab …** / **blüht bis …**, Notizfeld mit **Diktieren**. | |
| W4 | Trachtpflanze: **Raps** tippen · Stand: **deinen Hausstand** wählen · **blüht ab …** | Ein Datumswähler mit der Überschrift **„Erster Blühtag – das Jahr zählt nicht"**. Nimm den **28. April**. Der Knopf heißt danach **28. April**. | |
| W5 | **blüht bis …** → **20. Mai** → **Speichern** | Der Kalender zeigt eine Zeile: links **Raps** und darunter der Stand, in der Mitte ein **Balken** über das Jahr (Monatsbuchstaben J F M A M J J A S O N D darüber), rechts z.B. **„blüht in 137 Tagen"**. Eine **weiße Linie** im Balken steht auf heute. | |
| W6 | Dieselbe Zeile **antippen** | Ein Blatt mit **Raps**, darunter **„28. April bis 20. Mai"** und der Herkunft **„von dir eingetragen"**. Darunter die Knöpfe **Zeitraum** und **Gesehen**, der Abschnitt **Beobachtungen** („Noch keine…") und unten **Pflanze aus dem Kalender nehmen**. | |
| W7 | **Gesehen** → Chip **blüht an** bleibt gewählt → Datum **1. Mai dieses Jahres** → **Speichern** | Zurück im Kalender: die Raps-Zeile beginnt jetzt am **1. Mai** statt am 28. April — der Balken ist nach rechts gerutscht. | |
| W8 | Die Zeile wieder antippen | Jetzt steht **„1. Mai bis 20. Mai"** und als Herkunft **„beobachtet, Eintrag als Grundlage"**. Darunter **„Beginn aus 1 Beobachtung"**. In der Liste die Zeile **„blüht an am 1.5.<Jahr> · <Stand>"**. Das Ende kommt weiter aus deinem Eintrag — nur den Beginn hast du gesehen. | |
| W9 | **Gesehen** noch einmal, Art **blüht an**, Datum **11. Mai** (ein anderes Jahr ist nicht nötig) | Der Beginn steht nun auf **6. Mai** — dem Mittel aus dem 1. und dem 11. Mai. Im Blatt: **„Beginn aus 2 Beobachtungen, 10 Tage Streuung"**. | |
| W10 | **Gesehen**, Art **verblüht**, Datum **22. Mai** | Jetzt sind **beide** Tage beobachtet: **„6. Mai bis 22. Mai"**, Herkunft **„beobachtet, Eintrag als Grundlage"**, darunter Beginn *und* Ende mit ihren Zahlen. | |
| W11 | Im Datumswähler bei **Gesehen** nach vorn blättern | Tage **nach heute** lassen sich nicht wählen. Was noch nicht war, hast du nicht gesehen. | |
| W12 | **Gesehen**, Art **blüht an**, Datum **im Oktober** (weit weg vom Mai) | Der Kalender rechnet den Beginn **nicht** mehr: im Blatt steht **„Beobachtungen liegen zu weit auseinander — es gilt dein eingetragener Zeitraum"**, und die Zeile beginnt wieder am **28. April**. Eine Blüte dauert keine fünf Monate — ein Tag genau dazwischen wäre erfunden. Die Oktober-Zeile danach über das **×** löschen, dann stimmt es wieder. | |
| W13 | **+ Pflanze** → **Haselnuss**, Stand **leer lassen**, ab **20. Dezember**, bis **20. Februar** → Speichern | Die Zeile steht im Kalender, und ihr Balken ist in **zwei Stücken**: rechts bis zum Jahresende, links vom Jahresanfang. Ein Winterblüher wird nicht in die falsche Jahreshälfte gelegt. Links steht nur **Haselnuss**, ohne Stand. | |
| W14 | **+ Pflanze** → **Linde**, Stand **leer**, ab **20. Juni**, bis **10. Juli** → Speichern | Eine Pflanze ohne Stand gilt **überall**: Ihr Zeitraum zählt an jedem Stand, an dem du für die Linde nichts eigenes eingetragen hast. Die Linde für jeden Stand neu einzutragen ist nicht nötig. | |
| W15 | Zweites Volk an einen **zweiten Stand** stellen (Volk bearbeiten → Standort), dann den Kalender öffnen | Über der Heute-Karte eine Chip-Leiste: **alle Stände**, dein Hausstand, der zweite Stand. Sie **bricht um** und wird nicht seitwärts geschoben — bei großer Schrift siehst du alle Chips. | |
| W16 | Chip **zweiter Stand** antippen | Die Liste zeigt die Pflanzen dieses Standes **und** Haselnuss und Linde (die für alle gelten) — aber **Raps** nicht, denn den hast du nur für den Hausstand eingetragen. | |
| W17 | **Linde** antippen → **Zeitraum** → Stand auf den **zweiten Stand** stellen, ab **25. Juni**, bis **15. Juli** → Speichern | Jetzt gibt es die Linde **zweimal**: allgemein (20.6.–10.7.) und für diesen Stand (25.6.–15.7.). Beim Chip „zweiter Stand" steht sie **einmal** da, mit **25. Juni** — der eigene Eintrag gilt, nicht der allgemeine. | |
| W18 | Dieselbe Linde-Zeile des Standes → **Zeitraum** → Stand wieder **leer** machen → Speichern | Es bleibt **eine** Linde ohne Stand übrig, mit **25. Juni**. Zwei Zeiträume für dasselbe Paar gäbe es nicht — welcher dann im Kalender steht, wäre Zufall. | |
| W19 | Eine Pflanze so anlegen, dass sie **heute** blüht (ab gestern, bis in zwei Wochen) | Die Heute-Karte ist jetzt **grün umrandet** und nennt die Pflanze mit **„blüht seit 1 Tag"**. Die Zeile in der Liste hat einen **grünen** Pflanzennamen. | |
| W20 | Saison-Liste öffnen (die Aufgabe, die gerade ansteht) | Unter der Aufgabe, bei der noch Völker offen sind, eine **grüne Zeile mit Blüten-Symbol**: **„<Stand>: <Pflanze> blüht seit 1 Tag"**. Blüht nichts oder steht für den Stand nichts im Kalender, ist dort **keine** Zeile — kein Satz „nichts blüht". | |
| W21 | Mehr → **Auswahllisten anpassen** | Eine neue Liste **Trachtpflanze** mit deinen Pflanzen. Benenn **Raps** in **Winterraps** um: der Kalender zeigt danach Winterraps, Zeitraum und Beobachtungen hängen weiter dran. | |
| W22 | In derselben Liste **Winterraps löschen** versuchen | Es wird **abgelehnt**, mit der Zahl: solange eine Blütezeit oder eine Beobachtung darauf steht, geht der Name nicht weg. | |
| W23 | Mehr → **Bienenstände** → deinen Hausstand umbenennen (seit Build 82 nicht mehr unter „Auswahllisten anpassen") | Der Kalender zeigt den neuen Standnamen, und die Zeilen bleiben, wo sie waren. | |
| W24 | Eine Pflanze antippen → **Pflanze aus dem Kalender nehmen** | Eine Rückfrage, die die Zahl nennt: „Der Zeitraum und **2 Beobachtungen** gehen mit. Das lässt sich nicht zurücknehmen." Nach **Löschen** ist die Pflanze weg — samt ihrer Beobachtungen, nicht nur der Zeitraum. | |
| W25 | Mehr → **Daten sichern** → Sicherung schreiben, dann in der Test-App **alles löschen** und die Sicherung **zurücklesen** | Der Blühkalender ist wieder da: Zeiträume **und** Beobachtungen. Die beiden neuen Tabellen sind in der Sicherung. | |

**Das kann dieser Build noch nicht:**

* **Keine Meldung aufs Handy.** Der Kalender ruft nicht an, wenn der Raps
  aufgeht. Was gerade blüht, steht im Kalender selbst und im Saisonplan bei
  den Arbeiten an dem Stand — mehr nicht. (So war es abgesprochen.)
* **Keine mitgelieferten Pflanzen und keine Vorschläge.** Auch die
  Auswahlliste „Trachtpflanze" ist am Anfang leer. Jede Zahl, die die App
  hier mitbrächte, wäre für deine Lage geraten.
* **Kein Wetter und kein Vorjahresvergleich.** Ein warmer März verschiebt
  die Blüte, und das weiß die App nicht. Sie mittelt nur, was du
  eingetragen hast — und ein milder und ein kalter Frühling mitteln sich
  gegenseitig weg.
* **Keine Verbindung zum Honig.** Welche Tracht in welchem Eimer steckt,
  schließt die App nicht aus dem Kalender. Die Sorte trägst du am Eimer
  weiter selbst ein.
* **Ein Zeitraum je Pflanze und Stand.** Zwei Rapsfelder am selben Stand
  mit zwei Blühzeiten gehen nicht; dann nimm zwei Namen.
* **Keine Beobachtung ohne Stand.** Gesehen wird immer an einem Ort — ein
  Mittelwert über zwei Stände mit verschiedenen Lagen wäre falsch.

---

## Ganz neu (Build 78) — Diktieren statt tippen

Aus der Idee: *„Eingeben, ohne das Handy allzu dreckig zu machen."* An
klebrigen Händen ist jeder Tastendruck einer zu viel. Darum steht unter den
Freitextfeldern jetzt ein Knopf **Diktieren**: antippen, sprechen, der Text
steht im Feld.

Aufgenommen wird nicht in BeeBrain, sondern in Androids eigener
Spracheingabe. Darum fragt die App **nicht** nach dem Mikrofon — und darum
sieht das Fenster so aus, wie du es von der Google-Suche kennst.

**Vor dem Prüfen einmal einrichten:** Android → Einstellungen → System →
Sprachen und Eingabe → Spracheingabe → **Deutsch herunterladen** (die
Offline-Erkennung). Ohne das geladene Sprachpaket braucht das Diktat Netz,
und am Bienenstand ist keins.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| V1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| V2 | Ein Volk öffnen → Maßnahme → Art **Durchsicht** → runter zum Abschnitt **Notiz** | Unter dem Feld „Beobachtungen" ein Knopf mit Mikrofon und dem Wort **Diktieren**. | |
| V3 | **Diktieren** antippen | Androids Spracheingabe-Fenster kommt. Oben steht **„Beobachtungen zur Maßnahme"** — damit du siehst, in welches Feld du sprichst. | |
| V4 | Sagen: „Zwei Waben Brut, Königin gesehen" | Das Fenster geht zu, und der Satz steht im Feld „Beobachtungen". | |
| V5 | **Noch einmal** diktieren: „Keine Schwarmzellen" | Der zweite Satz kommt **hinten dazu**, der erste bleibt stehen: „Zwei Waben Brut, Königin gesehen. Keine Schwarmzellen". Das Diktat **ersetzt nichts**. | |
| V6 | Erst tippen („Futterteig gegeben"), dann diktieren | Auch hier kommt das Gesprochene hinten dazu. Getipptes geht nie verloren. | |
| V7 | **Diktieren** antippen und das Fenster **abbrechen** (Zurück) | Das Feld bleibt genau, wie es war, und es kommt **keine** Meldung. Abbrechen ist eine Entscheidung, kein Fehler. | |
| V8 | Maßnahme speichern | Im Verlauf am Volk steht der diktierte Text, Wort für Wort. | |
| V9 | Dieselbe Probe an einem zweiten Feld: Volk bearbeiten → **Notizen / Auffälligkeiten** | Auch dort der Knopf, auch dort steht im Fenster, worum es geht („Notiz zum Volk"). | |
| V10 | Flugmodus an, dann diktieren | Mit geladenem deutschen Sprachpaket (siehe oben) geht es **ohne Netz**. Geht es nicht, sagt das Fenster es selbst — dann fehlt das Sprachpaket. **Schreib mir, was dastand.** | |

**An diesen zehn Feldern steht der Knopf** (überall dort, wo man einen Satz
schreibt):

* Maßnahme → **Beobachtungen**
* Volk bearbeiten → **Notizen / Auffälligkeiten**
* Eimer anlegen → **Notiz** · Eimer öffnen → **Notiz**
* Ort → **Notiz** · Lagerposten → **Notiz**
* Lagerposten → **Schaden melden → „Was ist kaputt?"**
* Bestellung → **Notiz** · Einkauf → **Notiz**
* Rechnung → **Zusatzinformationen**

**Das kann dieser Build noch nicht:**

* **Kein Mitschreiben, während du sprichst.** Das Fenster nimmt einen Satz
  und geht wieder. Für laufendes Mitschreiben bräuchte die App das
  Mikrofonrecht — und eine Berechtigungsfrage an klebrigen Händen ist genau
  das, was hier vermieden werden sollte.
* **Nur Freitext, keine Zahlen und keine Auswahl.** „Vier Brutwaben" landet
  nicht im Zahlenfeld, und „Art: Durchsicht" wählt nichts aus. Gesprochene
  Zahlen schreibt die Erkennung je nach Handy als Wort oder als Ziffer —
  darauf lässt sich nicht rechnen.
* **Kein Knopf am Rückmelde-Fenster** („Was ist passiert?") und keiner an
  den eigenen Schritten aus Build 77. Beides schreibt man am Tisch.
* **Hat das Handy keine Spracheingabe, steht kein Knopf da.** Nicht ein
  Knopf, der nichts tut — gar keiner.
* **Die Sprache ist fest Deutsch.** Umschalten geht nicht.

---

## Ganz neu (Build 77) — Der Saisonplan: eigene Schritte und ein Stichtag

Ein Gang war bisher eine Packliste für die Arbeiten, die an jedes Volk
kommen. Was dazugehört, aber an **keinem** Volk hängt — Beuten reinigen,
Futter bestellen, Wasserstelle einrichten —, stand nirgends. Das trägst du
jetzt selbst ein: **eigene Schritte** je Gang, mit Haken. Dazu ein
**Stichtag** je Gang, den du setzt. Und zwei weitere Gänge aus den
vorhandenen Arbeiten.

**Nichts davon ist geraten.** Welche Schritte du machst und wann, weiß nur
du; die App bringt die Gänge mit und lässt dich den Inhalt eintragen. Am
ersten Tag ist es darum etwas leer.

**Im Dezember siehst du nur einen Gang** — „Frühjahrsvorbereitung" unter
*Vorher besorgen (ab März)*. Die beiden neuen Gänge haben ihre Monate im
Sommer und Herbst und tauchen erst dort auf. Das ist richtig und nicht
kaputt; prüfen kannst du alles am Frühjahrsgang.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| U1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| U2 | Saison öffnen | Oben **Vorher besorgen (1)** mit der Karte „Frühjahrsvorbereitung", rechts **ab März**. Darunter „Jetzt dran" mit der **Restentmilbung** — und zwar nur dort. | |
| U3 | Dieselbe Seite genau ansehen: steht eine Arbeit zweimal da? | **Nein.** Was in einem Gang steckt (Auswinterung, Wabentausch, Schiede, Honigraum), steht **nicht** zusätzlich einzeln unter „Jetzt dran" oder „Als Nächstes". Vorher stand jede Arbeit doppelt. | |
| U4 | Die Karte „Frühjahrsvorbereitung" antippen | Unter der Beschreibung eine Zeile **„Stichtag setzen"**, darunter „Kein Tag gesetzt – es gilt der Zeitraum der Arbeiten". | |
| U5 | Diese Zeile antippen, im Kalender den **15. März** wählen | Oben steht jetzt **15. März**, darunter **„in N Tagen"** (vom 12. Dezember aus: 93). Unten die Meldung „Steht jetzt im Gang. Eine Meldung schickt die App dazu noch nicht." | |
| U6 | Zurück zur Saison-Liste | Auf der Karte steht jetzt eine Zeile mit Kalendersymbol: **15. März · in N Tagen**. | |
| U7 | Gang wieder öffnen, Abschnitt **Eigene Schritte (0)** | Der Hinweis „Noch keine. Trag ein, was du bei diesem Gang sonst noch machst – Beuten reinigen, Futter bestellen, Wasserstelle einrichten." und darunter **Schritt hinzufügen**. | |
| U8 | **Schritt hinzufügen** → Titel „Mittelwände bestellen", Hinweis „30 Stück, Imkerei Müller" → Speichern | Die Überschrift wird **Eigene Schritte (1)**, die Zeile steht da mit Haken links, dem Hinweis klein darunter und einem Bleistift rechts. | |
| U9 | Noch zwei anlegen: „Beuten reinigen" und „Wasserstelle einrichten" | **Eigene Schritte (3)**, in der Reihenfolge, in der du sie eingetragen hast — nicht alphabetisch, nicht umgekehrt. | |
| U10 | Den Haken bei „Mittelwände bestellen" setzen | Der Text wird durchgestrichen und blass. **Das geht hier im Vorlauf ausdrücklich** — bestellen tut man im Winter. | |
| U11 | Zurück und den Gang noch einmal öffnen | Der Haken ist **noch da**. (Wäre er weg, wäre er nie gespeichert worden.) | |
| U12 | Auf der Saison-Liste die Karte ansehen | Rechts unten **2 Schritte offen** (die Völker sind im Vorlauf noch nicht gezählt). | |
| U13 | Beim Bleistift von „Beuten reinigen" den Titel auf „Beuten desinfizieren" ändern | Die Zeile heißt jetzt so, der Haken und die Stelle in der Liste bleiben. | |
| U14 | Beim Bleistift von „Wasserstelle einrichten" auf **Löschen** | Die Zeile ist weg, **Eigene Schritte (2)**. | |
| U15 | Einen Schritt mit **leerem** Titel anlegen wollen | Unten die Meldung **„Ohne Text kein Schritt"**, nichts wird angelegt. | |
| U16 | Mehr → **Alles löschen**, dann Saison öffnen | Die eigenen Schritte sind weg (sie gehören zu deinen Daten), die Gänge selbst stehen wieder da. Den Stichtag bitte danach noch einmal setzen. | |

**Das kann dieser Build noch nicht:**

* **Es kommt keine Meldung zum Stichtag.** Der Tag steht in der App, die App
  erinnert nicht daran. Das steht auch so dabei — ein Aufkleber, der eine
  Meldung zusagt, die nicht kommt, wäre schlimmer als keiner.
* **Die beiden neuen Gänge siehst du erst in ihren Monaten:** „Abräumen und
  behandeln" ab Juni (Honigernte + Sommerbehandlung), „Einwintern" ab August
  (Einfütterung + Wintervorbereitung). Im Dezember sind sie nicht zu finden.
* **Ein Stichtag gilt für den Gang, nicht für eine einzelne Arbeit.** Für
  „Honigraum aufsetzen" allein gibt es keinen Tag.
* **Die eigenen Schritte haben kein Material.** Sie kommen nicht in die
  Packliste und rechnen nichts gegen das Lager.
* **Ein Haken gilt für eine Saison.** Im nächsten Jahr steht derselbe
  Schritt wieder offen da — das ist gewollt, aber am Gerät erst nächstes
  Frühjahr zu sehen.
* **Die Reihenfolge der Schritte lässt sich nicht ziehen.** Sie ist die, in
  der du sie eingetragen hast.

---

## Ganz neu (Build 76) — Aktualisieren geht wieder aus jeder Fassung

Der Knopf „Nach Aktualisierung suchen" hat seit Build 71 nichts mehr
gefunden. Nicht wegen der Suche, sondern wegen des Angebots: Jede Fassung,
die draußen ist, nimmt **genau ein** Paket, und an den Veröffentlichungen
71 bis 75 hingen **zwei** (universal und 64-Bit). Zwei sind für sie so viel
wie keins — deshalb der Satz „kein installierbares Paket". Ab jetzt hängt
nur noch **ein** echtes Paket an, dazu das Test-Paket. Dafür ist der
Download wieder **72 MB** statt 42.

Damit das kleine Paket später wieder kommen kann, **ohne** zu raten, steht
seine Voraussetzung jetzt in der App: unter App-Information die Zeile
**Gerät** mit der Architektur, für die die App gerade läuft.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| T1 | **Zuerst, bevor du irgendwas von Hand lädst:** Mehr → **Nach Aktualisierung suchen**, mit der Fassung, die gerade drauf ist | **Build 83 wird angeboten** — mit Buildnummer, Größe (~72 MB) und den Neuigkeiten. **Nicht** mehr der Satz „Der neuesten Veröffentlichung hängt kein installierbares Paket an." **Das ist die Prüfung dieses Builds.** Kommt doch der alte Satz, schreib mir, welche Buildnummer unter App-Information steht. | |
| T2 | **Laden und installieren** antippen | Der Download läuft (über WLAN), danach fragt Android, ob installiert werden soll. Zustimmen → die App ersetzt sich selbst, **die Daten sind alle noch da**. Nichts von Hand, nichts über den Browser. | |
| T3 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| T4 | Dieselbe Seite, unter der Datenbankversion | Eine neue Zeile **Gerät**. Darin steht **`arm64 · 64-Bit`** oder **`arm · 32-Bit`** — ein Klartext, kein `android…`-Kürzel. **Schreib mir, was dasteht**: steht dort `arm64`, kann das kleine 42-MB-Paket ab dem nächsten Build wieder das einzige werden. | |
| T5 | Noch einmal **Nach Aktualisierung suchen** | **„Du bist auf dem neuesten Stand."** | |
| T6 | Auf GitHub die Veröffentlichung **build-81** öffnen | **Zwei** Dateien, nicht drei: `BeeBrain-build-81.apk` (~72 MB) und `BeeBrain-Test-build-81.apk`. Kein `BeeBrain-64bit-…`. | |
| T7 | Dasselbe in der **Test-App** | Sie bietet weiter ihr eigenes Paket an (`-Test-`), nie das echte. Umgekehrt genauso: die echte App nimmt nie das Test-Paket. | |

**Das kann dieser Build noch nicht:**

* **Der Download ist wieder groß** (72 MB statt 42). Über Mobilfunk kann er
  abbrechen; die App kann einen abgebrochenen Download nicht fortsetzen.
  Lad ihn über WLAN.
* **Ein kleineres Paket gibt es gar nicht mehr** — auch nicht zum Laden von
  Hand. Es kommt erst wieder, wenn die Zeile **Gerät** aus T4 belegt, dass
  dein Handy ohne die 32-Bit-Teile auskommt, und dann als **einziges**
  Paket.
* **Die alten Veröffentlichungen 71 bis 75 bleiben unerreichbar** über den
  Knopf — an ihnen hängen weiter zwei Pakete. Das ist ohne Belang: der Knopf
  schaut immer nur auf die **neueste**.

---

## Ganz neu (Build 75) — Schnellrechnung

Am Hoftor steht jemand mit dem Geld in der Hand. Der Rechnungs-Editor kann
alles — vier Reiter, Vorschau, Absender, Layout — und genau das ist dann zu
viel. Darum gibt es jetzt den **Schnellweg**: Kunde wählen, die üblichen
Posten antippen, Rechnung steht.

**Welche Posten die üblichen sind, pflegst du nicht.** Es wird aus deinen
Rechnungen abgelesen: was du oft verkauft hast, steht vorn, und was
**dieser** Kunde schon gekauft hat, steht ganz vorn — beim Händler der
Karton, beim Nachbarn das Glas. Dazu kommen die Posten aus der
**Artikelliste**, auch die, die noch nie auf einer Rechnung standen.

**Auch die Menge je Tipp kommt aus der Vergangenheit.** Wer Honig immer im
Zwölferkarton abgibt, legt mit einem Tipp zwölf Gläser dazu und nicht eines.

**Der Preis ist der aus der Artikelliste** — das ist der, den du pflegst.
Weicht der zuletzt wirklich verkaufte davon ab, steht er klein darunter.
Keiner der beiden wird stillschweigend genommen.

Für diesen Abschnitt brauchst du: **zwei Kunden** im Adressbuch, **zwei
Artikel** in der Artikelliste und **eine Rechnung**, die schon geschrieben
ist (aus Nr. 91 im Jahresdurchlauf) — ohne Vergangenheit hat der Schnellweg
nichts abzulesen.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| S1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| S2 | Reiter **Artikel** → zwei anlegen | **„Glas 500 g"**, Menge `1`, Einheit `Stk`, Preis `5,50`, Steuer `7`. Und **„Karton Honig"**, Menge `12`, Einheit `Stk`, Preis `60,00`, Steuer `7`. | |
| S3 | Den **Plus-Knopf** unten antippen | Im Blatt steht **„Schnellrechnung"** als **erster** Eintrag, darunter klein „Kunde, die üblichen Posten antippen, fertig". | |
| S4 | Antippen | Der Dialog **„Kunde auswählen"** kommt **sofort** — ohne dass du ihn suchen musst. Ganz oben ein **Suchfeld**, darunter die Überschrift **„ZULETZT ABGERECHNET"** mit dem Kunden aus Nr. 91, dann **„ALLE KUNDEN"**. | |
| S5 | Ins Suchfeld zwei Buchstaben tippen | Nur noch die Treffer, **eine** Liste ohne die beiden Überschriften. Das Kreuz rechts leert die Suche wieder. | |
| S6 | Einen Kunden wählen | Der Bildschirm **„Schnellrechnung"**. Oben eine Karte mit dem Namen, darunter **PLZ und Ort**, rechts **„Ändern"**. | |
| S7 | Die Liste darunter | Überschrift **„Die üblichen Posten – 〈Kundenname〉 zuerst"**, darunter der Satz „Antippen legt dazu. Was hier steht, kommt aus den vergangenen Rechnungen und aus der Artikelliste." Dann die Posten: die aus Nr. 91 verkauften **vor** den neuen Artikeln. | |
| S8 | Die Zeile **Karton Honig** | Unter dem Namen: **„60,00 € je Stk · ein Tipp: 12 Stk"**. Bei „Glas 500 g" steht nur **„5,50 € je Stk"** — ein Tipp ist eines, und das muss nicht dastehen. | |
| S9 | **Glas 500 g** antippen | Die Zeile wird **grün** hinterlegt, rechts erscheinen ein **Minus**, die Menge **„1 Stk"** und das Plus. Unten links **„5,50 €"** und **„1 Posten · Preise brutto"**. | |
| S10 | Noch zweimal antippen | **„3 Stk"**, unten **„16,50 €"**. Dann **Karton Honig** einmal antippen: **„12 Stk"**, unten **„76,50 €"** und **„2 Posten"**. | |
| S11 | Beim Glas auf **Minus** | **„2 Stk"**, Summe **„71,00 €"**. Weiter bis **0**: die Menge und das Minus sind weg, die Zeile ist **nicht mehr grün**, und unten stehen wieder **„1 Posten"**. | |
| S12 | Haken **„Bar bezahlt"** setzen | Darunter der Satz „Dann steht die Rechnung gleich auf „bezahlt" und trägt keine Zahlungsfrist." | |
| S13 | **„Rechnung anlegen"** | Passt ein Posten zu einem Lagerposten, kommt die gewohnte Frage **„Aus dem Lager abbuchen?"** — dieselbe wie im Editor, mit Haken je Zeile. Danach unten die Nachricht **„✓ Rechnung 〈Nummer〉 · 〈Betrag〉"** mit dem Knopf **„Öffnen"**. Du bist wieder, wo du vorher warst. | |
| S14 | Auf **„Öffnen"** tippen | Der Rechnungs-Editor mit dieser Rechnung: Nummer, heutiges Datum, der Kunde, die Posten mit den Mengen von eben. Der Haken **„bar bezahlt"** ist gesetzt, der Stand ist **bezahlt**. | |
| S15 | Zurück → Reiter **Rechng.** | Die Rechnung steht in der Liste, Stand **bezahlt**. Ohne den Haken aus S12 stünde dort **Entwurf**. | |
| S16 | Noch einmal Schnellrechnung, **derselbe** Kunde | Die eben verkauften Posten stehen jetzt **vorn** — der Schnellweg hat mitgelernt, ohne dass du etwas gepflegt hast. | |
| S17 | Schnellrechnung, **anderer** Kunde | Jetzt stehen **dessen** Posten vorn. Hat er noch nichts gekauft, ist die Reihenfolge die allgemeine (häufigster zuerst, bei Gleichstand der jüngste). | |
| S18 | Artikelliste: **Glas 500 g** auf `6,00` ändern | In der Schnellrechnung steht **„6,00 € je Stk"** und klein darunter in Orange **„zuletzt verkauft zu 5,50 €"**. Gerechnet wird mit **6,00 €** — der gepflegte Preis gilt, aber du siehst den Unterschied. | |
| S19 | Nichts antippen | **„Rechnung anlegen"** ist **grau** und tut nichts. Eine Rechnung ohne Posten gibt es nicht. | |
| S20 | Den Kunden über **„Ändern"** wechseln | Die gewählten Mengen **bleiben** stehen — wer den Kunden korrigiert, soll nicht neu tippen. Nur die Reihenfolge der Posten richtet sich neu. | |
| S21 | Mehr → Einstellungen → **Rechnungsnummern** → Format auf `RE-{KUNDE:3}-{JAHR}-{NR:3}` | Schnellrechnung anlegen → die Nummer trägt das **Kundenkürzel**, z.B. `RE-MEY-2026-001`. Im gewohnten Editor steht dort `XXX`, weil dort die Nummer vor der Kundenwahl entsteht. Danach das Format zurückstellen. | |
| S22 | **Frische App** (Mehr → alles löschen), dann Schnellrechnung | Statt der Liste steht **„Noch keine üblichen Posten"** mit der Erklärung und dem Knopf **„Zur Artikelliste"**. Artikel anlegen, zurück → die Knöpfe sind da. Der Knopf „Rechnung anlegen" fehlt, solange es nichts zum Antippen gibt. | |

**Was dieser Build noch nicht kann:**

* **Keine Angebote und keine Bestellungen** über den Schnellweg — nur
  Rechnungen. Für die anderen bleibt der Editor.
* **Kein Posten von Hand.** Was nicht in der Artikelliste steht und noch nie
  verkauft wurde, gibt es hier nicht; dafür ist der Editor da (oder du legst
  den Artikel einmal an).
* **Keine Menge zum Eintippen.** Zwölf Gläser sind ein Tipp auf einen
  Zwölferposten oder zwölf Tipps — eine Zahlentastatur gibt es nicht.
* **Kein Rabatt, kein freier Preis.** Der Preis kommt aus der Artikelliste
  bzw. vom letzten Verkauf; ändern geht nur im Editor.
* **Der Beleg wird nicht verschickt und nicht gedruckt.** Die Rechnung
  steht; Mail, Teilen und PDF sind im Editor, über „Öffnen".
* **Die halb getippte Rechnung wird nicht gemerkt.** Wer den Bildschirm
  verlässt, ohne anzulegen, fängt neu an — es ist ja nichts verkauft.

---

## Ganz neu (Build 74) — Frühjahrsvorbereitung in einem Gang

Im Frühjahr fährt man nicht viermal zum Stand: Auswintern, Waben tauschen,
Schiede setzen und Honigraum geben passiert mit demselben Anhänger. Darum
gibt es in der Saison jetzt **eine Gruppe** mit **einer Packliste** für den
ganzen Gang — zusammengefasst, gegen das Lager gehalten, und **Erledigtes
fällt heraus**: Ist der Wabentausch durch, kommen die Mittelwände nicht mehr
mit.

Dazu zwei Änderungen am Imkerjahr: **„Schiede setzen"** ist ein eigener
Schritt geworden (März–Mai), und der **Drohnenrahmen** kommt jetzt dort
dazu, wo er hingehört — beim **Honigraum**, in einem Griff. Der eigene
Schritt heißt deshalb **„Drohnenrahmen ausschneiden"** (Mai–Juli), denn das
Ausschneiden ist die Arbeit, die sich alle drei Wochen wiederholt.

**Nichts davon ist gespeichert.** Die Gruppe nennt nur Aufgabennamen;
Fortschritt, Packliste und Fehlmengen werden gerechnet. Die Haken an der
Packliste gelten für den laufenden Gang und sind beim nächsten Öffnen weg —
die Liste richtet sich dann ohnehin neu nach dem, was offen ist.

**Du prüfst das im Dezember, also im Vorlauf.** Die Gruppe steht erst im
März an; bis dahin erscheint sie unter **„Vorher besorgen"** — als
Einkaufsliste für den ganzen Bestand. Was nur im März–Mai zu sehen ist,
steht unten dabei.

Für diesen Abschnitt brauchst du: **mindestens zwei aktive Völker** und
**einen Lagerposten „Mittelwände"** mit einem Bestand, der **knapp** ist
(z.B. Stückzahl 5 bei 3 Völkern — gebraucht werden 4 je Volk).

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| N1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| N2 | Reiter **Saison** aufmachen | Oben nach der Monatszeile ein neuer Abschnitt **„Vorher besorgen (1)"** mit einer Karte **„Frühjahrsvorbereitung"**. Rechts oben an der Karte **„ab März"**, darunter **„Packliste für alle 〈n〉 Völker"**. **Kein Fortschrittsbalken** — der neue Durchgang hat nicht angefangen. | |
| N3 | Die Karte antippen | Der Bildschirm **„Frühjahrsvorbereitung"**. Oben der Satz, worum es geht, darunter eine Karte **„Ab März"** mit: **„Das steht noch nicht an – die Liste ist zum Besorgen. Gerechnet wird mit allen 〈n〉 Völkern, weil der neue Durchgang bei null anfängt; was im letzten Jahr gemacht wurde, zählt hier nicht."** | |
| N4 | Abschnitt **Packliste** | Darüber **„Für alle 4 Arbeiten an 〈n〉 Völkern"**. Darunter **zehn** Posten mit Kästchen: Stockmeißel, Smoker + Rauchmaterial, Futterteig, Ersatzwaben, Mittelwände, Schiede, Honigraum-Zarge, Absperrgitter, Rähmchen, Drohnenrahmen. | |
| N5 | Die Mengen rechts prüfen | Je Volk: Futterteig **1 kg**, Ersatzwaben **2 Stk**, Mittelwände **4 Stk**, Schiede **2 Stk**, Zarge **1 Stk**, Gitter **1 Stk**, Rähmchen **10 Stk**, Drohnenrahmen **1 Stk** — also bei 3 Völkern 3 kg, 6, 12, 6, 3, 3, 30, 3. Beim **Stockmeißel** und beim **Smoker** steht **keine Menge**: Werkzeug kommt einmal mit. | |
| N6 | Der Stockmeißel | Er steht in **drei** der vier Arbeiten — auf der Liste aber nur **einmal**. Genau das ist der Sinn der Gruppe. | |
| N7 | Die Zeile **Mittelwände** | Klein darunter in Rot: **„5 Stk im Lager · 〈x〉 Stk fehlen"**, die Menge rechts ist **rot** und daneben ein Warndreieck. Unter der Liste ein roter Kasten **„Das reicht nicht:"** mit **„Mittelwände: 〈x〉 Stk"**. | |
| N8 | Im roten Kasten auf **„Mittelwände"** tippen | Der Lagerposten öffnet sich. Bestand hochsetzen (Zugang buchen), zurück → die Zeile ist **grün/grau** statt rot, und der rote Kasten ist weg. | |
| N9 | Einen Posten mit Schaden ansehen | Melde am Posten „Mittelwände" einen Schaden (Mehr → Lager → Schaden melden). In der Packliste steht dann **„〈n〉 Stk im Lager · 〈m〉 Stk kaputt"**, und **gerechnet wird ohne das Kaputte** — eine kaputte Mittelwand kann man nicht einsetzen. | |
| N10 | Ein Posten, den das Lager nicht führt | Bei **Smoker + Rauchmaterial** (oder was du nicht als Lagerposten hast) steht **keine** Unterzeile. Unbekannt ist **keine** Fehlmenge — die App weiß darüber einfach nichts. | |
| N11 | Ein Kästchen abhaken | Der Posten wird **durchgestrichen** und grau. Zurück und wieder hinein → der Haken ist **weg**. So soll es sein: die Haken sind für den Gang, nicht für die Ewigkeit. | |
| N12 | Abschnitt **Arbeiten (4)** | Vier Zeilen in dieser Reihenfolge: **Auswinterung / Frühjahrsdurchsicht**, **Alte Waben austauschen**, **Schiede setzen**, **Honigraum aufsetzen**. Im Vorlauf steht unter jeder nur ihr Zeitraum (**„März – Mai"** usw.) und **kein Pfeil** — antippen tut hier nichts, weil der Stand des neuen Durchgangs noch nicht existiert. | |
| N13 | Weiter nach unten | **Kein** Abschnitt „Noch offen je Volk" — im Vorlauf wäre das bei jedem Volk alles, und das steht schon oben. | |
| N14 | Zurück in die Saison, Abschnitt **„Jetzt dran"** | Im Dezember: **Restentmilbung**. Der Abschnitt **„In einem Gang"** ist **nicht** da — richtig, im Dezember fährt man nicht zur Frühjahrsvorbereitung. | |

**Die beiden Katalog-Änderungen und der laufende Gang sind erst im Frühjahr
zu sehen.** Am schnellsten prüfst du sie, indem du am Handy das Datum
einmal auf **15. März** stellst (Android → Einstellungen → System → Datum
und Uhrzeit, „Automatisch" aus), die App neu aufmachst und danach
zurückstellst.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| N15 | Saison im **März** | Der Abschnitt **„In einem Gang (1)"** steht **ganz oben**, vor „Jetzt dran". An der Karte ein **Fortschrittsbalken** und **„0 von 〈4 × n〉 Handgriffen"**, rechts **„〈n〉 Völker offen"**. „Vorher besorgen" ist weg. | |
| N16 | Die Karte antippen | Oben die Fortschrittskarte: **„0 von 〈4 × n〉 Handgriffen"** und darunter **„4 Arbeiten × 〈n〉 Völker"**. Über der Packliste jetzt: **„Für 〈4 × n〉 offene Arbeiten · Erledigtes ist nicht dabei"**. Die vier Arbeiten haben jetzt **einen Pfeil**. | |
| N17 | **Honigraum aufsetzen** antippen | Die Beschreibung endet mit: **„Dabei kommt der Drohnenrahmen in den Brutraum – beides in einem Griff, sonst muss man das Volk zweimal öffnen."** Im Material steht **Drohnenrahmen 1 Stk je Volk**. | |
| N18 | **Schiede setzen** antippen | Ein eigener Schritt, März–Mai: **„Den Sitz auf die Volksstärke einengen: Schiede neben die besetzten Waben, Leerwaben heraus."**, Material **Schiede 2 Stk je Volk** und **Stockmeißel**. Beim **Wabentausch** stehen die Schiede **nicht mehr** im Material — sonst wären sie doppelt gezählt. | |
| N19 | Eine Arbeit antippen (z.B. **Alte Waben austauschen**) | Die gewohnte Aufgabenseite mit den Völkern. Dort bei **allen** Völkern abhaken, zurück → die Gruppe rechnet neu: der Balken rückt, und in der Packliste sind die **Mittelwände weg**. Der **Stockmeißel bleibt** — die Schiede brauchen ihn noch. | |
| N20 | Abschnitt **„Noch offen je Volk"** | Je Volk eine Zeile mit Name, darunter die noch offenen Arbeiten mit **„ · "** verbunden (z.B. **„Schiede setzen · Honigraum aufsetzen"**), rechts die Anzahl. **Wer am meisten vor sich hat, steht oben**; bei gleichem Stand nach Name. | |
| N21 | Alles abhaken | Oben grün **„abgeschlossen"**, der Balken voll, die Packliste sagt **„Nichts mehr offen – es muss nichts mit."**, und unten steht **„Bei allen Völkern ist alles erledigt"**. In der Saisonliste rutscht die Karte **unter** die offenen. | |
| N22 | Datum auf **15. Juni** stellen, Saison aufmachen | Unter „Jetzt dran" steht **„Drohnenrahmen ausschneiden"** (Mai–Juli) — **nicht mehr** „Drohnenrahmen geben". Antippen: **„Den verdeckelten Baurahmen alle drei Wochen ausschneiden – sonst schlüpfen die Milben wieder aus."**, Material **Stockmeißel** und **Eimer für Drohnenbrut**. Danach das Datum zurückstellen. | |

**Was dieser Build noch nicht kann:**

* ~~**Nur eine Gruppe.** Die Frühjahrsvorbereitung.~~ **Überholt durch Build
  77:** Dazu kamen „Abräumen und behandeln" und „Einwintern". Drohnenrahmen
  und Schwarmkontrolle stehen weiter einzeln.
* **Die Haken an der Packliste werden nicht gespeichert.** Wer die App
  zuklappt, fängt beim Packen von vorn an.
* **Es gibt keinen Zettel zum Ausdrucken** und kein Teilen der Packliste.
* **Der Vorlauf rechnet mit dem heutigen Bestand**, nicht mit den Völkern,
  die du im Frühjahr haben willst. Dafür ist die Einkaufsliste aus Build 73
  da („Völker geplant").
* **Eine frei eingetragene Wabenmaßnahme hakt Wabentausch *und* Schiede ab**
  — beides ist Arbeit an den Waben, und ohne Zuordnung kann die App sie
  nicht trennen. Trag die beiden aus der Saison-Ansicht heraus ein, dann
  bleiben sie getrennt.

---

## Ganz neu (Build 73) — Reparaturbedürftig, Futterbedarf, Einkaufsliste

Drei Dinge, die zusammengehören: **was kaputt ist** zählt nicht mehr als
Bestand, **wieviel Futter die Völker brauchen** rechnet sich aus den
Wiegungen, und **was fürs nächste Jahr eingekauft werden muss** aus dem
Verbrauch des letzten.

**Gespeichert ist fast nichts.** Nutzbar = Bestand minus offene Schäden.
Futterbedarf = Ziel minus letzte Wiegung. Einkaufsliste = Verbrauch je Volk
× geplante Völker minus was da ist. Jede Zahl lässt sich nachrechnen.

Für diesen Abschnitt brauchst du: **einen Lagerposten mit Bestand** (z.B.
Beuten, Stückzahl 10, Mindestbestand 8, Preis je Stück), **ein paar
Abgänge mit Grund „Verbrauch"** in einem Jahr, und **mindestens ein
gewogenes Volk mit Zielgewicht** (Ziel steht in Mehr → Zielgewicht).

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| N1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** (Build 83 setzt Ablegerart und Zielvolk an die Maßnahmen). | |
| N2 | Mehr → Lager → den Posten „Beuten" öffnen | Ein neuer Abschnitt **„Reparaturbedürftig"** unter den Orten, darin **„Alles in Ordnung."** und ein Knopf **„Schaden melden"**. | |
| N3 | **„Schaden melden"** antippen | Ein Fenster: Menge (steht auf `1`), **„Was ist kaputt?"** mit blassem Beispiel „Boden morsch", **„Wo?"** (nur wenn der Posten Orte hat) und Notiz. | |
| N4 | Menge `3`, „Boden morsch", Ort wählen, melden | Oben im Abschnitt rot: **„3 Stk nicht einsatzbereit — 7 Stk nutzbar"**, darunter die Zeile **„3 Stk · Boden morsch"** mit **„Heute gemeldet"** und dem Ort, dazu ein Haken- und ein Papierkorb-Symbol. | |
| N5 | Mehr als da ist melden (z.B. `20`) | Das Fenster lässt es **nicht** durch: rot am Mengenfeld **„Mehr als da ist: Bestand 10 Stk, davon schon 3 Stk gemeldet."** | |
| N6 | „Was ist kaputt?" leer lassen und melden | Rot: **„Was ist kaputt?"** — ohne Schaden geht keine Meldung durch. | |
| N7 | Zurück ins Lager (Liste) | An der Zeile „Beuten" eine **rote Zeile „3 Stk in Reparatur · 7 Stk nutzbar"**. Oben in der Filterleiste ein neuer roter Chip **„Reparatur (1)"**. | |
| N8 | Den Chip **„Reparatur"** antippen | Nur Posten mit offenen Schäden bleiben stehen. Noch einmal antippen → alle wieder da. | |
| N9 | Mindestbestand prüfen | Der Mindestbestand war `8`, nutzbar sind `7` → der Posten steht jetzt **unter Mindestbestand** (rot, „es fehlen 1 Stk"), obwohl 10 im Regal liegen. Genau so soll es sein: 3 davon sind kaputt. | |
| N10 | Am Posten den **Haken** am Schaden antippen | Ein Fenster „Erledigt": **„Was ist mit 3 Stk „Boden morsch" passiert?"** mit **„Ausgemustert"** (rot) und **„Geflickt"** (grün). | |
| N11 | **„Geflickt"** wählen | Meldung „✓ Als geflickt abgehakt". Der Abschnitt zeigt wieder „Alles in Ordnung." und darunter **„1 Schaden erledigt"**. Der **Bestand bleibt 10** — geflickt wird nichts abgebucht. | |
| N12 | Noch einen Schaden melden (`2`, „Deckel verzogen") und diesmal **„Ausgemustert"** | Meldung „✓ Ausgemustert und abgebucht". Der **Bestand sinkt auf 8**, und in den Buchungen steht ein Abgang mit Grund **Schwund** und der Notiz **„Ausgemustert: Deckel verzogen"**. | |
| N13 | Einen Schaden melden und den **Papierkorb** antippen | Ein Fenster: **„Die Meldung verschwindet ganz — für ein geflicktes Teil ist der Haken richtig, nicht das Löschen."** Nach dem Löschen ist die Zeile weg und der Bestand **unverändert**. | |
| N14 | Mehr → Lager → oben das **Rechner-Symbol** (oder Mehr → **„Futter und Einkauf"**) | Ein Bildschirm mit zwei Reitern: **„Futterbedarf"** und **„Einkaufsliste"**. | |
| N15 | Reiter **Futterbedarf** | Oben drei Zahlen: **Völker**, **brauchen Futter**, **am Ziel**. Darunter, wenn etwas fehlt: **„Es fehlen 〈x〉 kg Gewicht"**. | |
| N16 | Der graue Kasten darunter | Solange keine Futterausbeute eingetragen ist: **„Wieviel Futter das ist, steht erst da, wenn in den Einstellungen unter „Futterausbeute" eingetragen ist, wieviel Gewicht ein Kilo deines Futters bringt."** Keine erfundene Kilo-Zahl. | |
| N17 | Mehr → **Futterausbeute** (unter Zielgewicht) | Ein Feld **„Futterausbeute in kg Gewicht je kg Futter"** mit Beispiel `0,75`. Trag `0,5` ein → der Hinweis darunter sagt: **„Gelesen wird 0,5 — für 10 kg Gewicht sind das 20 kg Futter."** Speichern. | |
| N18 | `2` eintragen (über der Grenze) | **„Daraus lässt sich keine Ausbeute lesen – erlaubt sind 0,1 bis 1."** Dasselbe bei Buchstaben. Leeren → **„Leer heißt: Im Futterbedarf steht nur das fehlende Stockgewicht in kg, keine Futtermenge – die wird nicht geraten."** | |
| N19 | Zurück auf Futterbedarf (mit `0,5` gespeichert) | Unter den fehlenden Kilo steht jetzt in Pfirsich **„Dafür etwa 〈doppelt so viel〉 kg Futter"**, und der graue Kasten ist weg. | |
| N20 | Die Völkerliste darunter | Nach **Stand** gruppiert, je Stand „Zusammen 〈x〉 kg". Je Volk der Name, der Satz **„Zuletzt 〈x〉 kg am 〈Datum〉 · Ziel 〈y〉 kg · 〈z〉 kg fehlen"** und rechts die fehlenden Kilo. Völker ohne Stand stehen **am Ende** unter „Ohne Stand". | |
| N21 | Am Volk nach der Wiegung füttern (Maßnahme „Fütterung", `10` kg) und zurück | An der Volkszeile eine **grüne** Zeile **„seit dem Wiegen 10 kg gegeben"**. Die fehlenden Kilo bleiben **unverändert** — ein Kilo Sirup ist kein Kilo Stockgewicht, das sagt nur die Waage. | |
| N22 | Ein Volk ohne Wiegung | Ganz unten der Abschnitt **„Ohne Zahl (n)"** mit dem Grund: **„noch nicht gewogen"** bzw. **„kein Zielgewicht"** — bei beidem mit „ · " verbunden. Antippen führt ans Volk. | |
| N23 | Eine Volkszeile antippen | Das Volk öffnet sich. Zurück → die Zahlen sind **neu gerechnet** (wiegst du dort, ändert sich der Bedarf sofort). | |
| N24 | Reiter **Einkaufsliste** | Oben der Satz, auf dem alles beruht: **„Aus 〈Jahr〉 · 〈n〉 Völker heute · geplant 〈n〉"**, darunter zwei Felder: **„Verbrauch aus"** (Jahr zum Auswählen) und **„Völker geplant"**. | |
| N25 | Die Liste darunter | Je Posten: der Name, darunter klein **„18 kg · 1,5 kg je Volk"** (der Verbrauch des Jahres und je Volk), darunter **„Brauchen 24 kg · 6 kg da · 18 kg kaufen"**. Rechts die Kaufmenge und, wenn ein Preis hinterlegt ist, der Betrag. | |
| N26 | Ein Posten, der reicht | Statt „kaufen" steht grün **„reicht"**, und rechts steht keine Menge. Zu kaufende Posten stehen **oben**, darin das Teuerste zuerst. | |
| N27 | **„Völker geplant"** auf eine größere Zahl setzen und Eingabe abschließen | Die ganze Liste rechnet neu: mehr Völker, mehr Bedarf. `0` oder Buchstaben werden **nicht** übernommen (eine Liste für null Völker wäre überall 0). | |
| N28 | **„Verbrauch aus"** auf ein anderes Jahr stellen | Die Liste rechnet aus dem Verbrauch dieses Jahres. Angeboten werden nur Jahre, in denen **wirklich** etwas verbraucht wurde. | |
| N29 | Die Summe über der Liste | **„〈n〉 Posten nachkaufen"** und darunter **„Zusammen 〈Betrag〉"**. Hat ein zu kaufender Posten **keinen Preis**, steht dahinter **„〈n〉 davon ohne Preis — nicht darin enthalten"**. Keine Summe, die stillschweigend die Hälfte auslässt. | |
| N30 | Einen Posten mit Schaden ansehen | In der Zeile steht zusätzlich **„〈x〉 in Reparatur"**, und die Kaufmenge rechnet **ohne** das Kaputte. | |
| N31 | Eine Postenzeile antippen | Der Lagerposten öffnet sich. Zurück → die Liste ist neu gerechnet. | |
| N32 | Verkauf prüfen | Verkauf eine Rechnung mit Gläsern (Grund **Verkauf**) → die Gläser erscheinen **nicht** auf der Einkaufsliste. Gezählt wird nur, was an die Völker geht: Verbrauch, Eigenbedarf, Schwund. | |
| N33 | Mehr → **Alles löschen** | Danach stehen Lager, Futterbedarf und Einkaufsliste leer da — mit dem Satz „Noch kein Verbrauch" bzw. „Noch keine Völker", nicht mit einer leeren Seite. | |

### Das kann dieser Build noch nicht

* **Der Futterbedarf zieht Fütterungen nicht ab.** Er zeigt sie daneben an.
  Wieviel von einem Kilo Sirup als Gewicht ankommt, weiß nur die Waage —
  nach dem Füttern also noch einmal wiegen.
* **Die Einkaufsliste rechnet mit der heutigen Völkerzahl.** Wieviele Völker
  im Basisjahr standen, steht nirgends. Darum steht die Zahl, mit der
  gerechnet wird, über der Liste.
* **Kein Mittelwert über mehrere Jahre.** Ein Jahr ist die Grundlage; du
  wählst, welches.
* **Reparaturen haben keinen Termin und keine Erinnerung.** Es steht nur da,
  seit wann der Schaden offen ist.
* **Der Lagerwert zählt Kaputtes mit.** Eine Beute mit Loch ist nach dem
  Flicken wieder eine Beute; um wieviel sie heute weniger wert ist, weiß
  niemand.

---

## Ganz neu (Build 72) — Zahlungserinnerungen und Mahnungen

Eine gestellte Rechnung, deren Zahlungsziel vorbei ist, sagt das jetzt
selbst: in der Rechnungsliste rot an der Karte, auf dem Start-Bildschirm als
Zeile, und das Handy meldet sich, wenn der nächste Schritt ansteht. Drei
Stufen — **Zahlungserinnerung**, **1. Mahnung**, **2. Mahnung** —, jede mit
einem Text, der vor dem Verschicken noch dasteht und sich ändern lässt.
Danach ist in der App Schluss; was weiter kommt, ist ein Mahnverfahren.

**Nichts davon ist gespeichert.** Überfällig rechnet die App aus
Fälligkeitstag und den verschickten Stufen. Setzt du die Rechnung auf
bezahlt, ist alles sofort weg — ohne Aufräumen.

Für diesen Abschnitt brauchst du **eine überfällige Rechnung**. Leg sie
dafür an: Rechnung → Datum **drei Wochen zurück** stellen, Zahlungsziel
`14` Tage, Kunde mit E-Mail-Adresse, speichern, Stand auf **gestellt**
schalten. Dann ist sie 7 Tage überfällig.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| N1 | Mehr → App-Information | **Build #83**, Datenbankversion **38** — die Zahlen des Builds, der gerade drauf ist. | |
| N2 | Rechnungen, Chip **alle** | An der überfälligen Karte eine **rote Zeile** mit Uhr-Symbol: **„überfällig seit 7 Tagen · noch nichts verschickt"**, mit einem Pfeil rechts. Unten an der Karte ein neuer Knopf **„Zahlungserinnerung"**. | |
| N3 | Start-Bildschirm aufmachen | Unter „Rechnungen gestellt" eine **rote Zeile „Rechnungen überfällig 1"**. Antippen führt in die Rechnungsliste. (Steht keine Rechnung überfällig, ist die Zeile gar nicht da — keine rote Null.) | |
| N4 | Die rote Zeile an der Karte antippen | Ein Fenster „Rechnung …": **„Fällig war sie am 〈Datum〉 – überfällig seit 7 Tagen."**, darunter **„Noch nichts verschickt."** und unten **„Zahlungserinnerung steht ab 〈Fälligkeit + 7 Tage〉 an."** Schließen. | |
| N5 | Den Knopf **„Zahlungserinnerung"** antippen | Der Text steht schon da, **mit eingesetzten Werten**: die Rechnungsnummer, das Rechnungsdatum, der Betrag, der Fälligkeitstag und `7` als Tageszahl — keine geschweiften Klammern mehr. Darunter die Wahl **„Verschicken" / „Von Hand"** und ein Feld **„Notiz (kommt nicht mit hinaus)"**. | |
| N6 | Auf **„Von Hand"** stellen | Der Satz darunter wechselt zu **„Angerufen, am Stand angesprochen – die Stufe wird nur vermerkt, es geht nichts hinaus."**, und der Knopf heißt jetzt **„Vermerken"**. | |
| N7 | Notiz `am Telefon zugesagt für Freitag` eintippen → **Vermerken** | Meldung **„Zahlungserinnerung vermerkt"**. Die rote Zeile heißt jetzt **„… · Zahlungserinnerung verschickt"**, und der Knopf unten heißt **„1. Mahnung"**. | |
| N8 | Die rote Zeile wieder antippen | Im Verlauf steht **„Zahlungserinnerung · 〈heute〉 · von Hand"** und darunter deine Notiz. Unten: **„1. Mahnung steht ab 〈heute + 10 Tage〉 an."** | |
| N9 | Im Verlauf den **Rückgängig-Pfeil** an der Zeile antippen | Rückfrage **„Zahlungserinnerung zurücknehmen"** mit dem Datum und dem Satz, dass eine verschickte Mail dadurch nicht zurückkommt. **Zurücknehmen** → Meldung, und die Karte steht wieder auf **„noch nichts verschickt"**, der Knopf wieder auf „Zahlungserinnerung". | |
| N10 | Noch einmal **„Zahlungserinnerung"**, diesmal **Verschicken** | Oben steht **„Als Mail an 〈Adresse〉, die Rechnung im Anhang."** Antippen → das Mail-Programm öffnet sich, Betreff **„Zahlungserinnerung zur Rechnung 〈Nummer〉"**, dein Text im Rumpf, **die Rechnung als PDF im Anhang**. Zurück in BeeBrain: die Stufe ist vermerkt, im Verlauf steht als Weg **„als Mail"**. | |
| N11 | Eine zweite überfällige Rechnung bei einem Kunden **ohne** E-Mail-Adresse | Im Mahn-Fenster steht **„Beim Kunden steht keine E-Mail-Adresse – es geht über das Teilen-Blatt, die Rechnung liegt im Anhang."** Verschicken → das Android-Teilen-Blatt kommt. Im Verlauf steht danach **„geteilt"**, nicht „als Mail". | |
| N12 | Die Rechnung auf **bezahlt** schalten | Rote Zeile weg, Mahn-Knopf weg, die Zeile auf dem Start-Bildschirm weg oder eins weniger. Zurück auf **gestellt** → alles wieder da, **mit dem Verlauf von vorher**. | |
| N13 | Mehr → Einstellungen → Abschnitt **Mahnwesen** | Zwei Zahlen: **„Erinnern ab Fälligkeit" 7 Tage** und **„Abstand zur nächsten Stufe" 10 Tage**. Darunter die drei Texte, alle auf **„Vorgabe"**, und die Zeile mit den Platzhaltern. | |
| N14 | „Erinnern ab Fälligkeit" antippen, `0` eintragen | Wird angenommen (null Tage heißt: am Fälligkeitstag selbst). Dann `400` versuchen → **„Zwischen 0 und 365 Tage, bitte als ganze Zahl"**. Wieder auf `7` stellen. | |
| N15 | „Abstand zur nächsten Stufe" antippen, `0` eintragen | Wird **nicht** angenommen: **„Zwischen 1 und 365 Tage…"** — zwei Stufen am selben Tag gibt es nicht. | |
| N16 | **„1. Mahnung"** in der Textliste antippen | Der Standardtext steht im Feld, darunter die Platzhalter mit Erklärung. Hänge `Viele Grüße, {kunde}` an → speichern: Die Zeile sagt jetzt **„eigener Text"**. Beim nächsten Mahnen steht dein Satz da, mit dem Kundennamen eingesetzt. | |
| N17 | Denselben Text wieder **ganz leer** machen → speichern | Meldung **„1. Mahnung: wieder die Vorgabe"**, die Zeile steht wieder auf **„Vorgabe"**. | |
| N18 | Android → Einstellungen → Apps → BeeBrain → Benachrichtigungen | Es gibt jetzt **zwei** Kanäle: **„Wärmeschrank"** und **„Zahlungen"**. Du kannst den einen abschalten und den anderen behalten. | |
| N19 | Auf GitHub die Veröffentlichung **build-72** öffnen | Weiter drei Dateien. Das **64bit**-Paket ist jetzt **42 MB** groß (in Build 71 waren es 51 MB) — es lässt nun auch die 32-Bit-Teile der Zusatzpakete weg. Installieren: ersetzt die vorhandene App, die Daten sind alle noch da. | |
| N20 | ~~Mehr → **Nach Aktualisierung suchen**, noch auf Build 71~~ | **Hinfällig.** Hier stand, Build 72 werde mit 42 MB angeboten. Angeboten wurde gar nichts — bei zwei echten Paketen sagt die App „kein installierbares Paket". Behoben in **Build 76**, siehe den Block ganz oben. | |
| N21 | Alles löschen (Test-App) | Danach ist auch der Mahnverlauf weg: Rechnung neu anlegen, überfällig machen → **„noch nichts verschickt"**. | |

**Das kann dieser Build noch nicht:**

* **Die Meldung kommt nur, wenn die App zwischendurch einmal offen war.**
  Die Weckzeit wird beim Starten der App gesetzt — und nur für eine
  Rechnung, die **schon** überfällig ist und deren nächster Schritt noch
  bevorsteht. Lag der Tag schon in der Vergangenheit, kommt für ihn keine
  Meldung nach; sichtbar ist die Rechnung dann trotzdem, rot in der Liste
  und auf dem Start-Bildschirm.
* **Keine Mahngebühr und keine Verzugszinsen.** Die Mahnung nennt nur den
  Rechnungsbetrag.
* **Teilzahlungen gibt es nicht.** Eine Rechnung ist offen oder bezahlt;
  „500 € von 800 € sind da" lässt sich nicht eintragen, und die Mahnung
  rechnet nichts ab.
* **Nach der 2. Mahnung ist Schluss** — kein Mahnbescheid, keine
  Übergabe an ein Verfahren. Der Verlauf bleibt aber ansehbar.

---

## Ganz neu (Build 71) — ein kleineres Paket zum Laden

> **Überholt durch Build 76.** Das zusätzliche Paket hat den Update-Knopf in
> der App lahmgelegt (die Begründung steht im Block ganz oben) und ist
> wieder weg. Die durchgestrichenen Zeilen unten sind nicht zu prüfen; sie
> bleiben stehen, damit nachvollziehbar ist, was hier falsch versprochen
> wurde.

Das Paket war 72 MB groß und brach über Mobilfunk beim Laden ab. Jetzt hängt
an jeder Veröffentlichung **zusätzlich ein kleineres Paket**:
`BeeBrain-64bit-build-71.apk` mit 51 MB. Es lässt die Flutter-Teile für alte
32-Bit-Geräte weg — dein Handy braucht sie nicht. Beide tragen dieselbe
Buildnummer und dieselbe Signatur, du kannst also jederzeit zwischen ihnen
wechseln, in beide Richtungen, ohne vorher zu löschen.

| # | Was du tust | Was dastehen muss | ✓ |
|---|---|---|---|
| N1 | Auf GitHub die Veröffentlichung **build-71** öffnen | Drei Dateien zum Laden: `BeeBrain-build-71.apk` (72 MB), `BeeBrain-64bit-build-71.apk` (51 MB) und `BeeBrain-Test-build-71.apk`. | |
| N2 | Das **64bit**-Paket laden und installieren | Der Download läuft durch. Die Installation ersetzt die vorhandene App ohne Rückfrage nach dem Löschen — und deine Daten sind alle noch da. | |
| N3 | In der App: Mehr → App-Information | **Build #83**, Datenbankversion **38** — die Zahlen des Builds, der gerade drauf ist. | |
| N4 | ~~Mehr → **Nach Aktualisierung suchen** (noch auf Build 70)~~ | **Hinfällig, und zwar von Anfang an.** Hier stand, es werde Build 71 mit der kleineren Größe angeboten. Das konnte nie passieren: Die Fassung auf dem Handy nimmt **genau ein** Paket, und sobald zwei echte anhängen, bietet sie **keins** an. Darum kam seit Build 71 immer „kein installierbares Paket". Behoben in **Build 76** — siehe den Block ganz oben. | |
| N5 | ~~In der Test-App dasselbe~~ | **Hinfällig** aus demselben Grund. Richtig ist nur: Die Test-App nimmt ausschließlich das `-Test-`-Paket. | |

**Rückblick:** Das kleine Paket war über den Knopf in der App **nie**
erreichbar, nur von Hand über GitHub. Das kam erst mit Build 76 heraus; dort
ist es behoben, und das kleine Paket fällt dafür bis auf Weiteres weg.

---

## Ganz neu (Build 70) — Rechnungen rundherum

Fünf Sachen an Rechnung, Angebot und Brief: Ein Beleg kann von einer
**anderen Anschrift** kommen als vom Betrieb (Marktstand, Hofladen eines
Partners) — gepflegt als eigene Liste, gewählt am Beleg. Eine Rechnung kann
**bar bezahlt** sein; dann steht keine Zahlungsfrist und keine
Bankverbindung drauf, sondern ein Dank. Beim Kunden steht jetzt eine
**E-Mail-Adresse**, und der Versand geht damit in die Mail-App statt ins
Teilen-Blatt. Die Auswertung sagt, **wie oft eine Rechnung kommt** und was
in den nächsten zwölf Monaten zu erwarten ist. Und die **doppelten
Firmenfelder** im Rechnungs-Editor (IBAN, BIC, PayPal, Steuernummer) sind
weg — sie wirkten nur in der Vorschau, das fertige PDF nahm immer die
Einstellungen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Die Liste ist da** | Mehr → Einstellungen → Abschnitt Firma: Unter „Firmendaten" ein Knopf **„Absenderanschriften"** mit dem Erklärtext darüber. Antippen → leere Liste mit dem Satz, wofür das gut ist. | |
| 2 | **Einen Absender anlegen** | Unten rechts **„Absender"** → Name `Hofladen Degen`, Straße `Dorfstraße 4`, PLZ `26197`, Ort `Großenkneten` → speichern. Die Zeile muss **„Dorfstraße 4 · 26197 Großenkneten"** und **„auf 0 Belegen"** zeigen. | |
| 3 | **Eine halbe Anschrift geht nicht** | Noch einen anlegen, aber die PLZ leer lassen → speichern: Es muss eine Meldung kommen, die sagt, dass alle vier Felder gebraucht werden. Nichts wird angelegt. | |
| 4 | **Am Beleg wählbar** | Rechnungen → neue Rechnung → **Reiter 2 („Absender")**: Oben die Karte **„So steht es auf dem Beleg"** mit deinen Firmendaten und einem Knopf „Firmendaten ändern". Darunter die Auswahl **„Von welcher Anschrift"** — vorbelegt mit **„Betriebsanschrift"**, in der Liste auch `Hofladen Degen`. | |
| 5 | **Die Anschrift wirkt auch in der Vorschau** | `Hofladen Degen` wählen → Reiter **„Design"** (dort steht die Vorschau): In der Vorschau müssen oben und in der Rücksendezeile **Hofladen Degen, Dorfstraße 4, 26197 Großenkneten** stehen — nicht der Betriebsname. | |
| 6 | **Konto und Steuernummer bleiben die der Firma** | Dieselbe Vorschau weiter unten: **IBAN, BIC, PayPal und Steuernummer** müssen die **des Betriebs** sein. Geld geht auf dein Konto, auch wenn der Umschlag von anderswo kommt. | |
| 7 | **Im PDF steht es genauso** | Rechnung mit Kunden und einem Posten füllen → speichern → aus der Liste das PDF aufmachen: Kopfzeile, die kleine Zeile über der Empfängeranschrift **und** die Fußzeile müssen `Hofladen Degen` zeigen, die Bankzeile deine IBAN. | |
| 8 | **Auch am Brief** | Mehr → Briefe → neuer Brief: Über dem Empfänger der Abschnitt **„Absender"** mit derselben Auswahl, und darunter die Zeile, die zeigt, was gedruckt wird. `Hofladen Degen` wählen, Brief speichern, PDF aufmachen → dieselbe Anschrift oben. | |
| 9 | **Die Zählung stimmt** | Zurück zu Mehr → Einstellungen → Absenderanschriften: Bei `Hofladen Degen` muss jetzt **„auf 2 Belegen"** stehen (eine Rechnung, ein Brief). | |
| 10 | **Löschen nimmt keinen Beleg mit** | `Hofladen Degen` antippen → löschen: Die Frage muss **die 2 Belege nennen** und sagen, dass sie wieder mit der Betriebsanschrift kommen. Löschen → die Rechnung aufmachen: Reiter „Absender" steht wieder auf **Betriebsanschrift**, und das PDF zeigt den Betrieb. Die Rechnung selbst ist **unverändert** da. | |
| 11 | **Bar bezahlt setzen** | Neue Rechnung, Kunde und ein Posten über `48,00` → Reiter „Absender": unten der Schalter **„Bar bezahlt"**. Anmachen → speichern. In der Liste muss die Rechnung auf **bezahlt** stehen, nicht auf Entwurf oder verschickt. | |
| 12 | **Der Beleg sagt es auch** | Das PDF dieser Rechnung aufmachen: Rechts oben steht **„Bezahlt: bar"** statt „Zahlbar bis: …". Unten, wo sonst die Bankverbindung steht, ein Kasten **„Bar bezahlt — Der Betrag ist bar beglichen. Vielen Dank."** Keine IBAN, kein Zahlungsziel. | |
| 13 | **Die Vorschau zeigt dasselbe** | Dieselbe Rechnung aufmachen, Reiter **„Design"**: In der Vorschau muss unten **„Bar bezahlt. Vielen Dank."** stehen, nicht die Bankzeile. | |
| 14 | **Zurücknehmen geht in beide Richtungen** | In der Liste die Rechnung auf **„offen"** stellen (langes Antippen oder das Status-Menü) → wieder aufmachen: Der Schalter **„Bar bezahlt" muss aus** sein. Umgekehrt: Schalter anmachen und speichern → der Stand springt auf **bezahlt**. | |
| 15 | **Nur an der Rechnung** | Ein **Angebot** anlegen → Reiter „Absender": Der Schalter „Bar bezahlt" darf dort **nicht** stehen. Ein Angebot wird nicht bezahlt. | |
| 16 | **E-Mail beim Kunden** | Neue Rechnung → Reiter „Empfänger": Unter Ort das Feld **„E-Mail"** mit dem Hinweis, dass die Adresse beim Verschicken im Empfängerfeld steht. Eine Adresse eintragen, speichern. | |
| 17 | **Die Adresse bleibt im Adressbuch** | Mehr → Kunden → denselben Kunden aufmachen: Die E-Mail muss dastehen. Und falls du beim Kunden früher eine **Telefonnummer** eingetragen hattest: Sie muss **noch da** sein — bis Build 69 hat der Rechnungs-Editor sie beim Speichern gelöscht. | |
| 18 | **Verschicken geht in die Mail-App** | Die Rechnung in der Liste → **Verschicken**: Es muss die **Mail-App** aufgehen, mit der Adresse des Kunden im Empfängerfeld, Betreff und PDF als Anhang. Unten in der App die Meldung **„Als Mail an …"**. | |
| 19 | **Ohne Adresse das Teilen-Blatt** | Eine Rechnung an einen Kunden **ohne** E-Mail verschicken: Es muss das gewohnte **Teilen-Blatt** kommen und die Meldung **„Zum Teilen gegeben – beim Kunden steht keine E-Mail-Adresse"**. Kein Knopf, der nichts tut. | |
| 20 | **Die Prognose** | Reiter **Stats** → unter „Rechnungen" die Karte **„Wie oft eine Rechnung kommt"**. Hast du weniger als drei Rechnungen in den letzten zwölf Monaten, muss dort der Satz stehen, dass es dafür **drei Rechnungen über mindestens einen Monat** braucht — keine erfundene Zahl. | |
| 21 | **Mit genug Rechnungen rechnet sie** | Trag (in der Test-App) **drei** Rechnungen mit Datum über zwei Monate verteilt ein → Stats: Jetzt müssen **„Rechnungen 3"**, **„etwa alle N Tage eine"** und **„je Rechnung <Betrag>"** dastehen. Rechne einmal selbst nach: N ist der Abstand erste bis letzte geteilt durch zwei. | |
| 22 | **Die nächsten zwölf Monate** | Darunter der zweite Teil **„Die nächsten zwölf Monate"**. Hast du noch kein voriges Jahr in der App, muss dort stehen, dass **ein Vorjahr fehlt**. Gibt es eins, stehen „zu erwarten N Rechnungen", „zusammen <Betrag>", der Hinweis **„für X von 12 Monaten"** und die nächsten drei Monate einzeln. | |
| 23 | **Die doppelten Firmenfelder sind weg** | Rechnung aufmachen → Reiter „Absender": Es darf **kein** Eingabefeld für Firmenname, Straße, PLZ, Ort, Steuernummer, IBAN, BIC oder PayPal mehr geben — nur die **Anzeige** der Firmendaten und den Knopf „Firmendaten ändern". | |
| 24 | **Ohne Firmendaten kein Beleg** | Nur in der Test-App nach dem Alles-Löschen: Rechnung anlegen und speichern wollen, **ohne** vorher Firmendaten einzugeben: Es muss **„Firmendaten fehlen – erst in den Einstellungen anlegen"** kommen. Früher stand dann „Meine Imkerei" auf dem Beleg. | |

**Das kann dieser Build noch nicht:** Eine Absenderanschrift hat **kein
eigenes Logo**, keine eigene Telefonnummer und keine eigene
Steuernummer — nur Name und Anschrift werden ersetzt. Der Barhaken sitzt
**an der Rechnung**, nicht an einem Datum: Wann bar gezahlt wurde, hält die
App nicht fest. Und die Prognose rechnet nur mit Rechnungen; **Bestellungen
und Barkasse** zählt sie nicht mit.

---

## Ganz neu (Build 69) — Honig zukaufen über die Lieferung

Zugekauften Honig musstest du zweimal eintippen: einmal als Einkauf (damit
der Betrag in den Ausgaben steht), einmal als Eimer im Honiglager (damit der
Honig da ist). Jetzt gibt es in der Lieferung eine Karte **„Honig
zugekauft"**: Sorte, Anzahl Eimer, Kilo je Eimer, Preis je Eimer — und
daraus werden Eimer mit eigenem Code. Dazu trennt die Auswertung den Zukauf
**mit** Beleg von dem **ohne**, damit die Ausgaben nichts doppelt zählen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Die Karte ist da** | Mehr → Lager → oben der Lastwagen → neue Lieferung: Zwischen „Beleg" und „Posten" muss die Karte **„Honig zugekauft"** stehen, mit dem Satz „Aus jeder Zeile werden Eimer im Honiglager, jeder mit eigenem Code. Imker und Kaufdatum kommen von oben." | |
| 2 | **Ein Ort für die ganze Lieferung** | Oben im Kopf (nicht mehr unten bei den Posten) muss das Feld **„Wohin geliefert"** stehen, mit dem Satz „Ein Ort für die ganze Lieferung – Posten wie Eimer." Wähle „Keller". | |
| 3 | **Eine Zeile Honig eintragen** | Lieferant `Imkerei Degen`, Datum heute, Betrag brutto `340`, 7 %, dann **„Honig zugekauft"** antippen: Sorte **Sommerblüte**, Eimer `4`, kg je Eimer `24,8`, Preis je Eimer `85`. Unter der Zeile muss **„4 Eimer, zusammen 99,2 kg · 340,00 €"** erscheinen. | |
| 4 | **Die Zeilensumme zählt den Honig mit** | Unten bei den Posten muss die Zeilensumme die 340 € **enthalten** (also „Zeilen 340,00 € · Rechnung 340,00 €"). Trag jetzt noch einen Lagerposten mit Preis dazu — die Summe muss um dessen Betrag wachsen. | |
| 5 | **Speichern macht Eimer** | Speichern → Mehr → Honiglager: Dort müssen **vier** Eimer stehen, Sorte Sommerblüte, jeder **24,8 kg**, jeder mit **eigenem Code**, Herkunft **„Gekauft"**, Imker **Imkerei Degen**, Lagerplatz **Keller**. | |
| 6 | **Der Preis steht je Eimer** | Einen der vier aufmachen: Unter „Honig" muss **85,00 €** als Preis dastehen — nicht 340 €. Vier mal 85 ist die Lieferung, 85 ist der Eimer. | |
| 7 | **Die Spur zur Lieferung** | An demselben Eimer, unter den Stammdaten: die Zeile **„Aus der Lieferung von Imkerei Degen vom …"** mit Lastwagen-Symbol. Antippen → die Lieferung geht auf. Zurück → der Eimer steht wieder da. | |
| 8 | **Von Hand angelegte Eimer haben die Zeile nicht** | Mehr → Honiglager → Eimer anlegen, Herkunft „Gekauft", Imker eintragen → speichern → aufmachen: Die Lieferungs-Zeile darf **nicht** dastehen. Es gibt keinen Beleg, und die App erfindet keinen. | |
| 9 | **Die Lieferung zeigt ihre Eimer** | Die Lieferung aus Nr. 3 wieder aufmachen: In der Karte „Honig zugekauft" muss **„Daraus sind 4 Eimer geworden, 99,2 kg:"** stehen, darunter die vier Codes mit Sorte, Kilo und Preis, und der Satz, dass ein Eimer im Honiglager geändert wird, nicht hier. Die **Eingabezeile ist leer** — sie kommt nicht zurück. | |
| 10 | **Zweimal speichern legt dazu, nicht drüber** | In derselben Lieferung noch eine Zeile Honig: **1** Eimer, `25` kg, ohne Preis → speichern → wieder aufmachen: Jetzt stehen **fünf** Eimer da. Die ersten vier müssen **dieselben Codes** haben wie vorher. (Anders als die Lagerposten, die beim zweiten Speichern ersetzt werden — an einem Eimer hängt der Code auf dem Deckel.) | |
| 11 | **Ohne Preis bleibt ohne Preis** | Der fünfte Eimer muss in der Liste mit **„ohne Preis"** dastehen, und im Honiglager darf an ihm **kein** Preis stehen — keine 0,00 €. | |
| 12 | **Der Beleg geht, der Honig bleibt** | In der Lieferung oben **löschen**: Die Frage muss sagen, dass die **5 zugekauften Eimer im Honiglager bleiben, nur ohne Lieferung dahinter**. Löschen → Mehr → Honiglager: Die fünf Eimer sind **noch da**. Einen aufmachen: die Lieferungs-Zeile ist **weg**. | |
| 13 | **Die Ausgaben zählen nicht doppelt** | Reiter Stats → Abschnitt **Ausgaben**: Unter der Jahressumme müssen jetzt **zwei** Zeilen stehen können — **„darin Honigzukauf: …"** für den Honig, der an einer Lieferung hängt (er steckt schon in der Summe), und **„dazu Honigzukauf: …"** für Eimer ohne Lieferung (der kommt obendrauf). Nach Nr. 12 hängt keiner mehr an einer Lieferung, also darf nur noch „dazu" dastehen. | |
| 14 | **Eine leere Zeile macht keinen Eimer** | Neue Lieferung → „Honig zugekauft" → Zeile dazu, aber **Anzahl oder kg leer lassen** → speichern: Es darf **kein** Eimer entstehen. | |

**Das kann dieser Build noch nicht:** Eine Zeile zugekauften Honigs lässt
sich nach dem Speichern **nicht mehr ändern** — die Eimer sind entstanden,
und geändert oder gelöscht werden sie im **Honiglager**, einzeln. Der
Zustand der neuen Eimer ist **„Geschleudert"**, also der Anfang der Kette:
Was der Kollege schon gemacht hat, weiß die App nicht, und sie rät nicht.
Und der Zukauf hat **keine eigene Warengruppe im Lager** — zugekaufter Honig
ist ein Eimer, kein Lagerposten.

---

## Ganz neu (Build 68) — Barzahlung abwarten und Kartons mit ausbuchen

Zwei Dinge, die bisher an der Bestellung fehlten. Erstens: Es gab nur
„ausgeliefert" (bucht nichts) und „ohne Rechnung erledigt" (bucht und ist
vom Tisch) — den Fall „Ware ist raus, Geld kommt bar, aber noch nicht"
konnte die App nicht. Jetzt bucht sie die Gläser aus und lässt den
Merkzettel trotzdem offen stehen. Zweitens: **Kartons** gehen mit raus. Die
App weiß jetzt, wieviele, und bucht sie mit ab.

Prüf das zuerst. Nummer 1 und 2 richten es ein, danach reicht **eine**
Bestellung mit Gläsern.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 1 | **Kartonposten anlegen** | Mehr → Lager → Neuer Posten → Warengruppe **„Kartons"** → die Abschnittsüberschrift muss **„Für welche Gläser?"** heißen (nicht „Welches Glas?") und der Satz darunter von Kartons sprechen. Füllgewicht `500 g`, Einheit Stk, Name „Karton 500 g" → speichern. Dann über eine Buchung **10 Stück** zugehen lassen. | |
| 2 | **Gläser je Karton** | Mehr → Einstellungen → Abschnitt **Bestellungen** → Feld **„Gläser je Karton"**: Es muss `250:20, 500:12, 1000:6` dastehen. Lass es so und speichere. (Tipp einmal Unsinn hinein — der Hinweis darunter muss sagen, was davon gelesen wird.) | |
| 3 | **Das Blatt zeigt die Kartons** | Mehr → Bestellungen → eine Bestellung über **12 Gläser à 500 g** → erst **„ausgeliefert"** (den Weg gibt es nur an einer gelieferten Bestellung — die Ware ist raus, das sagt das Blatt), dann Knopf **„wartet auf Barzahlung"**. Im Blatt muss stehen: „Aus dem Lager gehen 12 Gläser und 1 Karton", darunter die Glaszeile **und** die Zeile „500 g · 1 Karton für 12 Gläser". | |
| 4 | **Aufgerundet, nicht abgeschnitten** | Dieselbe Bestellung auf **13 Gläser** ändern → wieder „wartet auf Barzahlung": Es müssen **2 Kartons** dastehen. Dreizehn Gläser passen nicht in einen, und ein halb leerer zweiter wird trotzdem vom Stapel genommen. | |
| 5 | **Gebucht wird beides** | Im Blatt **„Ausbuchen und auf Geld warten"** → Meldung nennt Gläser **und** Kartons. Dann Mehr → Lager: Der Glas-Posten ist um 13 kleiner, der Karton-Posten um 2. | |
| 6 | **Der Zettel bleibt offen** | Zurück in die Bestellliste, Filter **„offen"**: Die Bestellung muss **noch dastehen**, mit der Marke **„wartet auf Bargeld"** und dem Satz **„Bargeld fehlt – seit heute"**. Sie darf **nicht** unter „erledigt" stehen. | |
| 7 | **Nicht zweimal drängen** | An derselben Karte: Die Marke **„Rechnung fehlt"** darf **nicht** zusätzlich dastehen, und der Satz „Rechnung fehlt seit …" auch nicht. Es fehlt Geld, nicht ein Beleg. Am Start-Bildschirm darf sie ebenfalls nicht unter „Rechnung fehlt" auftauchen. | |
| 8 | **Zweimal setzen verdoppelt nichts** | Noch einmal „wartet auf Barzahlung" → ausbuchen. Der Lagerbestand muss **derselbe** sein wie nach Nr. 5 (nicht noch einmal 13 weniger), und der Satz muss weiter „seit heute" sagen — nicht von vorn anfangen. | |
| 9 | **Bar bezahlt** | An der Karte **„bar bezahlt"** → sie geht nach „erledigt", Marke **„erledigt"**. Im Lager müssen die Buchungen **stehenbleiben** — die Gläser sind weg, das Geld ist jetzt auch da. | |
| 10 | **Zurücknehmen holt beides zurück** | Noch eine Bestellung auf denselben Weg bringen → an der Karte **„zurücknehmen"**: Die Meldung muss Gläser **und** Kartons getrennt nennen („12 Gläser und 1 Karton kommen zurück"), nicht eine Zahl daraus machen. Danach steht die Bestellung wieder ganz offen (kein „wartet auf Bargeld", kein „erledigt"), und beide Lagerbestände sind wieder wie vorher. | |
| 11 | **Ohne Karton-Posten wird keiner erfunden** | Bestellung über **250-g-Gläser** (dafür gibt es keinen Karton-Posten) → „wartet auf Barzahlung": Im Blatt muss eine Zeile stehen, dass für **250 g** kein Karton gebucht wird, und im Lager darf sich kein Karton-Posten bewegen. Dasselbe, wenn du im Feld aus Nr. 2 die Zeile `500:12` löschst: Dann wird auch für 500 g keiner gebucht. | |
| 12 | **Der alte Weg kann es auch** | An einer weiteren Bestellung **„ohne Rechnung erledigt"** → im Blatt müssen die Kartons jetzt genauso dastehen und mitgebucht werden. Das „nur abhaken, nichts buchen" darunter muss weiter nichts buchen. | |

**Das kann dieser Build noch nicht:** Wer die Bestellung über **„Rechnung
daraus machen"** abrechnet, bucht nur die **Gläser** — die Kartons gehen
dort nicht mit ab, und sie stehen auch nicht als Posten auf der Rechnung.
Kartons werden nur über die beiden direkten Wege gebucht („ohne Rechnung
erledigt" und „wartet auf Barzahlung"). Und „wartet auf Barzahlung" ist
keine Teilzahlung: Entweder das Geld ist da oder nicht, einen Betrag kann
man nicht hinterlegen.

---

## Ganz neu (Build 67) — Ableger mit Spur, Schwarm, Königin mit Schritten

Bis Build 66 war ein Ableger ein Volk wie jedes andere: Du hast es von Hand
angelegt, und woher es kam, stand höchstens in der Notiz. Jetzt zeigt die
App die **Abstammung** — nach oben das Muttervolk, nach unten, was daraus
geworden ist. Dazu zwei Dinge, die vorher nur in der Notiz standen: **wie
viele Waben** aus dem Muttervolk gegangen sind, und **welcher Schritt** an
der Königin dran war.

Prüf das zuerst — es ist das, was sich geändert hat. Die Nummern 13–23
brauchen zwei Völker; leg sie notfalls schnell über Völker → „Neues Volk"
an (Teil 2 macht es gründlich).

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 13 | **Beim ersten Volk kein leeres Dropdown** | Lösch alles (Mehr → ganz oben) → Völker → Neues Volk → Abschnitt **Abstammung**: Dort darf **kein** Auswahlfeld stehen, sondern der Satz „Das erste Volk hat kein Muttervolk…". Ein Knopf, der nichts anbietet, wäre ein falsches Versprechen. | |
| 14 | **Gebildet aus: die Auswahl** | Zweites Volk anlegen und speichern → wieder aufmachen → Abstammung → „Gebildet aus" → erster Eintrag muss **„nicht von hier"** sein, danach die anderen Völker. Das Volk selbst darf **nicht** in seiner eigenen Liste stehen. | |
| 15 | **Ableger bilden** | Volk 1 aufmachen → Abstammung → Knopf **„Ableger bilden"** → im Dialog (seit Build 83: Art, Spendervölker, Stand, Datum) nichts umstellen, nur bei Volk 1 **Waben** `3` eintragen → **Bilden**. Die App springt in den neuen Ableger. | |
| 16 | **Der Ableger kam richtig an** | Im neu geöffneten Volk: Art steht auf **„Ableger"**, Standort und Aufstellungsort sind die der Mutter, Nummer ist die aus dem Dialog, und unter Abstammung steht **<Volk 1> · 3 Waben** mit Pfeil nach oben, darüber das Bildungsdatum. Königin-Jahrgang und Herkunft müssen **leer** sein — die der Mutter zu übernehmen wäre geraten. | |
| 17 | **Die Schwächung steht am Muttervolk** | Zurück zu Volk 1 → Verlauf: Es muss eine Maßnahme **„Ableger gebildet"** dastehen, in der Zeile **„3 Waben abgegeben"** und die Notiz mit dem Namen des Ablegers. Am **Ableger** darf diese Zeile *nicht* im Verlauf stehen — die Waben sind beim Muttervolk weg, nicht beim Ableger da; beim Ableger steht sie unter **Abstammung**. | |
| 18 | **Daraus gebildet** | Volk 1 → Abstammung: unter „Daraus gebildet:" steht der Ableger mit Pfeil nach unten und seiner Art. Bilde einen zweiten Ableger → danach muss dort **„Daraus gebildet (2):"** stehen. | |
| 19 | **Antippen führt hin** | In Volk 1 die Zeile „Daraus gebildet" antippen → der Ableger geht auf. Zurück → im Ableger die Zeile mit <Volk 1> unter Abstammung antippen → Volk 1 geht auf. | |
| 20 | **Kein Kreis** | Im **Ableger** unter „Gebildet aus" nachsehen: Volk 1 steht drin (das ist richtig), aber der Ableger selbst nicht. Dann in **Volk 1** nachsehen: der **Ableger darf dort nicht** zur Auswahl stehen — sonst wären beide gegenseitig ihre Mutter. Bilde einen Ableger **vom Ableger** und prüf in Volk 1, dass auch dieser Enkel nicht auftaucht. | |
| 21 | **Zurück auf „nicht von hier"** | Im Ableger „Gebildet aus" auf **„nicht von hier"** stellen → speichern → wieder aufmachen: Die Abstammungszeile ist weg. (Vorher ging das Wegnehmen gar nicht.) | |
| 22 | **Muttervolk löschen nimmt den Ableger nicht mit** | Volk 1 löschen → der Ableger muss **noch dastehen**, mit derselben Nummer und demselben Stand, nur ohne Abstammung. Ein Ableger ist ein Volk, das am Stand steht — dass seine Mutter weg ist, ist kein Grund, ihn mitzunehmen. | |
| 23 | **Art „Schwarm"** | Neues Volk → Art: Es müssen **vier** Chips stehen — Wirtschaftsvolk, Ableger, **Schwarm**, MiniPlus, in dieser Reihenfolge. Beim eigenen Schwarm zusätzlich unter Abstammung das Volk eintragen, aus dem er kam; beim fremden Schwarm auf „nicht von hier" lassen. | |
| 24 | **Königin: die Schritte** | An einem Volk → Maßnahme → Art **„Königin"** → es erscheint der Abschnitt **„Was ist passiert"** mit acht Chips: Zelle gegeben, geschlüpft, zugesetzt, begattet, gezeichnet, weiselrichtig gesehen, umgeweiselt, weisellos. Einen antippen → er färbt sich. **Nochmal antippen → die Wahl ist wieder weg.** | |
| 25 | **Jahrgang und Herkunft nur beim Zusetzen** | Im selben Abschnitt: Bei **„zugesetzt"** und **„umgeweiselt"** erscheinen darunter die Felder **Jahrgang** und **Herkunft**. Bei „begattet", „gezeichnet" oder „geschlüpft" dürfen sie **nicht** erscheinen — da sitzt dieselbe Königin schon im Volk. | |
| 26 | **Die Rückfrage nach dem Speichern** | Volk mit Königin „Jahrgang 2025" → Maßnahme „Königin" → „zugesetzt" → Jahrgang `2026`, Herkunft „Eigenzucht" → **Speichern**. Es muss fragen: **„Königin am Volk nachziehen?"** — mit dem, was heute dasteht, und dem, was neu dastehen soll. | |
| 27 | **„Nein, so lassen" lässt es so** | Dieselbe Rückfrage mit **„Nein, so lassen"** beenden → am Volk steht weiter **Jahrgang 2025**. Die Maßnahme bleibt trotzdem gespeichert. | |
| 28 | **„Nachziehen" zieht nach** | Noch eine Maßnahme, diesmal **„Nachziehen"** → Meldung „✓ Königin am Volk nachgezogen" → am Volk steht **Jahrgang 2026 · Eigenzucht**. | |
| 29 | **Keine Frage ohne Anlass** | Maßnahme „Königin" → „begattet" → speichern: Es darf **keine** Rückfrage kommen. Ebenso wenn du bei „zugesetzt" Jahrgang und Herkunft leer lässt, und ebenso, wenn genau das schon am Volk steht. | |
| 30 | **Eine alte Maßnahme ändern fragt nicht** | Die Maßnahme aus Nr. 28 wieder aufmachen, Notiz ändern, speichern → **keine** Rückfrage. Wer eine alte Maßnahme berichtigt, will nicht die heutige Königin überschreiben. | |
| 31 | **Waben nur beim Ableger** | Maßnahme → Art **„Ableger gebildet"** → Abschnitt **„Ableger"** mit den Art-Chips und „Waben aus dem Muttervolk" (bis Build 82 hieß er „Waben" und hatte nur das Feld). Bei jeder anderen Art darf er **nicht** da sein. Umgekehrt: „Was ist passiert" gibt es nur bei Art „Königin". | |
| 32 | **Die Schritte sind deine Liste** | Mehr → Verzeichnisse → **„Schritte an der Königin"**: alle acht stehen da, lassen sich umbenennen, umsortieren, ausblenden, und du kannst eigene anlegen. Blende „Zelle gegeben" aus → am Maßnahmen-Bildschirm ist der Chip weg. **Aber:** Jahrgang und Herkunft zieht die App nur bei „zugesetzt" und „umgeweiselt" nach, nicht bei einem selbst angelegten Schritt — das hängt daran, was der Schritt bedeutet, nicht wie er heißt. | |
| 33 | **Die Zahlen unten** | Mehr → App-Information: **Build #83**, **Datenbankversion 38**. | |

**Das kann dieser Build noch nicht:** Ablegerbildung und Königinnenzucht
stehen **nicht** in „Jetzt im Bienenjahr" — die Saison-Liste kennt sie noch
nicht, du gehst über das Volk. Eine Zuchtserie („zehn Zellen aus Volk 3")
gibt es nicht; jeder Schritt steht am Volk, an dem er passiert ist.
(Der Stand des Ablegers und die Art, auf die er gebildet wurde, ließen sich
in Build 67 noch nicht wählen — **seit Build 83 beides**, siehe den Block
ganz vorn.)

---

## Noch offen aus Build 66 — große Schrift

Steht hier, bis du es abgehakt hast. Mit der groß gestellten Schrift aus dem
Kopf dieses Blattes prüfst du es beim Durchgehen sowieso mit. Drei Dinge
gingen vorher kaputt, und nach allen drei suchst du überall:

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 34 | **Der Schwebeknopf deckt nichts zu** | In jeder Liste (Völker, Rechnungen, Kunden, Artikel, Briefe, Honiglager, Lager, Einkäufe, Bestellungen, Dateien, Orte) **ganz nach unten** scrollen: Die letzte Zeile muss **lesbar und antippbar** bleiben, nicht unter dem runden Knopf liegen. | |
| 35 | **Keine Überschrift läuft aus dem Bild** | Auf jedem Bildschirm oben und bei jeder Karte mit Symbol: Der Text muss umbrechen, nicht rechts abgeschnitten sein. | |
| 36 | **Chips brechen um** | Filterleisten (Zustand, Status, Art) und die Chip-Reihen in den Formularen: Sie müssen in die nächste Zeile rutschen, nicht gestaucht oder abgeschnitten werden. | |
| 37 | **Codes und Beträge werden kleiner, nicht abgeschnitten** | Eimer-Code (`SO-042`), Rechnungsbeträge, Lagerwert: Sie müssen vollständig dastehen, notfalls etwas kleiner. | |

---

# Teil 1 — Von null anfangen

Das Fundament. Ohne das stehen später die Rechnungen ohne Absender und die
Eimer ohne Ort da.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 38 | **Alles löschen** | Mehr → ganz oben der Knopf, der alles löscht (nur in der Test-App) → bestätigen. Danach: alle Listen leer, Start-Bildschirm ohne Karten. | |
| 39 | **Firmendaten** | Mehr → Firmendaten: Name, Mail, Telefon, Website, Adresse, Steuernummer, Bank, PayPal eintragen → speichern → wieder aufmachen: steht alles noch da? | |
| 40 | **Rechnungsnummern** | Mehr → Rechnungsnummern: Vorlage festlegen → unten muss die **Vorschau der nächsten Nummer** stehen. | |
| 41 | **Orte anlegen** | Mehr → Orte → anlegen: **„Hausstand"** (nur Bienenstand), **„Keller Regal"** (hier liegt was), **„Wärmeschrank"** (hier wird gearbeitet → Wärmeschrank), **„Abfüllplatz"** (hier wird gearbeitet → abfüllen). Je Ort eine Notiz dazu. | |
| 42 | **Jede Auswahl zeigt nur ihre eigenen Orte** | Am Volk darf unter „Standort" **kein** Lagerort („Keller Regal") auftauchen; am Eimer unter „Ort" **kein** Bienenstand. Der Standort kommt seit Build 82 aus der Liste „Bienenstände", der Aufstellungsort von den Völkern, die Lagerorte aus der Liste „Orte". | |
| 43 | **Ort umbenennen zieht überall mit** | An „Hausstand" den Stift → „Hausstand 1": Der Satz muss **vorher sagen**, was es trifft. Danach: Steht das Volk am neuen Namen? Der Eimer im Keller auch? Ein gedrucktes Schild noch gültig? | |
| 44 | **Löschen ist gesperrt, solange etwas darauf steht** | Im selben Dialog der Mülleimer an einem Ort, an dem ein Volk oder ein Eimer steht → er muss **stehenbleiben** und sagen, wo der Name noch steht. | |
| 45 | **Artikel anlegen** | Reiter Artikel → drei anlegen: „Honig 500 g Glas", „Honig 250 g Glas", „Kerze" — mit Preis, Einheit und MwSt.-Satz. | |
| 46 | **Lagerposten anlegen** | Mehr → Lager → anlegen: ein Glas-Posten mit **Füllgewicht 500 g**, Sorte, Etikett, Verschluss (daran hängt später das Leergut beim Abfüllen), dazu „Mittelwände", „Futtersirup", „Ameisensäure 60 %". Mindestbestand setzen. | |
| 47 | **Bestand auf einen Ort buchen** | Am Glas-Posten → Zugang 200 Stück, Grund, **Ort „Keller Regal"** → der Bestand muss **am Ort** stehen, nicht nur als Gesamtzahl. | |
| 48 | **Kunden anlegen** | Reiter Kunden → zwei anlegen. Die Kundennummer vergibt die App — prüf, dass die zweite weiterzählt. | |
| 49 | **Vorlage wählen** | Reiter Vorlagen → „DIN 5008 Standard" anwenden. Dann einmal **Eigene Vorlage erstellen** aufmachen: Logo, Kopfbild, Farben, Schriftgrößen, Felder auf der Vorschau mit dem Finger verschieben. | |
| 50 | **Zielgewicht je Stockgröße** | Mehr → Völker → Zielgewicht in kg eintragen (z. B. Zander 10er: 35 kg). Das braucht Teil 3 am Jahresende. | |
| 51 | **Sichern** | Mehr → Sichern: eine Datei schreiben und wegschicken. Mach das **jetzt**, wo wenig drinsteht — dann kannst du am Ende das Zurücklesen prüfen, ohne den Durchgang zu verlieren. | |

---

# Teil 2 — Die Völker anlegen

Von jeder Art mindestens eines. Gern mehrere Wirtschaftsvölker — die Liste
und die Saison-Aufgaben zeigen erst mit mehreren, ob sie stimmen.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 52 | **Die Nummer zählt je Stand** | Völker → Neues Volk → Standort „Zuhause", Aufstellungsort „Wirtschaftsstand": Im Feld „Nr." steht die nächste freie Nummer **an diesem Stand**. Aufstellungsort wechseln → die Zählung fängt neu bei 1 an. Eine selbst getippte Zahl bleibt stehen. | |
| 53 | **Der Name entsteht** | Ins Feld „Kürzel" `WS` tippen → unter dem Namensfeld steht `Heißt „1 WS Zuhause"`. Ohne Kürzel steht der Aufstellungsort ausgeschrieben da. Das Kürzel gilt für **alle** Völker an diesem Aufstellungsort — prüf es am zweiten Volk dort. | |
| 54 | **Drei Wirtschaftsvölker** | Art „Wirtschaftsvolk", Stockgröße setzen, Königin mit Jahrgang und Herkunft, Standort „Zuhause"/„Wirtschaftsstand". Alle drei speichern. | |
| 55 | **Ein MiniPlus** | Art „MiniPlus", eigener Aufstellungsort („Begattungsstand"). | |
| 56 | **Ein zugekauftes Volk** | Art „Wirtschaftsvolk", Abstammung auf **„nicht von hier"** — so steht ein Zukauf da. | |
| 57 | **Ableger und Schwarm kommen im Jahr** | Ableger in Nr. 71, Schwarm in Nr. 75. Hier nur nachsehen, dass alle vier Art-Chips da sind. | |
| 58 | **QR-Code und Stockkarte** | An einem Volk: QR-Code und Stockkarte als PDF ansehen, Etikett drucken. | |
| 59 | **Aufkleber und Chip** | Mehr → Aufkleber → für ein Volk einen anlegen und drucken. Dann Mehr → Scannen → **NFC-Chip** beschreiben und wieder einlesen: Er muss zum Volk führen. | |
| 60 | **Die Liste filtert** | Völker → Chips alle / aktiv / abgegeben / eingegangen. Setz ein Volk auf „abgegeben" und prüf, dass es aus „aktiv" verschwindet, aber nicht aus „alle". | |

---

# Teil 3 — Das Bienenjahr

Ab hier geht es der Reihe nach durchs Jahr. Das Geschäft steht an der
Stelle, wo es anfällt.

## März / April — Auswinterung, Wabentausch, Schiede

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 61 | **Jetzt im Bienenjahr** | Start-Bildschirm → Karte „Jetzt im Bienenjahr": Für März/April müssen **Auswinterung**, **Alte Waben austauschen** und **Schiede setzen** dastehen, darunter „Als Nächstes" die zwei Folgemonate. Steht gerade ein anderer Monat an, tippe die Aufgabe über die Saison-Liste an. | |
| 61a | **In einem Gang** | Saison-Liste → ganz oben der Abschnitt **„In einem Gang"** mit **„Frühjahrsvorbereitung"**: eine Packliste für alle vier Frühjahrsarbeiten. Vor März steht sie unter **„Vorher besorgen"** (siehe den Block „Ganz neu (Build 74)" oben). | |
| 61b | **Eigene Schritte und Stichtag** | Den Gang öffnen: oben die Zeile **Stichtag** (setzen → steht auf der Karte mit „in N Tagen"), darunter **Eigene Schritte**. Trag „Beuten reinigen" ein, hak es ab, geh heraus und wieder hinein — der Haken ist noch da. Im nächsten Jahr steht der Schritt wieder offen. Eine Meldung zum Stichtag kommt **nicht**. | |
| 61c | **Nichts steht doppelt** | Die vier Frühjahrsarbeiten dürfen **nur** im Gang stehen, nicht zusätzlich einzeln unter „Jetzt dran". Dasselbe im Sommer für Honigernte und Varroa Sommer, im Herbst für Einfütterung und Wintervorbereitung. | |
| 62 | **Eine Aufgabe aufmachen** | „Auswinterung" antippen: Es müssen **alle Völker mit ihrem Stand** dastehen, dazu die **Packliste** (Stockmeißel, Smoker, Futterteig 1 kg je Volk, Ersatzwaben 2 Stück je Volk) und **„Das fehlt im Lager"** mit dem Weg dorthin. | |
| 63 | **Durchsicht eintragen** | An einem Volk → Maßnahme → Art **„Durchsicht"** → Brutwaben `4`, besetzte Waben `7`, Sanftmut `4`, Königin gesehen ✓, Schwarmzellen aus, Foto anhängen, Notiz → speichern. Im Verlauf muss die Zeile mit allen Zahlen dastehen. | |
| 63a | **Diktieren statt tippen** | Bei derselben Maßnahme unter „Notiz" den Knopf **Diktieren**: sprechen, der Satz steht im Feld. Noch einmal diktieren → der zweite Satz kommt hinten dazu. Abbrechen lässt das Feld, wie es war. Steht kein Knopf da, fehlt dem Handy die Spracheingabe (siehe den Block „Ganz neu (Build 78)" oben). | |
| 64 | **Wabentausch mit Lagerabgang** | Maßnahme → Art **„Wabenerneuerung"** → speichern: Die App muss fragen, ob sie **Mittelwände** abbuchen soll. Ja → im Lager müssen sie fehlen. | |
| 64a | **Schiede setzen** | Saison-Liste → **„Schiede setzen"** (eigener Schritt seit Build 74, März–Mai): Packliste **Schiede 2 Stück je Volk** und **Stockmeißel**. Beim Wabentausch stehen die Schiede **nicht** mehr mit. Trag den Schritt **aus der Saison-Ansicht heraus** ein — dann bleibt er vom Wabentausch getrennt. | |
| 65 | **Honig zukaufen — mit Beleg** | Mehr → Lager → oben der Lastwagen → Lieferant, Betrag brutto, 7 %, **Beleg fotografieren**, Ort „Keller" → Karte **„Honig zugekauft"**: Sorte, Anzahl Eimer, kg je Eimer, Preis je Eimer → speichern. Im Honiglager müssen die Eimer stehen, jeder mit eigenem Code; am Eimer die Zeile **„Aus der Lieferung von …"**. Danach Reiter Stats → Abschnitt „Honig": Der Zukauf muss in Euro **und je kg** dastehen. | |
| 66 | **Honig zukaufen — ohne Beleg** | Für den Honig, zu dem es keine Rechnung gibt: Mehr → Honiglager → Eimer anlegen → Herkunft **„Gekauft"**, Imker eintragen, **Gesamtpreis oder €/kg** eintippen — das andere rechnet sich. Dieser Eimer hat **keine** Lieferungs-Zeile. In den Ausgaben muss er unter **„dazu Honigzukauf"** stehen, der aus Nr. 65 unter **„darin Honigzukauf"**. | |
| 66a | **Material liefern lassen** | Dieselbe Maske, diesmal **Lagerposten**: Rechnungsnummer, 19 %, Haken „bezahlt" aus, zwei Zeilen mit Posten, Menge und Preis → speichern. Dann: Liegt die Ware im Lager? Kam die Frage **„Preis im Lager mitziehen?"**, und steht danach der **Netto**-Preis am Posten? | |
| 67 | **Ein Brief** | Reiter Briefe → neuer Brief an den Honiglieferanten: Empfänger, Zusatzzeile, Betreff, Anrede, Text, Gruß, Faltmarken **aus** → speichern → zurück → wieder aufmachen: Text **und** die Faltmarken-Einstellung müssen dastehen. Dann drucken oder als PDF senden. | |

## April / Mai — Honigraum mit Drohnenrahmen

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 68 | **Honigraum aufsetzen** | Saison-Liste → „Honigraum aufsetzen": In der Beschreibung muss stehen, dass **der Drohnenrahmen dabei mit in den Brutraum** kommt, und in der Packliste **Honigraum-Zarge, Absperrgitter, 10 Rähmchen und 1 Drohnenrahmen je Volk**. Dann je Volk eine Maßnahme eintragen. | |
| 68a | **Drohnenrahmen ausschneiden** | Ab **Mai** steht in der Saison-Liste **„Drohnenrahmen ausschneiden"** (Mai–Juli) — das ist die wiederkehrende Arbeit, nicht das Einsetzen. Packliste: **Stockmeißel** und **Eimer für Drohnenbrut**. | |
| 68b | **Blühkalender füllen** | Mehr → **Blühkalender** → **+ Pflanze**: **Raps** am Hausstand, ab 28. April bis 20. Mai. Siehst du draußen, dass es anfängt: Zeile antippen → **Gesehen** → Datum von heute. Ab zwei Beobachtungen rechnet der Kalender mit **deinen** Tagen statt mit dem eingetragenen Zeitraum (siehe den Block „Ganz neu (Build 79)" oben). Was gerade blüht, steht als grüne Zeile unter den Saison-Aufgaben an dem Stand. | |
| 69 | **Material kommt vor der Ernte** | Mehr → Lager → Lieferung eintragen (wie Nr. 66), diesmal 500 g-Gläser und Kartons. Prüf, dass der Bestand am **Ort** ankommt, den du angibst, und dass die Gläser danach am Start-Bildschirm nicht mehr unter „Unter Mindestbestand" stehen. | |

## Mai / Juni — Schwarmkontrolle, Ableger, Königinnen, Schwärme

Das Herz des Jahres — und das, was Build 67 neu kann.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 70 | **Schwarmkontrolle** | Saison-Liste → „Schwarmkontrolle" (alle 7–9 Tage): Packliste mit Ablegerkasten. Dann an einem Volk Maßnahme → Art **„Schwarmkontrolle"** → **Schwarmzellen ✓** → speichern. Im Verlauf muss „Schwarmzellen" dastehen. | |
| 71 | **Ableger bilden** | Am Volk mit Schwarmzellen → Abstammung → **„Ableger bilden"** → Art **Brutableger**, 3 Waben, Datum → Bilden. Das ist Nr. 15–19 des Build-67-Blocks und Z2–Z6 des Build-83-Blocks; wenn du die schon abgehakt hast, nur noch: Steht der Ableger in der Völkerliste, und zählt die Karte oben am Start-Bildschirm ihn unter „Ableger"? | |
| 71a | **Sammelbrutableger aus mehreren Völkern** | An einem zweiten Volk mit Schwarmzellen → **„Ableger bilden"** → Art **Sammelbrutableger** → **„Volk dazu"** und ein drittes Volk wählen → bei beiden je 2 Waben → als Standort **den Ablegerstand** wählen → Bilden. Danach: An beiden Spendervölkern steht je eine Maßnahme mit „2 Waben abgegeben", der Ableger steht am Ablegerstand mit dessen nächster Nummer, und unter seiner Abstammung stehen beide Völker. | |
| 72 | **Königin ziehen — der ganze Weg** | An dem Ableger die Schritte der Reihe nach als **je eine Maßnahme „Königin"** eintragen, mit Datum ein paar Tage auseinander: **Zelle gegeben** → **geschlüpft** → **begattet** → **gezeichnet** → **weiselrichtig gesehen**. Danach im Verlauf: Alle fünf stehen untereinander, jede mit ihrem Schritt im Text, die neueste oben. So liest du am Stand ab, wie weit die Königin ist. | |
| 73 | **Königin zusetzen und umweiseln** | Am MiniPlus eine Maßnahme „Königin" → **zugesetzt** mit Jahrgang und Herkunft → nachziehen lassen. An einem Wirtschaftsvolk eine → **umgeweiselt** mit neuem Jahrgang → nachziehen lassen. Beide Male muss am Volk danach die **neue** Königin stehen. | |
| 74 | **Weisellos** | An einem Volk Maßnahme „Königin" → **weisellos** → speichern: keine Rückfrage, und am Volk ändert sich die Königin **nicht**. Im Verlauf steht „weisellos" — das ist die Angabe, mit der du wiederkommst. | |
| 75 | **Einen Schwarm einlogieren** | Völker → Neues Volk → Art **„Schwarm"**, Stand eintragen. **Eigener Schwarm:** unter Abstammung das Volk eintragen, aus dem er kam → am Muttervolk muss er dann unter „Daraus gebildet" stehen. **Fremder Schwarm:** auf „nicht von hier" lassen. | |
| 76 | **Ein Angebot schreiben** | Reiter Rechng. → Neu → **Angebot** → Kunde, zwei Positionen aus den Artikeln → Vorschau aufziehen → speichern. Danach: Steht es unter „Angebote"? Lässt es sich vom Start-Bildschirm aus **in eine Rechnung umwandeln**, und gehen Kunde und Positionen mit? | |

## Juni bis August — Honigernte

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 77 | **Ernte eintragen** | Am Volk → Maßnahme → Art **„Honigernte"** → Menge `18`, Einheit kg → speichern. Die App muss fragen, ob sie den Honig **gleich als Eimer anlegen** soll. Ja. | |
| 78 | **Der Eimer** | Im angelegten Eimer: Die App hat den **Code** vergeben (z. B. `SO-042`) — der wird auf den Deckel geschrieben. Sorte, Einwaage oder Gebinde, Wassergehalt, Zustand prüfen und ergänzen. | |
| 79 | **Lagerplatz = Ort + Platznummer** | Am Eimer → Lagerplatz → Ort **„Keller Regal"** aus der Auswahl, Platznummer `1` → oben muss **„Keller Regal · 1"** stehen. Scanner und Ort-Blatt müssen den Eimer unter beidem finden. | |
| 80 | **Code lesen statt tippen** | Honiglager → Code eingeben: alle Wege einmal — **tippen**, **aus dem Kamerabild lesen** (die App erkennt die Handschrift auf dem Deckel), **abfotografieren**. | |
| 81 | **Etiketten drucken** | Honiglager → Etiketten drucken: zehn auf einen Bogen, Code groß im Klartext. | |
| 82 | **Zustand abhaken** | Am Eimer: geschleudert → Melitherm durch → Wärmeschrank ein → aus → zurück in die Kette. Jeder Haken muss sich **zurücknehmen** lassen. Im Verlauf steht jeder Schritt mit Datum. | |
| 83 | **Wärmeschrank** | Eimer hineinstellen: Stunden (erstes Mal, danach als Vorschlag), und was danach geschieht (nichts oder durchs Melitherm). Dann **Start-Bildschirm**: Zeile „Wärmeschrank: 1 Eimer drin, um 14:30 durch", antippen führt ins Honiglager. | |
| 84 | **Maßnahmen im Schrank** | Am Eimer im Schrank: „drehen" oder „tauschen" nach x Stunden, y-mal. Die Erinnerung läuft über den Stecker — siehe Nr. 108. | |
| 85 | **Melitherm** | Einen kandierten Eimer markieren → Melitherm → Takt in Minuten und wie oft → starten. Der Takt **erinnert nur**, er hält den Lauf nicht an. Lauf abbrechen und einmal durchlaufen lassen. | |
| 86 | **Leerer Eimer steht nicht im Schrank** | Einen Eimer im Schrank ganz abfüllen oder leer buchen → die Zeile am Start-Bildschirm ist weg, im Verlauf steht „aus dem Wärmeschrank · Eimer ist leer", und es kommt **keine** Meldung mehr. | |
| 87 | **Abfüllen** | Am Eimer → Abfüllen: Entnahme buchen → die **Gläser gehen ins Lager**, das **Leergut geht ab** (dafür braucht der Posten das Füllgewicht aus Nr. 46). Dann die Abfüllung **rückgängig** machen und prüfen, dass beide Buchungen weg sind. | |
| 88 | **Leere Eimer sind ausgeblendet** | Honiglager: Ein leer gebuchter Eimer darf nicht in der Liste stehen, bis du leere Eimer einschaltest. Der Satz über der Liste muss sagen, dass welche ausgeblendet sind — und wie viele. | |

## Juli bis September — Behandeln, einfüttern, verkaufen

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 89 | **Varroabehandlung** | Saison-Liste → „Varroabehandlung (Sommer)" → Packliste (Ameisensäure 200 ml je Volk, Schwammtuch, Schutzbrille, Bodenschieber). Dann am Volk Maßnahme → Art **„Varroabehandlung"** → Mittel „Ameisensäure 60 %", Menge `200`, Einheit ml → speichern → die App muss fragen, ob sie das Mittel **abbuchen** soll. | |
| 90 | **Einfütterung** | Maßnahme → Art **„Fütterung"** → Menge `15`, Einheit kg → abbuchen lassen. Prüf im Lager, dass der Futtersirup fehlt. | |
| 90a | **Futterbedarf** | Mehr → **Futter und Einkauf** → Reiter Futterbedarf: je Stand „Zusammen 〈x〉 kg", je Volk „Zuletzt … · Ziel … · 〈z〉 kg fehlen". Völker ohne Wiegung oder ohne Ziel stehen unten unter „Ohne Zahl" mit dem Grund. Mit eingetragener **Futterausbeute** steht daneben, wieviel Futter das wäre. Nach dem Füttern: die grüne Zeile „seit dem Wiegen … gegeben" erscheint, die fehlenden Kilo bleiben — erst das Wiegen ändert sie. | |
| 91 | **Rechnungen schreiben** | Reiter Rechng. → Neu → **Rechnung** → Kunde aus dem Adressbuch, zwei Positionen aus den Artikeln → die **Vorschau läuft mit** → aufziehen → speichern, als Mail senden, teilen, drucken. Die App muss fragen, ob sie die **Gläser gleich abbuchen** soll. | |
| 91a | **Schnellrechnung** | Plus-Knopf → **Schnellrechnung**: Kunde wählen (zuletzt abgerechnete stehen oben), die üblichen Posten antippen, Haken **bar bezahlt**, **Rechnung anlegen**. Die Rechnung steht sofort auf **bezahlt**; die Lagerfrage kommt wie im Editor. Die Posten und ihre Mengen kommen aus deinen bisherigen Rechnungen und aus der Artikelliste — siehe den Block „Ganz neu (Build 75)" oben. | |
| 92 | **Status weiterschalten** | Rechnungen → Chips alle / Entwurf / versandt / bezahlt. Eine Rechnung von Entwurf bis bezahlt durchschalten — auch vom Start-Bildschirm aus. | |
| 92a | **Überfällig und mahnen** | An einer gestellten Rechnung das Datum so zurückstellen, dass das Zahlungsziel vorbei ist → rote Zeile an der Karte („überfällig seit … Tagen"), rote Zeile auf dem Start-Bildschirm, Knopf **„Zahlungserinnerung"**. Durch alle drei Stufen gehen (Erinnerung, 1., 2. Mahnung) — einmal verschicken, einmal von Hand vermerken, einmal zurücknehmen. Nach der 2. Mahnung ist der Knopf weg, der Verlauf bleibt. Auf **bezahlt** schalten → alles weg. | |
| 93 | **Bestellungen (Kundenwünsche)** | Mehr → Bestellungen → anlegen: Kunde, Zeilen mit Sorte und Gläsern je Größe, Wunschtermin (spätestens), geplanter Liefertermin, Notiz. Dann den Stand durchschalten: geplant → nicht geliefert → ausgeliefert → abgerechnet → erledigt. | |
| 94 | **Versprochen und frei** | Mehr bestellen, als im Lager liegt → am Start-Bildschirm muss **„Mehr versprochen als da"** erscheinen, und an der Bestellung die Warnung „Versprochen und frei". | |
| 95 | **Rechnung aus der Bestellung** | An einer Bestellung → **Rechnung daraus machen**: Kunde und Zeilen gehen mit. An einer anderen → **ohne Rechnung erledigen** (Geld ging in die Hand), einmal **mit** und einmal **ohne** Lagerbuchung. | |
| 96 | **Die Barkasse am Monatsende** | Reiter Stats → **Einnahme eintragen**: Betrag, woher (Markt, Hofverkauf, PayPal), Notiz. Dann unter „Zusammen": Die **Monatsübersicht** muss Rechnungen **und** Kasse zeigen. Trag für zwei Monate je zwei Einnahmen ein und prüf, dass die Monate richtig trennen. | |

## Oktober / November — Wintervorbereitung und Inventur

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 97 | **Wintervorbereitung** | Saison-Liste → „Wintervorbereitung" → Packliste (Mäusegitter, Spanngurt je Volk) → je Volk eine Maßnahme „Sonstiges" mit Notiz. | |
| 98 | **Wiegen** | Am Volk → Maßnahme → Art **„Wiegen"** → Gewicht eintragen. Mach das an allen Völkern, eines absichtlich **ohne**. | |
| 99 | **Stockgewicht in der Auswertung** | Reiter Stats → **Stockgewicht**: je Volk am Jahresende, wer **am Ziel** ist und wer **darunter** (Ziel aus Nr. 50), und welche Völker **nicht gewogen** wurden — das Volk aus Nr. 98 muss dort stehen. | |
| 100 | **Vorjahresvergleich** | Trag an einem Volk eine Wiegung mit einem Datum **im Vorjahr** ein → im Stockgewicht muss der Vergleich zum Vorjahr erscheinen. | |
| 101 | **Handlung ausführen** | Mehr → **Buchungsregeln** ansehen: welche Posten abgehen, welche entstehen, Menge je Stück, je Glasgröße getrennt. Dann Mehr → **Handlung ausführen** → Wachs einschmelzen oder Kerzen ziehen: Stückzahl, Größe, Sorte → gebucht wird, was die Regel vorgibt. | |
| 102 | **Inventur** | Mehr → Lager → an einem Posten **Inventur**: gezählten Bestand eintragen → die App bucht die **Differenz**. Die Buchung muss sich zurücknehmen lassen. | |
| 102a | **Reparaturbedürftig** | Am Lagerposten → Abschnitt **Reparaturbedürftig** → „Schaden melden": Menge, was kaputt ist, wo. Danach steht im Lager „〈x〉 in Reparatur · 〈y〉 nutzbar", der Chip **Reparatur** filtert darauf, und der **Mindestbestand rechnet mit der nutzbaren Menge**. Abhaken: **Geflickt** bucht nichts, **Ausgemustert** bucht als Schwund ab. Mehr melden als da ist, geht nicht. | |
| 103 | **Umlagern** | Einen Posten von „Keller Regal" an einen anderen Ort umlagern → beide Orte müssen danach stimmen. Ein Posten darf an **mehreren** Orten liegen. | |
| 104 | **Am Ort nachsehen** | Mehr → Orte → „Keller Regal" → **Am Ort**: welche Eimer hier stehen, welches Material hier liegt, welche Völker hier sind — alles gerechnet aus den Buchungen. Mit Etikett zum Drucken. | |

## Dezember / Januar — Restentmilbung und Jahresabschluss

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 104a | **Am Bienenstand nachsehen** | Mehr → **Bienenstände** → einen Stand → **Am Stand**: Adresse und Koordinaten (mit „In der Karte öffnen" und „Kopieren"), wem das Land gehört, die Notiz, was hier gerade blüht, und wer hier steht — je Aufstellungsort mit den Nummern, den **Lücken** dazwischen („Frei: 3") und doppelten Nummern in **rot**. | |
| 105 | **Restentmilbung** | Saison-Liste → „Restentmilbung" (brutfreie Zeit, **nur einmal je Winter**) → Packliste (Oxalsäure 50 ml je Volk) → je Volk eine Maßnahme „Varroabehandlung" → abbuchen lassen. | |
| 106 | **Die Auswertung im Ganzen** | Reiter Stats von oben nach unten: **Zusammen** (Rechnungen und Kasse, Monate), **Honig** (je Sorte abgefüllt und im Eimer, Zukauf, Durchschnitt, Top-Kunden), **Stockgewicht**, **Ausgaben** (Einkäufe des Jahres, je Lieferant, Vorsteuer, noch offen, und der Honigzukauf getrennt in „darin" und „dazu"). Die Jahresliste oben muss alle Jahre zeigen, in denen etwas passiert ist. | |
| 106a | **Einkaufsliste fürs nächste Jahr** | Mehr → **Futter und Einkauf** → Reiter Einkaufsliste: Oben die Grundlage („Aus 〈Jahr〉 · 〈n〉 Völker heute · geplant 〈n〉"), je Posten der Verbrauch des Jahres und je Volk, dazu „Brauchen … · … da · … kaufen" (oder grün „reicht"). Die geplante Völkerzahl ändern → alles rechnet neu. Die Summe sagt, wenn Posten **ohne Preis** nicht darin enthalten sind. Verkaufte Gläser stehen **nicht** darauf. | |
| 107 | **Offene Posten und Nachlegen** | Start-Bildschirm: **Offene Rechnungen, Bestellungen, Angebote** — Status mit einem Tipp weiterschalten. Außerdem **Nachlegen** und **Unter Mindestbestand** (dafür einen Posten unter den Mindestbestand buchen). | |

---

# Teil 4 — Werkzeuge, Ablage, Einstellungen

Das, was nicht an einem Monat hängt. Geh es am Ende durch.

| # | Was | So prüfst du es | Notiz |
|---|---|---|---|
| 108 | **Stecker am Wärmeschrank (Tapo)** | Mehr → Stecker am Wärmeschrank: Adresse und Konto eintragen, **Verbindung prüfen**. Das Passwort wird **nicht** auf dem Handy gespeichert — prüf, dass nach dem Verlassen des Bildschirms nichts davon dasteht. | |
| 109 | **Scannen, alle drei Wege** | Mehr → Scannen: **Sucher** (Kamera), **QR-Code vom Foto**, **NFC-Chip**. Eine **unbekannte** Nummer muss beim ersten Mal zuzuordnen sein (Volk, Eimer oder Ort) und danach immer dorthin führen. | |
| 109a | **Widget auf dem Startbildschirm** | Startbildschirm lange tippen → Widgets → **BeeBrain** aufhängen. Es zeigt die offenen Rechnungen, die Summe, die Entwürfe, bis zu drei Namen und bis zu vier Schnellknöpfe. Einen Knopf antippen → die **Schnellrechnung** geht mit Kunde und Posten vorbelegt auf, **ohne** dass schon etwas angelegt ist (siehe den Block „Ganz neu (Build 81)“ oben). | |
| 110 | **Aufkleber** | Mehr → Aufkleber: für Ort, Volk, Eimer, Regal; Nummer von Hand oder automatisch. Ausgewählte drucken oder teilen, einen Aufkleber wieder **lösen**. | |
| 111 | **Chip beschreiben** | Am Eimer, am Volk und auf dem Ort-Blatt je einen Chip beschreiben und wieder scannen. Brich einmal mitten im Beschreiben ab → es muss eine **Meldung** kommen, nicht still schiefgehen. Und ein Chip ohne Nummer darf nicht erfunden werden. | |
| 112 | **Schild drucken (3D)** | Mehr → Schild drucken (3D): Vorlage (Volk, Eimer, Stand, Ort, Platzhalter), Inhalt wählen, Befestigung (Nur Platte, Zwei Löcher, Magnet, Klemme), Maße in Millimeter → **STL-Datei teilen**. Die Datei muss im Slicer **ohne Reparatur** aufgehen. | |
| 113 | **Dateien** | Mehr → Dateien: eine Mappe anlegen, ein PDF und ein Foto hinterlegen → drucken, öffnen, teilen, umbenennen, Notiz, Mappe wechseln, löschen. Eine hinterlegte Datei ist eine **Kopie** — das Original bleibt, wo es war. Prüf auch, was bei einer Datei passiert, die nicht druckbar ist. | |
| 114 | **Verzeichnisse** | Mehr → Verzeichnisse: Zustände, Honigsorten, Lager-Kategorien, Buchungsgründe, **Maßnahmen am Volk**, **Schritte an der Königin**, **Ablegerarten** (neu in Build 83), Handlungen am Lager. Je Verzeichnis: umbenennen, umsortieren, Farbe, eigener Eintrag, ausblenden, **auf Werk zurücksetzen**. | |
| 115 | **Weitere Einstellungen** | Mehr: **Wann ein Eimer leer ist** (Tara in Gramm), **Wärmeschrank** (Stunden erstes Mal, Stunden danach, ab wann „zu lange drin"), **Bestellungen** (nach wie vielen Tagen „Rechnung fehlt", Gläser je Karton), **Mahnwesen** (Tage ab Fälligkeit, Abstand zur nächsten Stufe, die drei Texte), **Futterausbeute** (kg Gewicht je kg Futter). | |
| 116 | **Fehlerberichte** | Mehr → Fehlerberichte: abgelegte Berichte kopieren, per Mail schicken, löschen. Erscheint am Start-Bildschirm **„Beim Lesen schiefgegangen"**, muss dort stehen, welche Daten es waren. | |
| 117 | **Daten aus dem Rechnungsgenerator** | Mehr → Daten übernehmen: Absender, Bankdaten, Farben. Das Logo geht nur über eine Datei. | |
| 118 | **Aktualisierung** | Mehr → Aktualisierung: nach einer neuen Fassung suchen. Steht die neueste drauf: **„Du bist auf dem neuesten Stand."** Steht eine ältere drauf, wird sie **angeboten** — der Satz vom fehlenden installierbaren Paket darf nicht mehr kommen. Installieren darf sie sich **nur auf Knopfdruck**, nie von allein. | |
| 119 | **Die Zahlen am Ende** | Mehr → App-Information: Name **BeeBrain** (in der Test-App „BeeBrain Test"), Version **1.0.0**, Build **#82**, Datenbankversion **37**, **Gerät** `arm64 · 64-Bit` oder `arm · 32-Bit`. Die Zeilen „API-Version" und „Status" sind weg. | |
| 120 | **Zurücklesen** | Mehr → Zurücklesen → die Datei aus Nr. 51: Es muss **vorher fragen**, dass der Bestand ersetzt wird. Danach ist die App im Stand von Teil 1 — das ist die Probe, dass die Sicherung trägt. **Mach das zuletzt**, es wirft diesen Durchgang weg. | |
| 121 | **Schrift zurückstellen** | Android → Einstellungen → Anzeige → Schriftgröße zurück auf normal. Sonst prüfst du den nächsten Build mit großer Schrift. | |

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
* **Zum Stichtag kommt keine Meldung.** Er steht in der App, erinnert aber
  nicht; Android-Meldungen gibt es nur für den Wärmeschrank.
* **Diktieren gibt es nur an Freitextfeldern.** Zehn Stellen, alle unter dem
  Feld mit einem Knopf „Diktieren" — Zahlen, Auswahllisten und Datumsfelder
  bleiben zum Tippen. Mitgeschrieben wird nicht, während du sprichst.
* **Keine Zuchtserie.** Jeder Schritt an der Königin steht am Volk, an dem
  er passiert ist. „Zehn Zellen aus Volk 3" gibt es als eigene Liste nicht.
* **Kein Kalender.** „Jetzt im Bienenjahr" geht nach Monat, nicht nach
  Termin. Einen Termin für den 12. Mai kann man nicht setzen.
* **Kein Auslesen von Bestellungen aus WhatsApp oder Mail** — alles
  offline, alles von Hand. Spracheingabe gibt es seit Build 78, den
  Blühkalender seit Build 79.
* **Der Blühkalender bringt keine Pflanzen mit** und meldet nichts aufs
  Handy. Er rechnet nur mit dem, was du einträgst und draußen siehst —
  Wetter und Vorjahresvergleich kennt er nicht.
* **Die Schnellrechnung kann nur Rechnungen** — keine Angebote, keine
  Bestellungen, keinen Posten von Hand und keinen freien Preis. Dafür ist
  der Rechnungs-Editor da.
* **Meldungen** gibt es nur für den Wärmeschrank, über den Stecker. Ohne
  Stecker kommt keine.
* **Beim Ableger bilden wandert die Nummer nicht mit.** Setzt du ihn auf
  einen anderen Stand, bekommt er dort die nächste freie Nummer — ziehst du
  ihn **später** um, bleibt seine alte Nummer stehen, bis du sie änderst.
