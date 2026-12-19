<div align="center">

# OxideTerm Mobile

**Un client SSH nativo per iOS, iPadOS e Android.**

SSH · Mosh · Telnet · SFTP · modifica remota · port forwarding · sincronizzazione cloud

[![Ultima versione](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Piattaforme](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![Licenza](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![Community LINUX DO](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![Community WeChat](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Download**](#install) ·
[**Guida alla sincronizzazione**](#desktop-sync) ·
[**Documentazione**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Feedback**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile: host, terminale e SFTP" width="920">

</div>

---

## Cos'è OxideTerm Mobile

OxideTerm Mobile è il compagno per iOS, iPadOS e Android della famiglia [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm), sviluppato con Flutter e Rust. Separa host, file, chiavi e impostazioni in viste dedicate condividendo al di sotto le connessioni SSH attive, e si adatta in modo fluido dagli smartphone ai tablet in orizzontale.

## Perché OxideTerm Mobile

- **Connettiti una volta, usa tutto.** Terminali SSH, directory SFTP, trasferimenti di file e port forwarding condividono un'unica connessione SSH tramite ID di esecuzione. Chiudere un terminale lascia attivi trasferimenti e tunnel, e tornare alla lista degli host non disconnette la sessione.
- **Progettato per le reti mobili.** Usa SSH standard con controllo heartbeat oppure apri una sessione UDP **Mosh** che sopravvive al passaggio tra Wi-Fi e rete cellulare mostrando chiaramente lo stato di attesa.
- **Pensato per touchscreen, tablet e tastiere fisiche.** Trascina la ghiera vernier per spostare il cursore carattere per carattere senza coprire la riga, espandi la barra tasti a due righe per modificatori e simboli, oppure lascia che gli schermi ampi (`>= 840dp`) passino automaticamente a barra laterale sinistra, finestre centrate e schede sessione in linea.
- **Sincronizzazione bidirezionale con OxideTerm Desktop.** Sincronizza host, gruppi, percorsi jump, port forwarding, comandi rapidi e profili Mosh e Telnet su otto backend cloud usando lo stesso formato cifrato v3.
- **Condivide stile e font di OxideTerm.** Include offline tutti i 33 temi colore di OxideTerm e quattro Nerd Fonts.

---

## Screenshot

### Editor di testo remoto, port forwarding e temi

![Editor di testo remoto, port forwarding e 33 temi OxideTerm](../screenshots/editor-tunnels-themes.png)

### Layout adattivo per schermi ampi (iPad e tablet)

![Barra laterale sinistra e schede terminale in linea su iPad](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Installazione

- **Android (ARM64)**: Scarica [OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk) oppure sfoglia [tutte le versioni](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases).
- <a id="ios-install"></a>**iOS / iPadOS**: Scarica il [file IPA non firmato](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa) e firmalo con il tuo ID Apple in AltStore, SideStore o Sideloadly prima di installarlo.

<a id="desktop-sync"></a>

## Sincronizzazione manuale con OxideTerm Desktop

1. Sul computer sincronizza una volta con uno spazio v3 a tua scelta. Sul telefono, in **Impostazioni → Sincronizzazione cloud**, usa lo stesso servizio, account, spazio dei nomi e password di sincronizzazione. Il token o la password del servizio va inserito separatamente.
2. Per importare solo alcuni host SSH, selezionali nell’anteprima e aggiungili. Gli host esistenti e il cloud non cambiano.
3. Per la sincronizzazione bidirezionale, concedi accesso in lettura e scrittura. Controlla modifiche ed eliminazioni su entrambi i lati, risolvi i conflitti e conferma. Sincronizza di nuovo sul computer.

La sincronizzazione delle password con crittografia end-to-end è disattivata per impostazione predefinita. Abilita le credenziali sensibili sul desktop e sincronizza, poi attiva **Sincronizza password di accesso** sul telefono per questa operazione. Le chiavi private restano locali. Non inserire segreti nei comandi rapidi sincronizzati.

In **Chiavi** puoi associare una chiave locale a più host SSH, salti o profili Mosh.

---

## Funzionalità

### Host, protocolli e sincronizzazione cloud

- Organizza profili salvati **SSH**, **Mosh** e **Telnet** in gruppi, cerca e filtra la lista degli host oppure apri una connessione SSH temporanea senza salvarla
- **SSH**: accesso con password (salvata, richiesta a ogni connessione o password vuota esplicita), chiavi private gestite e autenticazione `keyboard-interactive` a più passaggi (2FA / OTP)
- **Jump host**: configura un percorso ordinato di jump host prima di connetterti, con autenticazione separata per ogni hop e test del percorso che individua il punto di errore
- **Mosh**: connettiti tramite profili Mosh dedicati o **Apri con Mosh** da qualsiasi host SSH diretto; avvia `mosh-server` tramite un canale SSH temporaneo, conserva la chiave di sessione solo in memoria, riassocia i socket UDP locali al ripristino della rete e offre un fallback esplicito **Passa a SSH** se l'avvio o UDP falliscono
- **Telnet**: client RFC 854 in puro Dart (`NAWS`, `TTYPE`, `ECHO`, `SGA`) con terminatori di riga configurabili in ingresso e uscita (`LF`, `CRLF`, `CR` o invariato)
- **Sincronizzazione cloud** (**Impostazioni → Sincronizzazione cloud**): l’importazione in sola lettura aggiunge host SSH, gruppi e percorsi di salto. La sincronizzazione bidirezionale manuale include anche port forwarding, comandi rapidi e profili Mosh e Telnet. Prepara ogni scelta sui conflitti prima di confermare e riprendi i caricamenti interrotti nello stesso spazio. Supporta HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (API compatibile GitHub), GitHub Gist, Dropbox, OneDrive e Google Drive.

  Dropbox, OneDrive e Google Drive usano un token di accesso inserito manualmente. Per una cartella app, usa un token emesso per la stessa app cloud e lo stesso account usati su desktop.
- Mantieni più connessioni indipendenti in parallelo — incluse più connessioni verso lo stesso server — e verifica tutti i terminali, le viste SFTP, i trasferimenti e i tunnel interessati prima di disconnettere

### Terminale

- Emulazione VT basata sul fork di `xterm.dart` mantenuto da lollipopkit (autore di ServerBox), con ulteriori adattamenti mobili di OxideTerm
- Menu compatto in alto a destra per strumenti, impostazioni di sessione e disconnessione senza coprire l'output
- Ghiera vernier per spostare orizzontalmente il cursore con precisione senza coprire il prompt
- Barra tasti espandibile su due righe con `Esc`, `Tab`, `Ctrl`, `Alt` (un tocco per il tasto successivo, doppio tocco per bloccare), frecce, `Home`/`End`, `PgUp`/`PgDn` e simboli shell comuni; si nasconde automaticamente sugli schermi ampi con tastiera fisica
- Conferma prima di incollare testo contenente interruzioni di riga
- Famiglia e dimensione del font (`8–32 pt`), forma del cursore (blocco, sottolineatura o barra) e lampeggio regolabili
- **Immagine di sfondo del terminale** (**Impostazioni → Aspetto**): scegli un'immagine locale, regola l'intensità, seleziona una delle quattro modalità di adattamento (**Copri**, **Contieni**, **Allunga**, **Affianca**) e trascina il selettore interattivo del punto focale per inquadrare la parte esatta della foto
- **Evidenziazioni del terminale** (**Impostazioni → Evidenziazioni terminale**): regole per parole chiave o regex con priorità e colorazione semantica, sovrascrivibili per sessione dal menu del terminale
- **Cerca nel terminale**: cerca nell'output corrente anche attraverso gli a capo automatici, con distinzione maiuscole/minuscole e regex
- **Comandi rapidi** (**Impostazioni → Comandi rapidi**): salva comandi su una riga per host o globali con preferiti; prepara la bozza e premi **Inserisci** senza inviare Invio

### File, segnalibri e modifica remota di testo

- Browser SFTP abbinato a un'area locale di staging sul dispositivo, accessibile da **File** o direttamente da una connessione SSH attiva
- Navigazione breadcrumb, risoluzione dei collegamenti simbolici, permessi POSIX, dimensioni e date di modifica
- **Segnalibri di directory per host**: aggiungi una stella a qualsiasi cartella remota per tornarci subito dalla scheda **File** (riutilizzando sessioni aperte o connettendosi automaticamente) o dalla barra rapida in SFTP
- **Anteprima e modifica remota di testo sul posto** (fino a `4 MiB` UTF-8): si apre in anteprima in sola lettura per evitare modifiche accidentali durante lo scorrimento, poi passa sul posto in modifica con trova e sostituisci, annulla/ripeti, barra simboli, evidenziazione leggera per file di configurazione, a capo automatico, preservazione di `UTF-8 BOM` e `LF`/`CRLF`, rilevamento conflitti di versione remota e rinomina atomica via file temporaneo con fallback in scrittura diretta
- Coda trasferimenti per upload e download con velocità in tempo reale, avanzamento, annullamento, riavvio, ripresa da offset (verificata su metadati e chiave host) e recupero dopo il riavvio dell'app
- Gestione conflitti in upload (sovrascrivi o mantieni entrambi, `name (1).ext`), importazione dal selettore di sistema ed esportazione tramite il foglio di condivisione nativo

### Port forwarding

- Inoltro locale (`-L`), remoto (`-R`) e dinamico (`-D` SOCKS5) associato a una connessione SSH attiva
- Regole salvate per host (sincronizzate nel cloud) insieme a regole temporanee per la connessione corrente
- Binding su loopback (`127.0.0.1` / `::1`) per impostazione predefinita; le regole locali e remote possono abilitare interfacce esterne (`0.0.0.0` / `::`), mentre SOCKS5 dinamico resta solo su loopback
- Rilevamento conflitti di porta, stato di raggiungibilità della destinazione e copia dell'endpoint con un tocco

### Chiavi e sicurezza

- Importa chiavi private PEM e OpenSSH (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`), cifrate o non cifrate, oppure genera coppie di chiavi `Ed25519` offline sul dispositivo
- Visualizza impronte `SHA256` e algoritmi, e copia la chiave pubblica OpenSSH con un tocco
- Scelte indipendenti per salvare profilo host, password dell'account e passphrase della chiave
- **Blocco biometrico** (**Impostazioni → Blocco biometrico**): protegge avvio e ritorno in primo piano con Face ID o impronta digitale, con fallback sul codice del dispositivo

### Personalizzazione e layout adattivo

- 33 temi scuri e chiari condivisi con OxideTerm Desktop, con anteprime in sola lettura per terminale, lista host e SFTP
- Traslucenza vetro regolabile e rispetto automatico dell'impostazione di sistema «Riduci movimento»
- Quattro font terminale inclusi (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) con copertura CJK e glifi Nerd Fonts
- **Layout adattivo per schermi ampi** (`>= 840dp` su iPad e tablet in orizzontale): sostituisce il dock inferiore con una barra laterale sinistra con selettore di sessioni attive, centra i fogli come dialoghi compatti, limita la larghezza di liste e moduli ed espande le pillole di sessione terminale/SFTP in schede in linea
- 12 cataloghi lingua dell'interfaccia (inglese, cinese semplificato, cinese tradizionale, giapponese, coreano, francese, tedesco, italiano, spagnolo, portoghese, portoghese brasiliano e vietnamita) oppure segue la lingua di sistema

---

## Privacy e sicurezza

- Password salvate, chiavi private e passphrase sono custodite nel keystore di sistema (iOS Keychain o Android Keystore). I profili host e i file dello spazio di lavoro salvano solo metadati non sensibili e ID delle chiavi.
- Password monouso, risposte `keyboard-interactive`, chiavi di sessione di avvio Mosh e passphrase non salvate non vengono mai scritte in profili, log o cronologia, e i riferimenti vengono rilasciati al termine o all'annullamento dell'autenticazione. (Le stringhe Dart sono gestite dal garbage collector e non garantiscono l'azzeramento in memoria sul posto.)
- Le chiavi host sono verificate tramite un archivio `known_hosts` condiviso tra terminali SSH, avvio SSH di Mosh, SFTP, jump host e port forwarding. Una chiave host modificata blocca la connessione fino alla conferma esplicita.
- Le regole di port forwarding ascoltano solo su loopback per impostazione predefinita, così i servizi inoltrati non risultano esposti sulla rete locale salvo attivazione esplicita per singola regola.
- Tutte le operazioni SSH, Mosh, Telnet, SFTP e di inoltro vengono eseguite in-process tramite API tipizzate senza invocare comandi shell locali.

---

## Compilare dai sorgenti

Servono Flutter (`>=3.50.0`, Dart `^3.14.0`) e Rust con i target desiderati, più Xcode per iOS o Android SDK e NDK per Android. Flutter compila automaticamente le librerie native Rust tramite `hook/build.dart`.

```bash
# Installa dipendenze e genera le localizzazioni
flutter pub get
flutter gen-l10n

# Avvia su simulatore, emulatore o dispositivo connesso
flutter run

# Esegui analisi statica e test
flutter analyze
flutter test
```

### Architettura

`SshConnections` gestisce le connessioni attive per UUID di esecuzione invece di legarle a una pagina o a un nome host. Sessioni terminale SSH, viste SFTP, trasferimenti attivi e regole di port forwarding mantengono ciascuno un riferimento indipendente; chiudere un consumatore non interrompe mai gli altri. Le sessioni Mosh e Telnet usano vettori isolati e chiuderle non influisce sulle sessioni SSH dello stesso host.

```text
lib/
├── ssh/            # Registro connessioni, jump host, known_hosts, credenziali, inoltri -L/-R/-D
├── protocols/      # Client Telnet RFC 854 in puro Dart e gestore sessioni UDP Mosh
├── terminal/       # Controller terminale mobile, evidenziazioni, ricerca e integrazione VT
├── files/          # Coda SFTP, controlli conflitti/ripresa, I/O testo remoto, staging locale
├── cloud_sync/     # Adattatori cloud cifrati v3, bridge FFI e worker di sincronizzazione
├── workspace/      # Profili SSH / Mosh / Telnet, gruppi, segnalibri, comandi rapidi, tunnel
├── screens/        # Viste Host, File, Chiavi, Impostazioni, Terminale, SFTP, Editor remoto e Tunnel
├── design/         # 33 palette, superfici vetro, layout adattivo, dock e animazioni
├── settings/       # Preferenze app, blocco biometrico e archiviazione immagine di sfondo
└── l10n/           # Cataloghi ARB per tutte le lingue dell'interfaccia
native/
├── cloud_sync/     # Core Rust di sincronizzazione CRDT cifrata v3 e bridge FFI
└── terminal_regex/ # Motore regex Rust per ricerca ed evidenziazioni del terminale
third_party/
└── xterm/          # Fork xterm.dart di lollipopkit con patch locali
```

---

## Crediti

OxideTerm Mobile si basa su questi progetti open source e font:

- [dartssh2](https://pub.dev/packages/dartssh2): SSHv2, SFTP e port forwarding in puro Dart
- [dart_mosh](https://pub.dev/packages/dart_mosh): trasporto Mosh in puro Dart
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) di xuty e [il fork di lollipopkit usato da ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): il nostro motore terminale si basa su questo fork e include [patch locali](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): crittografia Ed25519 in Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): archiviazione su iOS Keychain e Android Keystore
- [local_auth](https://pub.dev/packages/local_auth): autenticazione Face ID, impronta digitale e codice del dispositivo
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) e [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): font terminale inclusi

---

## Licenza e note

Il codice applicativo proprio di OxideTerm Mobile è rilasciato con licenza [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE). I componenti di terze parti sono distribuiti secondo le rispettive licenze.

In **Impostazioni → Informazioni → Licenze open source**, cerca per nome del componente per leggere offline i testi completi delle licenze. Ad esempio, cerca `ServerBox` per trovare la [licenza MIT e l'avviso di copyright](../../third_party/xterm/LICENSE) del fork di xterm.dart. Consulta le [note di terze parti](../../assets/licenses/NOTICE.txt) per l'attribuzione di componenti e font.

Usa OxideTerm Mobile solo su sistemi di tua proprietà o a cui sei autorizzato ad accedere.
