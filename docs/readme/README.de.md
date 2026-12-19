<div align="center">

# OxideTerm Mobile

**Ein nativer SSH-Client für iOS, iPadOS und Android.**

SSH · Mosh · Telnet · SFTP · Remote-Editor · Portweiterleitung · Cloud-Sync

[![Aktuelle Version](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Plattformen](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![Lizenz](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![LINUX DO-Community](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![WeChat-Community](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Download**](#install) ·
[**Synchronisierung**](#desktop-sync) ·
[**Dokumentation**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Feedback**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile: Hosts, Terminal und SFTP" width="920">

</div>

---

## Was ist OxideTerm Mobile

OxideTerm Mobile ist der mobile Begleiter für iOS, iPadOS und Android aus der [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm)-Familie, entwickelt mit Flutter und Rust. Die App trennt Hosts, Dateien, Schlüssel und Einstellungen in klare Ansichten, teilt darunter jedoch aktive SSH-Verbindungen und passt sich nahtlos vom Smartphone bis zum Querformat-Tablet an.

## Warum OxideTerm Mobile

- **Einmal verbinden, alles nutzen.** SSH-Terminals, SFTP-Verzeichnisse, Dateiübertragungen und Portweiterleitungen teilen sich eine SSH-Verbindung anhand ihrer Laufzeit-ID. Das Schließen eines Terminals unterbricht weder Übertragungen noch Tunnel, und der Wechsel zurück zur Host-Liste trennt die Verbindung nicht.
- **Für Mobilfunknetze gemacht.** Nutze Standard-SSH mit Heartbeat-Überwachung oder öffne eine **Mosh**-UDP-Sitzung, die WLAN-/Mobilfunkwechsel übersteht und beim Warten auf das Netz einen klaren Status zeigt.
- **Für Touchscreens, Tablets und Hardware-Tastaturen.** Ziehe am Vernier-Rad, um den Cursor zeichenweise zu bewegen, ohne die Zeile zu verdecken; klappe die zweireihige Tastenleiste für Modifikatoren und Symbole aus; oder lass breite Bildschirme (`>= 840dp`) automatisch auf linke Seitenleiste, zentrierte Dialoge und Inline-Sitzungstabs umschalten.
- **Bidirektionale Synchronisierung mit OxideTerm Desktop.** Synchronisiere Hosts, Gruppen, Jump-Pfade, Portweiterleitungen, Schnellbefehle sowie Mosh- und Telnet-Profile über acht Cloud-Backends im selben verschlüsselten v3-Format.
- **Design und Schriften wie am Desktop.** Alle 33 OxideTerm-Farbthemes und vier Nerd-Fonts sind offline enthalten.

---

## Screenshots

### Remote-Texteditor, Portweiterleitung und Themes

![Remote-Texteditor, Portweiterleitung und 33 OxideTerm-Themes](../screenshots/editor-tunnels-themes.png)

### Adaptives Breitbild-Layout (iPad & Tablets)

![Linke Seitenleiste und Inline-Terminaltabs auf dem iPad](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Installation

- **Android (ARM64)**: Lade [OxideTerm-Mobile-v0.1.2-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.2/OxideTerm-Mobile-v0.1.2-android-arm64-v8a.apk) herunter oder sieh dir [alle Versionen](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases) an.
- <a id="ios-install"></a>**iOS / iPadOS**: Lade die [unsignierte IPA](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.2/OxideTerm-Mobile-v0.1.2-ios-unsigned.ipa) herunter und signiere sie vor der Installation mit deiner Apple-ID in AltStore, SideStore oder Sideloadly.

<a id="desktop-sync"></a>

## Manuell mit OxideTerm Desktop synchronisieren

1. Synchronisiere am Desktop einmal mit einem v3-Speicher deiner Wahl. Wähle auf dem Mobilgerät unter **Einstellungen → Cloud-Synchronisierung** denselben Dienst, dasselbe Konto, denselben Namensraum und dasselbe Sync-Passwort. Das Passwort oder Token des Speicherdienstes ist davon unabhängig.
2. Für den reinen Import wählst du in der Vorschau einzelne SSH-Hosts aus. Vorhandene Hosts und Cloud-Daten bleiben unverändert.
3. Für den Abgleich in beide Richtungen brauchst du Lese- und Schreibrechte. Prüfe Änderungen und Löschungen auf beiden Seiten, löse Konflikte und bestätige. Synchronisiere erneut am Desktop.

Die Ende-zu-Ende-verschlüsselte Passwortsynchronisierung ist standardmäßig aus. Aktiviere am Desktop die Synchronisierung sensibler Zugangsdaten und synchronisiere. Wähle dann auf dem Handy für diesen Vorgang **Anmeldepasswörter synchronisieren**. Private Schlüssel bleiben lokal. Schreibe keine Geheimnisse in synchronisierte Schnellbefehle.

Unter **Schlüssel** kannst du mehreren SSH-Hosts, Sprungservern oder Mosh-Profilen einen lokalen Schlüssel zuweisen.

---

## Funktionen

### Hosts, Protokolle und Cloud-Sync

- Gespeicherte **SSH**-, **Mosh**- und **Telnet**-Profile in Gruppen ordnen, durchsuchen und filtern oder eine temporäre SSH-Verbindung ohne Speichern öffnen
- **SSH**: Anmeldung per Passwort (gespeichert, bei jeder Verbindung abfragen oder explizit leer), verwaltete private Schlüssel und mehrstufiges `keyboard-interactive` (2FA / OTP)
- **Jump-Hosts**: Geordneten Jump-Host-Pfad vor dem Verbinden festlegen, mit eigener Authentifizierung je Hop und Pfadtest zur genauen Fehlerlokalisierung
- **Mosh**: Verbindung über eigene Mosh-Profile oder **Mit Mosh öffnen** bei jedem direkten SSH-Host; startet `mosh-server` über einen kurzlebigen SSH-Kanal, hält den Sitzungsschlüssel nur im Arbeitsspeicher, bindet lokale UDP-Sockets bei Netzrückkehr neu und bietet bei Start- oder UDP-Fehlern einen expliziten **Zu SSH wechseln**-Fallback
- **Telnet**: Reiner Dart-Client nach RFC 854 (`NAWS`, `TTYPE`, `ECHO`, `SGA`) mit konfigurierbaren Zeilenenden für Ein- und Ausgabe (`LF`, `CRLF`, `CR` oder unverändert)
- **Cloud-Synchronisierung** (**Einstellungen → Cloud-Synchronisierung**): Der schreibgeschützte Import übernimmt SSH-Hosts mit Gruppen und Sprungpfaden. Der manuelle Abgleich in beide Richtungen umfasst auch Portweiterleitungen, Schnellbefehle sowie Mosh- und Telnet-Profile. Alle Konfliktentscheidungen vor dem Bestätigen vormerken und unterbrochene Uploads im selben Bereich fortsetzen. Unterstützt HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (GitHub-kompatible API), GitHub Gist, Dropbox, OneDrive und Google Drive.

  Dropbox, OneDrive und Google Drive verwenden ein manuell eingegebenes Zugriffstoken. Für einen App-Ordner muss das Token für dieselbe Cloud-App und dasselbe Konto wie am Desktop ausgestellt sein.
- Mehrere unabhängige Verbindungen gleichzeitig halten — auch mehrere zum selben Server — und vor dem Trennen alle betroffenen Terminals, SFTP-Ansichten, Übertragungen und Tunnel prüfen

### Terminal

- VT-Terminalemulation auf Basis des von ServerBox-Autor lollipopkit gepflegten `xterm.dart`-Forks mit weiteren mobilen Anpassungen durch OxideTerm
- Kompaktes Menü oben rechts für Werkzeuge, Sitzungseinstellungen und Trennen, ohne die Ausgabe zu verdecken
- Vernier-Cursorrad für präzise horizontale Cursorbewegung ohne verdeckten Prompt
- Ausklappbare zweireihige Tastenleiste mit `Esc`, `Tab`, `Ctrl`, `Alt` (einfach tippen für die nächste Taste, doppelt tippen zum Einrasten), Pfeiltasten, `Home`/`End`, `PgUp`/`PgDn` und gängigen Shell-Symbolen; blendet sich auf breiten Bildschirmen mit Hardware-Tastatur automatisch aus
- Bestätigungsvorschau vor dem Einfügen von mehrzeiligem Text
- Einstellbare Schriftart, Schriftgröße (`8–32 pt`), Cursorform (Block, Unterstrich, Balken) und Cursorblinken
- **Terminal-Hintergrundbild** (**Einstellungen → Erscheinungsbild**): Lokales Bild wählen, Stärke anpassen, aus vier Anpassungsmodi wählen (**Ausfüllen**, **Einpassen**, **Strecken**, **Kacheln**) und mit dem interaktiven Fokuspunkt-Wähler den sichtbaren Bildausschnitt festlegen
- **Terminal-Hervorhebungen** (**Einstellungen → Terminal-Hervorhebungen**): Priorisierte Schlüsselwort- oder Regex-Regeln sowie semantische Einfärbung, pro Sitzung im Terminalmenü überschreibbar
- **Im Terminal suchen**: Suche über weiche Zeilenumbrüche hinweg mit Groß-/Kleinschreibung und Regex
- **Schnellbefehle** (**Einstellungen → Schnellbefehle**): Einzeilige Befehle pro Host oder global mit Favoriten speichern; Entwurf prüfen und über **Einfügen** ohne Enter übernehmen

### Dateien, Lesezeichen und Remote-Texteditor

- SFTP-Browser mit lokalem Zwischenspeicher auf dem Gerät, erreichbar über **Dateien** oder direkt aus einer aktiven SSH-Verbindung
- Breadcrumb-Navigation, Symlink-Auflösung, POSIX-Rechte, Dateigrößen und Änderungszeiten
- **Verzeichnis-Lesezeichen pro Host**: Beliebige entfernte Ordner mit Stern markieren und direkt aus dem Tab **Dateien** (unter Wiederverwendung offener Sitzungen oder mit automatischem Verbinden) oder aus der Schnellleiste in SFTP anspringen
- **Remote-Textvorschau und In-Place-Editor** (bis `4 MiB` UTF-8): Öffnet schreibgeschützt gegen versehentliche Änderungen beim Scrollen und wechselt direkt in den Bearbeitungsmodus mit Suchen & Ersetzen, Rückgängig/Wiederholen, Symbolleiste, leichtgewichtiger Konfigurations-Hervorhebung, Zeilenumbruch-Schalter, Erhalt von `UTF-8 BOM` und `LF`/`CRLF`, Konflikterkennung entfernter Versionen sowie atomarem Umbenennen über temporäre Datei mit Direkt-Schreib-Fallback
- Übertragungswarteschlange für Uploads und Downloads mit Live-Geschwindigkeit, Fortschritt, Abbrechen, Neustart, Offset-Fortsetzung (geprüft gegen Metadaten und Host-Schlüssel) und Wiederherstellung nach App-Neustart
- Namenskonflikte beim Upload per Überschreiben oder Beide behalten (`name (1).ext`), System-Dateiimport und nativer Teilen-Export

### Portweiterleitung

- Lokale (`-L`), entfernte (`-R`) und dynamische (`-D` SOCKS5) Weiterleitung gebunden an eine aktive SSH-Verbindung
- Gespeicherte Regeln pro Host (über Cloud-Sync synchronisiert) neben temporären Regeln für die aktuelle Verbindung
- Standardmäßig nur auf Loopback (`127.0.0.1` / `::1`) gebunden; lokale und entfernte Regeln können pro Regel externe Schnittstellen (`0.0.0.0` / `::`) aktivieren, dynamisches SOCKS5 bleibt stets auf Loopback beschränkt
- Portkonflikt-Erkennung, Ziel-Erreichbarkeit und Ein-Tipp-Kopie der Listen-Adresse

### Schlüssel und Sicherheit

- Import verschlüsselter oder unverschlüsselter PEM- und OpenSSH-Privatschlüssel (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`) oder Offline-Erzeugung von `Ed25519`-Schlüsselpaaren auf dem Gerät
- Anzeige von `SHA256`-Fingerabdrücken und Algorithmen sowie Ein-Tipp-Kopie des OpenSSH-Public-Keys
- Getrennte Entscheidungen zum Speichern von Host-Profil, Kontopasswort und Schlüssel-Passphrase
- **Biometrische Sperre** (**Einstellungen → Biometrische Sperre**): Schützt App-Start und Rückkehr in den Vordergrund per Face ID oder Fingerabdruck mit Gerätecode-Fallback

### Personalisierung und adaptives Layout

- 33 integrierte dunkle und helle Themes wie bei OxideTerm Desktop, inklusive schreibgeschützter Vorschauen für Terminal, Host-Liste und SFTP
- Einstellbare Glas-Transparenz und automatische Berücksichtigung von „Bewegung reduzieren“
- Vier integrierte Terminalschriften (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) mit CJK- und Nerd-Fonts-Abdeckung
- **Adaptives Breitbild-Layout** (`>= 840dp` auf iPad und Querformat-Tablets): Ersetzt das untere Dock durch eine linke Seitenleiste mit Sitzungswechsler, zentriert Sheets als kompakte Dialoge, begrenzt Listen- und Formularbreiten und klappt Terminal-/SFTP-Sitzungskapseln zu Inline-Tab-Leisten auf
- 12 Oberflächensprachen (Englisch, vereinfachtes Chinesisch, traditionelles Chinesisch, Japanisch, Koreanisch, Französisch, Deutsch, Italienisch, Spanisch, Portugiesisch, brasilianisches Portugiesisch, Vietnamesisch) oder Systemsprache

---

## Datenschutz und Sicherheit

- Gespeicherte Passwörter, private Schlüssel und Passphrasen liegen im System-Keystore (iOS Keychain oder Android Keystore). Host-Profile und Workspace-Dateien enthalten nur unkritische Metadaten und Schlüssel-IDs.
- Einmalpasswörter, `keyboard-interactive`-Antworten, Mosh-Bootstrap-Sitzungsschlüssel und nicht gespeicherte Passphrasen werden niemals in Host-Profile, Protokolle oder Verläufe geschrieben und nach Abschluss oder Abbruch der Authentifizierung freigegeben. (Da Dart-Strings vom Garbage Collector verwaltet werden, ist ein sicheres Überschreiben im Speicher nicht garantierbar.)
- Host-Schlüssel werden über einen gemeinsamen `known_hosts`-Speicher für SSH-Terminals, Mosh-SSH-Bootstrap, SFTP, Jump-Hosts und Portweiterleitungen geprüft. Ein geänderter Host-Schlüssel blockiert die Verbindung bis zur ausdrücklichen Bestätigung.
- Portweiterleitungen binden standardmäßig nur an Loopback, sodass weitergeleitete Dienste nicht unbeabsichtigt im lokalen Netz erreichbar sind.
- Alle SSH-, Mosh-, Telnet-, SFTP- und Weiterleitungsoperationen laufen im Prozess über typisierte APIs, ohne lokale Shell-Befehle auszuführen.

---

## Aus dem Quellcode bauen

Benötigt werden Flutter (`>=3.50.0`, Dart `^3.14.0`) und Rust mit den gewünschten Zielarchitekturen sowie Xcode für iOS oder Android SDK und NDK für Android. Flutter baut die nativen Rust-Bibliotheken automatisch über `hook/build.dart`.

```bash
# Abhängigkeiten installieren und Lokalisierungen erzeugen
flutter pub get
flutter gen-l10n

# Auf Simulator, Emulator oder verbundenem Gerät starten
flutter run

# Statische Analyse und Tests ausführen
flutter analyze
flutter test
```

### Aufbau

`SshConnections` verwaltet aktive Verbindungen per Laufzeit-UUID statt über eine Seite oder einen Hostnamen. SSH-Terminals, SFTP-Ansichten, aktive Übertragungen und Portweiterleitungen halten jeweils eigene Referenzen; das Schließen eines Verbrauchers beeinträchtigt die anderen nicht. Mosh- und Telnet-Sitzungen nutzen isolierte Träger und berühren beim Schließen keine SSH-Verbindungen zum selben Host.

```text
lib/
├── ssh/            # Verbindungsregister, Jump-Hosts, known_hosts, Zugangsdaten, -L/-R/-D-Weiterleitungen
├── protocols/      # Reiner Dart RFC-854-Telnet-Client und Mosh-UDP-Sitzungsverwaltung
├── terminal/       # Mobiler Terminal-Controller, Hervorhebungen, Suche und VT-Integration
├── files/          # SFTP-Warteschlange, Konflikt-/Resume-Prüfung, Remote-Text-I/O, lokaler Zwischenspeicher
├── cloud_sync/     # Verschlüsselte v3-Cloud-Adapter, FFI-Replica-Bridge und Sync-Worker
├── workspace/      # SSH-/Mosh-/Telnet-Profile, Gruppen, Lesezeichen, Schnellbefehle, Tunnelregeln
├── screens/        # Ansichten für Hosts, Dateien, Schlüssel, Einstellungen, Terminal, SFTP, Remote-Editor, Tunnel
├── design/         # 33 Farbpaletten, Glasflächen, adaptives Layout, Dock und Animationen
├── settings/       # App-Einstellungen, biometrische Sperre und Hintergrundbild-Speicher
└── l10n/           # ARB-Sprachkataloge für alle unterstützten Sprachen
native/
├── cloud_sync/     # Rust-v3-CRDT-Sync-Kern und FFI-Bridge
└── terminal_regex/ # Rust-Regex-Engine für Terminalsuche und Hervorhebungen
third_party/
└── xterm/          # lollipopkits xterm.dart-Fork mit lokalen Patches
```

---

## Danksagung

OxideTerm Mobile baut auf diesen Open-Source-Projekten und Schriftarten auf:

- [dartssh2](https://pub.dev/packages/dartssh2): SSHv2, SFTP und Portweiterleitung in reinem Dart
- [dart_mosh](https://pub.dev/packages/dart_mosh): Mosh-Transport in reinem Dart
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) von xuty und [lollipopkits Fork für ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): Unsere Terminal-Engine basiert auf diesem Fork mit [lokalen Patches](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): Ed25519-Kryptografie in Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): iOS Keychain- und Android Keystore-Speicher
- [local_auth](https://pub.dev/packages/local_auth): Face ID, Fingerabdruck und Gerätecode-Authentifizierung
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) und [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): integrierte Terminalschriften

---

## Lizenz und Hinweise

Der eigene Anwendungscode von OxideTerm Mobile steht unter der [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE). Drittanbieter-Komponenten werden unter ihren jeweiligen Lizenzen verteilt.

Unter **Einstellungen → Über → Open-Source-Lizenzen** lassen sich die enthaltenen Lizenztexte offline nach Komponentenname durchsuchen. Eine Suche nach `ServerBox` zeigt beispielsweise die [MIT-Lizenz und den Copyright-Hinweis](../../third_party/xterm/LICENSE) des xterm.dart-Forks. Weitere Angaben zu Komponenten und Schriften stehen in den [Drittanbieter-Hinweisen](../../assets/licenses/NOTICE.txt).

Verwende OxideTerm Mobile ausschließlich auf Systemen, die dir gehören oder für die du eine Zugriffsberechtigung besitzt.
