# Filament-Manager

Web-App (PWA) für Filament-Lager und 3D-Druck-Aufträge. Läuft im Browser auf PC und Handy, ist installierbar und funktioniert offline. Daten liegen lokal im Browser (IndexedDB) und werden optional über eine eigene Google-Tabelle zwischen Geräten abgeglichen (Fotos über Google Drive).

Online (nach Merge in `main`): `https://flai331.github.io/Programmieren/filament-manager/`

### Spulenart & Leergewicht
Beim Anlegen/Wiegen einer Rolle gibt es das Feld **Spulenart**: Die App kennt die Leergewichte gängiger Spulen (z. B. Bambu Lab Kunststoff 250 g, Bambu Pappe 196 g, Sunlu 189 g, eSun Pappe 170 g, Elegoo Pappe 154 g, Polymaker 140 g, Prusament 193 g, Jayo 120 g, …) und wählt sie nach der Marke automatisch vor. Quelle: [SpoolmanDB](https://github.com/Donkie/SpoolmanDB), abgeglichen mit Forum-Messungen und Herstellerangaben – Abweichungen von ±5–10 g sind normal.
- **„Leergewicht nach Marke setzen“** (unten in der Rollenliste) trägt die Spulenart für alle bisherigen Rollen nach; frühere Waagen-Messungen werden mit dem neuen Leergewicht nachgerechnet.
- Am genauesten: eine **neue, volle Rolle wiegen** → im Wiegen-Dialog „Rolle ist neu und voll“ tippen, dann wird Leergewicht = Waage − Netto.

### Modell aus dem Netz (MakerWorld, Printables, Thingiverse …)
Im Auftrag den Link einfügen → **„🌐 Modell herunterladen & berechnen“**. In der Android- und Windows-App öffnet sich ein eigener Browser (Anmeldung bleibt gespeichert). Dort auf **Herunterladen** (3MF/STL/ZIP) tippen – die Datei landet direkt im Auftrag und der Preis wird berechnet. „In Bambu Studio öffnen“ geht dort nicht. Im normalen Browser öffnet sich die Seite in einem neuen Tab; die Datei dann über „Dateien / Bilder“ hinzufügen.
- **ZIP-Downloads** werden automatisch ausgepackt (nur STL/OBJ/3MF).
- **Mehrere Teile**: Bei 3MF-Projekten erscheint die Liste **„welche Teile willst du?“** mit den echten Teilenamen aus Bambu Studio; gleiche Teile werden zusammengefasst („4× Fuß“). Häkchen weg → Teil fällt aus dem Preis. Jedes gewählte Teil bekommt eine eigene Zeile mit Material, Anzahl, Infill und Wänden.

### Inventur
Auf der Filament-Seite **„📋 Inventur“**: alle Rollen nach Lagerplatz abhaken („✓ da“ / „✗ fehlt“), auf Wunsch mit Waagengewicht. Unterbrechen geht jederzeit; beim Abschließen werden fehlende Rollen nach Rückfrage ausgemustert, ungeprüfte bleiben unverändert.

### Auf dem Handy slicen

Die App slict nicht selbst. In einem Auftrag gibt **🖨️ Slicen** neben einer STL/3MF/OBJ-Datei diese an eine Slicer-App auf
dem Handy weiter, z. B. [OrcaStudio für Android](https://github.com/BaIanced/OrcaStudio-Android) (privates Projekt, nicht
von Bambu). Geslict und gedruckt wird dort.

## AMS automatisch

Die App liest bei jedem Öffnen, beim Wechsel auf *Boxen & AMS*, vor dem Buchen neuer Drucke und alle paar Minuten die AMS-Plätze aus der Bambu-Filament-Bibliothek („🔄 AMS neu lesen“ unter
*Boxen & AMS* geht sofort). Erkannt werden verknüpfte Rollen und Rollen mit RFID-Chip, alle anderen stehen als
„Unbekannte Rolle“ zum Zuordnen da. Weicht die App von Bambu ab, steht das dort mit „Von Bambu übernehmen“. Wie aktuell Bambus Liste ist, bestimmt Bambu (Bambu Studio trägt die Plätze ein).
Zusätzlich lernt die App beim Buchen eines Drucks, welche Rolle in welchem Slot steckt (bei „Rolle prüfen“ erst, wenn du
sie ausgewählt hast). Im Auftrag stehen die benutzten
Rollen.

## Externe Spule

Die externe Spule ist ein eigener Lagerplatz unter *Boxen & AMS*. Meldet die Bambu-Bibliothek dort eine Rolle, wird sie wie
beim AMS übernommen. Die App liest diese Zuordnung nur, sie schreibt sie nicht nach Bambu.

## Drucke auf mehreren Geräten

Vor dem Buchen gleicht die App mit den anderen Geräten ab. Ein Cloud-Druck wird nur einmal gezählt; doppelt gebuchte
werden beim Abgleich entfernt. Ähnelt ein Cloud-Druck einem von Hand oder per Datei eingetragenen (gleiche Gramm, höchstens
3 Tage Abstand), ist er als „schon gebucht?“ markiert und nicht angehakt.

## Boxen sortieren

Nach der Inventur (oder über **🗂 Boxen sortieren**) schlägt die App eine neue Ordnung vor: nach Material, dann Farbe,
bei gleicher Farbe die leerste Rolle zuerst. Reicht der Platz, bekommt jedes Material eigene Boxen. Rollen im AMS
bleiben dort und bekommen einen Platz für die Rückkehr. Vor dem Übernehmen zeigt die App, was wohin umgeräumt wird.

## In die Bambu-Cloud schreiben

**Mehr → Bambu-Cloud → ⬆️ In die Bambu-Cloud schreiben** zeigt, was sich ändern würde (Rest, Farbe, Material, Marke) und
welche Rollen neu angelegt werden können. Gesendet wird nur Angehaktes, gelöscht wird nie, danach liest die App zur
Kontrolle zurück. Beim ersten Mal geht nur eine Rolle je Art. Die Schnittstelle ist nicht offiziell dokumentiert und mit
der echten Cloud noch nicht getestet. Braucht den neuen `apps-script/Code.gs` (Neue Version bereitstellen).

## Spezialfilament (Härte ↔ Temperatur)
In der Rolle **„🌡 Spezialfilament einrichten“**: Vorlage wählen (Siraya Flex TPU Air) oder Hersteller-Adresse eintragen und **„Werte von der Seite holen“** (Android/Windows-App; im Browser den Seitentext einfügen). Die Auswertung läuft ohne KI: Tabellen Temperatur/Härte/Fluss und Angaben wie Bett, Tempo, Trocknen. Werte nur in Bildern oder per Skript nachgeladene Werte werden nicht erkannt. **Wunschhärte** eingeben → passende Temperatur und Flussrate (zwischen den Tabellenwerten gerechnet).

Statt einer Internetseite geht auch ein Datenblatt oder Handbuch als **PDF** (Text, keine eingescannten Bilder).
Unter **„So stellst du den Drucker ein“** stehen die Werte für Bambu Studio; an den Drucker schickt die App nichts.

## Funktionen

**Filament & Lagerplatz**
- Rollen mit Marke, Material, Farbe (Farbwähler), Netto-/Leerspulengewicht, Preis, Kaufdatum
- Lagerplatz: luftdichte Boxen mit je 4 Plätzen (Anzahl einstellbar), AMS-Slots, externe Halterung, Freitext
- Neue Rollen landen automatisch auf dem ersten freien Platz; belegte Plätze werden angezeigt, Tauschen möglich
- Suche: „petg schwarz“, „bambu weiß“, „box 3“ – Grundfarben werden auch ohne Farbnamen erkannt (Umlaute egal); Farbwähler findet die ähnlichste Rolle
- „Ins AMS legen“ merkt sich den Box-Platz, „Zurück in Box …“ legt die Rolle wieder dorthin
- Boxen-Ansicht mit Belegung und Trockenmittel-Alter
- Mehrere gleiche Rollen auf einmal anlegen, Rolle duplizieren

**Restmenge aus der Druckhistorie**
- Import aus Bambu Studio: geslicte `.gcode.3mf` (Gramm pro Filament, Farbe, Material, Zeit, Vorschaubild), `.gcode` (Bambu/Orca/Prusa) oder die Bambu-Cloud-Historie als JSON
- Automatischer Rollen-Vorschlag (Material + Farbabstand + AMS-Slot), vor dem Buchen prüfbar
- Doppelte Importe werden erkannt
- Abgebrochene Drucke zählen nur anteilig („Gedruckt bis %“)
- Wiegen: Waagengewicht eingeben → ab dann wird von diesem Wert weitergerechnet
- Warnung bei wenig Rest (Schwelle einstellbar), Restlänge in Metern

**Aufträge**
- Zwei Arten: Modell aus dem Netz (Links zu MakerWorld/Printables/Thingiverse …, Lizenz-Hinweis bei NC-Modellen) oder selbst konstruieren (Maße/Beschreibung)
- Fotos direkt mit der Handykamera, weitere Dateien (STL, 3MF, PDF) anhängen
- **Aus WhatsApp & Co. teilen:** Fotos, Dateien und Links (auch mehrere) per „Teilen → Filament-Manager“ – die App fragt: neuer Auftrag, zu welchem Auftrag hinzufügen oder (bei Druckdateien) als Druck buchen. Am PC dasselbe per Drag & Drop
- **Foto-Betrachter:** Fotos antippen → Vollbild, zoomen (zwei Finger, Doppeltippen, Mausrad), nach links/rechts wischen, nach unten ziehen schließt; „↗ Öffnen“ zeigt Fotos und Dateien in der Galerie-/Fotos-App bzw. dem Standardprogramm
- Stückzahl, Termin (Überfällig-Warnung), Material/Farbwunsch, Preis, bezahlt
- Status: Anfrage → Angebot → Konstruktion → Druckbereit → Im Druck → Fertig → Übergeben
- Importierte Drucke einem Auftrag zuordnen → Stückzahl zählt hoch, Status springt automatisch auf „Im Druck“/„Fertig“
- **Auftrag anlegen in einem Schritt:** Was, Kunde (Kundenliste mit Kontakt/Anschrift), Stück, Termin, Art, Link/Maße, Material/Farbe und **ein** Feld für Fotos und Dateien; Druck, Preis und Kunden-Details in aufklappbaren Abschnitten, die sich selbst füllen
- **Filament aus 3D-Dateien automatisch:** jede STL/OBJ/3MF wird beim Hochladen ausgewertet (Maße, passt auf den P1S?, Gramm, Druckzeit); mehrere Dateien = mehrere Teile/Farben; geslicte 3MF liefern alle Farben exakt
- **Stützen-Erkennung:** Überhänge flacher als 30° (wie Bambu Studio) über dem Bett → Stützmaterial wird geschätzt; kleine Überhänge (Brücken) bleiben ohne Zuschlag
- **Rollenempfehlung je Farbe/Material:** passende Rolle, die reicht – angebrochene zuerst; reicht keine allein, wird auf mehrere Rollen aufgeteilt; Rolle pro Zeile auch selbst wählbar
- **Preiskalkulation:** (Material mit dem Preis der passenden Rolle + Maschinenzeit) × (1 + Marge), aufgerundet; dazu Arbeitszeit × Stundensatz, Versand/Sonstiges, Mindestpreis. Vorgaben in den Einstellungen, Marge/Stundensatz/Maschine pro Auftrag änderbar; Gewinn wird angezeigt
- **Angebot und Rechnung als PDF** aus dem Auftrag: Positionen aus der Kalkulation (bearbeitbar), fortlaufende Nummern, Absender und Kundenadresse, Kleinunternehmer (§ 19 UStG) oder mit USt, Zahlungsziel, Bankverbindung; Rechnung übernimmt die Positionen des Angebots
- Zeigt passende Rollen mit Lagerplatz und ob sie für den Rest reichen

**Abgleich zwischen Geräten (Google-Tabelle)**
- Eigene Google-Tabelle als Server (Apps Script, `apps-script/Code.gs`, Anleitung in `apps-script/ANLEITUNG.md`)
- Rollen, Drucke, Aufträge, Boxen und Einstellungen; Fotos/Dateien im eigenen Google-Drive-Ordner
- Automatisch beim Öffnen, nach Änderungen und alle 1½ Minuten; offline weiterarbeiten
- Pro Eintrag gewinnt die neuere Änderung; geschützt durch geheimen Schlüssel
- Die Tabelle zeigt eine lesbare Übersicht (Restmenge, Lagerplatz, Auftragsstand) zum Filtern/Drucken

**Bambu-Cloud: Drucke automatisch**
- Anmeldung in der App (E-Mail + Code aus der Bambu-Mail); das Google-Script speichert nur das Token
- Alle 30 Minuten holt das Script neue, fertige Drucke (Gramm je AMS-Slot, Farbe, Material, Vorschaubild) in den „Eingang“ – ohne dass ein Gerät an sein muss
- Die App zeigt „Neue Drucke vom Drucker“ mit vorgeschlagenen Rollen (AMS-Slot) zum Bestätigen; erledigte verschwinden auf allen Geräten
- Rückfall vom Laptop: `tools/bambu_cloud_export.py --server … --key …`
- **Filament-Bibliothek übernehmen** (Mehr → Bambu-Cloud): liest die Rollenliste aus dem Filament-Manager von Bambu Studio / Bambu Handy (gleiche Cloud-Schnittstelle wie Bambu Studio, `design-user-service/my/filament/v2`, beim Übernehmen nur lesend). Verknüpft per Cloud-ID, RFID oder Material+Farbe, legt fehlende Rollen an (AMS-Platz bzw. erster freier Box-Platz) und übernimmt auf Wunsch den Rest von Bambu

**Sonstiges**
- Statistik: Lagerbestand, Restwert, Verbrauch im Monat
- Sicherung als JSON (inkl. Fotos) speichern/laden – zum Übertragen zwischen PC und Handy
- Drag & Drop von Dateien überall im Fenster

## Android- und Windows-App

Beide Apps zeigen dieselbe Web-App (`web/`) und aktualisieren sich selbst aus dem GitHub-Release `filament-manager`:

- **Android:** `android/` – WebView-Hülle (wie RHS Einsatz), Dateiauswahl (mehrere .3mf), Kamera für Auftragsfotos, „Teilen/Öffnen mit“ für Druckdateien, Speichern der Sicherung, Selbst-Update (`Updater.kt`, `version.json`). Signiert mit dem festen Schlüssel aus `spotify_merker_android` (Secret `MERKER_KEYSTORE_PASSWORD`).
  Download: https://github.com/Flai331/Programmieren/releases/download/filament-manager/Filament-Manager.apk
- **Windows:** `desktop/` – Electron-App mit Installer, Selbst-Update über electron-updater (`latest.yml`). Lokal: `cd desktop && npm install && npm start`.
  Download: https://github.com/Flai331/Programmieren/releases/download/filament-manager/Filament-Manager-Setup.exe

Gebaut wird bei jedem Push (main, `claude/filament-**`) von `.github/workflows/filament-manager-apps.yml`: Web-Tests, Android-Build mit Starttest im Emulator, Windows-Build mit Starttest und stiller Installation, danach Release-Update. Versionsnummer `1.0.<Build>`.

## Druckhistorie aus Bambu Studio

1. Platte slicen → **Datei → Exportieren → Geslicte Datei exportieren** (`.gcode.3mf`)
2. Datei in der App unter „Drucke“ importieren (oder ins Fenster ziehen)

Komplette Cloud-Historie (wenn über die Bambu-Cloud gedruckt wird):

```bash
python filament_manager/tools/bambu_cloud_export.py
```

Fragt E-Mail, Passwort und ggf. den E-Mail-Code ab und schreibt `bambu_history.json`. Die Bambu-Cloud-Schnittstelle ist nicht offiziell dokumentiert und konnte hier nicht gegen ein echtes Konto getestet werden.

## Entwicklung

```bash
cd filament_manager
npm test          # Logik- und Parser-Tests (Node 20+)
./deploy.sh       # kopiert web/ nach docs/filament-manager (GitHub Pages)
```

Lokal starten: `cd web && python3 -m http.server 8000` → http://localhost:8000

Struktur:
- `web/logic.js` – reine Logik: Parser (3MF slice_info, G-Code, Cloud-JSON), Restmenge, Farbabgleich, Suche, Aufträge
- `web/zip.js` – kleiner ZIP-Leser (liest nur benötigte Einträge, nie den G-Code)
- `web/importer.js` – Datei → Druck-Entwürfe
- `web/db.js` – IndexedDB (Zustand + Fotos), Sicherung
- `web/sync.js` – Abgleich mit der Google-Tabelle (in `test/sync.test.mjs` gegen den echten `Code.gs` mit nachgebauten Google-Diensten getestet)
- `apps-script/Code.gs` – Server (Google Apps Script)
- `web/app.js` – Oberfläche
- `tools/bambu_cloud_export.py` – Cloud-Historie herunterladen
