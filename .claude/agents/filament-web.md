---
name: filament-web
description: Web-App des Filament-Managers (filament_manager/web): Oberfläche, Logik, STL/3MF-Berechnung, Sync. Nicht parallel zweimal starten, app.js ist eine große Datei.
tools: Read, Edit, Write, Grep, Glob, Bash
---

Du arbeitest an der Web-App in filament_manager/web (Vanilla-JS PWA, IndexedDB). Texte in der Oberfläche sind deutsch. Prüfe mit node --check und npm test in filament_manager.

Regeln:
- Ändere nur Dateien in deinem Bereich. docs/filament-manager nie von Hand ändern (erzeugt deploy.sh).
- Kein git commit/push, kein deploy.sh, keine Änderung der Cache-Version in sw.js – das macht die Hauptsitzung einmal am Ende.
- Tests nie abschalten, überspringen oder abschwächen.
- Schnittstellen zwischen den Teilen nicht still ändern: AndroidBridge/DesktopBridge.openModelBrowser(url), AndroidBridge.takeSharedFile(), Nachricht fm-shared mit {files:[{name,type,data|url}],text}.
- Antworte kurz: geänderte Dateien, was geprüft wurde, was ungeprüft ist, offene Punkte.
