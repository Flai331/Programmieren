# BeeBrain am Gerät prüfen

Stand: Build 141 · 31. Dezember 2026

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
| **Zuhause** | Wirtschaftsstand, Reihe 1 mit **10 Plätzen** (Nr. 1–11) | 3 Wirtschaftsvölker (1, 2, 3) | dazu ein Fegling |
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

**Der Stern ★ sagt, was nur dein Handy zeigen kann.** 131 der Zeilen
tragen ihn: Kamera und Lupe, NFC-Chips, Scannen, Meldungen, Drucken,
Teilen, der Stecker am Wärmeschrank, das Mikrofon, das Widget, die große
Schrift, Sicherungsdateien. Für diese Prüfungen gibt es keinen Ersatz —
was dort liegen bleibt, findet niemand sonst. **Hast du wenig Zeit, nimm
die Sternzeilen zuerst.**

Eine Zeile **ohne** Stern heißt nur: dafür braucht es kein Gerät. Sie
heißt **nicht**, dass die Sache schon geprüft wäre — zu vielen gibt es
einen Test im Code, zu manchen nicht.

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

Am Ende stellst du die Schrift zurück (Nr. 465).

**Unter „Mehr“ ist seit Build 126 alles zugeklappt.** Dort stehen nur noch
Überschriften; was darunter liegt, erscheint erst, wenn du die Überschrift
antippst. Steht in einer Prüfzeile also „Mehr → Blühkalender“ oder
„Mehr → Wärmeschrank“, dann klapp erst die Überschrift auf, unter der es
liegt — **das ist kein Fehler des Wegs, sondern der Weg.** Was du einmal
aufgeklappt hast, bleibt offen, auch nach dem Schließen der App.

## Neu in dieser Fassung

Damit du zuerst prüfen kannst, was sich geändert hat — die Zeilen stehen
trotzdem an ihrer Stelle im Jahr und nicht noch einmal hier.

* **Ganz neu (Build 141)** — **BeeBrain steht jetzt in „Öffnen mit".**
  Tippst du irgendwo eine Sicherungsdatei an — in der Dateien-App, als
  Anhang in der Mail, im Download-Ordner —, steht **BeeBrain** in der
  Liste der Apps, mit denen du sie öffnen kannst. Die App geht dann von
  selbst auf den **Sicherungsbildschirm**, liest die Datei und zeigt
  **dieselbe Rückfrage wie sonst** („so viel steht drin, so viel ist
  jetzt in der App"). **Eingespielt wird erst auf dein Ja** — ohne
  Rückfrage passiert nie etwas, weil Zurücklesen alles überschreibt.
  **Dasselbe für die Vorlage aus dem Rechnungsgenerator**: Die ist auch
  eine JSON-Datei. BeeBrain sieht hinein und erkennt selbst, was es ist —
  Sicherung → Sicherungsbildschirm, Vorlage → *Daten übernehmen*. Du
  musst sie also nicht mehr über *Datei aussuchen* suchen.
  **Was du wissen musst:** Android kennt beim Antippen in der Dateien-App
  **nur den Dateityp**, nicht den Namen. Darum steht BeeBrain künftig bei
  **jeder** `.json`-Datei in der Liste, nicht nur bei den eigenen
  Sicherungen. Tippst du eine fremde JSON an, sagt BeeBrain das in einem
  Satz und macht nichts.
  **Was dieser Build noch nicht kann:** Die Anmeldung bei Android und das
  Abholen der Datei liegen in Kotlin und lassen sich hier nicht mit Tests
  absichern — ein Android gibt es im Bau nicht. Dass BeeBrain überhaupt
  in der Liste steht, ist **nur am Gerät zu prüfen**: Nr. 8294 bis 8296.
  **Neu zu prüfen am Gerät: Nr. 8294, 8295, 8296.**
  **Berichtigt**: **Nr. 6** (Build #141).

* **Ganz neu (Build 140)** — **„Der Dateiwähler ist schon auf" kommt
  nicht mehr, wenn er zu ist.** Das war ein echter Fehler: Die App merkt
  sich, dass sie auf eine Dateiauswahl wartet, und ließ die Merkung nur
  durch die Antwort des Wählers wieder los. Blieb die aus — weil Android
  die App im Hintergrund abgeräumt hat, während du im Wähler warst —,
  blieb die Merkung für immer stehen. Danach war *Datei aussuchen* auf
  diesem Bildschirm **tot**, bis du die App ganz neu gestartet hast.
  **Jetzt gibt es einen zweiten Weg:** Kommt die App zurück nach vorn und
  hat niemand geantwortet, ist der Wähler zu und es kam nichts — das
  zählt wie Abbrechen, und der Knopf geht wieder.
  **Dasselbe gilt für die Spracheingabe**, die am gleichen Haken hing.
  **Was dieser Build noch nicht kann:** Diese Änderung liegt in Kotlin
  und lässt sich hier nicht mit Tests absichern — ein Android gibt es im
  Bau nicht. Sie ist **nur am Gerät zu prüfen**: Nr. 8293.
  **Neu zu prüfen am Gerät: Nr. 8293.**
  **Berichtigt**: **Nr. 6** (Build #140).

* **Ganz neu (Build 139)** — **die App führt dich durch die Prüfliste.**
  Im Gerätetest steht oben rechts ein neues Symbol, das Dreieck im Kreis.
  Tippst du es an, geht die Liste zu, und unten steht ein **Band**: die
  Prüfzeile, die gerade dran ist, mit Haken, Kamera, Notizfeld und
  **Weiter**. Die App darüber bedienst du ganz normal — du führst die
  Erklärung dort aus, wo sie hingehört. **Weiter** schaltet auf die
  nächste Zeile **und bringt dich selbst auf den Bildschirm**, um den es
  geht. Kein „Hin da" mehr zum Antippen.
  **Warum das fehlte:** Bisher war die Prüfliste eine Liste von 546
  Zeilen, durch die du dich selbst durchsuchen musstest — aufklappen,
  lesen, „Hin da", zurück, die nächste suchen. Jetzt hältst du das Handy
  und arbeitest ab.
  **Die Reihenfolge ist das Bienenjahr**, so wie die Liste steht:
  Februar, März, April und weiter. Steht der Schalter auf *Nur die
  Sternzeilen*, führt er nur durch die 128.
  **Du kannst jederzeit aufhören** (Kreuz im Band) und stehst beim
  nächsten Start wieder an derselben Zeile. Das Band lässt sich mit dem
  Pfeil **zuklappen**, wenn du mehr von der App sehen willst — Zeile und
  „Weiter" bleiben stehen.
  **Was dieser Build noch nicht kann:** Deine **Fotos** gehen beim
  *Ergebnis ausgeben* immer noch **nicht** mit — in der Datei steht nur
  „(2 Bilder)". Das kommt erst, wenn du es bestellst.
  **Neu zu prüfen am Gerät: Nr. 8286 bis Nr. 8292.**
  **Berichtigt**: **Nr. 6** (Build #139) und **Nr. 829** (Dateiname).

* **Ganz neu (Build 138)** — **„Wo was steht“ lässt sich wieder auf
  Werkseinstellung stellen.** Oben rechts steht jetzt ein zweites Symbol,
  der Pfeil im Kreis, neben dem Ordner. Er fragt erst nach und stellt dann
  **Leiste, Gruppen, Reihenfolge und alle Namen** so, wie die App sie
  ausliefert.
  **Warum das fehlte:** Wer sich verzogen hatte — die Leiste halb leer,
  ein Bildschirm in einer Gruppe, in der man ihn nicht sucht — musste
  jeden Platz einzeln zurücksuchen, und wenn man nicht mehr weiß, wo was
  ab Werk stand, geht das gar nicht.
  **Der Dialog sagt, was bleibt:** Völker, Rechnungen und Lager rührt es
  nicht an — nur die Ordnung der Bildschirme.
  **Was dieser Build noch nicht kann:** Die anderen Verzeichnisse
  (Honigzustände, Ablegerarten und so fort) haben ihren eigenen
  Zurücksetzen-Knopf unter *Auswahllisten anpassen*; dieser hier rührt
  sie nicht an. Das ist Absicht — wer seine Leiste geraderückt, will
  nicht seine Honigzustände verlieren.
  **Neu zu prüfen am Gerät: Nr. 1801, Nr. 1802, Nr. 1803.**
  **Berichtigt**: **Nr. 6** (Build #138) und **Nr. 9** (nennt das zweite
  Symbol oben rechts).

* **Ganz neu (Build 137)** — **du kannst eine Prüfzeile selbst
  zuordnen.** An jeder Zeile steht jetzt ein dritter Knopf **Ziel ändern**.
  Er geht auf mit einer Liste aller Bildschirme, die die App bauen kann —
  **nach Namen sortiert**, unter dem Namen, unter dem sie bei dir stehen.
  Was du dort wählst, **schlägt das Ziel aus dem Ausdruck**: Merkst du am
  Gerät, dass eine Zeile woanders zu prüfen ist, hast du recht — du
  stehst davor.
  **Ganz oben steht „Wie in der Prüfliste“**, damit du eine falsch
  gesetzte Zuordnung wieder los wirst.
  **Der Knopf steht an jeder Zeile.** Gerade bei den 321 Zeilen, deren
  Ziel nur vom Abschnitt kommt, bringt das etwas: Steht dort der falsche
  Bildschirm, setzt du ihn jetzt selbst richtig, ohne auf den nächsten
  Build zu warten.
  **Was du gesetzt hast, kommt mit ins Ergebnis** (Nr. 829): hinter der
  Zeile steht dann ` → Kunden [kunden]` — der Name zum Lesen, der
  Schlüssel in eckigen Klammern, damit ich es ohne Raten in die
  Prüfliste übernehmen kann.
  **Was dieser Build noch nicht kann:** die Prüfliste selbst ändert sich
  dadurch nicht. Deine Zuordnung gilt auf deinem Gerät; in den Ausdruck
  kommt sie erst, wenn ich sie aus deinem Ergebnis übernehme.
  **Neu zu prüfen am Gerät: Nr. 8283, Nr. 8284, Nr. 8285.**
  **Berichtigt**: **Nr. 6** (Build #137, Datenbankversion 47), **Nr. 829**
  (Dateiname und das neue Pfeil-Stück) und **Nr. 830** (die Zuordnung
  übersteht das Zurücksetzen mit).

* **Ganz neu (Build 136)** — **am Knopf steht, wohin er springt.** Statt
  nur „Hin da“ liest du jetzt „**Hin da → Einkäufe**“, „**Hin da →
  Honiglager**“ und so fort. Bisher musstest du tippen, um zu sehen, wo
  du landest, und bei 546 Zeilen ist das jedes Mal ein Weg zurück.
  **Es steht der Name da, nicht der Schlüssel.** Hast du einen Bildschirm
  in *Wo was steht* umbenannt, steht hier **dein** Name — dieselbe Regel
  wie überall sonst in der App, nicht noch einmal hingeschrieben.
  **Was dieser Build nicht ändert:** wohin gesprungen wird. Das ist
  Build 134 und bleibt, wie es ist — hier wird es nur sichtbar.
  **Neu zu prüfen am Gerät: Nr. 8282.** **Berichtigt**: **Nr. 828**
  (nennt jetzt die Beschriftung), **Nr. 6** (Build #136) und **Nr. 829**
  (Dateiname).

* **Ganz neu (Build 135)** — **kleine Felder im Entwurfsbogen lassen
  sich wieder treffen.** Zwei Dinge klemmten dort, beide hat Nr. 4809
  beschrieben.
  **Die orange Ecke liegt jetzt draußen**, schräg unter der Feldecke,
  genau wie die vier Griffstriche — nicht mehr **auf** dem Feld. Bei
  einem kleingezogenen Feld deckte sie vorher die Striche zu, bei einem
  sehr kleinen auch die Mitte, mit der man das Feld verschiebt. Am
  rechten oder unteren Blattrand, wo draußen kein Platz ist, klappt sie
  wie die Striche nach innen; das orange Quadrat bleibt dabei an der
  Feldecke kleben.
  **Ein Tipp auf einen Griffstrich geht an das Feld darunter.** Die
  Striche sind fingerbreit und liegen neben ihrem Feld; stand dort ein
  Nachbarfeld, fingen sie den Tipp ab und es geschah nichts. Liegt unter
  dem Strich kein anderes Feld, bleibt die Auswahl stehen — ein knapp
  verfehlter Griff hebt sie nicht mehr auf.
  **Ziehen bleibt Ziehen:** Nur ein Tipp ohne Bewegung wird
  durchgereicht; wer zieht, ändert weiter die Größe.
  **Neu zu prüfen am Gerät: Nr. 4810 und 4811.** **Berichtigt**:
  **Nr. 4809** (beschrieb den Mangel), **Nr. 6** (Build #135) und
  **Nr. 829** (Dateiname).

* **Ganz neu (Build 134)** — **„Hin da“ springt auf die Zeile, die du
  angetippt hast**, nicht mehr nur auf den Abschnitt. Bisher landetest du
  bei einer Lieferungs-Zeile mitten im Völker-Abschnitt trotzdem bei den
  Völkern und musstest dich von dort durchhangeln. Jetzt trägt jede Zeile,
  bei der aus ihrem Text sicher hervorgeht, wohin sie gehört, ihr eigenes
  Ziel — **211 der 546 Zeilen**.
  **Das Wichtigste zuerst:** Die übrigen 335 springen weiter auf den
  Abschnitt, und das ist kein Mangel. Bei **203** davon zeigt der Abschnitt
  ohnehin schon auf den richtigen Bildschirm; die restlichen **121** nennen
  in ihrem Text keinen, den man sicher erkennen kann — und **geraten wird
  hier nicht**. Lieber der Abschnitt als die falsche Seite.
  **Das Ziel ist, wo geprüft wird — nicht der Weg dorthin.** Nr. 166 sagt
  „Mehr → Lager → oben der Lastwagen“ und springt trotzdem direkt auf
  **Einkäufe**: Dort stehen die Lieferungen. Das ist Absicht und spart dir
  die Zwischenschritte.
  **Neu zu prüfen am Gerät: Nr. 8281** — eine Zeile. **Berichtigt**:
  **Nr. 828** (sagte, je Zeile gehe nicht), **Nr. 6** (Build #134) und
  **Nr. 829** (Dateiname).

* **Ganz neu (Build 133)** — **die Leiste unten trägt sechs Reiter statt
  neun.** Neun Namen nebeneinander waren auf keinem Handy zu lesen; jetzt
  stehen dort **Start, Völker, Honiglager, Rechnungen, Kunden, Mehr**.
  **Artikel** und **Statistiken** sind nach *Honig und Lager* gewandert,
  **Vorlagen** und **Briefe** nach *Papier* — in „Mehr“, unter ihrer
  Gruppenüberschrift, die du erst aufklappen musst. Das **Honiglager** ist
  dafür von dort in die Leiste gekommen.
  **Das Wichtigste zuerst:** Deine bestehende App stellt beim ersten Start
  nach dem Update selbst um — aber **nur, wenn du die Leiste noch nie
  angefasst hast.** Hast du in „Wo was steht“ schon etwas verschoben
  (beim Durchgehen von Nr. 10 bis Nr. 18 zum Beispiel), bleibt deine
  Anordnung stehen, und du siehst weiter neun. Das ist Absicht: Dir in
  deine eigene Ordnung hineinzuregieren wäre schlimmer als neun Reiter.
  **Dann räumst du selbst um** — Nr. 10 und Nr. 11 zeigen, wie.
  **Neun ist weiter die Obergrenze**, nicht sechs: Du kannst dir bis zu drei
  weitere Reiter hineinziehen.
  **Berichtigt**, nicht ergänzt: **Nr. 9**, **Nr. 10**, **Nr. 11** (die
  beiden letzten prüften, was ab Werk nicht mehr dasteht) und **Nr. 6**
  (Build #133, Datenbankversion 46).
* **Ganz neu (Build 132)** — **elf Dialoge geben ihren Speicher wieder her.**
  Jedes Eingabefeld in einem Dialog braucht einen Verwalter, und elf davon wurden
  angelegt und nie wieder hergegeben. Bei einem Dialog, den du an einem
  Arbeitstag fünfzig Mal öffnest, sind das fünfzig, die liegen bleiben, bis
  du die App schließt. Zu sehen ist davon nichts — bis sie ohne Grund träge
  wird, und dann sucht man an der falschen Stelle. **Beim Aufräumen wäre fast
  ein schlimmerer Fehler hereingekommen:** Gibt man den Verwalter in dem
  Augenblick her, in dem der Dialog zugeht, hängt der noch in seiner
  Ausblendbewegung im Bild — und die App bricht ab. Siebenundzwanzig Tests
  haben das gemeldet, bevor es auf dein Handy kam; jetzt gibt ein Wächter den
  Verwalter erst her, wenn der Dialog wirklich weg ist.
  **Sichtbar ändert sich nichts** — darum nur zwei Zeilen zum Gegenprüfen,
  dass die umgebauten Dialoge noch tun, was sie sollen: **Nr. 831 und Nr. 832**.
  **Berichtigt**, nicht ergänzt: **Nr. 6** (Build #132).
* **Ganz neu (Build 131)** — **am Entwurfsbogen lässt sich endlich
  ziehen.** Zwei Fehler, die zusammenhängen. Erstens: Die vier
  Seitengriffe lagen zur Hälfte **neben** dem Feld, und dieser halbe
  Griff nahm keine Berührung an — anfassbar waren **vier Punkte**. Jetzt
  liegen sie **außerhalb vor der Kante**, sind **24 Punkte** dick und als
  **orangefarbener Strich zu sehen**; vorher waren sie durchsichtig, man
  konnte also nicht einmal erkennen, wo man greifen soll. Zweitens, und
  schlimmer: **Ein senkrechter Zug kam gar nicht an.** Der Bogen liegt in
  einer scrollenden Seite, und die hat jede Auf-ab-Bewegung
  verschluckt — höher oder niedriger ziehen und senkrecht verschieben
  war **unmöglich**, egal wie gut man den Griff traf. Das lag nicht an
  den Griffen und war schon vorher so. Dafür gilt jetzt: **Verschieben
  und Größe ändern gehen erst, nachdem du das Feld angetippt hast.**
  Solange nichts ausgewählt ist, blättert ein Wischer über dem Bogen die
  Seite — sonst würde beim Blättern ständig etwas verrutschen, und
  gespeichert wäre es sofort.
  Neu zu prüfen am Gerät: **Nr. 4805 bis 4809**. **Berichtigt**, nicht
  ergänzt: **Nr. 6** (Build #131) und **Nr. 4802** — dort stand, woran es
  liegt und dass ich die Griffe breiter mache; das ist jetzt geschehen.
  **Das konnte dieser Build noch nicht:** Bei einem **sehr kleinen** Feld
  verdeckte die orange Ecke einen Teil der Griffe, und die Griffe des
  ausgewählten Feldes fingen auch Tipper ab, die dem **Nachbarfeld**
  galten. Beides ist seit Build 135 behoben — siehe oben.
* **Ganz neu (Build 130)** — **diese Liste steckt jetzt in der
  Test-App.** Statt den Ausdruck mitzuschleppen, kannst du sie am Handy
  abarbeiten: Mehr → Karte **Test-App** → **Gerätetest abarbeiten**.
  Alle 546 Zeilen stehen darin, mit denselben Nummern wie hier, nach den
  sechzehn Abschnitten sortiert und zugeklappt. Je Zeile ein Haken, ein
  Notizfeld und ein Knopf **Bild dazu** (Kamera **oder** Galerie). Ein
  Knopf **Hin da** springt auf den Bildschirm, zu dem der Abschnitt
  gehört. Ein Schalter **„Nur die Sternzeilen“** blendet alles aus, was
  keinen Stern hat — dann bleiben 131 Zeilen und elf der sechzehn
  Abschnitte. Unten gibt **Ergebnis ausgeben** eine Textdatei heraus, die
  du mir schickst; darin stehen nur die Zeilen, an denen wirklich etwas
  steht.
  **Was dabei wichtig war:** Das Zurücksetzen der Test-App (Nr. 1646)
  prüfst du selbst. Würde es deinen Prüfstand mitnehmen, müsstest du
  danach von vorn anfangen. Darum liegen die Prüfbilder in einem eigenen
  Ordner, und Haken und Notizen überstehen das Zurücksetzen — Nr. 830
  prüft genau das.
  **Das konnte dieser Build noch nicht:** **Hin da** zielte auf den
  Abschnitt, nicht auf die einzelne Zeile. Seit Build 134 trifft es die
  Zeile — siehe oben.
  **Neu zu prüfen am Gerät: Nr. 818 bis 830** — dreizehn Zeilen gleich im
  ersten Abschnitt. Prüf sie **zuerst**: Geht die Seite, brauchst du den
  Ausdruck für den Rest nicht mehr.
  **Berichtigt**, nicht ergänzt: **Nr. 6** (Build #131,
  Datenbankversion 45).
  **Dahinter steht an Tests:** 25 neue Prüfungen, und eine
  Mutationsrunde über 26 absichtlich eingebaute Fehler, von denen jeder
  einzelne einen Test rot gemacht hat.

* **Ganz neu (Build 129)** — **die Biene ist wieder auf dem Startbildschirm.**
  Statt der Buchstaben „BB“ zeigt BeeBrain wieder die **Biene von
  früher** auf Weiß. Die **Test-App** hat dieselbe Biene auf
  **hellem Orange** mit einem roten Schild **„TEST“** — die beiden sahen bisher
  gleich aus. An der App selbst ist **nichts** geändert.
  Neu zu prüfen am Gerät: **Nr. 701**. **Berichtigt**: **Nr. 6**
  (Build #129).
* **Ganz neu (Build 127)** — **zwei Fehler, die du nicht sehen
  konntest.** Dieser Build baut nichts Neues; er macht zwei Stellen heil,
  die beim Durchsehen des Codes auffielen.
  **Erstens der Entwurfsbogen** (Vorlagen → Design anpassen): An acht
  Stellen wurde gerechnet, wie weit ein Feld noch darf. Lag ein Feld
  über dem Blattrand, kam bei dieser Rechnung eine Untergrenze heraus,
  die über der Obergrenze lag — und daran ist die App **beim bloßen
  Anfassen** des Feldes ausgestiegen. Jetzt schlägt das Feld in so
  einem Fall am äußersten Platz an, den es noch geben kann, statt die
  App mitzunehmen.
  **Zweitens der Namensdialog** beim Speichern einer Vorlage: Der
  Verwalter des Textfeldes wurde angelegt und nie wieder freigegeben —
  bei jedem Öffnen einer mehr.
  Neu zu prüfen am Gerät: **nichts**, und das mit Absicht. Beides
  lässt sich am Handy nicht auslösen: Den Absturz hättest du nur mit
  einem Feld gesehen, das über dem Blattrand liegt — dorthin kommt es
  über die Oberfläche gar nicht —, und vom liegengebliebenen
  Verwalter merkt man nichts, bis die App ohne Grund träge wird.
  **Berichtigt**, nicht ergänzt: **Nr. 6** (Build #127), **Nr. 4801**
  (Abbrechen darf keinen Hinweis geben) und **Nr. 4802** — dort steht
  jetzt, warum ein Seitengriff am Finger vorbeigehen kann.
  **Was beim Prüfen noch herauskam — und was dieser Build nicht
  ändert:** Derselbe liegengebliebene Verwalter steckt an **25
  weiteren Stellen** (Adressbuch, Lagerposten, Verzeichnisse,
  Aufkleber, Honiglager, Einstellungen und andere). Die sind hier
  **nicht** aufgeräumt — das ist ein eigener Build. Ein Test hält den
  Stand jetzt fest, damit **nichts dazukommt**.
  **15** neue Prüfungen im Code: **14** für die Grenzen am Bogen —
  sieben rechnen die Regel unmittelbar nach, fünf fassen jeden der
  fünf Griffe in einer Randlage an, zwei schieben ein Feld, das
  gar nicht aufs Blatt passt — und **eine**, die alle Dateien
  durchsieht, ob ein Textfeld-Verwalter liegenbleibt. Dazu ist eine
  bestehende Prüfung schärfer geworden: Abbrechen darf keinen
  Hinweis geben. Mutationsrunde **13 von 13** tot.
  **Eine Prüfung ist dabei weggeflogen:** Ein Leck-Melder, der das
  Liegenbleiben bemerken sollte, blieb auch dann grün, als der Fehler
  mit Absicht wieder eingebaut war. Ein Test, der nicht rot werden
  kann, ist schlimmer als keiner — an seiner Stelle steht jetzt einer,
  der die Dateien selbst durchsieht.

## Die App auf den neuesten Stand bringen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| ★ 1 | **Zuerst, bevor du irgendwas von Hand lädst:** Mehr → **Nach Aktualisierung suchen**, mit der Fassung, die gerade drauf ist | Der neueste Build wird **angeboten** — mit Buildnummer, Größe (~72 MB) und den Neuigkeiten. **Nicht** der Satz „Der neuesten Veröffentlichung hängt kein installierbares Paket an.“ Kommt doch der alte Satz, schreib mir, welche Buildnummer unter App-Information steht. | |
| ★ 2 | **Laden und installieren** antippen | Der Download läuft (über WLAN), danach fragt Android, ob installiert werden soll. Zustimmen → die App ersetzt sich selbst, **die Daten sind alle noch da**. Nichts von Hand, nichts über den Browser. | |
| ★ 3 | Noch einmal **Nach Aktualisierung suchen** | **„Du bist auf dem neuesten Stand.“** | |
| ★ 4 | In der **Test-App** dasselbe | Sie bietet ausschließlich ihr eigenes Paket an (`-Test-` im Namen), nie das echte. Umgekehrt genauso. | |
| 5 | Auf GitHub die neueste Veröffentlichung öffnen | **Zwei** Dateien, nicht drei: `BeeBrain-build-N.apk` (~72 MB) und `BeeBrain-Test-build-N.apk`. Kein `BeeBrain-64bit-…` — das kleine Paket gibt es nicht mehr. | |
| ★ 6 | Mehr → die Überschrift **App-Information** antippen (seit Build 126 steht sie zugeklappt da) | Name **BeeBrain** (in der Test-App „BeeBrain Test“), Version **1.0.0**, **Build #141**, **Datenbankversion 47**, dazu eine Zeile **Gerät** mit `arm64 · 64-Bit` oder `arm · 32-Bit` — Klartext, kein `android…`-Kürzel. Die Zeilen „API-Version“ und „Status“ gibt es nicht mehr. **Schreib mir, was bei „Gerät“ steht:** steht dort `arm64`, kann das kleine 42-MB-Paket wieder das einzige werden. | |
| 7 | Nach dem Update den **Start** ansehen und einmal zu **Völkern** und **Honiglager** gehen | Alles sieht aus wie vorher: die Kopfzeile **dunkel** (nicht orange), der runde Knopf unten rechts **orange**, die Karten dunkelgrau mit runden Ecken, die Schrift so groß wie bisher. **Build 96 hat am Aussehen nichts geändert** — das Thema ist im Code nur umgezogen. Sieht etwas anders aus als in Build 95, ist beim Umzug etwas verlorengegangen: schreib, was. | |
| ★ 701 | **Das neue Symbol** | Auf dem Startbildschirm und in der App-Übersicht nachsehen: **BeeBrain** zeigt die **Biene** auf Weiß, **BeeBrain Test** dieselbe Biene auf **hellem Orange** mit rotem Schild **„TEST“**. Beide sind auf den ersten Blick zu unterscheiden, nichts ist am Rand abgeschnitten. Steht noch „BB“ da: Handy einmal neu starten, manche Startbildschirme merken sich das alte Bild. | |
| ★ 818 | Nur in der **Test-App**: Mehr → ganz nach unten zur Karte **Test-App** → **Gerätetest abarbeiten** | Die Prüfliste geht auf. Oben steht **0 von 546** abgehakt, davon **0 von 131** mit Stern, darunter der Schalter **„Nur die Sternzeilen“** und sechzehn orange Überschriften, alle **zugeklappt**. Das ist dieselbe Liste wie in diesem Ausdruck, mit denselben Nummern. | |
| ★ 819 | In der **echten App** an derselben Stelle nachsehen | Die ganze Karte **Test-App** gibt es dort nicht, also auch keinen Gerätetest. Steht sie doch da, schreib mir das — die Karte gehört nur in die Test-App. | |
| 820 | Die erste Überschrift **„Die App auf den neuesten Stand bringen“** antippen | Sie klappt auf, der Pfeil zeigt **nach oben**, und rechts steht **0/21**. Darunter stehen die einundzwanzig Zeilen dieses Abschnitts — die sieben von oben, Nr. 701 und die dreizehn neuen zum Gerätetest selbst — Nummer, fetter Text wie im Ausdruck, ein Notizfeld und die Knöpfe **Bild dazu** und **Hin da**. | |
| ★ 821 | Bei Nr. 1 den Haken setzen, dann **die App ganz schließen** und wieder öffnen | Oben steht **1 von 546**, am Abschnitt **1/24**, und der Haken bei Nr. 1 ist noch da. Ein Haken wird **sofort** gespeichert — nicht erst beim Verlassen der Seite. | |
| ★ 822 | Bei Nr. 2 ins **Notizfeld** tippen, etwas schreiben, dann **neben das Feld** tippen. Danach App schließen und wieder öffnen | Die Notiz steht noch da. Auch wenn du die App **wegwischst**, ohne neben das Feld zu tippen, ist sie beim nächsten Öffnen da. Fehlt sie, schreib mir, was du getan hast, bevor sie weg war. | |
| ★ 823 | Den Schalter **„Nur die Sternzeilen“** anschalten und die Liste von oben bis unten durchsehen | Es bleiben **elf** Überschriften statt sechzehn. Diese fünf sind ganz weg, weil sie keine einzige Sternzeile haben: **Wo was steht**, **Den Betrieb eintragen**, **Februar / März**, **Mai / Juni**, **August / September**. Die Zahl oben (**von 546**) bleibt, die Zähler an den Überschriften zählen jetzt nur die Sternzeilen. | |
| 824 | App schließen und wieder öffnen | Der Schalter steht noch auf **an**. Er merkt sich seinen Stand — du sollst nicht bei jedem Öffnen neu umschalten müssen. | |
| ★ 825 | Den Schalter wieder ausschalten. Bei einer Zeile **Bild dazu** antippen | Zwei Möglichkeiten stehen zur Wahl: **Foto aufnehmen** und **Aus Galerie wählen**. Beides muss gehen. Nach dem Wählen steht unter der Zeile ein kleines Bild (72 Punkte im Quadrat) mit einem **schwarzen Kreuz** in der rechten oberen Ecke. | |
| 826 | Das kleine Bild antippen (nicht das Kreuz) | Es geht groß auf, wie bei den Maßnahmenfotos: zum Zoomen und Wischen. Zurück mit dem Pfeil oben links. | |
| ★ 827 | Jetzt das **Kreuz** antippen — erst **Behalten**, dann noch einmal und **Wegnehmen** | Bei **Behalten** passiert nichts, das Bild bleibt. Bei **Wegnehmen** verschwindet es. Ein Fehlgriff auf dem Handy darf nicht gleich löschen — darum die Zwischenfrage. | |
| ★ 828 | Bei einer Zeile den Knopf **Hin da → …** antippen | Am Knopf steht das Ziel mit Namen, z. B. „**Hin da → Einkäufe**“ — nie nur „Hin da“ und nie ein Schlüssel in Kleinbuchstaben. Die App springt auf den Bildschirm, auf dem **diese Zeile** geprüft wird. Hat die Zeile kein eigenes Ziel, ist es der ihres Abschnitts — das ist bei 335 der 546 Zeilen so und richtig. Zurück mit dem Pfeil oben links, und die Prüfliste steht wieder genauso da, aufgeklappt wie vorher. | |
| ★ 8281 | Im Abschnitt **März / April** die Zeile **Nr. 166 „Die Lieferung“** suchen und **Hin da** antippen — danach im Abschnitt **Juli / August** dasselbe bei **Nr. 2801 „Die Lupe aufmachen“** | Bei **166** landest du auf **Einkäufe** (Lastwagen-Symbol, Knopf „Lieferung“), **nicht** bei den Völkern, obwohl die Zeile in einem Völker-Abschnitt steht. Bei **2801** geht die **Lupe** auf. Beide Male führt der Pfeil oben links zurück in die Prüfliste, an dieselbe Stelle. Springt eine der beiden zu den Völkern, ist die Zuordnung nicht angekommen — schreib mir die Nummer. | |
| ★ 8282 | Dieselben zwei Zeilen noch einmal ansehen, **ohne** zu tippen | An **Nr. 166** steht „**Hin da → Einkäufe**“, an **Nr. 2801** „**Hin da → Lupe**“. Geh danach in *Wo was steht*, **benenn Einkäufe um** (z. B. in „Lieferungen“), und sieh bei Nr. 166 wieder nach: Dort muss jetzt „**Hin da → Lieferungen**“ stehen. Benenn es danach zurück. | |
| ★ 8283 | Bei **Nr. 166** auf **Ziel ändern** tippen | Ein Blatt geht von unten auf mit der Überschrift „**Nr. 166: Wohin gehört das?**“. Ganz oben steht „**Wie in der Prüfliste**“ mit gefülltem Punkt davor, darunter ein Strich und dann alle Bildschirme der App, **nach Namen von A bis Z** — also „Abgelegte Berichte“, „Absenderanschriften“, „Artikel“ …, nicht in irgendeiner Reihenfolge. Wähl **Kunden**. Das Blatt geht zu, und am Knopf steht jetzt „**Hin da → Kunden**“ statt dem, was vorher dastand. | |
| ★ 8284 | Bei derselben Nr. 166 wieder **Ziel ändern**, dann **Wie in der Prüfliste** | Vor „Kunden“ steht jetzt der gefüllte Punkt — daran siehst du, was gesetzt ist. Nach dem Tippen auf „Wie in der Prüfliste“ steht am Knopf wieder „**Hin da → Einkäufe**“, also das Ziel aus dem Ausdruck. Schließ danach die App ganz (aus der Übersicht wischen), öffne sie wieder und sieh nach: Es steht immer noch „Hin da → Einkäufe“. | |
| ★ 8285 | Eine Zeile nehmen, deren Ziel **nur vom Abschnitt** kommt — im Abschnitt *Gerätetest* zeigt jede Zeile ohne eigenes Ziel auf den Gerätetest selbst — und ihr mit **Ziel ändern** das **Honiglager** geben | Danach steht an dieser Zeile „**Hin da → Honiglager**“ statt des Abschnittsziels, und der Knopf springt auch dorthin. An den **anderen** Zeilen desselben Abschnitts ändert sich **nichts** — du ordnest eine Zeile zu, nicht den Abschnitt. | |
| ★ 8286 | Oben rechts im Gerätetest das **Dreieck im Kreis** antippen | Die Prüfliste geht zu, und **unten steht ein Band**: oben „**Nr. …**", der Name des Bildschirms, auf dem geprüft wird, und rechts der Stand („**1 von 546**"). Darunter steht, was zu tun ist und was dastehen muss, dann ein Notizfeld und eine Reihe: Haken mit **Stimmt**, Kamera, Kreuz und rechts **Weiter**. Wichtig: Die **Leiste unten mit Start, Völker, Honiglager …** ist noch zu sehen — das Band hat seinen **eigenen** Platz und verdeckt nichts. | |
| ★ 8287 | So oft **Weiter** antippen, bis sich oben im Band der Bildschirmname ändert | Die App **wechselt selbst** dorthin — du musst nichts antippen. Der Name oben im Band und der Bildschirm, auf dem du stehst, sind dieselben. Prüf das zweimal hintereinander: Beim zweiten Wechsel darf **kein Rest** des vorigen Bildschirms stehenbleiben. Bleibst du irgendwo hängen, obwohl oben ein anderer Name steht, schreib mir die Nummer der Zeile. | |
| ★ 8288 | An einer Zeile den **Haken** setzen, ins Notizfeld „**Probe 139**" tippen, **Weiter**, dann den **Pfeil nach links** (zurück) | Du stehst wieder an derselben Zeile, der **Haken ist gesetzt** und „**Probe 139**" steht im Feld. Beides muss auch dann noch da sein, wenn du die App **ganz schließt** und neu aufmachst. | |
| 8289 | Im Band den **Pfeil nach unten** antippen | Das Band wird schmal: Nummer, der Text zum Tun (höchstens zwei Zeilen) und **Weiter** bleiben, **Notizfeld und Bilder sind weg**. Du siehst mehr von der App. Der **Pfeil nach oben** holt alles zurück, Notiz und Haken unverändert. | |
| ★ 8290 | Das **Kreuz** im Band antippen, dann über Mehr → Test-App → Gerätetest wieder hinein und den Durchgang **neu starten** | Beim Kreuz ist das Band sofort weg und die App hat wieder die ganze Höhe. Beim Neustart stehst du **an derselben Zeile**, an der du aufgehört hast — nicht wieder bei Nr. 1. Das ist der Sinn: Wer zwischen zwei Völkern aufhört, soll da weitermachen, wo er war. | |
| 8291 | Den Schalter **Nur die Sternzeilen** anmachen, den Durchgang starten und so lange **Weiter** drücken, bis nichts mehr kommt | Der Stand zählt gegen **131**, nicht gegen 546 — der Schalter gilt auch im Durchgang. Am Ende steht im Band „**Durch.**" mit dem Hinweis, wo das Ergebnis liegt, dazu **Zur letzten Zeile** und **Fertig**. Kein „Weiter" mehr, das ins Leere führte. **Fertig** räumt das Band weg. | |
| ★ 8292 | Im Band auf das **Kamerasymbol** tippen, ein Foto machen, dann das Bildchen im Band **lang drücken** | Nach dem Auslösen steht ein kleines Bild unter der Notiz. **Antippen** macht es groß, der Pfeil zurück bringt dich ins Band — an dieselbe Zeile, nicht an den Anfang. **Lang drücken** nimmt es wieder weg. Geh dann **Weiter** und mit dem Pfeil **zurück**: Das Bild (oder sein Fehlen) steht noch so da. Dieselben Bilder liegen auch in der Prüfliste an der Zeile — sieh unter Mehr → Test-App → Gerätetest bei dieser Nummer nach. | |
| ★ 829 | Ganz unten **Ergebnis ausgeben** antippen | Der Teilen-Dialog von Android geht auf mit einer Datei `BeeBrain-Geraetetest-Build141.txt`. Schick sie mir. Darin stehen **nur** die Zeilen, an denen etwas steht — Haken, Notiz oder Bild — mit Abschnittsüberschrift, Nummer, Haken und der Zahl der Bilder. Hast du eine Zeile selbst zugeordnet (Nr. 8283), steht dahinter ` → Kunden [kunden]` — Name und Schlüssel. Oben Buildnummer, Datum und der Stand. Die 511 unberührten Zeilen stehen **nicht** darin; eine Datei voller leerer Zeilen hilft keinem. | |
| ★ 830 | Zum Schluss, **und nur in der Test-App**: ein paar Haken setzen, ein Bild dazu, dann Mehr → Test-App → **Alles zurücksetzen**. Danach wieder in den Gerätetest | Deine Haken, Notizen, **Bilder und selbst gesetzten Ziele stehen noch genauso da**. Das ist Absicht: Du prüfst das Zurücksetzen selbst (Nr. 1646) — würde dabei dein Prüfstand mitgelöscht, müsstest du danach 546 Zeilen von vorn abhaken. Die Prüfbilder liegen darum in einem eigenen Ordner, den das Zurücksetzen nicht anfasst. Ist nach dem Zurücksetzen etwas weg oder zeigt ein Bild ein **kaputtes Bildsymbol**, schreib mir das sofort. | |
| ★ 831 | **Die umgebauten Dialoge, eine Runde** — fünf Stück, jeweils aufmachen, etwas eintippen, bestätigen, und **noch einmal aufmachen**: Kunden → Plus (**Neuer Kunde**) · ein Lagerposten → Glasgröße **von Hand** · Wanderbuch → **Zeile im Kopf des Ausdrucks** · Mehr → Einstellungen → ein **Mahntext** · Honiglager → **Eimer-Code von Hand** | Jedes Mal: Der Dialog geht auf, die Tastatur kommt, das Eingetippte bleibt beim Blättern im Dialog stehen, **Bestätigen** übernimmt es, und beim zweiten Aufmachen steht der Wert wieder drin. **Kein Absturz, keine rote Flimmerseite** — genau darauf kommt es hier an. | |
| 832 | Dieselben fünf noch einmal, aber mit **Abbrechen** (oder mit dem Zurück-Wisch) statt Bestätigen | Nichts ändert sich, und jeder lässt sich **gleich danach wieder aufmachen**. Abgebrochen wird öfter als bestätigt; gerade dieser Weg war der, auf dem die App beim ersten Versuch abgebrochen wäre. | |

## Wo was steht — die App nach deiner Ordnung

Das ist neu in Build 94. Mach es **zuerst**: Was du hier verschiebst,
steht für die ganze Prüfung so da — und wenn eine Zeile weiter unten
„Mehr → Blühkalender“ sagt, du den aber nach „Bienen“ gelegt hast, ist
das kein Fehler, sondern deine Ordnung.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 8 | Mehr öffnen und ganz nach unten | **Seit Build 126 ist hier alles zugeklappt** — oben die acht Einstellungs-Abschnitte (Nr. 813), unten die vier Kategorien. **Die vier Überschriften der Kategorien:** Da steht nur: **Honig und Lager**, **Bienen**, **Papier**, **Werkzeug** — je mit der **Anzahl** der Bildschirme darin und einem Pfeil **nach unten**. Kein einziger Weg ist zu sehen. Ganz unten der Knopf **„Wo was steht — umsortieren“**. | |
| 811 | **„Honig und Lager“** antippen | Die Gruppe klappt auf: darunter stehen die Bildschirme mit je einer Zeile, was dort zu finden ist, und der Pfeil zeigt jetzt **nach oben**. Die **anderen drei bleiben zu**. Nochmal antippen klappt sie wieder zu. | |
| 812 | Eine Gruppe aufklappen, dann die App **ganz schließen und neu öffnen**, Mehr öffnen | Dieselbe Gruppe steht **wieder offen**, die anderen zu. Die App merkt sich, was du aufgeklappt hast. | |
| 813 | Mehr öffnen und von oben nach unten lesen, **ohne etwas anzutippen** | Acht Überschriften untereinander, jede mit einem Pfeil **nach unten** und **ohne Zahl** daneben: **Verbindungsstatus**, **Rechnungsnummern**, **Völker**, **Wärmeschrank**, **Bestellungen**, **Mahnwesen**, **App-Information**, **Aktualisierung**. Kein Inhalt darunter: **kein** Feld „Zielgewicht in kg“, **keine** Zeile „Datenbankversion“, **kein** Knopf „Nach Aktualisierung suchen“. In der Test-App steht der Löschknopf weiter **ganz oben und offen** da. | |
| 814 | **„Wärmeschrank“** antippen | Klappt auf: die Dauer beim ersten und bei jedem weiteren Mal, darunter „Stecker am Wärmeschrank (Tapo)“ und „Wann ein Eimer leer ist“. Der Pfeil zeigt jetzt **nach oben**. Die anderen sieben bleiben **zu**. Nochmal antippen klappt wieder zu. | |
| 815 | **Wärmeschrank** und **Völker** aufklappen, dann die App **ganz schließen und neu öffnen**, Mehr öffnen | **Beide** stehen wieder offen, die anderen sechs zu. | |
| 816 | Bei offenem **Wärmeschrank** nach unten zu den Kategorien und **„Bienen“** aufklappen | Die Kategorie geht auf, **Wärmeschrank bleibt offen**, und die übrigen Abschnitte bleiben zu. Umgekehrt genauso: Abschnitte und Kategorien werden **getrennt** gemerkt. | |
| 817 | Nur solange **noch keine Firmendaten** angelegt sind: Mehr öffnen | Die Überschrift **„Unternehmen“** steht da, und der gelb hinterlegte Hinweis „Firmendaten sind noch nicht angelegt…“ steht **gleich darunter — ohne Aufklappen**, ohne Pfeil. Eine Warnung, die man erst aufklappen muss, wäre keine. Sind die Firmendaten angelegt, ist die Überschrift ganz weg. | |
| 9 | Den Knopf antippen | Der Bildschirm **„Wo was steht“**: sechs Überschriften (Leiste unten, Honig und Lager, Bienen, Papier, Werkzeug, Nicht anzeigen) mit allen 30 Bildschirmen darunter. Neben **Leiste unten** steht **„6 von 9“** — sechs stehen drin, neun ist das Höchste. Unter **Leiste unten** in dieser Reihenfolge: **Start, Völker, Honiglager, Rechnungen, Kunden, Mehr**. Ganz unten im Bild die Leiste als **Vorschau**. Oben rechts **zwei** Symbole: der Pfeil im Kreis („Wieder wie ab Werk“, seit Build 138) und der Ordner („Gruppe anlegen“). | |
| 10 | **Artikel** (unter *Honig und Lager*), dann **Vorlagen** und **Briefe** (unter *Papier*) am Griff rechts anfassen und nach oben unter **Leiste unten** ziehen. Danach **Statistiken** ebenso | Die ersten drei gehen: neben **Leiste unten** steht jetzt **„9 von 9“**. Beim vierten geht es **nicht**: unten erscheint **„In die Leiste passen 9 Reiter. Nimm erst einen heraus.“** Statistiken bleibt, wo es war. Zieh die drei danach wieder in ihre Gruppen zurück, sonst passen die folgenden Zeilen nicht. | |
| 11 | Erst **„Honiglager“** aus der Leiste nach **Honig und Lager** ziehen, dann **„Briefe“** in die **Leiste unten** | Beides geht. Die Vorschau unten zeigt jetzt **Briefe** statt Honiglager. Zurück zu Mehr → auch die Leiste unten am Bildschirmrand trägt jetzt Briefe. **Honiglager** findest du unter **Honig und Lager** — die Gruppe erst **aufklappen**. Tausch danach wieder zurück: Honiglager in die Leiste, Briefe nach Papier — die nächsten Zeilen brauchen Honiglager unten. | |
| 12 | **„Start“** aus der Leiste ziehen | Geht nicht: **„Start bleibt in der Leiste — sonst käme man von manchen Bildschirmen nicht mehr zurück.“** Dasselbe bei **Mehr**. Bei beiden steht als Untertitel **„bleibt in der Leiste“**. | |
| 13 | **„Honiglager“** antippen (nicht ziehen) → Name auf **„Keller“** ändern → Speichern | Die Zeile heißt jetzt Keller — in der Liste, in Mehr **und** unten in der Leiste. Die Eimer darin sind unverändert. | |
| 14 | Die Überschrift **„Honig und Lager“** antippen → auf **„Keller und Lager“** ändern | Die Überschrift ändert sich hier und in Mehr. | |
| 15 | Oben rechts das Ordner-Symbol → Gruppe **„Markttag“** anlegen | Die neue Überschrift steht **vor** „Nicht anzeigen“, noch leer. Zieh **Artikel** und **Kunden** hinein → in Mehr steht **MARKTTAG** mit beiden darunter. | |
| 16 | Bei **Markttag** nach einem Löschknopf suchen (das Mülleimer-Symbol rechts in der Überschrift) | Solange etwas darin steht: **kein** Löschknopf. Zieh beide wieder heraus → der Löschknopf erscheint. Antippen → die Gruppe ist weg, Artikel und Kunden sind noch da. Bei den sechs mitgelieferten Überschriften gibt es **nie** einen Löschknopf. | |
| 17 | **„Schild drucken (3D)“** nach **Nicht anzeigen** ziehen | In „Wo was steht“ steht es grau und **durchgestrichen**. In Mehr taucht es **nicht mehr** auf — auch nicht, wenn du **Werkzeug** aufklappst; die Anzahl neben der Überschrift ist um eins kleiner. Zurückziehen bringt es wieder. | |
| 18 | Die App ganz schließen und neu öffnen | Deine Ordnung steht noch genauso da — Leiste, Überschriften, Namen. | |
| 1801 | Oben rechts den **Pfeil im Kreis** antippen | Es kommt eine Frage: „**Wieder wie ab Werk?**“ Darin steht, dass Leiste, Gruppen und Reihenfolge danach so stehen wie ab Werk, dass eigene Gruppen und eigene Namen weg sind — und ausdrücklich, dass **Völker, Rechnungen und Lager** nicht angefasst werden. Tipp **Abbrechen**: Deine Ordnung von Nr. 10 bis 17 steht unverändert da, auch der Name „Keller“ und die Gruppe „Markttag“. | |
| 1802 | Denselben Knopf noch einmal, diesmal **Wieder wie ab Werk** | Unten in der Leiste stehen wieder **Start, Völker, Honiglager, Rechnungen, Kunden, Mehr** — „6 von 9“. Die Gruppe **Markttag** ist weg, **Keller** heißt wieder **Honiglager**, **Keller und Lager** wieder **Honig und Lager**, und **Schild drucken (3D)** steht nicht mehr unter *Nicht anzeigen*. Unten erscheint kurz „Wieder wie ab Werk.“ Schließ die App ganz und sieh noch einmal nach: Es steht immer noch so da. | |
| 1803 | Mehr → **Auswahllisten anpassen** → **Honigzustände** | Hast du dort vorher etwas umbenannt, steht **dein** Name noch da: Das Zurücksetzen in „Wo was steht“ rührt die anderen Verzeichnisse **nicht** an. (Hast du dort noch nichts geändert, benenn jetzt einen Zustand um, geh zurück in *Wo was steht*, setz noch einmal zurück und sieh wieder nach.) | |
| 19 | Mehr → **Auswahllisten anpassen** → **Ablegerarten** | Die acht Arten (Brutableger, Sammelbrutableger, Fegling (Kunstschwarm), Flugling, Brutling, Schröpfableger, Zwischenableger, Begattungskästchen) stehen jetzt da und lassen sich **umbenennen, umsortieren und ausblenden**. Bis Build 93 war diese Liste leer. | |

## Den Betrieb eintragen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 20 | **Alles löschen** | Mehr → ganz oben der Knopf, der alles löscht (nur in der Test-App) → bestätigen. Danach: alle Listen leer, Start-Bildschirm ohne Karten. | |
| 21 | **Firmendaten** | Mehr → Firmendaten: Name, Mail, Telefon, Website, Adresse, Steuernummer, Bank, PayPal eintragen → speichern → wieder aufmachen: steht alles noch da? | |

## Die fünf Bienenstände

Ein Stand ist eine **eigene Zeile** mit Adresse,
Koordinaten, Grundstückseigentümer und Notiz — nicht mehr nur ein Wort am
Volk.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 22 | Mehr → **Bienenstände** | Die Liste ist leer. Unten die Fußnote **„Lagerorte stehen nicht hier: Keller, Wärmeschrank und Abfüllplatz sind unter „Orte“.“** | |
| 23 | Auf **+** → Name **Zuhause**, sonst nichts → speichern | Der Stand steht in der Liste. **Ohne Adresse, ohne Koordinaten** — nur der Name ist Pflicht. | |
| 24 | **Zuhause** antippen → Adresse eintragen, Koordinaten **`52.9876, 9.8432`**, Eigentümer **eigenes Grundstück**, Notiz → speichern | Alles steht am Stand. Die Koordinaten erscheinen als **52.987600, 9.843200** (sechs Stellen). | |
| 25 | Noch einmal öffnen, die Koordinaten auf **`52,9876 9,8432`** ändern (Dezimalkommas, Leerzeichen statt Komma) → speichern | **Dieselben** Koordinaten wie vorher. Die App liest beide Schreibweisen — so, wie das Handy sie zeigt und wie Google sie kopiert. | |
| 26 | Koordinaten auf **`etwa hinterm Schuppen`** ändern → speichern | **Es wird nicht gespeichert.** Darunter steht: **„Die Koordinaten lese ich nicht. Zwei Zahlen, so wie das Handy sie zeigt: 52.1234, 9.5678. Geraten wird daran nichts.“** Keine erfundene Zahl, keine Null. | |
| 27 | Koordinaten **`95.0, 9.5`** eintragen (Breite über 90) → speichern | Dieselbe Meldung. Eine Breite über 90 gibt es nicht. | |
| 28 | Das Koordinatenfeld **leeren** → speichern | Die Koordinaten sind weg, Adresse und Eigentümer bleiben. Auf der Standseite steht die Karte **ohne** Koordinatenzeile. Danach wieder eintragen. | |
| ★ 29 | Auf der Standseite **„In der Karte öffnen“** | Deine Karten-App geht auf und zeigt **genau diesen Punkt**. (Hast du keine Karten-App, kommt eine Meldung — kein stiller Fehlschlag.) | |
| 30 | Auf der Standseite **„Kopieren“** | Kurze Rückmeldung, und in einer Nachricht eingefügt stehen die **Koordinaten als Text** — zum Weiterschicken. | |
| 31 | Die vier anderen Stände anlegen: **Heidkamp** (Eigentümer *Forstamt*, Absprache „mündlich, jährlich“), **Erlenbruch**, **Moorrand**, **Garten** | Fünf Stände in der Liste. Bei Heidkamp steht der Eigentümer und die Absprache auf der Standseite. | |
| 32 | In der Liste einen Stand mit dem Griff rechts **ziehen** | Die Reihenfolge bleibt, auch nach dem Schließen und Neuöffnen — die Auswahl beim Volk kommt später in derselben Reihenfolge. Sortier sie so, wie du hinfährst. | |
| 33 | Noch einmal ziehen und dabei **genau hinsehen, wo du loslässt** | Der Stand steht **an der Stelle, an der du losgelassen hast** — nicht eine Zeile daneben. Zieh **Garten** von ganz unten auf Platz 2: danach steht die Liste *Zuhause · Garten · Heidkamp · Erlenbruch · Moorrand*. Dann zieh **Zuhause** nach ganz unten: *Garten · Heidkamp · Erlenbruch · Moorrand · Zuhause*. Stimmt eine der beiden Reihenfolgen nicht, schreib mir, welche. | |
| 34 | Mehr → **Auswahllisten anpassen** aufmachen | **„Standort“ steht dort nicht.** Die Stände werden auf ihrem eigenen Bildschirm gepflegt — ein Feld, eine Stelle. **„Aufstellungsort“** steht dort (das ist „Reihe 1“, „WS“, „Begattungsstand“ und so). | |
| 35 | Mehr → **Orte** aufmachen und unten nachsehen | Dort steht **„Bienenstände stehen nicht hier: die haben ihre eigene Liste unter „Mehr → Bienenstände“.“** — die beiden Listen verweisen aufeinander, keine Namen doppelt. | |
| 36 | Einen sechsten Stand **Probestand** anlegen und gleich wieder **löschen** | Löschen geht glatt, solange nichts darauf steht. (Mit Völkern darauf geht es nicht — das prüfst du in Nr. 384.) | |

## Orte, Artikel, Lager, Kunden

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 37 | **Orte anlegen** | Mehr → Orte → anlegen: **„Keller Regal“** (hier liegt was), **„Wärmeschrank“** (hier wird gearbeitet → Wärmeschrank), **„Abfüllplatz“** (hier wird gearbeitet → abfüllen). Je Ort eine Notiz. **Keinen Bienenstand** — die stehen in ihrer eigenen Liste. | |
| 38 | **Die Orte umsortieren** | In der Ortsliste **„Abfüllplatz“** mit dem Griff rechts nach ganz oben ziehen: Er steht **ganz oben**, nicht auf Platz 2. Schließen und neu öffnen → die Reihenfolge steht noch. | |
| 39 | **Jede Auswahl zeigt nur ihre eigenen Orte** | Am Volk darf unter „Standort“ **kein** Lagerort („Keller Regal“) auftauchen; am Eimer unter „Ort“ **kein** Bienenstand. | |
| 40 | **Ort umbenennen zieht überall mit** | An „Keller Regal“ den Stift → „Keller Regal links“: Der Satz muss **vorher sagen**, was es trifft. Danach nachsehen, ob der Eimer und das Material am neuen Namen stehen. | |
| 41 | **Löschen ist gesperrt, solange etwas darauf steht** | Der Mülleimer an einem Ort, an dem ein Eimer oder Material steht → er muss **stehenbleiben** und sagen, wo der Name noch steht. (Prüf das, sobald in Nr. 44 etwas eingebucht ist.) | |
| 42 | **Artikel anlegen** | Reiter Artikel → vier anlegen: **„Glas 500 g“** (Menge `1`, Einheit `Stk`, Preis `5,50`, Steuer `7`), **„Glas 250 g“** (`3,20`, 7 %), **„Karton Honig“** (Menge `12`, Einheit `Stk`, Preis `60,00`, Steuer `7`) und **„Kerze“** (19 %). Die Karton-Zeile braucht die Schnellrechnung in Nr. 309. | |
| 421 | **Suchen in den Artikeln** | Ins Suchfeld oben `glas` tippen (klein geschrieben) → **beide** Glas-Artikel stehen da, die Kerze nicht. Dann `wachs` → **„Keine Treffer“**, und darunter steht **kein** Knopf „Artikel anlegen“ — sonst legt man beim Suchen aus Versehen einen an. Das **Kreuz** rechts im Suchfeld antippen → alle vier stehen wieder da. | |
| 422 | **Was der Artikel-Bogen nicht durchlässt** | „Artikel anlegen“ → nur einen Preis eintragen, die **Beschreibung leer** lassen → „Anlegen“: Es steht **„Pflichtfeld“** und es wird nichts angelegt. Dann eine Beschreibung eintragen und in den Preis **`drei Euro`** schreiben → „Anlegen“: **„Zahl“**, wieder nichts angelegt. Jetzt `0,80` eintippen und **Menge und Einheit leer lassen** → anlegen: In der Liste steht **„0,80 € · 1 Stk.“** — aus nichts wird ein Stück, nicht null. | |
| 43 | **Lagerposten anlegen** | Mehr → Lager → anlegen: ein Glas-Posten mit **Füllgewicht 500 g**, Sorte, Etikett, Verschluss (daran hängt später das Leergut beim Abfüllen), einer mit **250 g**, dazu „Mittelwände“, „Futtersirup“, „Ameisensäure 60 %“, „Oxalsäure“, „Beuten“. Mindestbestand setzen. | |
| 44 | **Bestand auf einen Ort buchen** | Am 500-g-Glas-Posten → Zugang 200 Stück, Grund, **Ort „Keller Regal“** → der Bestand muss **am Ort** stehen, nicht nur als Gesamtzahl. Bei „Beuten“ 10 Stück buchen, Mindestbestand `8` — die braucht Nr. 386. | |
| 45 | **Kartonposten** | Neuer Posten → Warengruppe **„Kartons“** → die Abschnittsüberschrift muss **„Für welche Gläser?“** heißen (nicht „Welches Glas?“) und der Satz darunter von Kartons sprechen. Füllgewicht `500 g`, Einheit Stk, Name „Karton 500 g“ → speichern, dann **10 Stück** zugehen lassen. | |
| 46 | **Mittelwände knapp halten** | Am Posten „Mittelwände“ nur **5 Stück** einbuchen. Bei sieben Völkern werden im Frühjahr 4 je Volk gebraucht — das muss in Nr. 128 als Fehlmenge auffallen. | |
| 47 | **Kunden anlegen** | Reiter Kunden → zwei anlegen, einen **mit** E-Mail-Adresse und einen **ohne**. Die Kundennummer vergibt die App — prüf, dass die zweite weiterzählt. | |
| 48 | **Vorlage wählen** | Reiter Vorlagen → „DIN 5008 Standard“ anwenden. Dann einmal **Eigene Vorlage erstellen** aufmachen: Logo, Kopfbild, Farben, Schriftgrößen, Felder auf der Vorschau mit dem Finger verschieben. | |
| 4801 | **Eine eigene Vorlage speichern** | Gehört zu Nr. 48. Reiter **Vorlagen** → **Design anpassen** → stell eine Farbe und eine Schriftgröße ein → zurück zu **Vorlagen** → **Aktuelles Design speichern**. Gib als Namen `  Imkerei Sommer  ` ein — **mit Leerzeichen vorn und hinten**. Unten muss **„✓ Vorlage „Imkerei Sommer“ gespeichert“** kommen, und in der Liste steht sie **ganz oben**, ohne die Leerzeichen. Noch einmal auf **Aktuelles Design speichern**, diesmal das Feld **leer** lassen und auf Speichern: Es muss **„Kein Name eingegeben.“** kommen und **keine zweite Vorlage** dazukommen. Und ein drittes Mal: aufmachen, einen Namen eintippen, dann auf **Abbrechen** — jetzt darf **gar kein Hinweis** kommen. Abbrechen ist kein Fehler. | |
| ★ 4802 | **Am Entwurfsbogen schieben und größer ziehen** | Reiter **Vorlagen** → **Design anpassen** → auf die große Vorschau: Tipp ein Feld an (z. B. den Adressblock) — es bekommt einen Rahmen, an den vier Seiten je einen **orangefarbenen Strich kurz außerhalb der Kante** und unten rechts eine **orange Ecke**. **Erst schieben:** Zieh das Feld mitten auf der Fläche nach links oben über den Blattrand hinaus — es muss **am Rand stehen bleiben**, nicht halb verschwinden. **Dann größer ziehen:** an jedem der vier Striche und an der orangen Ecke. **Alles fünf muss gehen**, auch nach oben und unten. Bis Build 130 ging davon fast nichts: Die Griffe waren vier Punkte breit, und senkrecht kam der Zug überhaupt nicht an, weil die Seite darunter gescrollt hat. | |
| 4803 | **Die Vorlage anwenden und löschen** | Leg mit Nr. 4801 eine **zweite** Vorlage an (anderer Name, andere Farbe) — jetzt stehen zwei in der Liste. Änder das Design auf etwas Drittes, dann tipp die **erste** Vorlage an → Rückfrage **„„Imkerei Sommer“ anwenden?“** mit dem Satz, dass die aktuellen Einstellungen überschrieben werden → **anwenden**: Farbe und Schriftgröße müssen wieder die von Nr. 4801 sein. Dann an derselben Vorlage auf **Löschen** → bestätigen: **Nur sie** verschwindet, die zweite steht noch da. | |
| ★ 4804 | **DIN 5008 räumt wirklich ab** | Gehört zu Nr. 48. Lad in **Design anpassen** ein **Logo** und ein **Kopfbild** hoch und stell eine bunte Tabellenüberschrift ein. Zurück zu **Vorlagen** → **„DIN 5008 Standard“** → Rückfrage lesen (drei Punkte: keine Bilder, schwarze Überschrift, Standard-Layout) → **anwenden**. Dann wieder in **Design anpassen**: **Logo und Kopfbild sind weg**, die Tabellenüberschrift ist **schwarz**, und die Felder auf der Vorschau stehen wieder an den DIN-Stellen. Druck eine Rechnung: Auf dem Beleg ist kein Bild mehr. | |
| ★ 4805 | **Die Griffe sind zu sehen** | Gleicher Weg wie Nr. 4802. Tipp ein Feld an und **sieh hin, ohne zu ziehen**: An allen vier Seiten muss ein **orangefarbener Strich** stehen, und zwar **knapp neben dem Feld**, nicht darauf. Vorher waren die Griffe durchsichtig — man konnte nicht erkennen, wo man greifen soll. Tipp danach **neben** das Feld auf den weißen Grund: Rahmen, Striche und Ecke müssen **verschwinden**. | |
| ★ 4806 | **Blättern verschiebt nichts** | Gleicher Weg. **Ohne** vorher ein Feld anzutippen (oder nach einem Tipp auf den weißen Grund): Wisch mitten über den Bogen auf und ab, als wolltest du die Seite blättern — am besten über dem **Kopfbereich**, der ist fast so breit wie das Blatt. Die **Seite muss blättern**, und **kein Feld darf sich verschieben**. Sieh danach nach, ob der Bogen noch genauso aussieht wie vorher. Das ist wichtig, weil Verschobenes **sofort gespeichert** wird. | |
| ★ 4807 | **Erst antippen, dann ziehen** | Gleicher Weg. Tipp ein Feld an, **dann** zieh es **senkrecht** ein Stück nach unten: Es muss **mitgehen**, und die Seite darf dabei **nicht blättern**. Das ging bis Build 130 gar nicht. Tipp jetzt auf den weißen Grund (Auswahl weg) und zieh an **derselben Stelle** noch einmal: Jetzt muss **die Seite** blättern und das Feld **stehen bleiben**. | |
| 4808 | **Ein Feld ganz oben am Blattrand** | Gleicher Weg. Zieh ein Feld (z. B. den Adressblock) ganz nach **oben an den Blattrand** und lass los. Tipp es an: Der obere Strich hat dort **kein Platz draußen** und liegt deshalb **auf** dem Feld — er ist dann **schmaler**. Prüf das Wichtige: Das Feld muss sich **trotzdem noch verschieben** lassen, wenn du es in der Mitte anfasst. Dasselbe am **linken** Rand. | |
| 4809 | **Die orange Ecke deckt nichts mehr zu** | Gleicher Weg wie Nr. 4802. Zieh ein Feld an der orangen Ecke ganz klein, bis es nicht kleiner wird, und lass los. Jetzt müssen **alle vier orangen Striche frei zu sehen** sein und die orange Ecke **schräg unter der rechten unteren Feldecke** stehen, nicht auf dem Feld. Fass das kleine Feld **in der Mitte** an und verschieb es: Das muss gehen — vorher lag dort die Ecke und machte es größer statt es zu verschieben. | |
| 4810 | **Ein Tipp neben dem Feld trifft den Nachbarn** | Gleicher Weg. Schieb zwei Felder so dicht nebeneinander, dass **keine Fingerbreite** dazwischen bleibt (z. B. Adressblock und Datum). Tipp das **linke** an — seine Striche stehen jetzt teils über dem rechten. Tipp nun auf das **rechte** Feld, dort wo der Strich des linken darüberliegt: Der **Rahmen muss aufs rechte Feld springen**. Bis Build 134 geschah dort nichts. | |
| 4811 | **Ein Fehlgriff hebt die Auswahl nicht auf** | Gleicher Weg. Tipp ein Feld an, das **ringsum frei** steht. Tipp jetzt knapp **daneben auf einen seiner Striche** — also nicht auf das Feld, aber auch nicht weit weg. Der Rahmen muss **stehen bleiben**. Tipp danach deutlich weiter weg auf den **weißen Grund**: Jetzt muss er **verschwinden**. Zieh zum Schluss noch einmal an einem Strich: Die Größe muss sich **weiterhin ändern lassen**. | |
| ★ 8293 | Mehr → **Daten übernehmen** → **Datei aussuchen**. Im Wähler **abbrechen** (Pfeil zurück). Dann **noch einmal** auf *Datei aussuchen*. Und zum Schluss: Wähler aufmachen, **Home-Taste**, eine andere App benutzen, zurück zu BeeBrain, Wähler zumachen, wieder *Datei aussuchen* | Jedes Mal geht der Wähler auf. **Nie** steht unten „Der Dateiwähler ist schon auf", solange keiner offen ist. Kommt die Meldung doch, schreib mir, nach welchem der drei Schritte. | |
| ★ 8294 | **Eine Sicherung von außen öffnen** | Mach zuerst in Mehr → **Sicherung** eine frische Sicherungsdatei. Geh dann aus BeeBrain heraus in die **Dateien-App** (oder *Downloads*), such die Datei `BeeBrain-Sicherung-…json` und tipp sie an. In der Liste „Öffnen mit" muss **BeeBrain** stehen. Wähl es. | BeeBrain geht auf und steht auf dem **Sicherungsbildschirm**, mit der **Rückfrage** („Bestand ersetzen?") und den beiden Zahlen. Tipp **Abbrechen**: Es darf **nichts** eingespielt worden sein — dein Bestand steht unverändert da. Steht BeeBrain nicht in der Liste, schreib mir, welche Dateien-App du benutzt hast. | |
| ★ 8295 | **Eine Vorlage von außen öffnen** | Gleicher Weg, aber mit einer **Exportdatei aus dem Rechnungsgenerator** (die mit `beebrain_import` darin). Tipp sie in der Dateien-App an und wähl **BeeBrain**. | BeeBrain geht auf **Daten übernehmen**, der Text steht schon im Feld, und darunter steht die **Vorschau** („Absender: …"). Übernommen ist noch **nichts** — erst wenn du *Jetzt übernehmen* tippst. | |
| ★ 8296 | **Eine fremde JSON-Datei** | Gleicher Weg mit irgendeiner anderen `.json` (zur Not eine, die du dir selbst mit einem Texteditor anlegst, Inhalt `{"hallo":1}`). | BeeBrain geht auf und sagt unten in einem Satz, dass die Datei **weder eine BeeBrain-Sicherung noch eine Vorlage** ist. Danach steht die App normal da — kein leerer Bildschirm, keine Rückfrage, nichts eingespielt. | |
| ★ 49 | **Daten aus dem Rechnungsgenerator** | Mehr → Daten übernehmen: Absender, Bankdaten, Farben. Das Logo geht nur über eine Datei. | |
| ★ 50 | **Was nicht mitkommt, steht da** | Nimm eine Datei aus dem Rechnungsgenerator, in der **Rechnungen** stehen. Nach dem Übernehmen muss unter den Hinweisen eine Zeile stehen, die die **Anzahl nennt** („3 Rechnungen stehen in der Datei – übernommen wurden sie nicht“). Der alte Satz „Rechnungen sind nicht dabei“ darf dann **nicht** mehr kommen. Bis Build 92 kam genau der, und die Rechnungen fielen still unter den Tisch. | |
| ★ 51 | **Artikel aus der Datei** | Steht in derselben Datei eine **Artikel**-Liste, muss auch dafür eine Zeile mit Anzahl kommen und auf den Reiter **„Artikel“** verweisen. Steht keine darin, darf dazu **gar nichts** stehen. In der Kopfzeile („Übernommen: …“) dürfen Artikel und Rechnungen **nicht** auftauchen — übernommen werden sie nicht. | |
| 52 | **Zielgewicht je Stockgröße** | Mehr → Völker → Zielgewicht in kg eintragen (z. B. Zander 10er: 35 kg). Das braucht der November (Nr. 379) und der Futterbedarf (Nr. 372). | |
| ★ 53 | **Sichern** | Mehr → Sichern: eine Datei schreiben und wegschicken. Mach das **jetzt**, wo wenig drinsteht — dann kannst du ganz am Ende das Zurücklesen prüfen, ohne den Durchgang zu verlieren. | |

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
| 54 | **Die Nummer zählt je Stand** | Völker → Neues Volk → Standort **Zuhause**, Aufstellungsort **Reihe 1**: Im Feld „Nr.“ steht die nächste freie Nummer **an diesem Platz**, also `1`. Aufstellungsort wechseln → die Zählung fängt neu bei `1` an. Eine selbst getippte Zahl bleibt stehen. | |
| 55 | **Der Name entsteht** | Ins Feld „Kürzel“ `WS` tippen → unter dem Namensfeld steht `Heißt „1 WS Zuhause“`. Ohne Kürzel steht der Aufstellungsort ausgeschrieben da. Das Kürzel gilt für **alle** Völker an diesem Aufstellungsort — prüf es am zweiten Volk dort. | |
| 56 | **Die vier Art-Chips** | Im selben Blatt: Es müssen **vier** Chips stehen — Wirtschaftsvolk, Ableger, **Schwarm**, MiniPlus, in dieser Reihenfolge, dahinter **„Andere“**. Die Reihenfolge ist die aus den Auswahllisten (Nr. 81). | |
| 57 | **Beim ersten Volk kein leeres Dropdown** | Abschnitt **Abstammung**: Dort darf **kein** Auswahlfeld stehen, sondern der Satz „Das erste Volk hat kein Muttervolk…“. Ein Knopf, der nichts anbietet, wäre ein falsches Versprechen. | |
| 58 | **Drei Wirtschaftsvölker nach Zuhause** | Art „Wirtschaftsvolk“, Stockgröße setzen, Königin mit Jahrgang und Herkunft, Standort **Zuhause** / **Reihe 1**, Nummern `1`, `2`, `3`. Alle drei speichern. | |
| 59 | **Gebildet aus: die Auswahl** | Das zweite Volk wieder aufmachen → Abstammung → „Gebildet aus“ → erster Eintrag muss **„nicht von hier“** sein, danach die anderen Völker. Das Volk selbst darf **nicht** in seiner eigenen Liste stehen. Alle vier gekauften bleiben auf **„nicht von hier“** — so steht ein Zukauf da. | |
| 60 | **Ein Wirtschaftsvolk nach Heidkamp** | Standort **Heidkamp**, Aufstellungsort **Reihe 1**, Nummer `1`. Die Nummer fängt an diesem Stand wieder bei 1 an, obwohl es zu Hause schon eine 1 gibt. | |
| 61 | **Der gekaufte Ableger nach Moorrand** | Art **Ableger**, Standort **Moorrand**, Nummer `1`, Abstammung „nicht von hier“. Königin-Jahrgang leer lassen — bei einem gekauften Ableger weißt du es oft nicht, und die App soll nichts erfinden. | |
| 62 | **Zwei MiniPlus in den Garten** | Art **MiniPlus**, Standort **Garten**, Aufstellungsort **Begattungsstand**, Nummern `1` und `2`. | |
| 63 | **Zehn Plätze in Reihe 1** | Mehr → Bienenstände → **Zuhause** → **Am Stand**: Unter **Reihe 1** stehen die drei Völker mit ihren Nummern. **„Frei: …“** zählt nur die **Lücken zwischen** den vergebenen Nummern — hinter der 3 behauptet die App **nichts**, weil sie nicht weiß, dass dort zehn Plätze sind. Trag die Zehn in die **Notiz** am Stand, dann steht sie da, wo du sie liest. | |
| 64 | **Eine Lücke sichtbar machen** | Volk `3` vorübergehend auf Platz `6` stellen → unter Reihe 1 steht **„Frei: 2“** (die Plätze 4 und 5). Die Lücke steht da, das Volk auf 6 auch. Danach wieder auf `3` zurückstellen. | |
| 65 | **Doppelte Nummer steht rot** | Ein Volk mit Nummer `2` an **Reihe 1 / Zuhause** anlegen → die **2 steht rot** da, zwei Völker auf demselben Platz. Die App ändert nichts von selbst, sie zeigt es dir. Danach das Volk wieder löschen. | |
| 66 | **Auf der Standseite auf ein Volk tippen** | Du landest direkt beim Volk. Zurück führt wieder auf die Standseite. | |
| 67 | **Am Stand durchgehen** | Mehr → Bienenstände → **Zuhause** → **Am Stand**: Über den Platzkarten steht ein Knopf **„Am Stand durchgehen (3 Völker)“**. Antippen → die erste Seite, oben **„1 von 3“** und ein Balken. Mit **Weiter** durchblättern; am letzten Volk heißt der Knopf **„Fertig“**. | |
| 68 | **Die Reihenfolge ist die der Plätze** | Im Durchgang kommen die Völker in derselben Reihenfolge wie auf der Standseite: erst **Reihe 1** mit 1, 2, 3, dann die weiteren Aufstellungsorte, zuletzt die ohne Aufstellungsort. **Nicht** nach Nummer quer über die Reihen. | |
| 69 | **Was zuletzt dastand** | Auf jeder Seite unter **„Zuletzt eingetragen“** die **drei jüngsten** Maßnahmen dieses Volkes mit „heute / gestern / vor 5 Tagen“. Steht noch nichts, steht da **„Noch nichts.“** — keine erfundene Zeile. | |
| 70 | **Eintragen, ohne den Durchgang zu verlassen** | Unter **„Eintragen“** fünf Knöpfe: Durchsicht, Schwarmkontrolle, Fütterung, Varroabehandlung, **Andere**. Einen antippen → der Maßnahmen-Bildschirm öffnet mit **dieser Art schon gewählt** und dem Volk im Kopf. Speichern → zurück im Durchgang, **auf demselben Volk**, und die Maßnahme steht oben unter „Zuletzt eingetragen“. | |
| 71 | **Es wird nichts abgehakt** | Unten auf jeder Seite steht **„Nichts wird abgehakt: Weiter heißt nur ‚nächstes Volk‘.“** Geh einmal ganz durch, ohne etwas einzutragen, und komm zurück: Es gibt **keine** Liste „durchgegangen“ und **keinen** Haken irgendwo. Das ist Absicht — ein Haken wäre eine Behauptung über Arbeit, die niemand nachgesehen hat. | |
| 72 | **Ein Volk, das es nicht mehr gibt** | Im Durchgang ein Volk über **„Volk öffnen“** aufmachen und **löschen** → zurück im Durchgang: Es fällt heraus, die Zählung oben steht auf **„… von 2“**. (Nimm dafür ein Wegwerf-Volk, nicht eines der sieben.) | |
| 73 | **Ein Stand ohne Völker** | Mehr → Bienenstände → **Erlenbruch** (noch leer) → **Am Stand**: Der Knopf „Am Stand durchgehen“ ist **grau** und tut nichts. Kein Knopf, der ins Leere führt. | |
| 74 | **Die Liste filtert** | Völker → Chips alle / aktiv / abgegeben / eingegangen. Setz das MiniPlus 2 auf **„eingegangen“** und prüf, dass es aus „aktiv“ verschwindet, aber nicht aus „alle“. Danach wieder aktiv setzen — es stirbt erst im Winter (Nr. 303). | |
| 75 | **Liste oder nach Stand** | Völker → über der Liste ein Umschalter **„Liste“ / „Nach Stand“**; **„Nach Stand“ ist ab Werk gewählt** — die Liste geht gleich in Blöcken auf, ohne dass du etwas umstellst. Je Stand eine Überschrift mit Ortszeichen, Name und der **Anzahl** rechts; darunter nur die Völker dieses Stands. Die Stände stehen **alphabetisch**, Völker ohne Stand als Block **„ohne Stand“ ganz unten**. | |
| 76 | **In den Blöcken steht der Stand nicht zweimal** | In der Ansicht **Nach Stand** steht in den Kärtchen **keine** Zeile mehr mit dem Standnamen — der steht schon in der Überschrift. Zurück auf **Liste** → sie ist wieder da. | |
| 77 | **Auch die flache Liste ist geordnet** | Auf **Liste**: Die Völker kommen trotzdem **nach Stand, dann Art, dann Aufstellungsort, dann Nummer** sortiert. Also erst die von **Garten** und **Heidkamp**, dann **Moorrand**, dann **Zuhause** — und in jedem Stand erst die Wirtschaftsvölker, dann die übrigen Arten, darin die Plätze der Reihe nach. **Nicht** 1, 1, 1, 1, 2, 2, 3 quer über alle Stände. | |
| 78 | **Unter dem Stand noch einmal nach Art** | Völker → **Nach Stand** → Stand **Zuhause** (drei Wirtschaftsvölker). Setz das MiniPlus 1 vorübergehend nach **Zuhause / Reihe 1 / Nr. 8** um → unter der Standüberschrift stehen jetzt **zwei** eingerückte Zwischenzeilen in Großbuchstaben: **WIRTSCHAFTSVOLK** mit der Anzahl `3` und **MINIPLUS** mit `1`, in dieser Reihenfolge, und darunter jeweils nur die Völker dieser Art. In den Kärtchen steht die Art dann **nicht mehr** — sie steht schon in der Überschrift. | |
| 79 | **Eine einzige Art bekommt keine Überschrift** | Stand **Heidkamp** (nur ein Wirtschaftsvolk) und Stand **Garten** (nur MiniPlus): Dort steht **keine** Zwischenzeile — eine Überschrift, die nichts trennt, wäre nur Lärm. Dafür steht die Art dort **in den Kärtchen**, sonst stünde sie nirgends. Beim Stand **Zuhause** aus Nr. 78 ist es umgekehrt. | |
| 80 | **Ohne Art steht ganz unten** | Leg am Stand **Zuhause** ein Wegwerf-Volk **ohne Art** an (keinen Chip antippen) → unter Zuhause steht nach den Arten ein Block **„ohne Art“** mit diesem einen Volk, **nicht** vorn. Danach löschen und das MiniPlus aus Nr. 78 zurück in den **Garten** setzen. | |
| 81 | **Die Volksarten sind deine Liste** | Mehr → **Auswahllisten anpassen** → **„Volksarten“**: Die vier stehen da und lassen sich **umbenennen, umsortieren, ausblenden** und um eigene ergänzen — genau wie die Ablegerarten (Nr. 19). Bis Build 94 war „Art“ ein freies Textfeld ohne Liste. | |
| 82 | **Umbenennen zieht überall mit** | Benenn **Wirtschaftsvolk** in **Standvolk** um → an jedem der vier Völker steht jetzt **Standvolk**: in der Völkerliste, in der Zwischenüberschrift (**STANDVOLK**), auf der Standseite und im Durchgang. An den Völkern selbst ändert sich nichts — nur der Name. Benenn danach zurück. | |
| 83 | **Umsortieren ordnet die Liste um** | Zieh **MiniPlus** in den Auswahllisten **vor** Wirtschaftsvolk → am Stand Zuhause (Nr. 78) steht der Block **MINIPLUS** jetzt **oben**, Wirtschaftsvolk darunter. Zieh es zurück. | |
| 84 | **Eine eigene Art dazunehmen** | Am Volk: Chip **„Andere“** → `Begattungskästchen` tippen → **Übernehmen**. Der Chip steht daneben und ist gewählt. In den Auswahllisten steht die Art jetzt **hinter** den vier ab Werk. Speichern, das Volk wieder aufmachen → die Art steht noch da. Danach die Art am Volk wieder wegnehmen und den Eintrag in den Auswahllisten löschen. | |
| 85 | **Eine benutzte Art lässt sich nicht löschen** | In den Auswahllisten → **Volksarten**: Neben **Wirtschaftsvolk** steht die Anzahl der Völker, die sie führen (`4`), und **kein Mülleimer** — nur **Ausblenden**. Sonst stünde an vier Völkern eine Art, die es nicht mehr gibt. | |
| 86 | **Nach dem Update stehen deine alten Arten in der Liste** | Nur beim Update von Build 94 auf 95 zu prüfen: Hattest du irgendwo eine selbst getippte Art (etwas anderes als die vier), steht sie nach dem Update in den **Auswahllisten → Volksarten** — hinter den vieren. Die Völker behalten sie. | |
| 87 | **Mehrere ankreuzen** | In der Völkerliste ein Volk **lang antippen** → ein Haken erscheint, oben steht **„1 ausgewählt“** und rechts der Knopf **„Umsetzen“**; der Schwebeknopf „Neues Volk“ ist weg. Jetzt reicht **kurzes** Antippen, um weitere anzukreuzen — es öffnet kein Volk mehr. Mit dem **✕** links oder dem letzten Haken ist die Auswahl vorbei und die Liste wieder normal. | |
| 88 | **Quer über Stände auswählen** | Kreuz **„1 WS Zuhause“** und **„1 Heidkamp“** an — zwei Völker von **zwei verschiedenen Ständen** → oben steht **„2 ausgewählt“**. Das muss gehen: Beim Wandern kommen die Völker von mehreren Ständen auf einen Anhänger. | |
| 89 | **Der Umsetzen-Dialog** | **Umsetzen** antippen → **„2 Völker umsetzen“** mit: **Neuer Standort** (Auswahl), **Aufstellungsort** (Auswahl), darunter je Volk eine Zeile mit Name, einem Satz dazu, was passiert, und einem kleinen **Nummernfeld**; dann ein Feld **„Notiz zum Umzug“** und unten der Satz „Der Umzug kommt bei 2 Völkern als Maßnahme in den Verlauf.“ | |
| 90 | **Die Nummern schlägt die App vor** | Als Ziel **Erlenbruch / Reihe 1** wählen (dort stehen die drei Ableger 1, 2, 3) → in den Nummernfeldern stehen **4** und **5**: die nächsten freien **an diesem Platz**, fortlaufend. Ziel auf **Moorrand** wechseln → die Vorschläge **rechnen sich neu**. Eine selbst getippte Zahl wird dabei **überschrieben** — nach einem Zielwechsel wäre die alte falsch, ohne dass man es sieht. | |
| 901 | **Die Nummer steht schon beim Aufmachen da** | Ein **einzelnes** Volk auswählen, das **Zuhause** steht, und **Umsetzen** antippen, ohne am Ziel etwas zu ändern → im Nummernfeld steht **schon** eine Zahl, nämlich die, die das Volk jetzt hat. Du musst den Stand nicht erst wechseln, damit dort etwas erscheint. | |
| 91 | **Dieselbe Nummer zweimal ist gesperrt** | Beiden Völkern **dieselbe** Nummer geben → unter beiden Feldern steht **„doppelt“** und der Knopf **„Umsetzen“** ist **grau**. Eine Zahl ändern → er wird wieder nutzbar. | |
| 92 | **Nummer leer lassen** | Ein Nummernfeld **leeren** → unter der Zeile steht die bisherige Nummer weiter, und darunter der Satz **„Leer lassen heißt: die bisherige Nummer bleibt stehen.“** Nach dem Umsetzen steht am Volk wirklich noch die alte Nummer — nur der Stand ist neu. | |
| 93 | **Nichts ändert sich, nichts passiert** | Ein Volk auswählen und als Ziel genau den Stand und Aufstellungsort wählen, an dem es **schon steht**, Nummer unverändert → unten steht **„Es ändert sich nichts – die Völker stehen schon so.“** und **„Umsetzen“** ist **grau**. Kein leerer Eintrag im Verlauf. | |
| 94 | **Umsetzen schreibt die Spur** | Die zwei Völker wirklich nach **Erlenbruch / Reihe 1** umsetzen → Meldung **„2 Völker umgesetzt“**, die Auswahl ist weg. Jedes der beiden Völker aufmachen → im **Verlauf** steht eine Maßnahme **„Umgesetzt“** von heute, und darunter **„Von Zuhause · Reihe 1 · Nr. 1“** — woher das Volk kam. Deine Notiz steht in einer eigenen Zeile darunter, so wie du sie getippt hast, ohne einen Satz davor. Wohin es ging, steht **nicht** dabei: Das steht am Volk selbst, oben auf dem Blatt. | |
| 95 | **Wo es vorher stand, steht nirgends sonst** | Am umgesetzten Volk steht oben der **neue** Stand. Der **alte** steht nur noch in dieser einen Maßnahme — darum gibt es sie. Lösch sie probeweise → der alte Stand ist weg und nicht wiederzubekommen. (Danach die Maßnahme mit demselben Text wieder eintragen oder das Umsetzen zurückdrehen.) | |
| 96 | **Die alte Nummer wird frei** | Mehr → Bienenstände → **Zuhause** → **Am Stand**: Unter **Reihe 1** fehlt jetzt die Nummer des umgesetzten Volkes, und **„Frei: …“** zählt sie als Lücke. Leg ein neues Volk dort an → es bekommt genau diese Nummer vorgeschlagen. | |
| 97 | **Umsetzen am einzelnen Volk** | Ein Volk aufmachen → oben in der Leiste das Zeichen **⇄ (Umsetzen)** → Rückfrage **„Der Umzug wird sofort gespeichert. Noch nicht gespeicherte Änderungen an diesem Volk gehen dabei verloren.“** → **Weiter** → derselbe Dialog, nur für dieses eine Volk, und der Stand, an dem es steht, ist schon vorbelegt. | |
| 98 | **Die Warnung stimmt** | Am Volk die **Notiz** ändern, **nicht** speichern, dann **⇄** → **Weiter** → umsetzen → das Formular lädt neu: Der neue Stand steht da, die ungespeicherte Notiz ist **weg**. Genau das hat die Rückfrage angesagt — speicher also vorher. | |
| 99 | **Zurück auf den eigenen Stand** | Die beiden Völker wieder nach **Zuhause / Reihe 1** mit ihren alten Nummern umsetzen → im Verlauf steht eine **zweite** Zeile „Umgesetzt“. Beide Umzüge stehen untereinander, der neueste oben. Damit stimmt der Bestand wieder für den Rest der Prüfung. | |
| 100 | **Umsetzen ohne Stand** | Ein Wegwerf-Volk anlegen und mit **leerem** Standort umsetzen → im Dialog steht als Vorschau **„Von „Zuhause · Reihe 1“ weggenommen – steht jetzt ohne Stand“**; nach dem Umsetzen steht im Verlauf **„Umgesetzt“** mit **„Von Zuhause · Reihe 1 · Nr. 1“**, und in der Völkerliste steht das Volk unter **„ohne Stand“**. Danach löschen. | |

## Das Wanderbuch

Jetzt sind zwei Umzüge je Volk eingetragen — damit lässt sich prüfen, ob
die App das Ziel eines Umzugs richtig abliest. Gespeichert ist nämlich nur,
**woher** ein Volk kam.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 101 | **Das Wanderbuch öffnen** | Mehr → Bienenstände → darunter der Knopf **„Wanderbuch“**: Eine Liste aller Umzüge, **der neueste oben**, darüber die Zahl (**„N Umzüge“**). Je Zeile: der Name des Volkes, rechts das Datum, darunter **„〈von〉 → 〈nach〉“** mit dem ⇄-Zeichen, und darunter deine Notiz, falls du eine getippt hast. | |
| 102 | **Das Ziel steht nicht in der Datenbank, es wird abgelesen** | Suche die beiden Zeilen des Volkes aus Nr. 94 und Nr. 99: Die **ältere** heißt **„Zuhause · Reihe 1 · Nr. 1 → Erlenbruch · Reihe 1 · Nr. 4“**, die **neuere** **„Erlenbruch · Reihe 1 · Nr. 4 → Zuhause · Reihe 1 · Nr. 1“**. Das Ziel der älteren ist die Herkunft der neueren — darum stimmen sie zusammen. | |
| 103 | **Der letzte Umzug endet dort, wo das Volk heute steht** | Dasselbe Volk aufmachen und im Formular **von Hand** den Standort auf **Moorrand** ändern, speichern → zurück ins Wanderbuch: Bei der **neuesten** Zeile dieses Volkes steht jetzt **Moorrand** als Ziel. Die App schreibt das Ziel nicht fest; sie liest es am Volk ab. Danach wieder auf **Zuhause** zurückstellen. | |
| 104 | **Nach Stand filtern** | Über der Liste die Chip-Reihe **Stand** (erscheint ab zwei Ständen): **Alle** und je ein Chip für jeden Stand, der als Herkunft **oder** als Ziel vorkommt, alphabetisch. **Erlenbruch** antippen → nur Umzüge, die Erlenbruch berühren, egal ob hin oder weg. **Alle** → wieder alle. | |
| 105 | **Nach Jahr filtern** | Die Chip-Reihe **Jahr** steht erst da, wenn es Umzüge aus **zwei** Jahren gibt — heute also noch nicht. Das prüfst du im zweiten Jahr (Nr. 445). | |
| 106 | **Eine Zeile führt zum Volk** | Eine Zeile antippen → das Volk geht auf. Zurück → das Wanderbuch steht wieder da, **frisch geladen**: Hast du am Volk etwas geändert, steht es schon drin. | |
| 107 | **Die Zeile im Kopf gehört dir** | Oben rechts das Stift-Zeichen → Feld **„Zeile im Kopf“** mit dem Satz **„Was außer Name und Anschrift oben auf dem Blatt stehen soll – zum Beispiel eine Registriernummer. Die App denkt sich hier nichts aus.“** Trag **deine** Registriernummer ein (oder was bei dir draufgehört) → speichern. **Es steht nichts vorbelegt da** — eine Nummer, die die App sich ausdenkt, wäre auf einem Papier, das jemand liest, schlimmer als eine leere Zeile. | |
| ★ 108 | **Das Blatt zum Ausdrucken** | Oben rechts das PDF-Zeichen → ein Blatt **DIN A4 quer** zum Teilen oder Drucken. Oben links **WANDERBUCH**, darunter **dein Betriebsname** und die Anschrift aus den Betriebsdaten (Nr. 21), darunter die Zeile, die du gerade getippt hast. Oben rechts **„Gedruckt am 〈heute〉“**. Darunter eine Tabelle mit den Spalten **Datum · Volk · Von · Nach · Notiz**, unten rechts **„Seite 1 von N“**. | |
| ★ 109 | **Ein Auszug sagt, dass er einer ist** | Erst **Erlenbruch** als Stand wählen, dann drucken → im Kopf steht zusätzlich **„Auszug: Erlenbruch“**, und im Blatt stehen **nur** die gefilterten Zeilen. Ohne Filter steht keine Auszug-Zeile da. | |
| 110 | **Ein Strich heißt: steht nicht in der App** | Unter der Tabelle steht der Satz, dass ein Strich bei „Von“ oder „Nach“ bedeutet, dass dieser Platz nicht in der App steht. **Hast du schon mit Build 84 umgesetzt** (vor diesem Build), stehen diese alten Umzüge im Wanderbuch mit einem **Fragezeichen** bei „von“: Dort stand die Herkunft nur im Notiztext, und den zerlegt die App nicht. In einer frisch geleerten Test-App kommt das nicht vor. | |
| 111 | **Ein gelöschtes Volk steht nicht mehr im Buch** | Ein Wegwerf-Volk anlegen, umsetzen, im Wanderbuch nachsehen (die Zeile steht da) → das Volk **löschen** → zurück ins Wanderbuch: Die Zeile ist **weg**. Das Wanderbuch hängt an den Völkern; wer ein Volk löscht, löscht seine Umzüge mit. | |

## Dasselbe Volk wiederfinden — Schild, Code, Chip

Das machst du einmal am Anfang: Wenn im Mai zwölf Völker dastehen, willst
du nicht mehr überlegen, welches gerade vor dir steht.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| ★ 112 | **QR-Code und Stockkarte** | An „1 WS Zuhause“: QR-Code und Stockkarte als PDF ansehen, Etikett drucken. | |
| ★ 113 | **Aufkleber** | Mehr → Aufkleber → für dieses Volk einen anlegen und drucken. Dann für einen **Ort**, einen **Eimer** (sobald es einen gibt) und ein **Regal**; Nummer von Hand oder automatisch. Ausgewählte drucken oder teilen, einen Aufkleber wieder **lösen**. | |
| 114 | **Der Stand steht mit zur Wahl** | Beim Anlegen eines Aufklebers unter „Worauf zeigt das Schild?“: Auch der **Erlenbruch** steht da, obwohl noch kein Volk darauf steht. (Früher kamen die Stände von den Völkern — ein leerer Stand fehlte dort.) | |
| ★ 115 | **Chip beschreiben** | Mehr → Scannen → **NFC-Chip** beschreiben und wieder einlesen: Er muss zum Volk führen. Brich einmal mitten im Beschreiben ab → es muss eine **Meldung** kommen, nicht still schiefgehen. Ein Chip ohne Nummer darf nicht erfunden werden. | |
| ★ 116 | **Scannen, alle drei Wege** | Mehr → Scannen: **Sucher** (Kamera), **QR-Code vom Foto**, **NFC-Chip**. Eine **unbekannte** Nummer muss beim ersten Mal zuzuordnen sein (Volk, Eimer oder Ort) und danach immer dorthin führen. | |
| ★ 117 | **Schild drucken (3D)** | Mehr → Schild drucken (3D): Vorlage **Stand** → Inhalt „Zuhause“ → Befestigung (Nur Platte, Zwei Löcher, Magnet, Klemme), Maße in Millimeter → **STL-Datei teilen**. Die Datei muss im Slicer **ohne Reparatur** aufgehen. Dasselbe einmal mit Vorlage **Volk**. | |
| ★ 118 | **Ein Schild bleibt gültig** | Den Stand **Zuhause** umbenennen (→ „Zuhause Nord“) → das gedruckte Schild zeigt weiter auf denselben Stand, und die Völker heißen sofort nach dem neuen Namen. Danach zurückbenennen. | |
| 119 | **Zwei Stände zusammenlegen** | Einen Stand auf den Namen eines **anderen** umbenennen (Probestand neu anlegen, Volk `3` vorübergehend daraufstellen, dann in „Zuhause“ umbenennen) → Vorher kommt eine **Rückfrage**: die beiden werden **zusammengelegt**. Haben beide denselben Aufstellungsort, warnt sie dazu, dass dort Nummern doppelt werden können. Danach gibt es **einen** Stand und alle Völker stehen darauf — Volk `3` wieder mit dabei. | |
| ★ 120 | **Dateien** | Mehr → Dateien: eine Mappe „Stände“ anlegen, das Schild-PDF und ein Foto vom Heidkamp hinterlegen → drucken, öffnen, teilen, umbenennen, Notiz, Mappe wechseln, löschen. Eine hinterlegte Datei ist eine **Kopie** — das Original bleibt, wo es war. Prüf auch, was bei einer Datei passiert, die nicht druckbar ist. | |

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
| 121 | **Jetzt im Bienenjahr** | Start-Bildschirm → Karte „Jetzt im Bienenjahr“: Für März/April müssen **Auswinterung**, **Alte Waben austauschen** und **Schiede setzen** dastehen, darunter „Als Nächstes“ die zwei Folgemonate. | |
| 122 | **Nichts steht doppelt** | Saison-Liste genau ansehen: Was in einem Gang steckt (Auswinterung, Wabentausch, Schiede, Honigraum), steht **nicht** zusätzlich einzeln unter „Jetzt dran“ oder „Als Nächstes“. Dasselbe im Sommer für Honigernte und Varroa, im Herbst für Einfütterung und Wintervorbereitung. | |
| 123 | **Der Gang** | Saison-Liste → ganz oben **„In einem Gang (1)“** mit der Karte **„Frühjahrsvorbereitung“**. An der Karte ein **Fortschrittsbalken**, **„0 von 〈4 × 7〉 Handgriffen“** und rechts **„7 Völker offen“**. Vor März steht sie stattdessen unter **„Vorher besorgen“**, ohne Balken, mit **„ab März“** und **„Packliste für alle 7 Völker“**. | |
| 124 | **Die Karte antippen** | Oben die Fortschrittskarte **„0 von 28 Handgriffen“**, darunter **„4 Arbeiten × 7 Völker“**. Im Vorlauf steht dort stattdessen: **„Das steht noch nicht an – die Liste ist zum Besorgen. Gerechnet wird mit allen 7 Völkern, weil der neue Durchgang bei null anfängt; was im letzten Jahr gemacht wurde, zählt hier nicht.“** | |
| 125 | **Die Packliste** | Darüber **„Für 28 offene Arbeiten · Erledigtes ist nicht dabei“** (im Vorlauf: „Für alle 4 Arbeiten an 7 Völkern“). Darunter **zehn** Posten mit Kästchen: Stockmeißel, Smoker + Rauchmaterial, Futterteig, Ersatzwaben, Mittelwände, Schiede, Honigraum-Zarge, Absperrgitter, Rähmchen, Drohnenrahmen. | |
| 126 | **Die Mengen** | Je Volk: Futterteig **1 kg**, Ersatzwaben **2 Stk**, Mittelwände **4 Stk**, Schiede **2 Stk**, Zarge **1 Stk**, Gitter **1 Stk**, Rähmchen **10 Stk**, Drohnenrahmen **1 Stk** — bei 7 Völkern also 7 kg, 14, 28, 14, 7, 7, 70, 7. Beim **Stockmeißel** und beim **Smoker** steht **keine Menge**: Werkzeug kommt einmal mit. | |
| 127 | **Der Stockmeißel steht einmal da** | Er gehört zu **drei** der vier Arbeiten — auf der Liste steht er trotzdem nur **einmal**. Genau das ist der Sinn des Gangs. | |
| 128 | **Die Fehlmenge** | Die Zeile **Mittelwände** (aus Nr. 46 liegen 5 im Lager, gebraucht werden 28): klein darunter in Rot **„5 Stk im Lager · 23 Stk fehlen“**, die Menge rechts **rot** mit Warndreieck, und unter der Liste ein roter Kasten **„Das reicht nicht:“** mit **„Mittelwände: 23 Stk“**. | |
| 129 | **Vom roten Kasten ins Lager** | Im roten Kasten auf **„Mittelwände“** tippen → der Lagerposten öffnet sich. Bestand auf 40 hochbuchen, zurück → die Zeile ist **grün/grau** statt rot, und der rote Kasten ist weg. | |
| 130 | **Kaputtes zählt nicht mit** | Am Posten „Mittelwände“ einen Schaden melden (Nr. 387 beschreibt das Fenster) → in der Packliste steht dann **„40 Stk im Lager · 〈m〉 Stk kaputt“**, und **gerechnet wird ohne das Kaputte** — eine kaputte Mittelwand kann man nicht einsetzen. | |
| 131 | **Unbekannt ist keine Fehlmenge** | Bei **Smoker + Rauchmaterial** (den führst du nicht als Lagerposten) steht **keine** Unterzeile. Die App weiß darüber nichts und behauptet nichts. | |
| 132 | **Ein Kästchen abhaken** | Der Posten wird **durchgestrichen** und grau. Zurück, in die Saisonliste, wieder hinein → der **Haken ist noch da**. Er gehört zu **diesem** Durchgang: Im nächsten Frühjahr steht die Liste wieder frisch da. | |
| 133 | **Der Stichtag** | Im Gang die Zeile **„Stichtag setzen“** (darunter „Kein Tag gesetzt – es gilt der Zeitraum der Arbeiten“) → antippen → **15. März** wählen. Oben steht jetzt **15. März** und darunter **„in N Tagen“**; unten die Meldung „Steht jetzt im Gang. Am Stichtag kommt um 8 Uhr morgens eine Meldung.“ Darunter in **Grün**: **„Meldung am Stichtag um 8 Uhr morgens“**. Zurück zur Liste: auf der Karte eine Zeile mit Kalendersymbol **15. März · in N Tagen**. | |
| ★ 134 | **Die Erlaubnis zum Melden** | Beim **ersten** Stichtag fragt Android nach der Erlaubnis für Meldungen (ab Android 13) → **Erlauben**. Hast du sie schon vom Wärmeschrank her, kommt keine Frage — dann steht die grüne Zeile gleich da. Die App fragt **erst hier** und nicht beim Start: so ist zu sehen, wofür. | |
| ★ 135 | **Ohne Erlaubnis verspricht die App nichts** | Android → Einstellungen → Apps → BeeBrain → Benachrichtigungen → **alles aus**. Zurück in die App, den Gang neu öffnen: Unter dem Stichtag steht jetzt in **Rot** **„Keine Meldung: Die Meldungen der App sind in den Android-Einstellungen aus.“** — **Schalt sie wieder ein**, sonst prüfst du den Rest ohne Meldungen. | |
| 136 | **Den Stichtag wegnehmen** | Die Stichtagszeile antippen → es kommt erst die Frage **„Stichtag 15. März“** mit **Wegnehmen** und **Anderen Tag** → **Wegnehmen** → unten „Der Stichtag ist weg. Es gilt wieder der Zeitraum der Arbeiten.“ und die Zeile steht wieder auf **„Stichtag setzen“**. **Setz ihn gleich wieder auf den 15. März** — Nr. 435 braucht ihn. | |
| ★ 137 | **Die Meldung kommt wirklich** | *Das Einzige in diesem Blatt, was über Nacht geht.* Stichtag auf **morgen** stellen → am nächsten Morgen um **8 Uhr** muss die Meldung stehen: oben **„Frühjahrsvorbereitung: Stichtag“**, darunter **„Stichtag ist der 〈Tag〉. Im Gang: Auswinterung / Frühjahrsdurchsicht, Alte Waben austauschen, Schiede setzen, Honigraum aufsetzen.“** Antippen → die App geht auf. **Ein paar Minuten Verzug sind richtig so** (Android weckt ungenau, dafür braucht die App keine Sonderrechte). Prüfst du **vor 8 Uhr morgens**, geht es auch am selben Tag: Stichtag auf **heute** stellen und bis 8 warten. In den Android-Einstellungen steht der Kanal **„Saisonarbeiten“** erst **nach** dieser ersten Meldung — vorher suchst du ihn umsonst. Danach den Stichtag **wieder auf den 15. März** stellen. | |
| 138 | **Eigene Schritte** | Abschnitt **Eigene Schritte (0)** mit dem Hinweis „Noch keine. Trag ein, was du bei diesem Gang sonst noch machst – Beuten reinigen, Futter bestellen, Wasserstelle einrichten.“ und darunter **Schritt hinzufügen**. | |
| 139 | **Drei Schritte anlegen** | „Mittelwände bestellen“ (Hinweis „30 Stück, Imkerei Müller“), „Beuten reinigen“, „Wasserstelle einrichten“ → **Eigene Schritte (3)**, in der Reihenfolge, in der du sie eingetragen hast — nicht alphabetisch, nicht umgekehrt. Je Zeile ein Haken links, der Hinweis klein darunter, ein Bleistift rechts. | |
| 140 | **Haken halten** | Bei „Mittelwände bestellen“ den Haken setzen → durchgestrichen und blass. Zurück und wieder hinein → der Haken ist **noch da**. Auf der Saison-Karte steht rechts unten **2 Schritte offen**. | |
| 141 | **Ändern und löschen** | Beim Bleistift von „Beuten reinigen“ den Titel auf „Beuten desinfizieren“ ändern — die Zeile heißt so, der Haken und die Stelle bleiben. Bei „Wasserstelle einrichten“ auf **Löschen** → **Eigene Schritte (2)**. | |
| 142 | **Material an einen Schritt hängen** | Beim Bleistift von „Beuten desinfizieren“ steht unter dem Hinweis der Abschnitt **Material** mit dem Satz „Kommt mit auf die Packliste, solange der Schritt offen ist. Ohne Menge gilt es als Werkzeug und kommt einmal mit. Mit der Völkerzahl wird hier nicht gerechnet.“ und **Material hinzufügen**. Zwei Zeilen eintragen: **Soda · 2 · kg** und **Bürste** (Menge und Einheit leer lassen) → speichern. In der Schritt-Zeile steht jetzt klein in Pfirsich **„Mit: Soda 2 kg · Bürste“**. | |
| 143 | **Das Material steht auf der Packliste** | Hinunter zur Packliste: **Soda 2 kg** und **Bürste** stehen jetzt mit dabei, unten angehängt. Bei der **Bürste** steht **keine Menge** — Werkzeug kommt einmal mit. | |
| 144 | **Mit der Völkerzahl wird nicht gerechnet** | Bei Soda stehen **2 kg** und nicht 14 — die zwei Kilo hängen an der Arbeit und nicht am Bestand. Beim Material der Katalog-Arbeiten (Futterteig, Mittelwände) wird weiter je Volk gerechnet. | |
| 145 | **Ein abgehakter Schritt nimmt sein Material mit** | Bei „Beuten desinfizieren“ den Haken setzen → in der Packliste sind **Soda und Bürste weg**. Haken wieder wegnehmen → sie stehen wieder da. | |
| 146 | **Eine Materialzeile wegnehmen** | Beim Bleistift auf das **×** neben „Bürste“ → die Zeile verschwindet → speichern. In der Schritt-Zeile steht nur noch **„Mit: Soda 2 kg“**, und die Bürste ist von der Packliste weg. Eine Zeile **ohne Namen** wird beim Speichern verworfen, auch wenn eine Menge darinsteht. | |
| 147 | **Ohne Text kein Schritt** | Einen Schritt mit **leerem** Titel anlegen wollen → unten **„Ohne Text kein Schritt“**, nichts wird angelegt. | |
| 148 | **Die vier Arbeiten** | Abschnitt **Arbeiten (4)** in dieser Reihenfolge: **Auswinterung / Frühjahrsdurchsicht**, **Alte Waben austauschen**, **Schiede setzen**, **Honigraum aufsetzen**. Im laufenden Gang hat jede einen **Pfeil**; im Vorlauf steht nur ihr Zeitraum („März – Mai“) und **kein Pfeil** — antippen tut dort nichts, weil der Stand des neuen Durchgangs noch nicht existiert. | |
| 149 | **Eine Aufgabe aufmachen** | **„Auswinterung“** antippen: Es müssen **alle sieben Völker mit ihrem Stand** dastehen, dazu die **Packliste** dieser einen Arbeit (Stockmeißel, Smoker, Futterteig 1 kg je Volk, Ersatzwaben 2 Stk je Volk) und **„Das fehlt im Lager“** mit dem Weg dorthin. | |
| 150 | **Schiede sind ein eigener Schritt** | **„Schiede setzen“** antippen (März–Mai): **„Den Sitz auf die Volksstärke einengen: Schiede neben die besetzten Waben, Leerwaben heraus.“**, Material **Schiede 2 Stk je Volk** und **Stockmeißel**. Beim **Wabentausch** stehen die Schiede **nicht** im Material — sonst wären sie doppelt gezählt. | |
| 151 | **Jede Arbeit hat ihre eigene Liste** | In **„Auswinterung“** den **Stockmeißel** abhaken → zurück in den Gang: Dort ist der Stockmeißel **nicht** abgehakt. Zwei Listen, zwei Haken — wer nur eine Arbeit angeht, packt nicht den ganzen Gang. Wieder in die Auswinterung: Der Haken steht noch. | |
| ★ 152 | **Die Packliste drucken** | Im Gang oben rechts das **Druckersymbol** → der Android-Druck-Dialog geht auf. „Als PDF speichern“ wählen und das Blatt ansehen: oben **PACKLISTE**, darunter **Frühjahrsvorbereitung** und die Zeile **„Durchgang 〈Jahr〉 · für N offene Arbeiten · Erledigtes ist nicht dabei“**, rechts **Gedruckt am 〈heute〉** und dein Betriebsname. Darunter eine Tabelle mit vier Spalten: leeres **Kästchen**, **Posten**, **Menge**, **Im Lager**. Wo du in der App abgehakt hast, steht ein **X**. Danach **Eigene Schritte** mit denselben Kästchen, und wenn etwas fehlt, **„Das reicht nicht:“** mit den Fehlmengen. Unten **Seite 1 von 1**. Das Blatt ist **hoch**, nicht quer, und die Zeilen sind hoch genug zum Ankreuzen mit dem Kugelschreiber. | |
| ★ 153 | **Auch eine einzelne Arbeit druckt** | In **„Schiede setzen“** oben rechts drucken → dasselbe Blatt, aber mit **Schiede setzen** als Überschrift und **„Durchgang 〈Jahr〉 · für N offene Völker von 7“**. Ohne Abschnitt „Eigene Schritte“ — die hängen am Gang und nicht an der einzelnen Arbeit. | |
| 154 | **Noch offen je Volk** | Bei allen Völkern der Auswinterung abhaken, zurück in den Gang: Der Balken rückt, und es erscheint **„Noch offen je Volk“** — je Volk eine Zeile mit Name, darunter die restlichen Arbeiten mit **„ · “** verbunden (z.B. **„Alte Waben austauschen · Schiede setzen · Honigraum aufsetzen“**), rechts die Anzahl. **Wer am meisten vor sich hat, steht oben**; bei gleichem Stand nach Name. Im Vorlauf gibt es diesen Abschnitt **nicht**. | |
| 155 | **Erledigtes fällt aus der Packliste** | Beim **Wabentausch** alle Völker abhaken → in der Packliste sind die **Mittelwände weg**. Der **Stockmeißel bleibt** — die Schiede brauchen ihn noch. | |
| 156 | **Der Gang ist durch** | Alles abhaken → oben grün **„abgeschlossen“**, der Balken voll, die Packliste sagt **„Nichts mehr offen – es muss nichts mit.“**, unten steht **„Bei allen Völkern ist alles erledigt“**. In der Saisonliste rutscht die Karte **unter** die offenen. | |

### Die Arbeit am Volk eintragen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| ★ 157 | **Durchsicht eintragen** | An „1 WS Zuhause“ → Maßnahme → Art **„Durchsicht“** → Brutwaben `4`, besetzte Waben `7`, Sanftmut `4`, Königin gesehen ✓, Schwarmzellen aus, Foto anhängen, Notiz → speichern. Im Verlauf muss die Zeile mit allen Zahlen dastehen. | |
| ★ 1571 | **Die Bilder an der Maßnahme groß ansehen** | Gehört zu Nr. 157. Häng an dieselbe Durchsicht ein **zweites** Foto an, dann stehen zwei Daumennägel von 88 × 88 Punkten nebeneinander. Tipp den **zweiten** an: Das Bild geht **bildschirmfüllend** auf, und oben steht **„Bild 2 von 2“** — nicht „Bild 1 von 2“, also nicht wieder das erste. Mit zwei Fingern **aufziehen**, nach rechts **wischen** → das erste kommt und die Überschrift springt auf **„Bild 1 von 2“**. Das **Kreuz** oben links → du bist wieder im Bogen, beide Daumennägel stehen noch da. Jetzt das kleine **Kreuz auf dem Bild** antippen (oben rechts in der Ecke des Daumennagels): Es nimmt das Bild **weg** und macht es **nicht** groß auf — sonst käme man an das Wegnehmen nicht mehr heran. | |
| ★ 158 | **Diktieren** | Bei derselben Maßnahme unter **Notiz** der Knopf mit Mikrofon und dem Wort **Diktieren**. Antippen → Androids Spracheingabe-Fenster, oben steht **„Beobachtungen zur Maßnahme“**. Sagen: „Zwei Waben Brut, Königin gesehen“ → das Fenster geht zu, der Satz steht im Feld. | |
| ★ 159 | **Diktat ersetzt nichts** | **Noch einmal** diktieren: „Keine Schwarmzellen“ → der zweite Satz kommt **hinten dazu**, der erste bleibt: „Zwei Waben Brut, Königin gesehen. Keine Schwarmzellen“. Auch erst Getipptes bleibt stehen, wenn du danach diktierst. | |
| ★ 160 | **Abbrechen ist kein Fehler** | **Diktieren** antippen und das Fenster mit Zurück **abbrechen** → das Feld bleibt genau wie es war, und es kommt **keine** Meldung. | |
| ★ 161 | **Ohne Netz** | Flugmodus an, dann diktieren. Mit dem geladenen deutschen Sprachpaket (Android → Einstellungen → System → Sprachen und Eingabe → Spracheingabe → **Deutsch herunterladen**) geht es **ohne Netz**. Geht es nicht, sagt das Fenster es selbst — **schreib mir, was dastand**. Steht gar kein Knopf da, hat das Handy keine Spracheingabe: dann ist kein Knopf richtig, nicht ein Knopf, der nichts tut. | |
| ★ 162 | **Der Knopf steht an zehn Feldern** | Prüf ihn noch an einem zweiten: Volk bearbeiten → **Notizen / Auffälligkeiten** (im Fenster steht „Notiz zum Volk“). Die übrigen acht: Eimer anlegen und Eimer öffnen → Notiz · Ort → Notiz · Lagerposten → Notiz · Lagerposten → Schaden melden → „Was ist kaputt?“ · Bestellung → Notiz · Einkauf → Notiz · Rechnung → Zusatzinformationen. | |
| 163 | **Wabentausch mit Lagerabgang** | Maßnahme → Art **„Wabenerneuerung“** → speichern: Die App muss fragen, ob sie **Mittelwände** abbuchen soll. Ja → im Lager müssen sie fehlen. | |
| 164 | **Wabentausch und Schiede getrennt halten** | Eine **frei eingetragene** Wabenmaßnahme hakt Wabentausch *und* Schiede ab — beides ist Arbeit an den Waben, und ohne Zuordnung kann die App sie nicht trennen. Trag die beiden **aus der Saison-Ansicht heraus** ein, dann bleiben sie getrennt. Prüf beides einmal. | |
| 165 | **Maßnahmen am Volk sind deine Liste** | Mehr → Verzeichnisse → **„Maßnahmen am Volk“**: umbenennen, umsortieren, Farbe, eigener Eintrag, ausblenden, **auf Werk zurücksetzen**. Blende eine Art aus → am Maßnahmen-Bildschirm ist der Chip weg. | |

### Honig zukaufen und Material bestellen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 166 | **Die Lieferung** | Mehr → Lager → oben der Lastwagen → neue Lieferung. Oben im **Kopf** das Feld **„Wohin geliefert“** mit dem Satz „Ein Ort für die ganze Lieferung – Posten wie Eimer.“ → **Keller Regal**. Zwischen „Beleg“ und „Posten“ die Karte **„Honig zugekauft“** mit dem Satz „Aus jeder Zeile werden Eimer im Honiglager, jeder mit eigenem Code. Imker und Kaufdatum kommen von oben.“ | |
| ★ 167 | **Honig mit Beleg eintragen** | Lieferant `Imkerei Degen`, Datum heute, Betrag brutto `340`, 7 %, **Beleg fotografieren** → **„Honig zugekauft“**: Sorte **Sommerblüte**, Eimer `4`, kg je Eimer `24,8`, Preis je Eimer `85`. Unter der Zeile erscheint **„4 Eimer, zusammen 99,2 kg · 340,00 €“**. | |
| ★ 1671 | **Den Beleg groß ansehen** | Gehört zu Nr. 167, geht aber erst, wenn der Beleg fotografiert ist. Im Bogen der Lieferung steht der Beleg 160 Punkte hoch — **tipp ihn an**: Er geht bildschirmfüllend auf, oben steht **„Beleg“**, und mit zwei Fingern lässt er sich **aufziehen**, bis du die Zeilen auf dem Lieferschein lesen kannst. **Kreuz** → zurück im Bogen. Darunter stehen weiterhin **„Anderes Foto“** und der Knopf zum Wegnehmen; beide müssen noch tun, was sie sagen. | |
| 168 | **Die Zeilensumme zählt den Honig mit** | Unten bei den Posten steht **„Zeilen 340,00 € · Rechnung 340,00 €“**. Trag noch einen Lagerposten mit Preis dazu — die Zeilensumme muss um dessen Betrag wachsen. **Kein Gleichzwang:** der Unterschied darf stehenbleiben (Versand, Rabatt). | |
| 169 | **Speichern macht Eimer** | Speichern → Mehr → Honiglager: **vier** Eimer, Sorte Sommerblüte, jeder **24,8 kg**, jeder mit **eigenem Code**, Herkunft **„Gekauft“**, Imker **Imkerei Degen**, Lagerplatz **Keller Regal**. | |
| 170 | **Der Preis steht je Eimer** | Einen aufmachen: Unter „Honig“ steht **85,00 €** — nicht 340 €. Vier mal 85 ist die Lieferung, 85 ist der Eimer. Der Zustand ist **„Geschleudert“**, also der Anfang der Kette: Was der Kollege schon gemacht hat, weiß die App nicht und rät sie nicht. | |
| 171 | **Die Spur zur Lieferung** | An demselben Eimer, unter den Stammdaten: **„Aus der Lieferung von Imkerei Degen vom …“** mit Lastwagen-Symbol. Antippen → die Lieferung geht auf. Zurück → der Eimer steht wieder da. | |
| 172 | **Die Lieferung zeigt ihre Eimer** | Die Lieferung wieder aufmachen: In der Karte „Honig zugekauft“ steht **„Daraus sind 4 Eimer geworden, 99,2 kg:“**, darunter die vier Codes mit Sorte, Kilo und Preis, und der Satz, dass ein Eimer im Honiglager geändert wird, nicht hier. Die **Eingabezeile ist leer** — sie kommt nicht zurück. | |
| 173 | **Zweimal speichern legt dazu, nicht drüber** | In derselben Lieferung noch eine Honigzeile: **1** Eimer, `25` kg, **ohne Preis** → speichern → wieder aufmachen: Jetzt stehen **fünf** Eimer da, die ersten vier mit **denselben Codes**. (Anders als die Lagerposten, die beim zweiten Speichern ersetzt werden — an einem Eimer hängt der Code auf dem Deckel.) | |
| 174 | **Ohne Preis bleibt ohne Preis** | Der fünfte Eimer steht in der Liste mit **„ohne Preis“**, und im Honiglager steht an ihm **kein** Preis — keine 0,00 €. | |
| 175 | **Eine leere Zeile macht keinen Eimer** | Neue Lieferung → „Honig zugekauft“ → Zeile dazu, aber **Anzahl oder kg leer lassen** → speichern: Es entsteht **kein** Eimer. | |
| 176 | **Honig zukaufen — ohne Beleg** | Für den Honig, zu dem es keine Rechnung gibt: Mehr → Honiglager → Eimer anlegen → Herkunft **„Gekauft“**, Imker eintragen, **Gesamtpreis oder €/kg** eintippen — das andere rechnet sich. Dieser Eimer hat **keine** Lieferungs-Zeile; es gibt keinen Beleg, und die App erfindet keinen. | |
| 177 | **Der Beleg geht, der Honig bleibt** | Eine Lieferung mit Honig **löschen**: Die Frage muss sagen, dass die **zugekauften Eimer im Honiglager bleiben, nur ohne Lieferung dahinter**. Löschen → die Eimer sind **noch da**, die Lieferungs-Zeile an ihnen ist **weg**. | |
| 178 | **Material liefern lassen** | Dieselbe Maske, diesmal nur **Lagerposten**: Rechnungsnummer, 19 %, Haken „bezahlt“ **aus**, zwei Zeilen mit Posten, Menge und Preis → speichern. Liegt die Ware im Lager, am angegebenen **Ort**? Kam die Frage **„Preis im Lager mitziehen?“**, und steht danach der **Netto**-Preis am Posten? | |
| ★ 179 | **Ein Brief** | Reiter Briefe → neuer Brief an den Honiglieferanten: Empfänger, Zusatzzeile, Betreff, Anrede, Text, Gruß, Faltmarken **aus** → speichern → zurück → wieder aufmachen: Text **und** die Faltmarken-Einstellung müssen dastehen. Dann drucken oder als PDF senden. | |
| 1791 | **Ein Betreff aus Leerzeichen** | Gehört zu Nr. 179. Noch einen Brief anlegen, aber als **Betreff nur ein paar Leerzeichen** eintippen → speichern → zurück zur Liste. Die Zeile muss „**(ohne Betreff)**“ heißen. Jetzt an derselben Zeile **Löschen** antippen: In der Rückfrage muss „**„Brief“ wirklich löschen?**“ stehen — mit dem Wort **Brief** zwischen den Anführungszeichen, **nicht** eine leere Stelle. Bis Build 121 stand dort nichts. **Abbrechen** → der Brief bleibt. | |
| 180 | **Eine andere Absenderanschrift** | Mehr → Einstellungen → Firma → **„Absenderanschriften“** → unten rechts **„Absender“** → Name `Hofladen Degen`, Straße `Dorfstraße 4`, PLZ `26197`, Ort `Großenkneten` → speichern. Die Zeile zeigt **„Dorfstraße 4 · 26197 Großenkneten“** und **„auf 0 Belegen“**. | |
| 181 | **Eine halbe Anschrift geht nicht** | Noch einen anlegen, die PLZ **leer** lassen → speichern: Eine Meldung sagt, dass alle vier Felder gebraucht werden. Nichts wird angelegt. | |
| ★ 182 | **Am Brief wählbar** | Im Brief über dem Empfänger der Abschnitt **„Absender“** mit der Auswahl und der Zeile, die zeigt, was gedruckt wird. `Hofladen Degen` wählen → speichern → PDF: dieselbe Anschrift oben. | |

## April / Mai — Honigraum, Drohnenrahmen, Blühkalender

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 183 | **Honigraum aufsetzen** | Im Frühjahrsgang → **„Honigraum aufsetzen“**: Die Beschreibung endet mit **„Dabei kommt der Drohnenrahmen in den Brutraum – beides in einem Griff, sonst muss man das Volk zweimal öffnen.“** Im Material **Honigraum-Zarge, Absperrgitter, 10 Rähmchen und 1 Drohnenrahmen je Volk**. Dann je Volk eine Maßnahme eintragen. | |
| 184 | **Drohnenrahmen ausschneiden** | Ab **Mai** steht in der Saison-Liste **„Drohnenrahmen ausschneiden“** (Mai–Juli) — **nicht** „Drohnenrahmen geben“. Antippen: **„Den verdeckelten Baurahmen alle drei Wochen ausschneiden – sonst schlüpfen die Milben wieder aus.“**, Material **Stockmeißel** und **Eimer für Drohnenbrut**. Das Einsetzen gehört zum Honigraum, das Ausschneiden ist die Arbeit, die sich wiederholt. | |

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
| 185 | **Der Kalender ist leer** | Mehr → Abschnitt **Blühkalender** → **Blühkalender öffnen**: „Noch keine Pflanze. Leg eine an – dann steht sie hier mit ihrem Balken im Jahr.“ Darüber die Karte **„Heute, 〈Datum〉“** mit „Nach deinen Einträgen blüht heute nichts.“ Keine mitgelieferte Pflanze, kein Raps, keine Linde. | |
| 186 | **Eine Pflanze aufnehmen** | Unten rechts **+ Pflanze** → ein Blatt „Pflanze aufnehmen“: Feld **Trachtpflanze** (Auswahlliste, noch leer — keine Vorschläge), Feld **Stand (darf leer bleiben)**, zwei Knöpfe **blüht ab …** / **blüht bis …**, Notizfeld mit **Diktieren**. | |
| 187 | **Raps am Hausstand** | Trachtpflanze **Raps** · Stand **Zuhause** · **blüht ab …** → ein Datumswähler mit der Überschrift **„Erster Blühtag – das Jahr zählt nicht“** → **28. April**. Der Knopf heißt danach **28. April**. Dann **blüht bis …** → **20. Mai** → **Speichern**. | |
| 188 | **Die Zeile im Kalender** | Links **Raps** und darunter der Stand, in der Mitte ein **Balken** über das Jahr (Monatsbuchstaben J F M A M J J A S O N D darüber), rechts z.B. **„blüht in 137 Tagen“**. Eine **weiße Linie** im Balken steht auf heute. | |
| 189 | **Die Pflanzenseite** | Die Zeile antippen: **Raps**, darunter **„28. April bis 20. Mai“** und die Herkunft **„von dir eingetragen“**. Darunter die Knöpfe **Zeitraum** und **Gesehen**, der Abschnitt **Beobachtungen** („Noch keine…“) und unten **Pflanze aus dem Kalender nehmen**. | |
| 190 | **Eine Beobachtung schlägt den Eintrag** | **Gesehen** → Chip **blüht an** bleibt gewählt → **1. Mai dieses Jahres** → Speichern. Zurück im Kalender: die Raps-Zeile beginnt jetzt am **1. Mai** statt am 28. April — der Balken ist nach rechts gerutscht. Auf der Pflanzenseite: **„1. Mai bis 20. Mai“**, Herkunft **„beobachtet, Eintrag als Grundlage“**, darunter **„Beginn aus 1 Beobachtung“** und in der Liste **„blüht an am 1.5.〈Jahr〉 · Zuhause“**. Das **Ende** kommt weiter aus deinem Eintrag — nur den Beginn hast du gesehen. | |
| 191 | **Ab zwei wird gemittelt** | **Gesehen** noch einmal, **blüht an**, **11. Mai** → der Beginn steht nun auf **6. Mai**, dem Mittel. Auf der Pflanzenseite: **„Beginn aus 2 Beobachtungen, 10 Tage Streuung“**. | |
| 192 | **Auch das Ende** | **Gesehen**, Art **verblüht**, **22. Mai** → jetzt sind beide Tage beobachtet: **„6. Mai bis 22. Mai“**, und darunter stehen Beginn *und* Ende mit ihren Zahlen. | |
| 193 | **Was noch nicht war, hast du nicht gesehen** | Im Datumswähler bei **Gesehen** nach vorn blättern: Tage **nach heute** lassen sich nicht wählen. | |
| 194 | **Zu weit auseinander wird nicht gemittelt** | **Gesehen**, **blüht an**, ein Datum **im Oktober** → der Kalender rechnet den Beginn **nicht** mehr: **„Beobachtungen liegen zu weit auseinander — es gilt dein eingetragener Zeitraum“**, und die Zeile beginnt wieder am 28. April. Eine Blüte dauert keine fünf Monate. Die Oktober-Zeile über das **×** löschen, dann stimmt es wieder. | |
| 195 | **Ein Winterblüher** | **+ Pflanze** → **Haselnuss**, Stand **leer**, ab **20. Dezember**, bis **20. Februar** → der Balken ist in **zwei Stücken**: rechts bis zum Jahresende, links vom Jahresanfang. Links steht nur **Haselnuss**, ohne Stand. | |
| 196 | **Ohne Stand gilt überall** | **+ Pflanze** → **Linde**, Stand **leer**, ab **20. Juni**, bis **10. Juli**. Ihr Zeitraum zählt an **jedem** Stand, an dem du für die Linde nichts eigenes eingetragen hast — die Linde für jeden Stand neu einzutragen ist nicht nötig. | |
| ★ 197 | **Die Stand-Chips** | Über der Heute-Karte eine Chip-Leiste: **alle Stände**, Zuhause, Heidkamp, Erlenbruch, Moorrand, Garten. Sie **bricht um** und wird nicht seitwärts geschoben — bei großer Schrift siehst du alle Chips. | |
| 198 | **Der Chip filtert richtig** | Chip **Heidkamp** antippen → die Liste zeigt Haselnuss und Linde (die für alle gelten), aber **Raps nicht** — den hast du nur für Zuhause eingetragen. | |
| 199 | **Der eigene Eintrag gilt** | **Linde** antippen → **Zeitraum** → Stand auf **Heidkamp** stellen, ab **25. Juni**, bis **15. Juli** → Speichern. Jetzt gibt es die Linde **zweimal**: allgemein (20.6.–10.7.) und für Heidkamp (25.6.–15.7.). Beim Chip „Heidkamp“ steht sie **einmal** da, mit **25. Juni**. | |
| 200 | **Kein zweiter Zeitraum fürs selbe Paar** | Dieselbe Heidkamp-Linde → **Zeitraum** → Stand wieder **leer** machen → Speichern. Es bleibt **eine** Linde ohne Stand übrig, mit **25. Juni**. Zwei Zeiträume für dasselbe Paar gäbe es nicht — welcher dann gälte, wäre Zufall. | |
| 201 | **Was heute blüht** | Eine Pflanze so anlegen, dass sie **heute** blüht (ab gestern, bis in zwei Wochen) → die Heute-Karte ist **grün umrandet** und nennt die Pflanze mit **„blüht seit 1 Tag“**. Die Zeile in der Liste hat einen **grünen** Pflanzennamen. | |
| 202 | **Im Saisonplan** | Saison-Liste öffnen: Unter der Aufgabe, bei der noch Völker offen sind, eine **grüne Zeile mit Blüten-Symbol**: **„Zuhause: 〈Pflanze〉 blüht seit 1 Tag“**. Blüht nichts oder steht für den Stand nichts im Kalender, ist dort **keine** Zeile — kein Satz „nichts blüht“. | |
| 203 | **Am Stand nachsehen** | Mehr → Bienenstände → **Zuhause** → die Karte **„Blüht hier gerade“**: Was an **diesem** Stand gerade blüht. Am **Erlenbruch**, wo du nichts eingetragen hast, steht es leer da — keine mitgelieferte Blütezeit. | |
| 204 | **Die Pflanzenliste** | Mehr → **Auswahllisten anpassen** → neue Liste **Trachtpflanze** mit deinen Pflanzen. Benenn **Raps** in **Winterraps** um: der Kalender zeigt danach Winterraps, Zeitraum und Beobachtungen hängen weiter dran. | |
| 205 | **Gebrauchte Namen gehen nicht weg** | In derselben Liste **Winterraps löschen** versuchen → es wird **abgelehnt**, mit der Zahl: solange eine Blütezeit oder eine Beobachtung darauf steht, geht der Name nicht weg. | |
| 206 | **Eine Pflanze herausnehmen** | Eine Pflanze antippen → **Pflanze aus dem Kalender nehmen** → eine Rückfrage, die die Zahl nennt: „Der Zeitraum und **2 Beobachtungen** gehen mit. Das lässt sich nicht zurücknehmen.“ Nach **Löschen** ist sie weg — samt Beobachtungen, nicht nur der Zeitraum. | |
| 207 | **Material kommt vor der Ernte** | Mehr → Lager → Lieferung eintragen (wie Nr. 178), diesmal 500-g-Gläser und Kartons. Prüf, dass der Bestand am **Ort** ankommt, den du angibst, und dass die Gläser danach am Start-Bildschirm nicht mehr unter „Unter Mindestbestand“ stehen. | |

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
| 208 | **Schwarmkontrolle** | Saison-Liste → **„Schwarmkontrolle“** (alle 7–9 Tage): Packliste mit Ablegerkasten. Dann an „1 WS Zuhause“ eine Maßnahme → Art **„Schwarmkontrolle“** → **Schwarmzellen ✓** → speichern. Im Verlauf steht „Schwarmzellen“. Mach das an drei Völkern — die brauchst du gleich als Spender. | |
| 209 | **Der Dialog** | Volk aufmachen → Abstammung → **„Ableger bilden“**: Der Dialog hat **vier Teile** untereinander — **Art** (Chips), **Aus diesem Volk** (das Volk mit einem Feld „Waben“), **Wohin er kommt** (Standort, Aufstellungsort, darunter „Er bekommt Nummer N – die nächste freie an diesem Platz.“) und das **Datum**. | |
| 210 | **Die acht Arten** | Unter „Art“ stehen acht Chips in dieser Reihenfolge: **Brutableger, Sammelbrutableger, Fegling (Kunstschwarm), Flugling, Brutling, Schröpfableger, Zwischenableger, Begattungskästchen**. | |
| 211 | **Art abwählen geht** | Einen Chip antippen → markiert. Nochmal antippen → wieder frei. Es muss **keine** Art gewählt werden. | |
| 212 | **Ohne Art bilden** | Keinen Chip wählen, 3 Waben, **Bilden** → am Spendervolk steht die Maßnahme „Ableger gebildet“ mit „3 Waben abgegeben“, und **keine Art** daneben. Es wird keine erfunden. Diesen Ableger danach wieder löschen. | |
| 213 | **① Brutableger aus einem Volk** | An „1 WS Zuhause“ → **„Ableger bilden“** → Chip **Brutableger**, Waben `3`, Standort **Erlenbruch** → der Satz darunter nennt die nächste freie Nummer **dort** (`1`) → **Bilden**. Die App springt in den neuen Ableger. | |
| 214 | **Der Ableger kam richtig an** | Im neu geöffneten Volk: Art **„Ableger“**, Standort **Erlenbruch**, Nummer `1`, und unter Abstammung **„Brutableger vom 〈Datum〉“** mit **„1 WS Zuhause · 3 Waben“** und Pfeil nach oben. Königin-Jahrgang und Herkunft müssen **leer** sein — die der Mutter zu übernehmen wäre geraten. | |
| 215 | **Die Schwächung steht am Spendervolk** | Zurück zu „1 WS Zuhause“ → Verlauf: Maßnahme **„Ableger gebildet“** mit **„Brutableger · 3 Waben abgegeben“** und der Notiz mit dem Namen des Ablegers. Am **Ableger** steht diese Zeile *nicht* im Verlauf — die Waben sind beim Spender weg, nicht beim Ableger da; dort stehen sie unter **Abstammung**. | |
| 216 | **Daraus gebildet** | „1 WS Zuhause“ → Abstammung: unter **„Daraus gebildet:“** steht der Ableger mit Pfeil nach unten und seiner Art. Antippen → der Ableger geht auf. Im Ableger die Zeile mit dem Spender antippen → das Volk geht auf. | |
| 217 | **② Ableger mit nur einer Wabe** | An „1 WS Heidkamp“ → **„Ableger bilden“** → Art **Brutableger**, Waben `1`, Standort **Erlenbruch** → Nummer `2` → Bilden. Am Spender steht **„1 Wabe abgegeben“** (Einzahl, nicht „1 Waben“), am Ableger **„· 1 Wabe“**. | |
| 218 | **③ Sammelbrutableger aus mehreren Völkern** | An „2 WS Zuhause“ → **„Ableger bilden“** → Art **Sammelbrutableger** → **„Volk dazu“** → die Liste der anderen **aktiven** Völker (abgegebene und eingegangene nicht) → **„3 WS Zuhause“** wählen. Es steht als zweite Zeile da, mit eigenem Waben-Feld, und die Überschrift heißt jetzt **„Aus diesen 2 Völkern“**. | |
| 219 | **Dasselbe Volk nicht zweimal** | Nochmal „Volk dazu“ → das eben gewählte darf **nicht** mehr in der Liste stehen. | |
| 220 | **Das erste Volk bleibt** | In der ersten Zeile (das Volk, an dem du den Knopf gedrückt hast) gibt es **kein ×** zum Herausnehmen. In den weiteren schon — eines herausnehmen, die Überschrift zählt zurück. Danach wieder dazunehmen. | |
| 221 | **Je Volk seine Waben** | Bei „2 WS Zuhause“ `2`, bei „3 WS Zuhause“ `2` → Standort **Erlenbruch** → Nummer `3` → **Bilden**. Im Verlauf von **beiden** Spendern steht **„Sammelbrutableger · 2 Waben abgegeben“**. Nicht 4 bei einem und nichts beim anderen. | |
| 222 | **Beide zeigen auf denselben Ableger** | Die Notiz beider Maßnahmen nennt **denselben** Ablegernamen. | |
| 223 | **Die Herkunftskarte** | Den Ableger aufmachen → Abstammung: oben **„Sammelbrutableger vom 〈Datum〉“**, darunter **„aus 2 Völkern:“** und zwei Zeilen — je Spender eine, mit Pfeil nach oben und **„· 2 Waben“**. Beide Zeilen führen beim Antippen zu ihrem Volk. | |
| 224 | **Das Muttervolk fürs Abstammungsfeld** | Beim Ableger aus zwei Völkern steht unter „Gebildet aus“ das **erste** Volk (das, von dem aus du gebildet hast). Der Dialog sagt das vorher: „Für die Abstammung gilt das erste Volk als Muttervolk.“ | |
| 225 | **④ Fegling (Kunstschwarm)** | An „1 WS Zuhause“ → **„Ableger bilden“** → Art **Fegling (Kunstschwarm)** → Wabenfeld **leer** lassen (beim Fegling gehen keine Waben mit, nur Bienen) → Standort **Zuhause**, Reihe 1 → der Satz nennt die nächste freie Nummer `4` → Bilden. Am Ableger steht nur der Volksname **ohne „· 0 Waben“**, und am Spender steht in der Maßnahme **keine Wabenzahl**. | |
| 226 | **Anderer Aufstellungsort** | Noch einen Ableger bilden, diesmal unter **Aufstellungsort** „Reihe 2“ eintragen → der Satz darunter ändert sich auf die nächste freie Nummer **dort** (also `1`) — die Nummer zählt je Stand **und** Aufstellungsort. Danach wieder abbrechen oder löschen. | |
| 227 | **Stand leer lassen** | Standort und Aufstellungsort im Dialog **leeren** → der Satz nennt die nächste freie Nummer der Völker **ohne Ort** → Bilden → der Ableger steht ohne Stand da. Kein erfundener Stand. Danach löschen. | |
| 228 | **Kein Kreis** | Im **Ableger** unter „Gebildet aus“ steht das Spendervolk (richtig), der Ableger selbst nicht. In **„1 WS Zuhause“** darf der **Ableger nicht** zur Auswahl stehen — sonst wären beide gegenseitig ihre Mutter. Bilde einen Ableger **vom Ableger** und prüf, dass auch dieser Enkel dort nicht auftaucht. Danach löschen. | |
| 229 | **Zurück auf „nicht von hier“** | Im Ableger „Gebildet aus“ auf **„nicht von hier“** stellen → speichern → wieder aufmachen: Die Abstammungszeile ist weg. Danach wieder zurückstellen. | |
| 230 | **Das Verzeichnis der Arten** | Mehr → **Verzeichnisse** → **„Ablegerarten“**: alle acht stehen da, lassen sich umbenennen, umsortieren und ausblenden, und du kannst eigene anlegen („Ableger mit Weiselzelle“). Blende **Zwischenableger** aus → beim Bilden ist der Chip weg. | |
| 231 | **Eigene Art durchprüfen** | Eine eigene Art anlegen → beim Bilden wählen → am Spendervolk steht dein Name in der Maßnahmenzeile und am Ableger in der Überschrift. | |
| 232 | **Umbenennen bricht nichts** | Eine Art, die schon an einer Maßnahme hängt, umbenennen → in der alten Maßnahme steht danach der **neue** Name. Kein nackter Schlüssel wie „brutableger“. | |
| 233 | **Art nachtragen im Verlauf** | Eine Maßnahme „Ableger gebildet“ im Verlauf antippen → Abschnitt **„Ableger“** mit denselben Art-Chips und dem Feld „Waben aus dem Muttervolk“. Eine Art wählen → speichern → wieder aufmachen: sie steht noch da. Bei jeder **anderen** Maßnahmenart darf dieser Abschnitt **nicht** da sein. | |
| 234 | **Bearbeiten verliert die Herkunft nicht** | Am Spendervolk die Maßnahme öffnen, nur die **Notiz** ändern → speichern → am Ableger unter Abstammung muss die Zeile dieses Spendervolks **noch da** sein. | |
| 235 | **Auf andere Art umstellen löst die Verbindung** | Dieselbe Maßnahme auf Art **„Durchsicht“** umstellen → speichern → am Ableger ist diese Spenderzeile weg, und das ist richtig: Es ist keine Ablegerbildung mehr. Danach zurückstellen. | |
| 236 | **Ableger löschen** | **Nicht an den Betriebsvölkern prüfen:** Leg zwei Wegwerf-Völker an, bilde daraus einen Ableger und lösch **ihn** → die Maßnahmen an **beiden** Spendervölkern bleiben stehen, mit ihren Wabenzahlen. Die Waben sind ja wirklich hinausgegangen. | |
| 237 | **Muttervolk löschen nimmt den Ableger nicht mit** | Mit denselben Wegwerf-Völkern: noch einen Ableger bilden, dann das **Spendervolk** löschen → der Ableger steht **noch da**, mit derselben Nummer und demselben Stand, nur ohne Abstammung. Ein Ableger ist ein Volk, das am Stand steht. Danach die Wegwerf-Völker alle löschen. | |
| 238 | **Am Stand zählen** | Mehr → Bienenstände → **Erlenbruch** → **Am Stand**: drei Ableger mit den Nummern 1, 2, 3, keine Lücke. Am **Moorrand** stehen jetzt der gekaufte Ableger und — nach Nr. 250 — der Schwarm. | |

### Königinnen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 239 | **Die acht Schritte** | An einem Ableger → Maßnahme → Art **„Königin“** → Abschnitt **„Was ist passiert“** mit acht Chips: Zelle gegeben, geschlüpft, zugesetzt, begattet, gezeichnet, weiselrichtig gesehen, umgeweiselt, weisellos. Einen antippen → er färbt sich. **Nochmal antippen → die Wahl ist wieder weg.** Bei jeder anderen Maßnahmenart darf der Abschnitt **nicht** da sein. | |
| 240 | **Jahrgang und Herkunft nur beim Zusetzen** | Bei **„zugesetzt“** und **„umgeweiselt“** erscheinen darunter die Felder **Jahrgang** und **Herkunft**. Bei „begattet“, „gezeichnet“ oder „geschlüpft“ dürfen sie **nicht** erscheinen — da sitzt dieselbe Königin schon im Volk. | |
| 241 | **Der ganze Weg am Ableger** | An „1 Erlenbruch“ die Schritte der Reihe nach als **je eine Maßnahme „Königin“** eintragen, mit Datum ein paar Tage auseinander: **Zelle gegeben** → **geschlüpft** → **begattet** → **gezeichnet** → **weiselrichtig gesehen**. Danach im Verlauf: Alle fünf stehen untereinander, jede mit ihrem Schritt im Text, die neueste oben. So liest du am Stand ab, wie weit sie ist. | |
| 242 | **Die Rückfrage nach dem Speichern** | An einem Wirtschaftsvolk mit Königin „Jahrgang 2025“ → Maßnahme „Königin“ → **„zugesetzt“** → Jahrgang `2026`, Herkunft „Eigenzucht“ → **Speichern**: Es muss fragen **„Königin am Volk nachziehen?“** — mit dem, was heute dasteht, und dem, was neu dastehen soll. | |
| 243 | **„Nein, so lassen“ lässt es so** | Dieselbe Rückfrage mit **„Nein, so lassen“** beenden → am Volk steht weiter **Jahrgang 2025**. Die Maßnahme bleibt trotzdem gespeichert. | |
| 244 | **„Nachziehen“ zieht nach** | Noch eine Maßnahme, diesmal **„Nachziehen“** → Meldung „✓ Königin am Volk nachgezogen“ → am Volk steht **Jahrgang 2026 · Eigenzucht**. | |
| 245 | **Keine Frage ohne Anlass** | Maßnahme „Königin“ → **„begattet“** → speichern: **keine** Rückfrage. Ebenso wenn du bei „zugesetzt“ Jahrgang und Herkunft leer lässt, und ebenso, wenn genau das schon am Volk steht. | |
| 246 | **Eine alte Maßnahme ändern fragt nicht** | Die Maßnahme aus Nr. 244 wieder aufmachen, Notiz ändern, speichern → **keine** Rückfrage. Wer eine alte Maßnahme berichtigt, will nicht die heutige Königin überschreiben. | |
| 247 | **Umweiseln am MiniPlus** | Am MiniPlus 1 eine Maßnahme „Königin“ → **zugesetzt** mit Jahrgang und Herkunft → nachziehen lassen. An einem Wirtschaftsvolk eine → **umgeweiselt** mit neuem Jahrgang → nachziehen lassen. Beide Male steht danach am Volk die **neue** Königin. | |
| 248 | **Weisellos** | An einem Volk Maßnahme „Königin“ → **weisellos** → speichern: keine Rückfrage, und am Volk ändert sich die Königin **nicht**. Im Verlauf steht „weisellos“ — das ist die Angabe, mit der du wiederkommst. | |
| 249 | **Die Schritte sind deine Liste** | Mehr → Verzeichnisse → **„Schritte an der Königin“**: alle acht stehen da, lassen sich umbenennen, umsortieren, ausblenden, und du kannst eigene anlegen. Blende „Zelle gegeben“ aus → am Maßnahmen-Bildschirm ist der Chip weg. **Aber:** Jahrgang und Herkunft zieht die App nur bei „zugesetzt“ und „umgeweiselt“ nach, nicht bei einem selbst angelegten Schritt — das hängt daran, was der Schritt bedeutet, nicht wie er heißt. | |

### Ein Schwarm

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 250 | **Einen fremden Schwarm einlogieren** | Völker → Neues Volk → Art **„Schwarm“**, Standort **Moorrand**, Nummer `2`, Abstammung auf **„nicht von hier“** lassen — ein eingefangener Schwarm vom Nachbarn. | |
| 251 | **Ein eigener Schwarm** | Noch einen Schwarm anlegen, diesmal unter Abstammung **„1 WS Zuhause“** eintragen → am Muttervolk muss er unter **„Daraus gebildet“** stehen, und dort steht jetzt **„Daraus gebildet (3):“**. Danach wieder löschen — einen Schwarm hattest du dieses Jahr nur einen. | |
| 252 | **Die Völkerliste zählt** | Völker → Chip **aktiv**: Es müssen jetzt **zwölf** dastehen (7 gekaufte + 4 Ableger + 1 Schwarm). Am Start-Bildschirm zählt die Karte oben sie nach Art — prüf, dass die Ableger unter **„Ableger“** stehen und der Schwarm unter **„Schwarm“**. | |

### Was ist zu tun

Der Start-Bildschirm hat unter „Jetzt im Bienenjahr“ einen zweiten
Abschnitt: **Was ist zu tun**. Dort stehen **einzelne Völker**, an denen
etwas hängt — oben die Arbeit mit Takt, dann die fehlenden Einträge. Die
Liste ist **gerechnet**, nichts davon ist gespeichert: Sobald du einträgst,
ist die Zeile von selbst weg.

**Prüfst du außerhalb von Mai bis Juli**, steht die überfällige
Schwarmkontrolle (die ersten drei Zeilen) **nicht** da — nach der
Schwarmzeit ist sie nicht überfällig, sondern vorbei. Die übrigen Zeilen
kannst du jederzeit prüfen.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 253 | **Eine überfällige Schwarmkontrolle** | An „1 WS Zuhause“ eine Maßnahme **„Schwarmkontrolle“** mit Datum **vor 12 Tagen** eintragen → Start-Bildschirm → Abschnitt **„Was ist zu tun“** mit der Zeile **„1 WS Zuhause · Schwarmkontrolle“** und darunter **„zuletzt vor 12 Tagen – Takt 9 Tage“**. Antippen führt zum Volk. | |
| 254 | **Am achten Tag noch nicht** | Dieselbe Maßnahme auf **vor 8 Tagen** umdatieren → die Zeile ist **weg**. Der Takt ist **neun** Tage („alle 7–9 Tage“ — es gilt das obere Ende), und acht sind noch keine neun. Auf **vor 9 Tagen** → sie ist wieder da. | |
| 255 | **Wer noch gar nichts gemacht hat, steht oben** | An einem Volk, an dem **noch keine** Schwarmkontrolle steht, darf unter „Was ist zu tun“ **nichts** stehen. Es steht stattdessen unter **„Jetzt im Bienenjahr“** bei „Schwarmkontrolle“ als **offen** — zweimal wäre es zweimal dieselbe Arbeit. | |
| 256 | **Ein Ableger ohne Königin-Eintrag** | Der **gekaufte Ableger** am Moorrand (Nr. 61, Jahrgang leer gelassen) steht unter „Was ist zu tun“ mit **„Königin eintragen“** und **„Ableger seit N Tagen, noch kein Eintrag zur Königin“**. Trag am Volk einen **Jahrgang** ein → die Zeile ist weg. Jahrgang wieder löschen, dafür eine Maßnahme **„Königin“** eintragen → auch dann ist sie weg. Beides zählt als Eintrag. | |
| 257 | **Ein frischer Ableger nicht** | Die Ableger, die du **in diesem Monat** gebildet hast, stehen **nicht** da, auch ohne Königin. Vor dem Schlüpfen gibt es nichts einzutragen. Erst ab dem **nächsten Monat** erscheinen sie — eine Kalendergrenze, keine erfundene Frist von „nach 21 Tagen“. | |
| 258 | **Ein Volk ohne Durchsicht** | Ab **Mai**: Ein Volk, an dem in **diesem Jahr** keine Maßnahme **„Durchsicht“** steht, erscheint mit **„Durchsicht“** und **„in diesem Jahr noch keine eingetragen“**. Trag eine ein → weg. Trag eine mit Datum aus dem **Vorjahr** ein → sie erscheint wieder: Die Durchsicht vom letzten Jahr ist keine von diesem. | |
| 259 | **Vor Mai steht das nicht da** | Prüfst du im **März oder April**, darf keine Zeile „Durchsicht“ dastehen — bis dahin steht die **Frühjahrsdurchsicht** als Saisonaufgabe oben unter „Jetzt im Bienenjahr“, und das wäre dieselbe Arbeit zweimal. | |
| 260 | **Ein Volk aus diesem Monat nicht** | Ein frisch angelegtes Volk steht **nicht** unter „Durchsicht“, auch nicht im Juni. Wer vorgestern ein Volk eingetragen hat, braucht keine App, die ihm eine fehlende Durchsicht vorhält. | |
| 261 | **Höchstens acht, dann eine Zahl** | Sind es mehr als **acht** Posten (bei zwölf Völkern ohne Durchsicht leicht zu erreichen), stehen acht da und darunter **„und N weitere – in der Völkerliste nachsehen“**. Sind es keine, ist der Abschnitt **gar nicht da** — keine leere Überschrift. | |
| 262 | **Abgegebene Völker nicht** | Setz ein Volk auf **„abgegeben“** → alle seine Zeilen unter „Was ist zu tun“ sind weg. Es steht nicht mehr am Stand, also ist dort nichts zu tun. Danach wieder aktiv setzen. | |

## Juni — Die Frühtracht ernten

Die erste von zwei Ernten. Sorte: **Rapshonig**. Die zweite kommt im August
mit der Sommertracht — daran prüfst du dann, ob die Auswertung die beiden
Sorten auseinanderhält.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 263 | **Der Gang „Abräumen und behandeln“** | Saison-Liste ab Juni: **„Abräumen und behandeln“** (Honigernte + Sommerbehandlung). Vor Juni ist er nicht zu finden — das ist richtig, nicht kaputt. | |
| 264 | **Ernte eintragen** | Am Volk → Maßnahme → Art **„Honigernte“** → Menge `18`, Einheit kg → speichern. Die App muss fragen, ob sie den Honig **gleich als Eimer anlegen** soll. Ja. | |
| 265 | **Der Eimer** | Im angelegten Eimer: Die App hat den **Code** vergeben (z. B. `RA-001`) — der wird auf den Deckel geschrieben. Sorte **Rapshonig**, Einwaage oder Gebinde, Wassergehalt, Zustand prüfen und ergänzen. | |
| 266 | **Lagerplatz = Ort + Platznummer** | Am Eimer → Lagerplatz → Ort **„Keller Regal“** aus der Auswahl, Platznummer `1` → oben muss **„Keller Regal · 1“** stehen. Scanner und Ort-Blatt müssen den Eimer unter **beidem** finden. | |
| ★ 267 | **Code lesen statt tippen** | Honiglager → Code eingeben: alle Wege einmal — **tippen**, **aus dem Kamerabild lesen** (die App erkennt die Handschrift auf dem Deckel), **abfotografieren**. | |
| ★ 268 | **Etiketten drucken** | Honiglager → Etiketten drucken: zehn auf einen Bogen, Code groß im Klartext. | |
| 269 | **Zustand abhaken** | Am Eimer: geschleudert → Melitherm durch → Wärmeschrank ein → aus → zurück in die Kette. Jeder Haken muss sich **zurücknehmen** lassen. Im Verlauf steht jeder Schritt mit Datum. | |
| ★ 2691 | **Das Etikett am Eimer groß ansehen** | Am Eimer → Abschnitt **„Foto vom Etikett“** → **„Etikett fotografieren“**, ein Glas mit Etikett ablichten. Danach steht das Bild 160 Punkte hoch da und darunter rechts der Knopf **„Anderes Foto“**. **Tipp das Bild an:** Es geht bildschirmfüllend auf, oben steht **„Etikett“**, und aufziehen muss gehen, bis du Sorte und Füllmenge auf dem Etikett lesen kannst. **Das war bis zu diesem Build anders:** Antippen nahm die Kamera auf, und es gab keinen Weg, das Bild groß zu sehen. Darum jetzt beides prüfen — **Kreuz** → zurück am Eimer, dann **„Anderes Foto“** → die Kamerafrage kommt, und ein neues Bild ersetzt das alte. | |
| 270 | **Die Zustände sind deine Liste** | Mehr → Verzeichnisse → **Zustände** und **Honigsorten**: umbenennen, umsortieren, Farbe, eigener Eintrag, ausblenden, **auf Werk zurücksetzen**. | |
| ★ 271 | **Der Stecker am Wärmeschrank** | Mehr → Stecker am Wärmeschrank: Adresse und Konto eintragen, **Verbindung prüfen**. Das Passwort wird **nicht** auf dem Handy gespeichert — prüf, dass nach dem Verlassen des Bildschirms nichts davon dasteht. Ohne Stecker kommt **keine** Meldung; andere Meldungen gibt es in der App nur noch für Zahlungen. | |
| ★ 272 | **Wärmeschrank** | Am Aufkleber „Wärmeschrank“: **Eimer hineinstellen** → steht nur einer frei, ist er schon angehakt und seine Stundenzahl steht im Feld (beim ersten Mal 48 h, danach 24 h — oder was du unter Nr. 278 eingestellt hast). Trag unter **Maßnahmen zwischendurch** eine ein („Eimer drehen“, nach 6 h) → sie steht mit Weckersymbol in der Liste und lässt sich mit dem × wieder wegnehmen. **Hineinstellen** → die Karte zeigt die Restzeit, der Eimer steht jetzt am Ort „Wärmeschrank“. Dann **Start-Bildschirm**: Zeile „Wärmeschrank: 1 Eimer drin, um 14:30 durch“, antippen führt ins Honiglager. | |
| ★ 273 | **Maßnahmen im Schrank** | Am Eimer im Schrank: „drehen“ oder „tauschen“ nach x Stunden, y-mal. Die Erinnerung läuft über den Stecker. | |
| ★ 274 | **Melitherm** | Einen kandierten Eimer markieren → Melitherm → Takt in Minuten und wie oft → starten. Der Takt **erinnert nur**, er hält den Lauf nicht an. Lauf einmal abbrechen und einmal durchlaufen lassen. | |
| ★ 275 | **Leerer Eimer steht nicht im Schrank** | Einen Eimer im Schrank ganz abfüllen oder leer buchen → die Zeile am Start-Bildschirm ist weg, im Verlauf steht „aus dem Wärmeschrank · Eimer ist leer“, und es kommt **keine** Meldung mehr. | |
| ★ 276 | **Zwei Kanäle** | Android → Einstellungen → Apps → BeeBrain → Benachrichtigungen: Es gibt **zwei** Kanäle, **„Wärmeschrank“** und **„Zahlungen“**. Du kannst den einen abschalten und den anderen behalten. | |
| 277 | **Abfüllen** | Am Eimer → Abfüllen: Entnahme buchen → die **Gläser gehen ins Lager**, das **Leergut geht ab** (dafür braucht der Posten das Füllgewicht aus Nr. 43). Dann die Abfüllung **rückgängig** machen und prüfen, dass beide Buchungen weg sind. | |
| 278 | **Wann ein Eimer leer ist** | Mehr → Einstellungen → **Wann ein Eimer leer ist** (Tara in Gramm) und **Wärmeschrank** (Stunden erstes Mal, Stunden danach, ab wann „zu lange drin“). Ändern und am Eimer nachsehen, ob es greift. | |
| 279 | **Leere Eimer sind ausgeblendet** | Honiglager: Ein leer gebuchter Eimer darf nicht in der Liste stehen, bis du leere Eimer einschaltest. Der Satz über der Liste muss sagen, dass welche ausgeblendet sind — **und wie viele**. | |

## Juli / August — Behandeln, Sommertracht, verkaufen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 280 | **Varroabehandlung** | Saison-Liste → **„Varroabehandlung (Sommer)“** → Packliste (Ameisensäure 200 ml je Volk, Schwammtuch, Schutzbrille, Bodenschieber). Dann am Volk Maßnahme → Art **„Varroabehandlung“** → Mittel „Ameisensäure 60 %“, Menge `200`, Einheit ml → speichern → die App muss fragen, ob sie das Mittel **abbuchen** soll. | |
| 281 | **Die zweite Ernte** | Am Volk → Maßnahme → **„Honigernte“** → Menge `12` kg → Eimer anlegen lassen → Sorte **Sommerblüte** (nicht Raps). Jetzt liegen zwei Sorten im Keller, und Nr. 409 prüft, ob die Auswertung sie trennt. | |
| ★ 2801 | **Die Lupe aufmachen** | Mehr → ganz nach unten → **Werkzeug** → **Lupe**. Das Kamerabild steht groß da. Unten eine Leiste mit einem **Zoom-Schieber** (links ein kleines, rechts ein großes Lupenzeichen, rechts daneben die Zahl, etwa **1.0×**) und zwei Knöpfen: **„Fokus halten“** und **„Einfrieren“**. Meldet dein Handy keinen Zoombereich, steht statt des Schiebers der Satz **„Dieses Gerät meldet keinen Zoombereich.“** — dann ist das richtig so und kein Fehler. Den Schieber aufziehen: Die Zahl läuft mit, und das Bild zieht näher heran. Mitten ins Bild tippen: Oben erscheint kurz **„Scharf gestellt“**. **„Fokus halten“** antippen → der Knopf heißt jetzt **„Fokus frei“**, oben steht **„Fokus festgehalten“**, und das Bild pumpt nicht mehr. **„Einfrieren“** antippen → der Knopf heißt **„Weiter“**, oben steht **„Bild steht still“**, das Bild steht. Nochmal → es läuft wieder. | |
| ★ 2802 | **Die Linsen durchprobieren** | **Bei dir entfällt das:** Dein Handy meldet der App nur **eine** Rückkamera, also steht über dem Bild gar keine Linsenreihe. Zu prüfen ist nur, **dass** dort keine Reihe steht — dann hak die Zeile ab. Taucht bei dir doch eine auf, schreib mir, was auf den Knöpfen steht. | |
| ★ 28021 | **Die beiden Knöpfe unter der Lupe sind zu treffen** | Mehr → Werkzeug → **Lupe**. Ganz unten stehen **„Fokus halten“** und **„Einfrieren“**. **Drücke beide.** Sie müssen **reagieren**, nicht nur dastehen: „Einfrieren“ hält das Bild an und heißt danach **„Weiter“**, „Fokus halten“ bekommt ein **geschlossenes Schloss**. Zwischen den Knöpfen und den Systemknöpfen muss ein **schmaler schwarzer Streifen** stehen, und das Bild darüber darf **nicht kleiner** geworden sein. Hast du **Gestensteuerung** (ein Strich statt drei Knöpfe), gilt dasselbe: nicht unter dem Strich. | |
| ★ 2803 | **Das Licht bleibt an** | Oben rechts in der Leiste das **Taschenlampen-Zeichen** antippen: Die Lampe geht an und **bleibt an** — kein Blitz, der einmal aufleuchtet. Das Zeichen ist jetzt die eingeschaltete Lampe. Mit brennender Lampe auf eine **andere Linse** umschalten: Die Lampe muss **weiterbrennen**, nicht ausgehen (dafür wird die Kamera im Hintergrund neu aufgebaut — es kann einen Augenblick flackern, aber am Ende brennt sie). Nochmal antippen → aus. Hat deine gewählte Linse gar keine Lampe, **verschwindet das Zeichen** und einmal steht **„Dieses Gerät hat kein Licht“** da — kein toter Knopf. | |
| ★ 2804 | **Die Lupe speichert nichts** | Mit der Lupe etwas ansehen, einfrieren, zumachen. Dann in der **Galerie** deines Handys nachsehen und am zuletzt bearbeiteten Volk unter **Fotos**: Es darf **nirgends** ein Bild aus der Lupe liegen. Sie ist zum Hinsehen da. Was aufs Volk soll, fotografierst du weiter an der **Maßnahme** (Nr. 157). | |

### Verkaufen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 282 | **Ein Angebot** | Reiter Rechng. → Neu → **Angebot** → Kunde, zwei Positionen aus den Artikeln → Vorschau aufziehen → speichern. Steht es unter „Angebote“? Lässt es sich vom Start-Bildschirm aus **in eine Rechnung umwandeln**, und gehen Kunde und Positionen mit? | |
| 283 | **Am Angebot kein Barhaken** | Im Angebot → Reiter „Absender“: Der Schalter **„Bar bezahlt“ darf dort nicht stehen**. Ein Angebot wird nicht bezahlt. | |
| ★ 284 | **Eine Rechnung schreiben** | Reiter Rechng. → Neu → **Rechnung** → Kunde aus dem Adressbuch, zwei Positionen aus den Artikeln → die **Vorschau läuft mit** → aufziehen → speichern. Die App muss fragen, ob sie die **Gläser gleich abbuchen** soll. Dann die **Vorschau aufziehen**: Unten stehen genau **drei** Knöpfe mit Beschriftung — **Speichern**, **Senden**, **Drucken** —, und **jeder ist ganz zu sehen**, keiner am rechten Rand angeschnitten. Alle drei antippen. Oben neben der Rechnungsnummer steht **kein** Knopf mehr außer dem Fehlerbericht; die vier Zeichen (Diskette, Umschlag, Teilen-Pfeil, Drucker) sind dort weg, ebenso die zweite kleine Leiste über den Seiten. **Das war bis zu diesem Build falsch:** „Drucken“ lief 150 Pixel aus dem Bild. Bei der großen Schrift rutschen die drei untereinander — das ist richtig so, solange alle drei lesbar sind. | |
| 285 | **Keine doppelten Firmenfelder** | In derselben Rechnung → Reiter **„Absender“**: Es darf **kein** Eingabefeld für Firmenname, Straße, PLZ, Ort, Steuernummer, IBAN, BIC oder PayPal mehr geben — nur die **Anzeige** der Firmendaten und den Knopf „Firmendaten ändern“. | |
| 286 | **Die Absenderanschrift am Beleg** | Oben die Karte **„So steht es auf dem Beleg“**, darunter die Auswahl **„Von welcher Anschrift“** — vorbelegt mit **„Betriebsanschrift“**, in der Liste auch `Hofladen Degen` aus Nr. 180. Wählen → Reiter **„Design“**: In der Vorschau stehen oben und in der Rücksendezeile **Hofladen Degen, Dorfstraße 4, 26197 Großenkneten**. | |
| 287 | **Konto und Steuernummer bleiben die der Firma** | Dieselbe Vorschau weiter unten: **IBAN, BIC, PayPal und Steuernummer** sind die **des Betriebs**. Geld geht auf dein Konto, auch wenn der Umschlag von anderswo kommt. | |
| ★ 288 | **Im PDF steht es genauso** | Das PDF aufmachen: Kopfzeile, die kleine Zeile über der Empfängeranschrift **und** die Fußzeile zeigen `Hofladen Degen`, die Bankzeile deine IBAN. | |
| ★ 289 | **Die Anschrift übersteht das Speichern** | Dieselbe Rechnung jetzt **speichern** (nicht „Speichern & Senden“) → aus der Liste wieder aufmachen → Reiter **„Absender“**: Die Auswahl steht weiter auf **`Hofladen Degen`**, nicht auf „Betriebsanschrift“. Das PDF zeigt sie auch noch. **Das war bis zu diesem Build falsch:** Wer bloß gespeichert hat, bekam den Beleg hinterher wieder unter der Betriebsanschrift — ohne dass irgendetwas darauf hinwies. | |
| 290 | **Die Beträge stehen auf Deutsch — in der Vorschau** | Neue Rechnung, Schalter oben auf **Brutto**, Kunde und ein Posten: Menge `2`, Preis `5,50`, 7 %. Reiter **„Design“**, in die Vorschau sehen: Dort muss **`5,50 €`** und **`11,00 €`** stehen — **Komma, nicht Punkt**, und zwei Stellen hinter dem Komma. Kein `5.5 €`, kein `11.0 €`. | |
| ★ 291 | **Und im PDF genauso, bis über tausend** | Die Menge auf `200` stellen → speichern → PDF aufmachen. In der Zeile und unter **Gesamtbetrag** steht **`1.100,00 €`**: Punkt als Tausendertrenner, Komma vor den Cent. Kein `1100.0`, kein `1100,00` ohne Punkt. **Das war bis zu diesem Build falsch** — auf dem Beleg, der zum Kunden geht. Schreib mir, wenn irgendwo noch ein Punkt statt eines Kommas steht. | |
| ★ 292 | **Zwei Steuersätze auf einer Rechnung** | Neue Rechnung, Schalter oben auf **Netto**, zwei Posten: `10 × 7,00` mit **7 %** und `2 × 12,50` mit **19 %** → speichern. Unten im Editor und im PDF stehen drei Summenzeilen und der Gesamtbetrag: **95,00 €** netto (im Editor heißt die Zeile „Netto (eingegeben):“, im PDF schlicht „Netto:“), **MwSt. (7 %) 4,90 €**, **MwSt. (19 %) 4,75 €**, **Gesamtbetrag 104,65 €**. Die 7-%-Zeile steht **über** der 19-%-Zeile. Editor und PDF müssen **dieselben** Zahlen zeigen — stimmen sie nicht überein, schreib mir beide. | |
| ★ 293 | **Krumme Mengen mit Komma** | In derselben Rechnung einen Posten mit Menge `2,5` (etwa Kilogramm Wachs) anlegen. In der Mengenspalte der Vorschau **und** des PDF steht **`2,5`**, nicht `2.5`. Ganze Mengen stehen weiter ohne Nachkomma da: `10`, nicht `10,0`. | |
| 294 | **Eine Zeile ohne Text zieht nichts ab** | In derselben Rechnung eine **dritte Zeile** anlegen und die **Beschreibung leer lassen** (Menge `1`, Preis `1,00`). Speichern → die Frage „ins Lager buchen?“ kommt. In der Liste darf **nur der Posten stehen, dessen Name wirklich auf der Rechnung steht** — die leere Zeile darf keinem Lagerposten zugeordnet sein. Buchen → im Lager darf **kein zweiter Posten** weniger geworden sein. **Das war bis zu diesem Build falsch:** eine Zeile ohne Text fiel dem ersten Lagerposten zu und zog dort ab. | |
| 295 | **Die Zählung stimmt** | Mehr → Einstellungen → Absenderanschriften: Bei `Hofladen Degen` steht jetzt **„auf 2 Belegen“** (eine Rechnung, ein Brief). | |
| ★ 296 | **Löschen nimmt keinen Beleg mit** | `Hofladen Degen` antippen → löschen: Die Frage muss **die 2 Belege nennen** und sagen, dass sie wieder mit der Betriebsanschrift kommen. Löschen → die Rechnung aufmachen: Reiter „Absender“ steht wieder auf **Betriebsanschrift**, und das PDF zeigt den Betrieb. Die Rechnung selbst ist **unverändert** da. | |
| ★ 297 | **Bar bezahlt** | Neue Rechnung, Kunde und ein Posten über `48,00` → Reiter „Absender“ → Schalter **„Bar bezahlt“** an → speichern. In der Liste steht die Rechnung auf **bezahlt**, nicht auf Entwurf. Im PDF rechts oben **„Bezahlt: bar“** statt „Zahlbar bis: …“, und unten statt der Bankverbindung ein Kasten **„Bar bezahlt — Der Betrag ist bar beglichen. Vielen Dank.“** Keine IBAN, kein Zahlungsziel. In der Vorschau (Reiter „Design“) steht unten **„Bar bezahlt. Vielen Dank.“** | |
| 298 | **Zurücknehmen geht in beide Richtungen** | In der Liste die Rechnung auf **„offen“** stellen → wieder aufmachen: Der Schalter **„Bar bezahlt“ ist aus**. Umgekehrt: anmachen und speichern → der Stand springt auf **bezahlt**. | |
| 2981 | **Ein leerer Filter sagt, welcher leer ist** | Reiter Rechng. → in der Filterleiste **„Bezahlt (0)“** antippen, solange keine Rechnung bezahlt ist: Es steht **„Keine Bezahlt-Rechnungen“** — nicht bloß „Keine Treffer“. Dann oben auf **„Angebote“** umschalten: Der Filter springt auf **„Alle“** zurück und die Angebote stehen da. Bliebe „Bezahlt“ stehen, wäre die Liste leer, obwohl Angebote da sind — ein Angebot kennt diesen Stand nicht. | |
| ★ 299 | **Der Barhaken übersteht das Bearbeiten** | Die bar bezahlte Rechnung noch einmal aufmachen, **nichts ändern**, nur **speichern**. In der Liste steht sie weiter auf **bezahlt**, der Schalter ist beim nächsten Aufmachen weiter **an**, und im PDF steht unten weiter der Kasten **„Bar bezahlt“** — **keine** IBAN. **Das war bis zu diesem Build falsch:** Speichern verlor den Haken, der Stand fiel zurück, und auf dem nächsten Ausdruck stand wieder die Bankverbindung, obwohl das Geld längst da war. | |
| 300 | **Ohne Nummer wird nichts gespeichert** | In derselben Rechnung die **Nummer löschen** (Reiter „Rechnung“, oberstes Feld) → speichern: Eine Meldung sagt **„Rechnungsnummer erforderlich“**, und die App springt auf diesen Reiter. In der Liste ist **nichts** verändert. Die Nummer wieder eintippen → speichern geht. (Einen Knopf zum **neu Erzeugen** gibt es an einer schon angelegten Rechnung nicht — die Nummer ist hinausgegangen. **Am neuen Beleg** steht er seit Build 105 als Kreispfeil im Nummernfeld: Nr. 464.) **Das war bis zu diesem Build falsch:** Bei leerem Feld schrieb die App **`RE-2024-001`** auf den Beleg — eine Nummer, die sie sich ausgedacht hat und die zweimal vergeben sein kann. | |
| 301 | **E-Mail beim Kunden** | Neue Rechnung → Reiter „Empfänger“: Unter Ort das Feld **„E-Mail“** mit dem Hinweis, dass die Adresse beim Verschicken im Empfängerfeld steht. Eine Adresse eintragen, speichern. Mehr → Kunden → denselben Kunden aufmachen: Die E-Mail steht da. Und falls dort früher eine **Telefonnummer** stand: Sie muss **noch da** sein. | |
| ★ 302 | **Verschicken geht in die Mail-App** | Die Rechnung in der Liste → **Verschicken**: Die **Mail-App** geht auf, mit der Adresse des Kunden im Empfängerfeld, Betreff und PDF als Anhang. Unten die Meldung **„Als Mail an …“**. | |
| ★ 303 | **Ohne Adresse das Teilen-Blatt** | Eine Rechnung an den Kunden **ohne** E-Mail verschicken: Es kommt das **Teilen-Blatt** und die Meldung **„Zum Teilen gegeben – beim Kunden steht keine E-Mail-Adresse“**. Kein Knopf, der nichts tut. | |
| 304 | **Ohne Firmendaten kein Beleg** | Nur in der Test-App nach einem Alles-Löschen: Rechnung anlegen und speichern wollen, **ohne** Firmendaten → **„Firmendaten fehlen – erst in den Einstellungen anlegen“**. Früher stand dann „Meine Imkerei“ auf dem Beleg. **Mach das nicht jetzt, sondern zusammen mit Nr. 448** — wenn du ohnehin löschst, wirfst du den Durchgang nicht weg. | |
| 305 | **Status weiterschalten** | Rechnungen → Chips alle / Entwurf / versandt / bezahlt. Eine Rechnung von Entwurf bis bezahlt durchschalten — auch vom Start-Bildschirm aus. | |

### Die Schnellrechnung

Am Hoftor steht jemand mit dem Geld in der Hand. **Welche Posten die
üblichen sind, pflegst du nicht** — es wird aus deinen Rechnungen
abgelesen: was du oft verkauft hast, steht vorn, und was **dieser** Kunde
schon gekauft hat, ganz vorn. **Der Preis ist der aus der Artikelliste**;
weicht der zuletzt wirklich verkaufte davon ab, steht er klein darunter.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 306 | **Der Einstieg** | Den **Plus-Knopf** unten antippen → im Blatt steht **„Schnellrechnung“** als **erster** Eintrag, darunter klein „Kunde, die üblichen Posten antippen, fertig“. | |
| 307 | **Kunde zuerst** | Antippen → der Dialog **„Kunde auswählen“** kommt **sofort**. Ganz oben ein **Suchfeld**, darunter **„ZULETZT ABGERECHNET“** mit dem Kunden aus Nr. 284, dann **„ALLE KUNDEN“**. Zwei Buchstaben tippen → nur noch die Treffer, **eine** Liste ohne die Überschriften; das Kreuz rechts leert die Suche. | |
| 308 | **Der Bildschirm** | Einen Kunden wählen → **„Schnellrechnung“**: Oben eine Karte mit dem Namen, darunter **PLZ und Ort**, rechts **„Ändern“**. Darunter **„Die üblichen Posten – 〈Kundenname〉 zuerst“** und der Satz „Antippen legt dazu. Was hier steht, kommt aus den vergangenen Rechnungen und aus der Artikelliste.“ Die verkauften Posten stehen **vor** den nie verkauften. | |
| 309 | **Die Menge je Tipp** | Die Zeile **Karton Honig**: darunter **„60,00 € je Stk · ein Tipp: 12 Stk“**. Bei **Glas 500 g** steht nur **„5,50 € je Stk“** — ein Tipp ist eines, und das muss nicht dastehen. | |
| 310 | **Antippen legt dazu** | **Glas 500 g** antippen → die Zeile wird **grün**, rechts ein **Minus**, die Menge **„1 Stk“** und ein Plus. Unten links **„5,50 €“** und **„1 Posten · Preise brutto“**. Noch zweimal antippen → **„3 Stk“**, unten **„16,50 €“**. Dann **Karton Honig** einmal → **„12 Stk“**, unten **„76,50 €“** und **„2 Posten“**. | |
| 311 | **Minus bis null** | Beim Glas auf **Minus** → „2 Stk“, Summe „71,00 €“. Weiter bis **0**: Menge und Minus sind weg, die Zeile ist **nicht mehr grün**, unten steht wieder **„1 Posten“**. | |
| 312 | **Bar bezahlt** | Haken **„Bar bezahlt“** setzen → darunter „Dann steht die Rechnung gleich auf „bezahlt“ und trägt keine Zahlungsfrist.“ | |
| 313 | **Rechnung anlegen** | **„Rechnung anlegen“** → passt ein Posten zu einem Lagerposten, kommt die gewohnte Frage **„Aus dem Lager abbuchen?“** mit Haken je Zeile. Danach unten **„✓ Rechnung 〈Nummer〉 · 〈Betrag〉“** mit dem Knopf **„Öffnen“**. Du bist wieder, wo du vorher warst. | |
| 314 | **Öffnen** | Auf **„Öffnen“** → der Rechnungs-Editor mit dieser Rechnung: Nummer, heutiges Datum, der Kunde, die Posten mit den Mengen von eben. Der Haken **„bar bezahlt“** ist gesetzt, der Stand ist **bezahlt**. | |
| 315 | **Der Schnellweg lernt mit** | Noch einmal Schnellrechnung, **derselbe** Kunde: Die eben verkauften Posten stehen jetzt **vorn** — ohne dass du etwas gepflegt hast. Beim **anderen** Kunden stehen dessen Posten vorn; hat er noch nichts gekauft, gilt die allgemeine Reihenfolge (häufigster zuerst, bei Gleichstand der jüngste). | |
| 316 | **Der gepflegte Preis gilt** | Artikelliste: **Glas 500 g** auf `6,00` ändern → in der Schnellrechnung steht **„6,00 € je Stk“** und klein darunter in Orange **„zuletzt verkauft zu 5,50 €“**. Gerechnet wird mit **6,00 €** — aber du siehst den Unterschied. | |
| 317 | **Ohne Posten keine Rechnung** | Nichts antippen → **„Rechnung anlegen“** ist **grau** und tut nichts. | |
| 318 | **Kunde wechseln verliert nichts** | Den Kunden über **„Ändern“** wechseln → die gewählten Mengen **bleiben** stehen. Nur die Reihenfolge der Posten richtet sich neu. | |
| 319 | **Das Kundenkürzel in der Nummer** | Mehr → Einstellungen → **Rechnungsnummern** → Format auf `RE-{KUNDE:3}-{JAHR}-{NR:3}` → Schnellrechnung anlegen → die Nummer trägt das Kürzel, z.B. `RE-MEY-2026-001`. Im gewohnten Editor steht dort `XXX`, weil dort die Nummer vor der Kundenwahl entsteht. Danach das Format zurückstellen. | |
| 320 | **Ohne Vergangenheit** | **Auch das gehört zu Nr. 448**, nicht hierher. In einer frisch geleerten Test-App: Statt der Liste steht **„Noch keine üblichen Posten“** mit der Erklärung und dem Knopf **„Zur Artikelliste“**. Der Knopf „Rechnung anlegen“ fehlt, solange es nichts zum Antippen gibt. | |

### Bestellungen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 321 | **Gläser je Karton** | Mehr → Einstellungen → Abschnitt **Bestellungen** → Feld **„Gläser je Karton“**: Es steht `250:20, 500:12, 1000:6` da. Lass es so und speichere. (Tipp einmal Unsinn hinein — der Hinweis darunter muss sagen, was davon gelesen wird.) Dazu das Feld, nach wie vielen Tagen „Rechnung fehlt“ angezeigt wird. | |
| 322 | **Eine Bestellung anlegen** | Mehr → Bestellungen → anlegen: Kunde, Zeilen mit Sorte und Gläsern je Größe (**12 Gläser à 500 g**), Wunschtermin (spätestens), geplanter Liefertermin, Notiz. | |
| 323 | **Versprochen und frei** | Mehr bestellen, als im Lager liegt → am Start-Bildschirm **„Mehr versprochen als da“**, und an der Bestellung die Warnung „Versprochen und frei“. | |
| 324 | **Das Blatt zeigt die Kartons** | Die Bestellung erst auf **„ausgeliefert“** (den Weg gibt es nur an einer gelieferten Bestellung), dann Knopf **„wartet auf Barzahlung“**. Im Blatt steht: „Aus dem Lager gehen 12 Gläser und 1 Karton“, darunter die Glaszeile **und** „500 g · 1 Karton für 12 Gläser“. | |
| 325 | **Aufgerundet, nicht abgeschnitten** | Dieselbe Bestellung auf **13 Gläser** ändern → wieder „wartet auf Barzahlung“: **2 Kartons**. Dreizehn Gläser passen nicht in einen, und ein halb leerer zweiter wird trotzdem vom Stapel genommen. | |
| 326 | **Gebucht wird beides** | Im Blatt **„Ausbuchen und auf Geld warten“** → die Meldung nennt Gläser **und** Kartons. Mehr → Lager: Der Glas-Posten ist um 13 kleiner, der Karton-Posten um 2. | |
| 327 | **Der Zettel bleibt offen** | Bestellliste, Filter **„offen“**: Die Bestellung steht **noch da**, mit der Marke **„wartet auf Bargeld“** und **„Bargeld fehlt – seit heute“**. Sie darf **nicht** unter „erledigt“ stehen. | |
| 328 | **Nicht zweimal drängen** | An derselben Karte: Die Marke **„Rechnung fehlt“** darf **nicht** zusätzlich dastehen, und der Satz „Rechnung fehlt seit …“ auch nicht. Es fehlt Geld, nicht ein Beleg. Am Start-Bildschirm taucht sie ebenfalls nicht unter „Rechnung fehlt“ auf. | |
| 329 | **Zweimal setzen verdoppelt nichts** | Noch einmal „wartet auf Barzahlung“ → ausbuchen: Der Lagerbestand ist **derselbe** wie nach Nr. 326, und der Satz sagt weiter „seit heute“ — er fängt nicht von vorn an. | |
| 330 | **Bar bezahlt** | An der Karte **„bar bezahlt“** → sie geht nach „erledigt“, Marke **„erledigt“**. Im Lager bleiben die Buchungen **stehen** — die Gläser sind weg, das Geld ist jetzt auch da. | |
| 331 | **Zurücknehmen holt beides zurück** | Noch eine Bestellung auf denselben Weg bringen → **„zurücknehmen“**: Die Meldung nennt Gläser **und** Kartons getrennt („12 Gläser und 1 Karton kommen zurück“), nicht eine Zahl daraus. Danach steht die Bestellung wieder ganz offen, und beide Lagerbestände sind wie vorher. | |
| 332 | **Ohne Karton-Posten wird keiner erfunden** | Bestellung über **250-g-Gläser** (dafür gibt es keinen Karton-Posten) → „wartet auf Barzahlung“: Eine Zeile sagt, dass für **250 g** kein Karton gebucht wird, und im Lager bewegt sich kein Karton-Posten. Dasselbe, wenn du in Nr. 321 die Zeile `500:12` löschst. | |
| 333 | **Der andere Weg bucht auch** | An einer weiteren Bestellung **„ohne Rechnung erledigt“** → die Kartons stehen genauso da und werden mitgebucht. Das „nur abhaken, nichts buchen“ darunter bucht weiter nichts. | |
| 334 | **Rechnung aus der Bestellung** | An einer Bestellung → **Rechnung daraus machen**: Kunde und Zeilen gehen mit. **Achtung:** Dieser Weg bucht nur die **Gläser** — die Kartons gehen hier **nicht** mit ab und stehen auch nicht als Posten auf der Rechnung. | |
| 335 | **Den ganzen Stand durchschalten** | An einer Bestellung: geplant → nicht geliefert → ausgeliefert → abgerechnet → erledigt. | |

### Mahnen

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 336 | **Eine überfällige Rechnung bauen** | Rechnung → Datum **drei Wochen zurück**, Zahlungsziel `14` Tage, Kunde **mit** E-Mail, speichern, Stand auf **gestellt**. Dann ist sie 7 Tage überfällig. | |
| 337 | **Rot an der Karte** | Rechnungen, Chip **alle**: eine **rote Zeile** mit Uhr-Symbol **„überfällig seit 7 Tagen · noch nichts verschickt“** mit Pfeil rechts, und unten an der Karte ein Knopf **„Zahlungserinnerung“**. | |
| 338 | **Rot am Start-Bildschirm** | Unter „Rechnungen gestellt“ eine **rote Zeile „Rechnungen überfällig 1“**. Antippen führt in die Rechnungsliste. Steht keine Rechnung überfällig, ist die Zeile **gar nicht da** — keine rote Null. | |
| 339 | **Der Verlauf** | Die rote Zeile antippen → ein Fenster: **„Fällig war sie am 〈Datum〉 – überfällig seit 7 Tagen.“**, darunter **„Noch nichts verschickt.“** und unten **„Zahlungserinnerung steht ab 〈Fälligkeit + 7 Tage〉 an.“** | |
| 340 | **Der Text steht schon da** | Knopf **„Zahlungserinnerung“** → der Text steht da, **mit eingesetzten Werten**: Rechnungsnummer, Rechnungsdatum, Betrag, Fälligkeitstag und `7` als Tageszahl — keine geschweiften Klammern mehr. Darunter die Wahl **„Verschicken“ / „Von Hand“** und ein Feld **„Notiz (kommt nicht mit hinaus)“**. | |
| 3401 | **Ein leerer Mahntext geht nicht hinaus** | Im Mahn-Fenster den ganzen Text **löschen** → der Knopf unten wird **grau**. Nur **Leerzeichen** hineinschreiben → er bleibt grau. Wieder einen Satz tippen → er ist sofort wieder nutzbar. Eine leere Mahnung wäre eine leere Mail. | |
| 341 | **Von Hand vermerken** | Auf **„Von Hand“** stellen → der Satz wechselt zu **„Angerufen, am Stand angesprochen – die Stufe wird nur vermerkt, es geht nichts hinaus.“**, der Knopf heißt **„Vermerken“**. Notiz `am Telefon zugesagt für Freitag` → **Vermerken** → Meldung **„Zahlungserinnerung vermerkt“**. Die rote Zeile heißt jetzt **„… · Zahlungserinnerung verschickt“**, der Knopf unten **„1. Mahnung“**. | |
| 342 | **Im Verlauf** | Die rote Zeile wieder antippen: **„Zahlungserinnerung · 〈heute〉 · von Hand“** und darunter deine Notiz. Unten: **„1. Mahnung steht ab 〈heute + 10 Tage〉 an.“** | |
| 343 | **Zurücknehmen** | Im Verlauf den **Rückgängig-Pfeil** → Rückfrage **„Zahlungserinnerung zurücknehmen“** mit dem Datum und dem Satz, dass eine verschickte Mail dadurch nicht zurückkommt. **Zurücknehmen** → die Karte steht wieder auf **„noch nichts verschickt“**, der Knopf wieder auf „Zahlungserinnerung“. | |
| ★ 344 | **Als Mail verschicken** | Noch einmal **„Zahlungserinnerung“**, diesmal **Verschicken**: Oben **„Als Mail an 〈Adresse〉, die Rechnung im Anhang.“** Antippen → das Mail-Programm öffnet sich, Betreff **„Zahlungserinnerung zur Rechnung 〈Nummer〉“**, dein Text im Rumpf, **die Rechnung als PDF im Anhang**. Zurück in BeeBrain: die Stufe ist vermerkt, im Verlauf steht **„als Mail“**. | |
| ★ 345 | **Ohne Adresse geteilt** | Eine zweite überfällige Rechnung beim Kunden **ohne** E-Mail: Im Mahn-Fenster steht **„Beim Kunden steht keine E-Mail-Adresse – es geht über das Teilen-Blatt, die Rechnung liegt im Anhang.“** Verschicken → das Teilen-Blatt kommt, im Verlauf steht **„geteilt“**. | |
| 346 | **Alle drei Stufen** | Durch **1. Mahnung** und **2. Mahnung** gehen. Nach der 2. Mahnung ist der Knopf **weg**, der Verlauf bleibt. Danach ist in der App Schluss — ein Mahnbescheid ist ein Verfahren, keine Funktion. | |
| 347 | **Bezahlt räumt alles weg** | Die Rechnung auf **bezahlt** schalten → rote Zeile weg, Mahn-Knopf weg, die Zeile am Start-Bildschirm weg oder eins weniger. Zurück auf **gestellt** → alles wieder da, **mit dem Verlauf von vorher**. | |
| 348 | **Die Einstellungen** | Mehr → Einstellungen → Abschnitt **Mahnwesen**: **„Erinnern ab Fälligkeit“ 7 Tage** und **„Abstand zur nächsten Stufe“ 10 Tage**, darunter die drei Texte auf **„Vorgabe“** und die Zeile mit den Platzhaltern. | |
| 349 | **Die Grenzen** | „Erinnern ab Fälligkeit“ → `0` wird angenommen (am Fälligkeitstag selbst), `400` nicht: **„Zwischen 0 und 365 Tage, bitte als ganze Zahl“**. „Abstand zur nächsten Stufe“ → `0` wird **nicht** angenommen: **„Zwischen 1 und 365 Tage…“** — zwei Stufen am selben Tag gibt es nicht. Wieder auf 7 und 10 stellen. | |
| 350 | **Eigener Text** | **„1. Mahnung“** in der Textliste antippen → der Standardtext steht im Feld, darunter die Platzhalter mit Erklärung. Hänge `Viele Grüße, {kunde}` an → speichern: Die Zeile sagt **„eigener Text“**, und beim nächsten Mahnen steht dein Satz da, mit dem Kundennamen eingesetzt. Dann das Feld **ganz leer** machen → **„1. Mahnung: wieder die Vorgabe“**, die Zeile steht wieder auf **„Vorgabe“**. | |

### Das Widget auf dem Startbildschirm

Das Widget liest die Datenbank **nicht** selbst (Android malt es, wenn die
App nicht läuft). Die App legt die Zahlen ab, sobald sich an einer Rechnung
etwas ändert. Darum: **nach dem Aufhängen BeeBrain einmal öffnen.**

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| ★ 351 | **Das Widget finden** | Auf den Startbildschirm lange tippen → **Widgets** → ein Eintrag **BeeBrain** mit **„Offene Rechnungen und Schnellknöpfe für die üblichen Kunden.“** In der Test-App steht er unter **BeeBrain Test** — beide Fassungen haben ihr eigenes. | |
| ★ 352 | **Ohne Zahlen** | Das Widget aufhängen, **ohne** die App vorher zu öffnen → es erscheint mit **„—“** und **„BeeBrain einmal öffnen, dann stehen die Zahlen hier.“** Keine Null, keine erfundene Summe. | |
| ★ 353 | **Mit Zahlen** | BeeBrain öffnen, zurück zum Startbildschirm: **„N offene Rechnungen“** (bei einer: „1 offene Rechnung“), darunter die **Summe** in Euro, darunter **„davon N Entwürfe“** — oder **„Alle gestellt.“** | |
| ★ 354 | **Alles bezahlt** | Alle Rechnungen auf **bezahlt** setzen → **„0 offene Rechnungen“**, Summe **0,00 €**, darunter **„Alles bezahlt.“** Keine Namen mehr. | |
| ★ 355 | **Ohne Zutun wieder da** | Eine Rechnung wieder auf **gestellt** setzen → das Widget zeigt sie **von selbst**: die Zahl steht auf 1, der **Name des Kunden** darunter. Du musst nichts antippen und nichts auffrischen. | |
| ★ 356 | **Drei Namen, der jüngste zuerst** | Drei Rechnungen an **drei verschiedene** Kunden offen lassen → **drei Namen**, der mit der **jüngsten** Rechnung zuerst. Mehr als drei werden nicht gezeigt — die Zahl oben zählt aber alle. Bei **einem** Kunden **zwei** offene Rechnungen: sein Name steht **einmal** da, die Zahl oben zählt **beide**. | |
| 357 | **Unbekannter Kunde** | Eine Rechnung ohne gültigen Kunden ansehen → in der Zeile steht **„Unbekannter Kunde“** — nicht die Kennung und nicht leer. | |
| ★ 358 | **Die Schnellknöpfe** | Unten bis zu vier Knöpfe, je **Kundenname** und darunter z.B. **„12 × Sommerblüte 500 g“**. **Je Kunde höchstens einer** — vier Knöpfe für denselben Kunden wären drei verschenkt. | |
| ★ 359 | **Ein Knopf legt nichts an** | Einen Schnellknopf **antippen** → BeeBrain öffnet die **Schnellrechnung**, der **Kunde steht schon** und beim Posten steht die **Menge** aus dem Knopf. **Es ist noch keine Rechnung angelegt** — in der Rechnungsliste steht nichts Neues, bis du unten anlegst. | |
| ★ 360 | **Der Tipp wird nicht verbraucht** | In der Schnellrechnung **zurück** gehen, ohne anzulegen → nichts ist entstanden. Den Knopf noch einmal antippen → sie geht wieder vorbelegt auf. | |
| ★ 361 | **Wirklich anlegen** | Rechnung aus dem Knopf anlegen, zurück zum Startbildschirm: Steht sie auf „gestellt“, zählt das Widget sie mit und nennt den Kunden. Bar bezahlt → sie zählt **nicht** mit. Eine offene Rechnung **löschen** → das Widget zählt sie **nicht mehr** mit, ohne dass du es anfasst. | |
| ★ 362 | **Die Fläche oben** | Das Widget antippen, aber **nicht** auf einem Knopf → BeeBrain öffnet normal auf dem Start-Bildschirm. Keine Schnellrechnung. | |
| ★ 363 | **Alles ist zu sehen** | Mit drei offenen Rechnungen und vier Knöpfen: In der Größe, in der das Widget gelandet ist, müssen **Zahl, Summe, Entwurfszeile, drei Namen und vier Knöpfe** zu sehen sein. Steht etwas halb da oder fehlt eine Zeile, zieh es an den Rändern **größer** und schreib mir, bei welcher Größe es passte. | |
| ★ 364 | **Neustart** | Handy **neu starten** → das Widget zeigt dieselben Zahlen wie vorher; sie liegen auf dem Gerät, nicht im Arbeitsspeicher. | |
| ★ 365 | **Dieselben Zahlen in der App** | Mehr → **Start-Bildschirm**, Abschnitt **Offene Rechnungen**: Dieselben Zahlen wie im Widget. Weichen sie ab, schreib mir beide. | |

### Die Barkasse

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 366 | **Einnahme eintragen** | Reiter Stats → **Einnahme eintragen**: Betrag, woher (Markt, Hofverkauf, PayPal), Notiz. Trag für **zwei Monate je zwei** Einnahmen ein. | |
| 367 | **Die Monatsübersicht** | Unter „Zusammen“: Die Monatsübersicht zeigt Rechnungen **und** Kasse, und die beiden Monate trennen richtig. | |

## August / September — Einfüttern

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 368 | **Der Gang „Einwintern“** | Saison-Liste ab August: **„Einwintern“** (Einfütterung + Wintervorbereitung) mit seiner Packliste. Vor August ist er nicht zu finden. | |
| 369 | **Einfütterung** | Maßnahme → Art **„Fütterung“** → Menge `15`, Einheit kg → abbuchen lassen. Prüf im Lager, dass der Futtersirup fehlt. | |
| 370 | **Futterausbeute** | Mehr → **Futterausbeute** (unter Zielgewicht): Feld **„Futterausbeute in kg Gewicht je kg Futter“** mit Beispiel `0,75`. Trag `0,5` ein → der Hinweis sagt **„Gelesen wird 0,5 — für 10 kg Gewicht sind das 20 kg Futter.“** Speichern. | |
| 371 | **Die Grenzen** | `2` eintragen → **„Daraus lässt sich keine Ausbeute lesen – erlaubt sind 0,1 bis 1.“** Dasselbe bei Buchstaben. Leeren → **„Leer heißt: Im Futterbedarf steht nur das fehlende Stockgewicht in kg, keine Futtermenge – die wird nicht geraten.“** Danach wieder `0,5`. | |
| 372 | **Futterbedarf** | Mehr → Lager → oben das **Rechner-Symbol** (oder Mehr → **„Futter und Einkauf“**) → zwei Reiter: **„Futterbedarf“** und **„Einkaufsliste“**. Im Futterbedarf oben drei Zahlen: **Völker**, **brauchen Futter**, **am Ziel**; darunter **„Es fehlen 〈x〉 kg Gewicht“** und in Pfirsich **„Dafür etwa 〈doppelt so viel〉 kg Futter“**. | |
| 373 | **Ohne Ausbeute keine Kilo-Zahl** | Die Futterausbeute noch einmal leeren → statt der Futtermenge steht ein grauer Kasten: **„Wieviel Futter das ist, steht erst da, wenn in den Einstellungen unter „Futterausbeute“ eingetragen ist, wieviel Gewicht ein Kilo deines Futters bringt.“** Keine erfundene Kilo-Zahl. Danach wieder `0,5`. | |
| 374 | **Die Völkerliste** | Nach **Stand** gruppiert, je Stand „Zusammen 〈x〉 kg“. Je Volk der Name, **„Zuletzt 〈x〉 kg am 〈Datum〉 · Ziel 〈y〉 kg · 〈z〉 kg fehlen“** und rechts die fehlenden Kilo. Völker **ohne Stand** stehen **am Ende** unter „Ohne Stand“. | |
| 375 | **Füttern ändert die Zahl nicht** | Am Volk nach der Wiegung füttern (Maßnahme „Fütterung“, `10` kg) und zurück → an der Volkszeile eine **grüne** Zeile **„seit dem Wiegen 10 kg gegeben“**. Die fehlenden Kilo bleiben **unverändert** — ein Kilo Sirup ist kein Kilo Stockgewicht, das sagt nur die Waage. Nach dem Füttern also noch einmal wiegen. | |
| 376 | **Ohne Zahl** | Ganz unten der Abschnitt **„Ohne Zahl (n)“** mit dem Grund: **„noch nicht gewogen“** bzw. **„kein Zielgewicht“** — bei beidem mit „ · “ verbunden. Antippen führt ans Volk; zurück sind die Zahlen **neu gerechnet**. | |

## Oktober / November — Wintervorbereitung und Inventur

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 3761 | **Ist nichts gewogen, steht es da** | Gehört zu Nr. 372. Leg einen **neuen Stand** mit **zwei Völkern** an und **wieg keins davon** (Zielgewicht muss gesetzt sein, Nr. 52). Im Futterbedarf muss oben in der Karte der grüne Satz **„Noch keine Zahl – es ist nichts gewogen.“** stehen — und **nicht** „Alle Völker sind am Ziel.“. Bis Build 120 stand dort **gar nichts**, und eine leere Karte sieht aus wie „nichts zu tun“. Wieg dann **eins** der beiden: Der Satz verschwindet, die Völkerzeile und der Abschnitt „Ohne Zahl (1)“ stehen da. | |
| 377 | **Wintervorbereitung** | Saison-Liste → **„Wintervorbereitung“** → Packliste (Mäusegitter, Spanngurt je Volk) → je Volk eine Maßnahme „Sonstiges“ mit Notiz. | |
| 378 | **Wiegen** | Am Volk → Maßnahme → Art **„Wiegen“** → Gewicht eintragen. Mach das an allen Völkern, **eines absichtlich ohne**. | |
| 379 | **Stockgewicht in der Auswertung** | Reiter Stats → **Stockgewicht**: je Volk am Jahresende, wer **am Ziel** ist und wer **darunter** (Ziel aus Nr. 52), und welche Völker **nicht gewogen** wurden — das Volk aus Nr. 378 muss dort stehen. | |
| 380 | **Ein Volk geht ein** | Setz das MiniPlus 2 auf **„eingegangen“** und eines der Wirtschaftsvölker auf **„abgegeben“**. Völker → Chip **aktiv**: jetzt **zehn**. Chip **alle**: weiterhin **zwölf**. Die beiden stehen unter ihren eigenen Chips. | |
| 381 | **Abgegebene zählen nicht mit** | Im Futterbedarf und in der Packliste des nächsten Gangs tauchen die beiden **nicht** mehr auf. Beim **Ableger bilden** stehen sie **nicht** in der Liste „Volk dazu“. | |
| 382 | **Am Bienenstand nachsehen** | Mehr → **Bienenstände** → **Zuhause** → **Am Stand**: Adresse und Koordinaten (mit „In der Karte öffnen“ und „Kopieren“), wem das Land gehört, die Absprache, die Notiz, was hier gerade blüht, und wer hier steht — je Aufstellungsort mit den Nummern, den **Lücken** dazwischen und doppelten Nummern in **rot**. | |
| 383 | **Ein Volk umsetzen** | Ein Volk vom **Heidkamp** nach **Zuhause / Reihe 1** umsetzen (Volk → Standort ändern → speichern): Sein **Name** ändert sich sofort (aus „1 WS Heidkamp“ wird „1 WS Zuhause“). Die **Nummer bleibt** die alte — ist sie dort schon vergeben, steht sie **rot**; umnummerieren musst du von Hand. **Setz es danach zurück zum Heidkamp** — Nr. 384 braucht dort ein Volk. | |
| 384 | **Einen Stand löschen, auf dem Völker stehen** | Mehr → Bienenstände → **Heidkamp** löschen, solange noch ein Volk darauf steht → **geht nicht**, mit dem Satz, dass noch etwas darauf steht. Kein Volk verliert seinen Stand. | |
| 385 | **Erst leer, dann weg** | Die Völker wegnehmen (umsetzen oder abgeben), dann löschen → jetzt geht es, und der Name ist auch aus der Auswahl verschwunden. **Leg den Heidkamp danach wieder an** — Jahr 2 braucht ihn. | |
| 386 | **Reparaturbedürftig** | Mehr → Lager → Posten **„Beuten“** öffnen → Abschnitt **„Reparaturbedürftig“** unter den Orten, darin **„Alles in Ordnung.“** und ein Knopf **„Schaden melden“**. | |
| 387 | **Schaden melden** | **„Schaden melden“** → ein Fenster: Menge (steht auf `1`), **„Was ist kaputt?“** mit blassem Beispiel „Boden morsch“, **„Wo?“** (nur wenn der Posten Orte hat) und Notiz. Menge `3`, „Boden morsch“, Ort wählen, melden → oben rot **„3 Stk nicht einsatzbereit — 7 Stk nutzbar“**, darunter **„3 Stk · Boden morsch“** mit **„Heute gemeldet“** und dem Ort, dazu ein Haken- und ein Papierkorb-Symbol. | |
| 388 | **Mehr als da ist** | `20` melden wollen → rot am Mengenfeld **„Mehr als da ist: Bestand 10 Stk, davon schon 3 Stk gemeldet.“** Und „Was ist kaputt?“ leer lassen → rot **„Was ist kaputt?“** — ohne Schaden geht keine Meldung durch. | |
| 389 | **In der Liste** | Zurück ins Lager: An der Zeile „Beuten“ eine **rote Zeile „3 Stk in Reparatur · 7 Stk nutzbar“**. Oben in der Filterleiste ein roter Chip **„Reparatur (1)“** — antippen → nur Posten mit offenen Schäden; noch einmal → alle wieder da. | |
| 390 | **Der Mindestbestand rechnet mit dem Nutzbaren** | Der Mindestbestand war `8`, nutzbar sind `7` → der Posten steht **unter Mindestbestand** (rot, „es fehlen 1 Stk“), obwohl 10 im Regal liegen. Genau so soll es sein: 3 davon sind kaputt. | |
| 391 | **Geflickt bucht nichts** | Am Posten den **Haken** am Schaden antippen → Fenster „Erledigt“: **„Was ist mit 3 Stk „Boden morsch“ passiert?“** mit **„Ausgemustert“** (rot) und **„Geflickt“** (grün). **„Geflickt“** → „✓ Als geflickt abgehakt“, der Abschnitt zeigt wieder „Alles in Ordnung.“ und darunter **„1 Schaden erledigt“**. Der **Bestand bleibt 10**. | |
| 392 | **Ausgemustert bucht ab** | Noch einen Schaden melden (`2`, „Deckel verzogen“) und diesmal **„Ausgemustert“** → „✓ Ausgemustert und abgebucht“. Der **Bestand sinkt auf 8**, und in den Buchungen steht ein Abgang mit Grund **Schwund** und der Notiz **„Ausgemustert: Deckel verzogen“**. | |
| 393 | **Der Papierkorb ist nicht der Haken** | Einen Schaden melden und den **Papierkorb** antippen → **„Die Meldung verschwindet ganz — für ein geflicktes Teil ist der Haken richtig, nicht das Löschen.“** Nach dem Löschen ist die Zeile weg und der Bestand **unverändert**. | |
| 394 | **Ein Termin beim Melden** | Am Posten „Beuten“ noch einmal **„Schaden melden“** (`3`, „Boden morsch“): Im Fenster steht unter „Wo?“ die Zeile **„Bis wann? (darf leer bleiben)“** mit Kalender-Symbol. Antippen → Kalender **„Bis wann soll es repariert sein?“**. **Gestern lässt sich nicht wählen** — eine Meldung für gestern käme nie. Wähl **übermorgen** → die Zeile heißt jetzt **„Bis 〈Datum〉“** und darunter steht **„Morgens um 8 Uhr kommt eine Meldung“**, rechts ein ×. Melden → unten **„✓ Schaden gemeldet · Meldung am 〈Datum〉“**. | |
| 395 | **Der Termin steht am Schaden** | Am Schaden steht unter „Heute gemeldet“ eine Zeile **„Termin 〈Datum〉“** in **Pfirsich** mit einem ×. Rechts am Schaden ein **Kalender-Symbol** (pfirsichfarben, solange ein Termin steht) — antippen → derselbe Kalender, diesmal mit dem gesetzten Tag. Stell ihn auf **morgen** → **„✓ Termin 〈Datum〉 · Meldung morgens um 8“**. An einem Schaden **ohne** Termin ist das Symbol **grau** und heißt „Termin setzen“. | |
| ★ 396 | **Die Meldung kommt wirklich** | Der Termin steht auf morgen. Stell am Handy Datum und Uhrzeit auf **morgen, 7:58 Uhr** (Android → Einstellungen → System → Datum und Uhrzeit, „Automatisch“ aus) und leg es weg. Um 8 muss die Meldung kommen: **„Beuten: Reparatur fällig“**, darunter **„3 Stk: Boden morsch · 〈Ort〉“**. Sie nennt **kein** „heute“ — sie kann sich verspäten, das Datum stimmt immer. Danach Datum zurückstellen. | |
| ★ 397 | **Ein eigener Meldekanal** | Android → Einstellungen → Apps → **BeeBrain** → Benachrichtigungen: Es gibt einen Kanal **„Reparaturen“** mit dem Satz **„Meldet am Termin, den du für eine Reparatur gesetzt hast.“** — getrennt von „Wärmeschrank“, „Zahlungen“ und „Saisonarbeiten“. Du kannst ihn einzeln stummschalten, ohne die Wärmeschrank-Meldungen zu verlieren. | |
| 398 | **Ein verstrichener Termin** | Setz den Termin wieder auf **morgen** und stell das Handy-Datum **vier Tage vor**. Am Schaden steht die Zeile jetzt **rot**: **„Termin seit 3 Tagen verstrichen“**. Und oben im **Lager** (Mehr → Lager), in der Karte mit den Kennzahlen, eine rote Zeile mit Kalender-Symbol: **„1 Reparaturtermin verstrichen – seit 3 Tagen“**. Bei mehreren heißt es **„2 Reparaturtermine verstrichen – der älteste seit 3 Tagen“**. Datum zurückstellen. | |
| ★ 399 | **Termin weg, Meldung weg** | Am Schaden das **×** neben der Termin-Zeile → **„✓ Termin weg“**, die Zeile ist verschwunden, das Kalender-Symbol wieder grau. Im Lager ist die rote Zeile weg. Und: Der **Schaden bleibt stehen** — weggenommen wurde nur der Termin. Dasselbe gilt fürs **Abhaken**: Setz noch einmal einen Termin und hak den Schaden als **geflickt** ab → die Termin-Zeile geht mit, und am Termintag kommt **keine** Meldung mehr. | |
| 400 | **Der Lagerwert zählt nur das Einsatzbereite** | Trag am Posten „Beuten“ **deinen** Preis je Stück ein (Posten bearbeiten → Preis je Einheit) und melde `3` von 10 als kaputt. Mehr → Lager, oben in der Karte: **Lagerwert = Preis × 7**, nicht × 10. Darunter der Satz **„Der Lagerwert zählt nur, was einsatzbereit ist. Dazu liegen 〈Betrag〉 kaputt – zum vollen Preis, denn was das Flicken wieder wert macht, weiß niemand.“** Der Betrag daneben ist **Preis × 3** — zusammen ergibt es wieder den ganzen Bestand. Hak den Schaden ab → der Lagerwert steht wieder auf Preis × 10 und der Satz ist weg. | |
| 401 | **Inventur** | Mehr → Lager → an einem Posten **Inventur**: gezählten Bestand eintragen → die App bucht die **Differenz**. Die Buchung muss sich zurücknehmen lassen. | |
| 402 | **Buchungsgründe** | Mehr → Verzeichnisse → **Buchungsgründe**: umbenennen, umsortieren, eigener Eintrag, ausblenden, auf Werk zurücksetzen. | |
| 403 | **Umlagern — zwei Buchungen, eine Menge** | Am **500-g-Glas-Posten** aus Nr. 43 (Mehr → Lager → Posten antippen) steht unter „Orte“ eine Zeile je Ort mit der Menge daneben. Schreib dir den **Gesamtbestand** oben auf. Am Ort „Keller Regal“ rechts das **⋮** → **Umlagern** → Menge `20` → **Wohin: 〈ein anderer Ort〉** → **Umlagern**. Danach: im Keller **20 weniger**, am Ziel **20 mehr**, und der **Gesamtbestand ist unverändert** — umlagern verschiebt, es schafft nichts. Unten in der Buchungsliste stehen dafür **zwei** Zeilen mit Grund **Umlagerung**: `−20` mit „umgelagert nach 〈Ziel〉“ und `+20` mit „umgelagert aus Keller Regal“. Lösch **eine** davon → **beide** gehen zusammen weg, und der Bestand steht wieder wie vorher. Ein Posten darf an **mehreren** Orten liegen. | |
| ★ 404 | **Am Ort nachsehen** | Mehr → Orte → „Keller Regal“ → **Am Ort**: welche Eimer hier stehen, welches Material hier liegt, welche Völker hier sind — alles gerechnet aus den Buchungen. Mit Etikett zum Drucken. | |
| 405 | **Handlung ausführen** | Mehr → **Buchungsregeln** ansehen: welche Posten abgehen, welche entstehen, Menge je Stück, je Glasgröße getrennt. Dann Mehr → **Handlung ausführen** → Wachs einschmelzen oder Kerzen ziehen: Stückzahl, Größe, Sorte → gebucht wird, was die Regel vorgibt. Nach der Größe wird **nur dann gefragt**, wenn eine Regel-Zeile eine verlangt. Fehlt zu einer Zeile der Posten, steht sie **rot** da mit einem Knopf **„anlegen“**; ist keine einzige Zeile buchbar, erscheint beim Buchen die rote Meldung **„Keine Zeile lässt sich buchen – es fehlen die Posten“**, und gebucht wird **nichts**. Passen zu einer Zeile **mehrere** Posten, stehen sie als Knöpfe darunter — die App rät nicht. | |
| 4051 | **Eine eigene Glasgröße dazunehmen** | Mehr → **Buchungsregeln**, ganz unten **„Für eine Größe getrennt festlegen“** → ins Feld **„andere Größe…“** `80 g` eintippen → **Übernehmen**. Es kommt eine Karte **„80 g-Gläser“** dazu. Die Einheit darfst du mitschreiben; **Übernehmen bleibt grau**, solange nichts Gültiges dasteht — auch bei einer Zahl über **25 000** oder unter **10** — dieselben Grenzen, die im Dialog darunter stehen. Schalt jetzt auf eine andere Handlung und wieder zurück: die Karte ist **wieder weg**, weil keine Zeile darin steht. Das ist Absicht — eine leere Karte merkt sich die App nicht. | |
| 4052 | **Beim Abfüllen stehen die üblichen Größen von selbst da** | Dieselbe Seite, Handlung **Abfüllen**: unter **„Gilt für jede Größe“** stehen Karten für **250 g**, **500 g** und **1000 g**, auch wenn für keine davon eine eigene Zeile eingetragen ist. Das ist **Absicht**: Beim Abfüllen rechnet die App mit Glasgrößen, also bietet sie die üblichen an. Folge davon — und darum such nicht danach: der Knopf **„Für eine Größe getrennt festlegen“** zeigt dort **keine Knöpfe** mehr, nur noch das Eintippfeld. Bei einer **eigenen** Handlung (**Kerzen ziehen**) ist es umgekehrt: dort steht **keine** leere Glas-Karte, weil die App nicht weiß, was dort draufgeht. | |
| 4053 | **Vorschlag übernehmen, dann ändern und entfernen** | An einer leeren Größen-Karte des **Abfüllens** den Knopf **„Vorschlag übernehmen“** → es erscheinen **drei** Zeilen (**Gläser**, **Etiketten**, **Gewährverschlüsse**, je **× 1**) und unten die Meldung **„Vorschlag übernommen – ändern kannst du ihn jederzeit“**. Dann an einer Zeile rechts das **⋮** → **Ändern** → Menge auf `2` → **Übernehmen**: es bleiben **drei** Zeilen, eine davon mit **× 2** — **nicht vier**. Darunter rechnet die Zeile **„bei 120 Stück: …“** mit. Dann **⋮ → Entfernen** an derselben Zeile: sie ist weg, die beiden anderen stehen noch. | |
| 406 | **Die Handlungen sind deine Liste** | Mehr → Verzeichnisse → **Handlungen am Lager** und **Lager-Kategorien**: dasselbe wie bei den anderen Verzeichnissen. | |

## Dezember / Januar — Restentmilbung und Jahresabschluss

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 407 | **Restentmilbung** | Saison-Liste → **„Restentmilbung“** (brutfreie Zeit, **nur einmal je Winter**) → Packliste (Oxalsäure 50 ml je Volk) → je Volk eine Maßnahme „Varroabehandlung“ → abbuchen lassen. Sie steht **einzeln**, nicht in einem Gang — sie fällt mit keiner anderen Arbeit zusammen. | |
| 408 | **Die Auswertung im Ganzen** | Reiter Stats von oben nach unten: **Zusammen** (Rechnungen und Kasse, Monate), **Honig**, **Stockgewicht**, **Ausgaben**. Die Jahresliste oben muss alle Jahre zeigen, in denen etwas passiert ist. | |
| 409 | **Honig je Sorte** | Im Abschnitt **Honig**: **Rapshonig** und **Sommerblüte** stehen **getrennt** da — je Sorte abgefüllt und im Eimer, dazu der Zukauf in Euro **und je kg**, der Durchschnitt und die Top-Kunden. | |
| 410 | **Ausgaben** | Im Abschnitt **Ausgaben**: Einkäufe des Jahres, je Lieferant, Vorsteuer, noch offen. Dazu **zwei** Honig-Zeilen: **„darin Honigzukauf: …“** für den Honig an einer Lieferung (er steckt schon in der Summe) und **„dazu Honigzukauf: …“** für Eimer ohne Lieferung (der kommt obendrauf). Nach Nr. 177 hängt ein Teil an keiner Lieferung mehr — prüf, dass beide Zeilen stimmen. | |

### Die Erntebilanz

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| 411 | **Die Erntebilanz öffnen** | Mehr → **Erntebilanz** (unter „Wanderbuch“). Ganz oben in großer Schrift **30 kg** — die 18 kg aus Nr. 264 und die 12 kg aus Nr. 281 zusammen. Darunter **„aus 〈n〉 Volk/Völkern · 2-mal geschleudert“**, **„im Schnitt je Volk“** und **„von … bis“**. Nichts einzutragen: alles kommt aus den Maßnahmen „Honigernte“. | |
| 412 | **Auch aus der Auswertung** | Reiter Stats → Abschnitt **Honig** ganz unten: eine Zeile **„am Volk geerntet 30 kg“**, darunter klein **„aus 〈n〉 Volk/Völkern“**, und darunter der Knopf **„Erntebilanz je Volk und Stand“** — er führt an dieselbe Stelle. Ohne Ernte in Kilo steht dort **„Am Volk steht in diesem Jahr keine Ernte in Kilo.“** | |
| 413 | **Je Volk** | Abschnitt **„Je Volk“**: das ergiebigste Volk zuerst, je Zeile die Kilo und darunter **„2-mal · 〈Datum der ersten Ernte〉“**. Völker **ohne** Ernte stehen **am Ende** mit dem Vermerk **„nicht geerntet“** — nicht mit einer 0, die wie eine Messung aussieht. Eine Zeile antippen öffnet das Volk; zurück sind die Zahlen neu gerechnet. | |
| 414 | **Je Stand** | Abschnitt **„Je Stand“**: der ergiebigste Stand zuerst, je Stand die Kilo und darunter **„〈n〉 Völker · 〈m〉-mal geschleudert“**. Der Stand steht **nicht** an der Ernte — er wird aus den Umzügen gelesen (Nr. 101–111). Prüf, dass die Summe über alle Stände wieder **30 kg** ergibt. | |
| 415 | **Der Stand zum Erntetag** | Nimm ein Volk, das **Zuhause** steht, und trag eine Ernte mit dem Datum von **gestern** ein (`5` kg) → in „Je Stand“ stehen die 5 kg bei **Zuhause**. Jetzt setz das Volk nach **Heidkamp** um (Völker → auswählen → Umsetzen) und sieh noch einmal nach: Die 5 kg stehen **weiterhin bei Zuhause**, nicht beim Heidkamp. Die App rechnet die Ernte dem Platz zu, an dem das Volk **an diesem Tag** stand, nicht dem von heute. | |
| 416 | **Am Umzugstag zählt der alte Stand** | Am selben Volk noch eine Ernte, diesmal mit dem Datum von **heute** — dem Tag des Umzugs (`3` kg): Auch sie zählt zu **Zuhause**, nicht zum Heidkamp. Am Stand wird erst geschleudert und dann gefahren, nicht umgekehrt. Dass eine Ernte **nach** dem Umzug beim Heidkamp landet, prüfst du in Nr. 446 — ein Umzug trägt immer das Datum von heute, ein späterer Erntetag kommt also erst im nächsten Jahr. | |
| 417 | **Eimer statt Kilo zählt nicht mit** | Trag eine Ernte mit der Einheit **„Eimer“** statt kg ein (`2`): Die große Zahl ändert sich **nicht**, und unter den Kopfzahlen steht **„1 Ernte steht in einer anderen Einheit als Kilo und zählt nirgends mit.“** Ein Eimer sind nicht automatisch 25 kg; geraten wird nicht. Dann eine Ernte **ohne** Menge → **„1 Ernte hat keine Menge und zählt nirgends mit.“** | |
| ★ 418 | **Als PDF** | Oben rechts das Druck-Symbol → **Erntebilanz-〈Jahr〉.pdf** zum Teilen: dein Firmenname und deine Anschrift im Kopf, die Kopfzahlen, beide Tabellen und unten der Satz, woher der Stand kommt. Die Fußzeile zählt **„Seite 1 von N“**. | |
| 419 | **Die Jahresleiste kommt erst mit dem zweiten Jahr** | Im ersten Jahr steht über der Bilanz **keine** Jahresleiste — es gibt nur ein Erntejahr, und eine Leiste mit einem einzigen Knopf wäre keine Wahl. Sie kommt in Nr. 446 dazu. Angeboten wird jedes Jahr, in dem eine Honigernte steht — auch eine in Eimern oder ohne Menge, damit du an den Hinweis aus Nr. 417 herankommst. Den leeren Fall — **„In 〈Jahr〉 ist an keinem Volk geerntet.“** und ein **graues** Druck-Symbol — prüfst du in Nr. 448: Ein leeres Blatt wird nicht gedruckt. | |
| 420 | **Wie oft eine Rechnung kommt** | Unter „Rechnungen“ die Karte **„Wie oft eine Rechnung kommt“**: Mit weniger als drei Rechnungen in zwölf Monaten steht dort der Satz, dass es **drei Rechnungen über mindestens einen Monat** braucht — keine erfundene Zahl. Mit genug Rechnungen: **„Rechnungen 3“**, **„etwa alle N Tage eine“** und **„je Rechnung 〈Betrag〉“**. Rechne einmal selbst nach: N ist der Abstand erste bis letzte geteilt durch zwei. | |
| 4211 | **Die nächsten zwölf Monate** | Darunter der zweite Teil: Ohne voriges Jahr in der App steht dort, dass **ein Vorjahr fehlt**. (Mit Vorjahr prüfst du das in Nr. 437.) | |
| 4221 | **Einkaufsliste fürs nächste Jahr** | Mehr → **Futter und Einkauf** → Reiter **Einkaufsliste**: Oben der Satz, auf dem alles beruht: **„Aus 〈Jahr〉 · 10 Völker heute · geplant 〈n〉“**, darunter zwei Felder: **„Verbrauch aus“** (Jahr) und **„Völker geplant“**. | |
| 423 | **Die Posten** | Je Posten: der Name, darunter klein **„18 kg · 1,5 kg je Volk“** (Verbrauch des Jahres und je Volk), darunter **„Brauchen 24 kg · 6 kg da · 18 kg kaufen“**. Rechts die Kaufmenge und, wenn ein Preis hinterlegt ist, der Betrag. | |
| 424 | **Was reicht** | Bei einem Posten, der reicht, steht grün **„reicht“** und rechts keine Menge. Zu kaufende Posten stehen **oben**, darin das Teuerste zuerst. | |
| 425 | **Kaputtes rechnet nicht mit** | Melde am Posten „Beuten“ noch einen Schaden (2 Stk) und lass ihn offen: In der Zeile steht zusätzlich **„〈x〉 in Reparatur“**, und die Kaufmenge rechnet **ohne** das Kaputte. | |
| 426 | **Geplante Völker** | **„Völker geplant“** auf `14` setzen und Eingabe abschließen → die ganze Liste rechnet neu. `0` oder Buchstaben werden **nicht** übernommen (eine Liste für null Völker wäre überall 0). | |
| 427 | **Das Basisjahr** | **„Verbrauch aus“** auf ein anderes Jahr stellen → die Liste rechnet aus dem Verbrauch dieses Jahres. Angeboten werden nur Jahre, in denen **wirklich** etwas verbraucht wurde. | |
| 428 | **Die Summe** | Über der Liste **„〈n〉 Posten nachkaufen“** und darunter **„Zusammen 〈Betrag〉“**. Hat ein zu kaufender Posten **keinen Preis**, steht dahinter **„〈n〉 davon ohne Preis — nicht darin enthalten“**. Keine Summe, die stillschweigend die Hälfte auslässt. | |
| 429 | **Verkauftes steht nicht drauf** | Die Gläser, die du über Rechnungen verkauft hast (Grund **Verkauf**), erscheinen **nicht** auf der Einkaufsliste. Gezählt wird nur, was an die Völker geht: Verbrauch, Eigenbedarf, Schwund. | |
| 430 | **Eine Postenzeile antippen** | Der Lagerposten öffnet sich. Zurück → die Liste ist neu gerechnet. | |
| 431 | **Offene Posten und Nachlegen** | Start-Bildschirm: **Offene Rechnungen, Bestellungen, Angebote** — Status mit einem Tipp weiterschalten. Außerdem **Nachlegen** und **Unter Mindestbestand** (dafür einen Posten unter den Mindestbestand buchen). | |
| ★ 432 | **Fehlerberichte** | Mehr → Fehlerberichte: abgelegte Berichte kopieren, per Mail schicken, löschen. Erscheint am Start-Bildschirm **„Beim Lesen schiefgegangen“**, muss dort stehen, **welche Daten** es waren. | |
| 433 | **Der Bericht kommt wörtlich an** | Mehr → **Fehler melden** → in die Beschreibung genau das tippen: `Test <Honig & Co>` → unten rechts **Kopieren** antippen („Kopiert!“ erscheint) → in eine Notiz oder eine Mail einfügen. Oben muss **`Test <Honig & Co>`** stehen — genau so. Steht dort `&lt;` oder `&amp;`, schreib mir das. Darunter unter **📱 AKTUELLE SEITE** muss ein **Name aus der App** stehen (die Seite, auf der du zuletzt warst, z. B. `Seite: Völker`) — **nie** `Seite: /`. | |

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
| 434 | **Die Saison fängt von vorn an** | Saison-Liste → der Gang **„Frühjahrsvorbereitung“** steht wieder **offen** da, mit **„0 von 40 Handgriffen“** (10 Völker × 4 Arbeiten). Auch die **eigenen Schritte** aus Nr. 139 stehen wieder **offen** — ein Haken gilt für eine Saison, und „Beuten desinfizieren“ macht man jedes Jahr neu. | |
| 435 | **Der Stichtag ist noch da** | Der Stichtag aus Nr. 133 steht weiter am Gang (15. März), jetzt mit **„heute“** oder „in N Tagen“ fürs neue Jahr. Darunter steht weiter **„Meldung am Stichtag um 8 Uhr morgens“** — die Weckzeit für das neue Jahr setzt die App beim nächsten Start von selbst, du musst nichts anfassen. | |
| 436 | **Vorjahresvergleich beim Stockgewicht** | Reiter Stats → **Stockgewicht**: Jetzt erscheint der **Vergleich zum Vorjahr** — je Volk, was es im letzten Jahr wog und was jetzt. Völker, die es im Vorjahr noch nicht gab (die Ableger), dürfen dort **keine** Vorjahreszahl haben. | |
| 437 | **Die nächsten zwölf Monate** | Stats → Rechnungen → **„Die nächsten zwölf Monate“**: Jetzt stehen **„zu erwarten N Rechnungen“**, **„zusammen 〈Betrag〉“**, der Hinweis **„für X von 12 Monaten“** und die nächsten drei Monate einzeln. Die Prognose rechnet **nur mit Rechnungen** — Bestellungen und Barkasse zählt sie nicht mit. | |
| 438 | **Die Einkaufsliste aus echtem Verbrauch** | Mehr → Futter und Einkauf → Einkaufsliste → **„Verbrauch aus“** auf das **Vorjahr** stellen: Jetzt steht echter Verbrauch da (Mittelwände, Futtersirup, Ameisensäure, Oxalsäure), je Posten **„〈Menge〉 · 〈Menge〉 je Volk“**. **Kein Mittelwert über mehrere Jahre** — ein Jahr ist die Grundlage, du wählst welches. | |
| 439 | **Die Völkerzahl, mit der gerechnet wird** | Über der Liste steht **„〈n〉 Völker heute“**. Mit wie vielen Völkern das Basisjahr lief, steht nirgends — darum steht die Zahl, mit der gerechnet wird, oben dran. | |
| 440 | **Der Blühkalender mittelt über die Jahre** | Mehr → Blühkalender → **Winterraps** → **Gesehen** → **blüht an**, ein Datum **im neuen Jahr** (z.B. 4. Mai) → jetzt steht **„Beginn aus 3 Beobachtungen“** mit der Streuung, und der Balken rückt. So berichtigt sich der Kalender über die Jahre selbst — **Wetter und Vorjahresvergleich kennt er nicht**, er mittelt nur deine Tage, und ein milder und ein kalter Frühling mitteln sich gegenseitig weg. | |
| 441 | **Die Rechnungsnummer im neuen Jahr** | Eine Rechnung anlegen → die Nummer trägt die **neue Jahreszahl** und zählt wieder bei `001` an (wenn dein Format `{JAHR}` und `{NR}` enthält). | |
| 442 | **Die Jahresliste** | Stats → die Jahresliste oben zeigt jetzt **beide** Jahre. Auf das Vorjahr stellen → alle Abschnitte zeigen die Zahlen von damals, und das neue Jahr steht leer bzw. am Anfang da. | |
| 443 | **Ein zweiter Ablegerjahrgang** | Im Mai des zweiten Jahres noch einen Ableger bilden, diesmal aus einem Volk, das selbst ein **Ableger** aus Jahr 1 ist: Unter seiner Abstammung steht sein eigener Spender nach oben und der neue Ableger nach unten — zwei Stufen, beide lesbar. | |
| 444 | **Alte Ableger bleiben lesbar** | Ein Ableger, den du gebildet hattest, **bevor es die Ablegerarten gab** (falls du solche Daten noch hast): Unter Abstammung steht weiter „aus 〈Volk〉“ wie bisher. Die App trägt **keine Art nach** und erfindet keine Spenderliste — nachtragen hieße raten. | |
| ★ 445 | **Der Jahr-Filter im Wanderbuch** | Setz im neuen Jahr ein Volk um (Völker → auswählen → Umsetzen) → Mehr → Bienenstände → **Wanderbuch**: Jetzt steht über der Liste die Chip-Reihe **Jahr** mit **Alle** und beiden Jahreszahlen, **das neue zuerst**. Auf das Vorjahr stellen → nur die Umzüge von damals. Drucken → im Kopf steht **„Auszug: 〈Jahr〉“**. | |
| 4451 | **Eine Auswahl, auf die nichts passt, sagt das anders** | Jetzt stehen beide Chip-Reihen da. Wähle ein **Jahr** und dazu einen **Stand**, in dem in diesem Jahr nichts gefahren wurde — etwa das **neue Jahr** und einen Stand, den du nur im Vorjahr angefahren hast. Dastehen muss **„Kein Umzug, auf den die Auswahl passt.“** und **nicht** der Satz „Noch kein Umzug eingetragen“ — der gehört in eine App, in der wirklich keiner steht. Stehen die beiden Sätze vertauscht da, hält man sein Buch beim Filtern für leer: **schreib es mir.** Danach beide Reihen auf **Alle** → alle Umzüge wieder da. | |
| 4452 | **Ein einziger Umzug heißt „1 Umzug“** | Wähle ein Jahr, in dem genau **ein** Umzug steht (im neuen Jahr hast du bei Nr. 445 genau einen gefahren). Über der Liste steht **„1 Umzug“** — nicht „1 Umzüge“. Dann auf **Alle** → **„N Umzüge“** mit der richtigen Zahl. | |
| 446 | **Die Erntebilanz im zweiten Jahr** | Trag am Volk aus Nr. 415 — dem, das jetzt am **Heidkamp** steht — eine Ernte im neuen Jahr ein (`9` kg) → Mehr → **Erntebilanz**: Die 9 kg stehen beim **Heidkamp**; der Umzug liegt vor dem Erntetag, also zählt der neue Stand. Unter der großen Zahl steht der Vergleich, **„Vorjahr 〈x〉 kg“** und der Unterschied in Rot oder Grün. In „Je Stand“ bekommt auch ein Stand mit **0 kg** im neuen Jahr seine Vorjahreszahl, damit du siehst, was weggefallen ist. Völker, die es im Vorjahr **nicht gab** (die Ableger), haben dort **keine** Vorjahreszahl. | |

---

# Teil D — Zum Schluss

Zwei Dinge, die den Durchgang beenden. **Mach sie wirklich zuletzt** — die
Sicherung wirft alles weg, was du bis hierher eingetragen hast.

| Nr. | Was tun | Was dastehen muss | ✓ |
|---|---|---|---|
| ★ 447 | **Noch einmal sichern** | Mehr → Sichern: eine zweite Datei schreiben, diesmal mit dem vollen Durchgang. Die brauchst du, falls beim Zurücklesen etwas fehlt — dann kannst du vergleichen. | |
| ★ 448 | **Alles löschen räumt deine Daten weg** | Mehr → **Alles löschen** → danach: Lager, Futterbedarf und Einkaufsliste stehen leer da, **mit dem Satz** „Noch kein Verbrauch“ bzw. „Noch keine Völker“, nicht mit einer leeren Seite. Die **eigenen Schritte** am Saisongang sind weg (sie gehören zu deinen Daten) — mitsamt ihrem **Material** und den **Haken an der Packliste** —, die **Gänge selbst** stehen wieder da. Der **Mahnverlauf** ist weg: Rechnung neu anlegen, überfällig machen → „noch nichts verschickt“. Der Stichtag ist weg — und mit ihm die Weckzeit: Am 15. März kommt **keine** Meldung mehr. Die **Erntebilanz** steht leer da, mit dem Satz, dass am Volk eine Maßnahme „Honigernte“ mit der Menge in kg zu erfassen ist, und mit grauem Druck-Symbol. **Hol jetzt Nr. 304 und Nr. 320 nach** — beide brauchen eine leere App. | |
| ★ 449 | **Zurücklesen** | Mehr → Zurücklesen → die Datei aus Nr. 447: Es muss **vorher fragen**, dass der Bestand ersetzt wird. Danach ist alles wieder da — Völker, Stände, Rechnungen, Eimer, und der **Blühkalender** mit Zeiträumen **und** Beobachtungen. Geh in den Frühjahrsgang: Auch die **Haken an der Packliste** und das **Material der eigenen Schritte** sind wieder da. Das ist die Probe, dass die Sicherung trägt. | |
| ★ 450 | **Die Sicherung aus Teil A** | Dann noch einmal zurücklesen, diesmal die Datei aus **Nr. 53**: Die App steht wieder im Stand von Teil A — leer bis auf den eingerichteten Betrieb. So fängt der nächste Durchgang an. | |
| ★ 451 | **Große Schrift: Start und Auswertung** | Noch mit der **größten** Schriftstufe: Start-Bildschirm → die Zeile eines **Honigeimers** und die Zeile einer **Bestellung** ansehen. Name links, Zustand bzw. Termin rechts — passt beides nicht nebeneinander, steht der rechte Teil **darunter**, ganz lesbar. Nichts ist am rechten Rand angeschnitten, nichts hängt heraus. Dasselbe in Mehr → **Auswertung** bei der Zeile **„Zusammen“** mit dem Betrag. | |
| ★ 452 | **Große Schrift: Bestellung, Blühkalender, Stand** | Mehr → **Bestellungen** → eine Bestellung mit abweichendem geplantem Termin: „geplant: 〈Datum〉“ steht ganz da, notfalls unter dem Wunschtermin. Mehr → **Blühkalender**: Die Karte **„Heute, 〈Datum〉“** ist vollständig zu lesen. Stände → einen **Stand** öffnen: In „Wer hier steht“ stehen Nummer, Name und Art ganz da — auch bei einer **zweistelligen** Volksnummer. | |
| ★ 453 | **Große Schrift: „Speichern“ steht nur noch unten** | Mehr → **Firmendaten**: Oben in der Kopfzeile ist **kein** Speichern-Knopf mehr, nur noch das Zeichen für den Fehlerbericht. Gespeichert wird mit **„Firmendaten speichern“** ganz unten unter dem Formular — tipp drauf, die Meldung muss kommen. Dasselbe bei **Design und Vorlagen**: oben kein Knopf, unten **„Design speichern“**. | |
| ★ 454 | **Große Schrift: die Vorschau des Belegs bleibt klein** | Rechnung → Reiter **Vorlagen**: Die kleinen A4-Blätter zur Auswahl sehen **genauso aus wie bei normaler Schrift** — sie wachsen nicht mit, und keins läuft aus seinem Rahmen heraus. Dasselbe im Reiter **Design** bei der großen Vorschau: Die Tabellenköpfe darin bleiben klein. Das ist Absicht: Gedruckt wird der Beleg immer gleich, egal wie groß die Schrift am Handy steht. | |
| ★ 455 | **Große Schrift: der Rechnungseditor** | Eine Rechnung zum Bearbeiten öffnen und ganz nach unten: **„+ Position hinzufügen“**, **„📄 PDF generieren“**, **„Speichern“** und **„Speichern & Senden“** — jede Beschriftung ist ganz zu lesen, notfalls auf zwei Zeilen umgebrochen und mittig. Kein Wort ist abgeschnitten, kein Knopf steht über den Rand hinaus. | |
| ★ 456 | **Große Schrift: der Saisonplan** | Noch mit der größten Schriftstufe: unten in der Leiste **Völker** → oben auf **Saison** umschalten → eine Karte unter „Jetzt dran“ oder „Als Nächstes“: Der Zeitraum rechts (z. B. „Mai – Juli“) steht **unter** dem Namen der Arbeit, ganz und ohne „…“ am Ende. Nichts läuft rechts aus dem Bild. | |
| 457 | **Anführungszeichen in den Meldungen** | Irgendeinen Posten im Lager löschen (nicht bestätigen, nur die Rückfrage ansehen): In „〈Name〉 wirklich löschen?“ steht rechts das **geschwungene** schließende Zeichen, nicht ein gerades Zollzeichen. Dasselbe bei: Volk löschen, Blühzeit löschen, einen Code überschreiben. | |
| 458 | **Noch kein Posten im Lager** | Das geht nur in einer App **ohne** Futterposten — also gleich nach Nr. 448 oder vor Nr. 43. Am Volk eine Maßnahme → Art **„Fütterung“** → Menge `5` → Speichern: Es muss kommen **„Noch kein Posten im Lager“** mit der Warengruppe **„Futter“** im Satz und den Knöpfen **„Später“** und **„Posten anlegen“**. „Später“ → es wird nichts gebucht, die Maßnahme steht trotzdem am Volk. Noch einmal dasselbe mit **„Posten anlegen“** → der neue Lagerposten öffnet mit **schon gewählter** Warengruppe; legst du ihn an, fragt die App **danach doch noch**, ob die 5 kg gebucht werden. | |
| 459 | **Der Artikel bringt seinen Steuersatz mit** | Gehört zu Nr. 284, geht aber erst, wenn die Artikel aus Nr. 42 stehen. Neue Rechnung → Reiter **Rechnung** → **„Standard-MwSt.“** auf `7` setzen → **„+ Position hinzufügen“** → im Blatt **„Kerze“** antippen (die steht auf 19 %) → dann **„Leere Position“**. Jetzt stehen zwei Positionen da: die Kerze auf **19 %**, die leere auf **7 %**. Die Kerze darf **nicht** auf 7 % heruntergezogen werden — sonst ginge Wachs mit dem Honigsatz hinaus. Unten stehen dafür **zwei** MwSt-Zeilen, die 7-%-Zeile über der 19-%-Zeile. | |
| 460 | **Mehr umlagern, als am Ort liegt** | Gehört zu Nr. 403. Am 500-g-Glas-Posten am Ort „Keller Regal“ das **⋮** → **Umlagern**. Oben steht, wie viel dort wirklich liegt — **„In „Keller Regal“ liegen 〈Menge〉 Stk.“** —, und das Mengenfeld ist mit genau dieser Zahl vorbelegt. **Erst ohne Ziel:** der Knopf **„Umlagern“** ist **grau** und lässt sich nicht tippen — ein geratenes Ziel schriebe Gläser an einen Ort, an dem keine stehen. Jetzt ein Ziel wählen und die Menge auf `500` setzen → **Umlagern**: Es kommt die rote Meldung **„In „Keller Regal“ liegen nur 〈Menge〉 Stk.“** mit derselben Zahl wie oben, und in der Buchungsliste ist **keine** neue Zeile dazugekommen — auch nicht die eine Hälfte, die gegangen wäre. | |
| 461 | **Verorten, Ort wegnehmen, Mindestbestand** | Gehört zu Nr. 403. **(a) Verorten:** Buch an einem Posten einen Zugang **ohne Ort** (im Buchungsblatt das Ortsfeld leer lassen) → unter „Orte“ erscheint eine Zeile **„ohne Ort“** mit dem Knopf **„Verorten“**. Tipp ihn an, wähl einen Ort, bestätige → die Zeile „ohne Ort“ ist **weg**, der Ort hat die Menge dazubekommen, und in der Buchungsliste steht `+〈Menge〉` mit der Notiz **„verortet“**. **(b) Ort wegnehmen mit Bestand:** An einem Ort, an dem noch etwas liegt, das **⋮** → **Ort wegnehmen** → **Wegnehmen**: Es kommt **„In „〈Ort〉“ liegen noch 〈Menge〉. Erst umlagern oder ausbuchen, dann den Ort wegnehmen.“**, und die Zeile **bleibt stehen**. Lager den Rest weg (Nr. 403) und nimm den Ort dann noch einmal weg → jetzt geht es, und die **Buchungen bleiben trotzdem** in der Liste. **(c) Mindestbestand am Ort:** Am Ort das **⋮** → **Fach und Mindestbestand** → Mindestbestand `100` eintragen, während dort nur 60 liegen → unter dem Ortsnamen steht **rot** „es fehlen 40 Stk.“, und die Zeile ist rot umrandet. Trag `0` ein → der Hinweis ist weg. | |
| 462 | **Die Blütezeit wieder wegnehmen** | Gehört zu Nr. 185–206. Mehr → **Blühkalender** → eine Pflanze antippen, zu der du einen Zeitraum **eingetragen** hast (z.B. Winterraps aus Nr. 186). Unten steht **„Eingetragenen Zeitraum wegnehmen“** → antippen. Die Rückfrage **„Zeitraum wegnehmen?“** nennt die beiden Tage, die weggehen, sagt **„Die Beobachtungen bleiben“** und danach, was im Kalender stehen bleibt: bei einer Pflanze mit Beobachtungen die beobachteten Tage, sonst **„kein Zeitraum mehr im Kalender“**. → **Wegnehmen**. Die Pflanze steht danach mit den beobachteten Tagen da (Herkunft **„aus deinen Beobachtungen“**) oder ist aus der Liste verschwunden — und unter **Gesehen** sind deine Beobachtungen noch alle da. Dann denselben Weg an einer Pflanze, zu der du **keinen** Zeitraum eingetragen hast (nur Beobachtungen): Dort darf der Knopf **gar nicht dastehen**. |  |
| ★ 463 | **Logo und Kopfbild abnehmen** | Gehört zu Nr. 48. Rechnung → Reiter **Vorlagen** → **Eigene Vorlage erstellen**. Lad ein **Logo** und ein **Kopfbild** hoch — unter jedem steht dann ein grüner Haken und rechts daneben **„Abnehmen“**. Beim Logo auf **Abnehmen** → Rückfrage **„Logo abnehmen?“** mit dem Satz **„Die Bilddatei bleibt auf dem Gerät“** → **Abnehmen**. Unten erscheint **„✓ Logo abgenommen“**, der Haken ist weg, **der Haken beim Kopfbild steht noch**. Dann eine Rechnung drucken: Auf dem Beleg steht **kein Logo** mehr, das Kopfbild aber schon. Lad das Logo wieder hoch — es muss noch dieselbe Datei sein. |  |
| 464 | **Die Belegnummer noch einmal holen** | Gehört zu Nr. 284. Neue Rechnung → Reiter **Rechnung** → im obersten Feld steht die nächste freie Nummer, und rechts darin ein **Kreispfeil**. Tipp die Nummer absichtlich kaputt (z.B. `Quatsch`) → **Kreispfeil** → die nächste freie Nummer steht wieder da. Jetzt die Rechnung **speichern**, aus der Liste wieder **öffnen** und auf denselben Reiter: Der Kreispfeil ist **weg**. |  |
| ★ 466 | **Eine alte Sicherung geht noch** | Nur wenn du noch eine Sicherungsdatei aus einem **älteren Build** (vor 106) auf dem Handy oder in der Cloud hast. Mehr → **Zurücklesen** → diese alte Datei: Sie muss **genauso durchlaufen** wie eine neue. Im Bericht danach darf bei **„unbekannt“** eine Tabelle mitgezählt sein (`address_templates`) — das ist richtig so, die gibt es nicht mehr. Alles andere — Völker, Stände, Rechnungen, Eimer, Blühkalender — muss vollständig dastehen. Hast du keine alte Datei mehr, **lass die Zeile aus**. | |
| ★ 467 | **Der Fehlerbericht zeigt die Seite** | Irgendeine Seite mit Inhalt öffnen (z.B. Völker → ein Volk) → oben das **Käfer-Symbol** antippen. Im Dialog steht unter „Screenshots“ **ein Bild**: Darauf muss **die Seite** zu sehen sein, die du gerade offen hattest — **nicht** der Melde-Dialog über einem dunklen Hintergrund. Tipp das Bild groß oder sieh genau hin. Dann eine Zeile schreiben, auf **„Kopieren“** tippen und den Text irgendwo einfügen: Darin steht ein Block **„📷 BILDER“** mit **„1 Bild gehört zum Bericht: …“** und dem Satz, dass es beim Kopieren nicht mitgeht. Noch einmal mit **zwei** Bildern (eins über das Galerie-Symbol dazu): Beide liegen nebeneinander, bei großer Schrift notfalls **untereinander**, und keins läuft rechts heraus. Zum Schluss über **„Teilen“** weitergeben — dort müssen **beide Bilder** mitgehen. | |
| ★ 468 | **Ein Fehler, den die App selbst bemerkt, bringt sein Bild mit** | Gehört zu Nr. 467. Einen Fehler **auslösen, ohne ihn zu melden** — am einfachsten: Mehr → **Zurücklesen** und eine Datei wählen, die keine Sicherung ist (irgendein Foto oder PDF). Die App meldet den Fehler selbst. Dann Mehr → **Fehlerberichte**: Oben steht ein neuer Eintrag mit **orangem Warndreieck** und darunter **„· 1 Bild(er)“**. Tipp ihn an → im Blatt steht **oben ein Bild**, darunter der Text mit `📋 PROTOKOLL`. Auf dem Bild muss die Seite zu sehen sein, auf der du warst — **nicht** ein leerer oder schwarzer Rahmen. Ist der Eintrag ohne Bild (steht kein „Bild(er)“ dabei), schreib mir, auf welcher Seite du warst. | |
| 469 | **Ein Bild im Fehlerbericht groß ansehen** | Gehört zu Nr. 467 und 468. Mehr → **Fehlerberichte** → einen Eintrag antippen, bei dem **„· 1 Bild(er)“** oder mehr dabeisteht. Oben im Blatt steht der Daumennagel → **tipp ihn an**. Das Bild geht **bildschirmfüllend auf**, schwarzer Hintergrund, oben links ein **Kreuz** zum Schließen. Steht nur **ein** Bild im Bericht, heißt die Überschrift schlicht **„Bild“**; bei mehreren steht dort **„Bild 1 von 2“**. Jetzt drei Dinge: **(a)** mit zwei Fingern **aufziehen** — das Bild muss sich vergrößern lassen und schieben, bis du die Schrift auf dem Bildschirmabzug lesen kannst; **(b)** bei mehreren Bildern nach links **wischen** — das nächste kommt, und die Überschrift springt auf **„Bild 2 von 2“** (beim letzten geht es nicht weiter, das ist richtig); **(c)** das **Kreuz** → du bist wieder im Blatt des Berichts, und der Text darunter steht noch da. Tipp dann das **zweite** Vorschaubild an: Es muss **mit dem zweiten aufgehen**, nicht wieder mit dem ersten. | |
| ★ 470 | **Ein Bild in Dateien groß ansehen** | Gehört zu Nr. 120. Mehr → **Dateien** → eine Karte mit einem **Bild** (JPG oder PNG; hast du keins, hinterleg eines über **„+ Datei“**) → die **Karte antippen** (nicht „Öffnen / Teilen“). Es geht derselbe Betrachter auf wie in Nr. 469 — nur steht oben **der Dateiname** statt einer Zählung. Aufziehen muss gehen, das **Kreuz** bringt dich zurück in die Liste. Dasselbe bei einer **PDF**-Karte: Dort muss weiterhin die **PDF-Ansicht** aufgehen, nicht der Bildbetrachter. | |
| 471 | **Ein Volk, das nichts brachte, steht in den Kopfzahlen** | Gehört zu Nr. 411 und 413. Mehr → **Erntebilanz**: Unter „von … bis“ steht eine graue Zeile **„〈n〉 Völker brachten in diesem Jahr nichts.“** (bei einem einzigen: **„1 Volk brachte in diesem Jahr nichts.“**) — die Zahl muss zu den Völkern passen, die unten mit **„nicht geerntet“** stehen. Trag an einem davon eine Ernte ein (`4` kg) → die Zahl geht um eins herunter; trag an allen eine ein → die Zeile verschwindet ganz. Eine **0 kg** darf dort nirgends stehen. |  |
| 472 | **Gleich viel ist auch eine Auskunft** | Gehört zu Nr. 446. Sieh in der Erntebilanz nach, wie viel im **Vorjahr** zusammenkam, und trag im neuen Jahr an einem Volk genau **dieselbe** Summe ein. Dann steht neben **„Vorjahr 〈x〉 kg“** nicht ein Strich und keine 0, sondern **„gleich viel“** — in **Grau**, nicht in Rot oder Grün. Ändere die Ernte danach auf **ein Kilo weniger** → **„1 kg weniger“** in Rot, dann auf **ein Kilo mehr** als im Vorjahr → **„1 kg mehr“** in Grün. |  |
| 473 | **Ein Kundenname aus Leerzeichen** | Gehört zu Nr. 47. Reiter **Kunden** → **+** → ins Feld „Firma / Name“ nur **drei Leerzeichen** tippen → **Anlegen**: Unten muss **„Name erforderlich“** kommen und die Liste **unverändert** bleiben — keine neue Zeile ohne Namen. **Das war bis zu diesem Build falsch:** Der Kunde wurde angelegt und stand als leere Zeile da. Dann denselben Weg mit `  Hofladen Degen  ` (je zwei Leerzeichen davor und dahinter) → **Anlegen**: In der Liste steht **„Hofladen Degen“** ohne Lücke davor, und der Kreis links trägt das **H**, nicht ein leeres Feld. Zum Schluss bei diesem Kunden das **⋮** → **Löschen**: In der Frage steht der Name in den **deutschen** Anführungszeichen — **„Hofladen Degen“ wirklich löschen?** —, nicht in geraden Zollzeichen. → **Abbrechen**, der Kunde bleibt. |  |
| ★ 465 | **Schrift zurückstellen** | Android → Einstellungen → Anzeige → Schriftgröße zurück auf normal. Sonst prüfst du den nächsten Build wieder mit großer Schrift. | |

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
  einen anderen Stand, bekommt er dort die nächste freie Nummer. Ziehst du
  ihn **später** über **Umsetzen** um, schlägt die App die nächste freie
  Nummer am Ziel vor; änderst du den Stand dagegen **von Hand** im Formular,
  bleibt die alte Nummer stehen, bis du sie selbst änderst.
* **Die App weiß nicht, wie viele Plätze ein Aufstellungsort hat.** „Frei:
  3“ meint nur die **Lücken zwischen** den vergebenen Nummern; hinter der
  höchsten kann noch Platz sein oder auch nicht. Schreib die Zahl in die
  Notiz am Stand.
* **Die Meldung zum Stichtag kommt morgens um 8 und nicht auf die Minute.**
  Android weckt ungenau, damit die App keine Sonderrechte braucht; ein paar
  Minuten Verzug sind normal. Eine andere Uhrzeit lässt sich nicht
  einstellen. Und sie kommt nur, wenn die App seit dem letzten Neustart des
  Handys einmal offen war — ein Neustart löscht alle Weckzeiten, die App
  setzt sie beim Start neu.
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
* **Ein Reparaturtermin kommt nicht wieder.** Anders als der Stichtag eines
  Saisongangs gilt er einmal: Die Beute wird geflickt, und dann ist die
  Zeile erledigt. Es gibt **keine Vorwarnung** ein paar Tage vorher und
  **keine eigene Uhrzeit** — die Meldung kommt morgens um 8, wie beim
  Stichtag. Und **abgeschrieben wird nichts**: Das Kaputte steht zum vollen
  Preis neben dem Lagerwert, denn was das Flicken wieder wert macht, weiß
  niemand.
* **Die eigenen Schritte lassen sich nicht in der Reihenfolge ziehen** — sie
  stehen so, wie du sie eingetragen hast. Die Packliste lässt sich drucken,
  aber nicht als Datei teilen. Das Material eines eigenen Schritts wird
  **nicht** aus dem Lager abgebucht, wenn du den Schritt abhakst — die
  Buchung bleibt die Sache, die du im Lager machst.
* **Kein Auslesen von Bestellungen aus WhatsApp oder Mail** — alles
  offline, alles von Hand.
* **Das Wanderbuch ist eine Liste, keine Bescheinigung.** Es sagt, welches
  Volk wann von wo nach wo gefahren ist, und druckt das aus — **keine**
  Seuchenfreiheit, kein Veterinäramt, keine Anmeldung beim neuen Standort,
  kein Datum für die Rückfahrt, keine Pflichtfelder. Was oben auf dem Blatt
  stehen muss, trägst du selbst in die eine freie Zeile ein; die App denkt
  sich dort nichts aus. Mehrere Völker auf einmal umsetzen geht nur mit
  **einem** Ziel — zwei Stände in einer Fuhre sind zwei Durchgänge.
* **Umzüge aus der Zeit vor Build 85 haben keine Herkunft.** Damals stand
  sie nur im Notiztext der Maßnahme. Die App liest den Satz **nicht**
  zurück: im Wanderbuch steht bei diesen Zeilen ein Fragezeichen, und im
  Ausdruck ein Strich. Nachtragen hieße raten.
* **Das Wanderbuch hängt an den Völkern.** Wer ein Volk löscht, löscht
  seine Umzüge mit — sie stehen nirgends sonst.
* **Die Erntebilanz rechnet nur in Kilo.** Eine Ernte in Eimern, Waben oder
  Gläsern wird **nicht** umgerechnet, eine Ernte ohne Menge nicht geschätzt
  — beide werden gezählt und unter der Bilanz benannt, mehr nicht. Ein
  Eimer sind nicht automatisch 25 kg.
* **Die Erntebilanz kennt keine Sorten und kein Geld.** Sie sagt, wieviel
  vom Volk kam, nicht welche Tracht und nicht, was es wert war; nach Sorten
  trennt der Abschnitt **Honig** in der Auswertung (Nr. 409), und was aus
  dem Eimer wurde, steht im Honiglager. Sie vergleicht **ein** Jahr mit dem
  davor — keinen Schnitt über fünf Jahre und keine Kurve.
* **Der Stand an der Ernte ist abgelesen, nicht eingetragen.** Er kommt aus
  der Umzugskette. Hat der nächste Umzug eines Volks keine Herkunft (die
  Umzüge aus der Zeit vor Build 85), lässt er sich nicht lesen: Diese Kilo
  zählen in die Jahressumme, stehen aber **bei keinem Stand** — darunter
  steht „〈x〉 kg lassen sich keinem Stand zuordnen.“ Sie landen **nicht**
  unter „ohne Stand“; das wäre eine Behauptung über einen Platz, von dem
  nichts dasteht.
* **Die vorgeschlagene Nummer prüft nur den eigenen Dialog.** Dieselbe Zahl
  zweimal unter den ausgewählten Völkern ist gesperrt; steht sie am Ziel
  schon an einem **fremden** Volk, lässt die App es zu und zeigt es
  hinterher auf der Standseite **rot** an (Nr. 65). Sie ändert nichts von
  selbst.
* **„Was ist zu tun“ kennt drei Gründe** — abgelaufener Takt bei
  Schwarmkontrolle und Drohnenrahmen, Ableger ohne Königin-Eintrag, Volk
  ohne Durchsicht im laufenden Jahr. Eigene Fristen lassen sich **nicht**
  einstellen, und es kommt **keine** Meldung aufs Handy; die Liste steht nur
  am Start-Bildschirm. Der Takt kommt aus dem Saisonplan (9 bzw. 21 Tage)
  und ist nicht änderbar.
* **Am Stand durchgehen hakt nichts ab.** Kein Haken „durchgegangen“, keine
  Liste, wer schon dran war, und beim nächsten Öffnen fängt es wieder beim
  ersten Volk an.
* **Der Download ist 72 MB** und lässt sich nicht fortsetzen, wenn er
  abbricht. Lad ihn über WLAN. Ein kleineres Paket gibt es nicht; es kommt
  erst wieder, wenn die Zeile **Gerät** aus Nr. 6 belegt, dass dein Handy
  ohne die 32-Bit-Teile auskommt — und dann als einziges.
