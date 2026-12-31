# Laufplan – Flutter Android App

## Was die App ist
Persönlicher 4-Wochen-Trainingsplan (`planDays` = 28), Vorrang: Laufen und Beweglichkeit. Inhalte in `lib/plan_data.dart`. Mit Klaas am 31.12.2026 vereinbart: kein fester Wochentag (Schichtdienst), Läufe nur 3 bis 5,5 km (Knie meldet sich ab 6 km), Kniebeugen nur schmerzfrei tief und kein kräftiges Wadendehnen (Achillessehne), Sprints frühestens im nächsten Block. Die frühere 8-km-Untergrenze gilt nicht mehr.
- Woche (`templateKeyFor`): A Lauf + Dehnen (`runA0-3`), B Oberkörper + Kraftausdauer (`upperB`, Woche 4 `upperBLight`), C kurzer Lauf + Beine/Rumpf (`legsC0-3`), Pause, D Lauf + Beweglichkeit (`runD0-3`), Pause, Pause. Mehrere Pausen hintereinander zeigt die Startseite nur einmal.
- EMOMs immer isoliert (erst alle Klimmzüge, 4 Min. Pause, dann Ring-Dips), nie im Wechsel. Erkannt am Namen „EMOM …“ (`isEmom`): statt Gewicht werden saubere Sätze eingetragen (`showEmomDialog`, Eintrag mit kg = 0 und Notiz).
- „3 Einheiten“ je Woche (`shortWeeks`, `short_weeks`): B + Kraftteil von C werden eine Einheit (`combineBC`), C wird Pause. Nur umstellbar, solange B und C offen sind.
- Update in der App (`lib/update.dart`, `Updater.kt`): prüft beim Öffnen `version.json` im Release `lauf-plan` gegen den eigenen versionCode (= Nummer des Workflow-Laufs), zeigt dann eine Karte auf der Startseite; Download und Installation per PackageInstaller. Von Hand: Info-Symbol → „Nach Update suchen“. Vor jedem Push `neu.txt` aktualisieren (Text „Was ist neu“ in der Karte).
- Tägliches Dehnen (`lib/stretching.dart`): Karte auf der Startseite, geführter Timer ohne Tippen, Haken je Datum in `stretch_days`.
- Ändert sich die Reihenfolge, erhöht man `Store.planLayout`: beim nächsten Start läuft einmalig `restartPlan` (Verlauf bleibt als früherer Durchgang).
- Startseite: „Nächste Einheit“ (erste offene, `_TodayCard`) und alle Einheiten der Reihe nach ohne Termine. Verpasste Einheiten werden nicht nachgeholt oder gestapelt. „Plan ab heute neu starten“ (`Store.restartPlan`): setzt `plan_start` auf heute, löscht Haken; Gewichte/Läufe/Protokoll bleiben als früherer Durchgang (Plan-Tag − 1000 je Neustart, `plan_gen`). Datums-Mechanik (`computeSchedule`, `doneOn_<tag>`, `pickDoneDate`) bleibt für Kalender-Export, freie Einheiten und „Datum ändern“
- Einheit: Stoppuhr gegen geschätzte Zeit, Übungen abhaken, Hinweise
- Timer pro Übung: Intervalle, Halten (Arbeit/Pause automatisch), manuelle Sätze mit Pausen-Countdown
- Wechselpausen zwischen den Kraftübungen (geschätzt, `Exercise.restAfter`): Pausen-Timer mit Vorschau der nächsten Übung, danach direkt deren Timer
- Strichfiguren-Animationen für alle Gym-Übungen (CustomPainter, Start-/Endpose interpoliert)
- Erklärvideo-Knopf nur für die Bein-Übungen (öffnet YouTube-Suche), im Übungsfenster und im Timer
- Kalender: einzelne Einheit mit frei wählbarem Datum/Uhrzeit (`ExportChoice.date`, nur für den Termin, Plan bleibt); „In den Kalender“ – einzelne Einheit/freie Einheit öffnet die Kalender-App mit vorausgefülltem Termin (Intent, ohne Berechtigung); alle offenen Einheiten werden direkt in einen gewählten Kalender geschrieben (READ/WRITE_CALENDAR, Termin-IDs in `cal_event_<kalender>_plan_<tag>`, erneutes Eintragen aktualisiert). Alternativ „Als Datei teilen“ (.ics; Google-Kalender-App öffnet .ics nicht)
- Freie Einheiten (z. B. Dehnen): Knopf „Freie Einheit“ unten rechts auf der Startseite; Datum/Uhrzeit/Dauer (Zeitansatz)/Notizen, Timer, „Zusätzlich“ oder „Statt Plan-Einheit“ (dann rückt die Plan-Einheit einen Tag nach, `blockedDates`); stehen im Plan beim jeweiligen Tag, einzeln als .ics exportierbar
- Plan bearbeiten (`lib/plan_edit.dart`): Plan = Bausteine (siehe `templateKeyFor`); Änderungen je Baustein als JSON in `tpl_<key>`, geladen in `planOverrides` (Store-Konstruktor), gelten für alle Tage des Bausteins; Übungen hinzufügen/bearbeiten/löschen/sortieren, Timer-Art, Sätze, Pausen, Wechselpause, Strichfigur (`Exercise.anim`) und Video (`Exercise.video`) wählbar; „Auf Original zurücksetzen“. Einstieg: Stift-Symbol auf der Startseite und in jeder Einheit. Nächste Stufe geplant: KI-Suche für neue Übungen (braucht Server + API-Schlüssel)
- Gewichte (`lib/weights.dart`): bei Kraftübungen in B und C (`tracksWeight`), vorbelegt mit dem Gewicht laut Plan, pro Übung Gewicht + Notiz je Plan-Tag eintragen (JSON `weight_log`, Schlüssel = Übungsname); „Letztes Mal“ steht unter der Übung und im Timer, Eingabe vorbelegt, nach dem Übungs-Timer automatische Abfrage, Verlauf im Eingabefenster
- Läufe (`lib/run_log.dart`): pro Laufabschnitt (am Namen erkannt, `tracksRun`) Strecke (km), Zeit, Zeiten pro Wiederholung (bei manuellen Runden: Intervalle, Tempo-km) und Notiz je Plan-Tag (JSON `run_log`); Tempo /km und Ø je Wiederholung berechnet; „Letztes Mal“ unter dem Abschnitt und im Timer, nach Intervall-/Tempo-Timer automatische Abfrage
- Protokoll (`lib/diary.dart`): pro Einheit Befinden (1–5), Ø/Max-Puls, Beschwerden Achillessehne/Knie (0–10) und Notiz (JSON `diary`, Schlüssel = Plan-Tag); Abfrage direkt nach „Einheit abschließen“ (überspringbar) und als Karte in der Einheit. Körperwerte (`Vitals`, JSON `vitals`): Ruhepuls und Körpergewicht pro Datum, Eingabe über das Protokoll. Startseite → Herz-Symbol: Bericht (`buildReport`: Überblick, Einheiten, Gewichte/Zusatzgewicht, Läufe, freie Einheiten) zum Kopieren oder Teilen als .txt – der Nutzer gibt ihn Claude, um den Plan anzupassen
- UI-Sprache: Deutsch (auch Datums-/Uhrzeitauswahl via `flutter_localizations`)

## Struktur
- `lib/main.dart` – Plan-Daten, Screens (Home, Session, Timer), Speicherung (shared_preferences)
- `lib/plan_data.dart` – Inhalte der Einheiten A bis D und Dehnübungen
- `lib/animations.dart` – Posen und Painter; Zuordnung über den Übungsnamen (`exerciseAnims`)
- `lib/device_calendar.dart` – Kanal `lauf_plan/calendar` zu `android/app/src/main/kotlin/de/klaas/lauf_plan/MainActivity.kt` (eingecheckt; Workflow ergänzt die Kalender-Berechtigungen im Manifest)
- `lib/calendar.dart` – .ics erzeugen (RFC 5545, Ortszeit ohne Zeitzone) und über `share_plus` teilen
- `lib/diary.dart` – Protokoll (Befinden, Puls, Beschwerden) und Bericht/Export
- `lib/free_sessions.dart` – freie Einheiten: Modell, Speicher (JSON in `free_sessions`), Bearbeiten-Seite
- `lib/videos.dart` – Erklärvideos als YouTube-Suche oder fester Link (Tibialis Raises: vom Nutzer gewähltes Short), nur Bein-Übungen (`exerciseVideos`, öffnet per `url_launcher`)
- Liegt als Ordner `lauf_plan/` im Repo `Flai331/Programmieren` (wie der Parkplatz-Merker).
- `../.github/workflows/lauf-plan-apk.yml` – baut bei Push (main, `claude/lauf-plan-**`) eine Release-APK und aktualisiert das GitHub Release `lauf-plan` (`Laufplan.apk`)
- Der `android/`-Ordner wird im Workflow per `flutter create` erzeugt, falls er fehlt. Eingecheckt ist nur `android/app/build.gradle.kts`: feste Signatur mit `spotify_merker_android/android/app/merker-release.p12` (wie Parkplatz-Merker), Passwort aus dem Secret `MERKER_KEYSTORE_PASSWORD`. So lassen sich neue APKs als Update installieren.

## Aufgabe
1. Projekt lokal prüfen: `flutter pub get`, `flutter analyze` – Fehler beheben (Warnungen wie `withOpacity` deprecated sind egal).
2. Optional lokal testen: `flutter create --platforms=android --project-name lauf_plan --org de.klaas .` und `flutter build apk --release`.
3. GitHub-Repository `lauf_plan` anlegen (falls nicht vorhanden), alles auf `main` pushen.
4. Workflow-Lauf mit `gh run watch` beobachten. Bei Fehler: Log mit `gh run view --log-failed` lesen, fixen, erneut pushen, bis der Build grün ist.
5. Am Ende den Link zum Release mit der `app-release.apk` ausgeben.

## Regeln
- Plan-Inhalte (Übungen, Sätze, Zeiten) nur auf ausdrücklichen Wunsch des Nutzers ändern; der Nutzer kann sie inzwischen selbst im Plan-Editor anpassen.
- Keine neuen Abhängigkeiten ohne Grund.
