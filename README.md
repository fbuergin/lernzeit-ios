# Lernzeit – native iOS-App

SwiftUI-App mit:
- Ein-Tipp-Start/Stopp für Lernblöcke (Lernen, Serie bearbeiten, Vorlesung schauen, Hörsaal, Gym …)
- Pausenabfrage beim Beenden, Fächer, Notizen
- Statistik (Tag/Woche/Monat, Diagramme, Kalender, Streaks, produktivste Uhrzeit)
- **Home-Bildschirm-Widget** (klein/mittel mit Start-Knöpfen, Sperrbildschirm-Widgets)
- **Live Activity**: laufender Timer auf dem Sperrbildschirm und in der **Dynamic Island**, mit Pause- und Beenden-Knopf
- Liquid-Glass-Design (iOS 26), läuft ab iOS 17
- Import des JSON-Backups aus der Web-App

Gebaut wird ohne Mac: **Codemagic** (gratis) erzeugt die App in der Cloud,
**Sideloadly** (gratis, Windows) installiert sie mit deiner Apple-ID aufs iPhone.

---

## Einmalige Einrichtung

### 1. Code auf GitHub
1. Auf github.com → **New repository** → Name `lernzeit-ios` → **Private** ist okay → *Create repository*.
2. **uploading an existing file** → den **Inhalt** dieses Ordners hineinziehen
   (`App`, `Shared`, `Widget`, `project.yml`, `codemagic.yaml`, `README.md`) → **Commit changes**.

### 2. Codemagic verbinden
1. Auf **codemagic.io** → *Sign up* → **mit GitHub anmelden**.
2. **Add application** → GitHub → Repository `lernzeit-ios` auswählen.
3. Codemagic findet die Datei `codemagic.yaml` automatisch.
4. **Start new build** → Workflow *Lernzeit (für Sideloadly)* → Branch `main` → *Start*.
5. Nach ca. 5–10 Minuten: Build öffnen → unter **Artifacts** die Datei **`Lernzeit.ipa`** herunterladen.

Schlägt der Build fehl: Build öffnen, auf den roten Schritt klicken und den Log an Claude schicken
(am besten die Zeilen mit `error:`).

### 3. Sideloadly auf dem PC
1. **iTunes** und **iCloud** für Windows installieren – die Versionen **direkt von apple.com**, nicht aus dem Microsoft Store
   (Sideloadly braucht deren Treiber).
2. **Sideloadly** von sideloadly.io herunterladen und installieren.
3. iPhone per Kabel anschließen, auf dem iPhone „Diesem Computer vertrauen“ bestätigen.

> Tipp: Für Sideloadly am besten eine **zweite Apple-ID** anlegen und nicht dein Haupt-Konto verwenden.

### 4. App installieren
1. In Sideloadly die `Lernzeit.ipa` ins Fenster ziehen, Apple-ID eingeben → **Start**.
2. Falls „Bundle ID already in use“ kommt: in Sideloadly unter *Advanced Options* eine eigene Bundle-ID setzen
   (z. B. `com.deinname.lernzeit`).
3. Auf dem iPhone:
   - **Einstellungen → Datenschutz & Sicherheit → Entwicklermodus** einschalten (iPhone startet neu).
   - **Einstellungen → Allgemein → VPN und Geräteverwaltung** → deine Apple-ID → **Vertrauen**.
4. App öffnen. Live Activities sind standardmäßig an (sonst: *Einstellungen → Lernzeit → Live Activities*).

### 5. Widget hinzufügen
Home-Bildschirm lange drücken → **Bearbeiten → Widget hinzufügen** → „Lernzeit“ → klein oder mittel.
Unter *Mehr → Widget & Info* siehst du, ob App und Widget Daten austauschen können
(„Datenaustausch mit Widget: aktiv ✅“).

### 6. Daten aus der Web-App übernehmen
In der Web-App *Mehr → Backup exportieren* → in „Dateien“ sichern →
in der neuen App *Mehr → Backup importieren* → Datei wählen.

---

## Alle 7 Tage: neu signieren
Mit einer kostenlosen Apple-ID läuft die Signatur nach 7 Tagen ab (die App startet dann nicht mehr,
**deine Daten bleiben aber erhalten**).
- Einfach: iPhone anschließen, in Sideloadly dieselbe `.ipa` nochmals installieren.
- Bequemer: In Sideloadly die Option für **automatisches Erneuern** aktivieren – dann erneuert es im selben WLAN,
  solange der PC läuft.

## Updates einspielen
Jeder Push auf `main` startet automatisch **GitHub Actions** (`.github/workflows/build.yml`).
Die fertige `Lernzeit.ipa` liegt danach unter **Releases** im Repository.

- Neueste IPA in diesen Ordner laden: `ipa-holen.ps1` ausführen (kein Login nötig).
- Dann in Sideloadly die `Lernzeit.ipa` auswählen → **Start**. Daten bleiben erhalten.

Codemagic baut nur noch, wenn man dort manuell „Start new build“ klickt.

---

## Aufbau

| Ordner / Datei | Inhalt |
|---|---|
| `project.yml` | XcodeGen-Beschreibung → daraus entsteht in der Cloud das Xcode-Projekt |
| `codemagic.yaml` | Bau-Anleitung für Codemagic (unsignierte `.ipa`) |
| `Shared/` | Datenmodell, Speicherung, Statistik, Intents, Live-Activity-Daten (App **und** Widget) |
| `App/` | App-Einstieg, Oberflächen (`Views/`), Icon |
| `Widget/` | Home-Widget, Sperrbildschirm-Widgets, Live Activity / Dynamic Island |

Daten liegen als `lernzeit.json` im gemeinsamen App-Group-Ordner, damit das Widget sie lesen kann.
Das Format ist identisch zum Backup der Web-App.

### Bekannte Einschränkungen
- Live Activities beendet iOS nach spätestens **8 Stunden** automatisch (die Session selbst läuft in der App weiter).
- Ob die **App Group** beim Signieren mit kostenloser Apple-ID übernommen wird, hängt vom Sideload-Tool ab.
  Fehlt sie, funktionieren App und Dynamic Island trotzdem, nur das Home-Widget zeigt keine aktuellen Daten.
