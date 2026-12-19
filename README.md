<div align="center">

# OxideTerm Mobile

**A native SSH client for iOS, iPadOS and Android.**

SSH · Mosh · Telnet · SFTP · remote editing · port forwarding · cloud sync

[![Latest release](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Platforms](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![License](https://img.shields.io/badge/license-MPL--2.0-blue)](LICENSE)
[![LINUX DO community](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![WeChat](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Download**](#install) ·
[**Sync guide**](#desktop-sync) ·
[**Documentation**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Feedback**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](README.md) | [简体中文](docs/readme/README.zh-Hans.md) | [繁體中文](docs/readme/README.zh-Hant.md) | [日本語](docs/readme/README.ja.md) | [한국어](docs/readme/README.ko.md) | [Français](docs/readme/README.fr.md) | [Deutsch](docs/readme/README.de.md) | [Español](docs/readme/README.es.md) | [Italiano](docs/readme/README.it.md) | [Português](docs/readme/README.pt-BR.md) | [Tiếng Việt](docs/readme/README.vi.md)

<img src="docs/screenshots/hero.png" alt="OxideTerm Mobile: hosts, terminal and SFTP on iPhone" width="920">

</div>

---

## What is OxideTerm Mobile

OxideTerm Mobile is the iOS, iPadOS and Android companion in the [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) family, built with Flutter and Rust. It separates hosts, files, keys and settings into focused views while sharing live SSH connections underneath, and adapts smoothly from phones to landscape tablets.

## Why OxideTerm Mobile

- **Connect once, use everything.** SSH terminals, SFTP directories, file transfers and port forwards share one SSH connection by runtime ID. Closing a terminal leaves transfers and forwards running, and returning to the host list doesn't disconnect you.
- **Built for mobile networks.** Use standard SSH with heartbeat probing, or open a **Mosh** UDP session that survives Wi-Fi/cellular switches and shows a clear status while waiting for the network.
- **Designed for touchscreens, tablets and hardware keyboards.** Drag the vernier dial to move the cursor character by character without covering the line, expand the two-row keybar for modifiers and symbols, or let wide screens (`>= 840dp`) switch automatically to a left sidebar, centered dialogs and inline session tabs.
- **Two-way sync with OxideTerm Desktop.** Sync hosts, groups, jump paths, port forwards, quick commands, Mosh profiles and Telnet profiles across eight cloud backends using the same encrypted v3 format.
- **Shares OxideTerm's look and fonts.** Ships offline with all 33 OxideTerm color themes and four bundled Nerd Fonts.

---

## Screenshots

### Remote text editor, port forwarding and themes

![Remote text editor, port forwarding and 33 OxideTerm themes](docs/screenshots/editor-tunnels-themes.png)

### Adaptive wide-screen layout (iPad & tablets)

![Adaptive wide-screen sidebar and inline terminal tabs on iPad](docs/screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Install

- **Android (ARM64)**: Download [OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk) or browse [all releases](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases).
- <a id="ios-install"></a>**iOS / iPadOS**: Download the [unsigned IPA](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa) and sign it with your Apple ID using AltStore, SideStore or Sideloadly before installing it on an iPhone or iPad.

<a id="desktop-sync"></a>

## Sync with OxideTerm Desktop

1. On desktop, sync once to a v3 space in storage you control. On mobile, open **Settings → Cloud sync**. Use the same storage, account, namespace and sync password. The storage password or token is separate.
2. To copy selected SSH hosts, preview the hosts and add the ones you want. This keeps existing hosts intact and writes nothing to the cloud.
3. For manual two-way sync, grant read and write access. Review changes and deletions on both sides, resolve conflicts and confirm. Sync again on desktop to receive mobile changes.

To include saved SSH, jump host and Mosh login passwords, enable **Sync sensitive credentials** on desktop, sync there, then turn on **Sync login passwords** on mobile for this run. This uses the same end-to-end encrypted v3 snapshot. The switch defaults to off and does not erase existing snapshots. Private keys stay local. Keep secrets out of quick commands, which sync as text.

After import, **Keys → Bind local key** lets you select multiple SSH hosts, individual jumps and Mosh profiles.

---

## Features

### Hosts, protocols and cloud sync

- Organize saved **SSH**, **Mosh** and **Telnet** profiles in groups, search and filter the host list, or open a temporary SSH connection without saving it
- **SSH**: sign in with passwords (saved, asked on every connect, or an explicit empty password), managed private keys, and multi-round `keyboard-interactive` prompts (2FA / OTP)
- **Jump hosts**: configure an ordered jump-host path before connecting, with separate sign-in for each hop and a path test that pinpoints failures
- **Mosh**: connect using dedicated Mosh profiles or **Open with Mosh** from any direct SSH host; bootstraps `mosh-server` over a short-lived SSH channel, keeps the session key in memory only, rebinds local UDP sockets on network resume, and offers an explicit **Switch to SSH** fallback if launch or UDP fails
- **Telnet**: pure-Dart RFC 854 client (`NAWS`, `TTYPE`, `ECHO`, `SGA`) with configurable input/output line endings (`LF`, `CRLF`, `CR`, or unchanged)
- **Cloud sync** (**Settings → Cloud sync**): Read-only import adds SSH hosts with groups and jump paths. Manual two-way sync also includes port forwards, quick commands, Mosh and Telnet profiles. Stage every conflict choice before confirming, and resume interrupted uploads in the same space. Supports HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (GitHub-compatible API), GitHub Gist, Dropbox, OneDrive and Google Drive.

  Dropbox, OneDrive, and Google Drive use an access token entered manually. For an app folder, use a token issued for the same cloud app and account as on desktop.
- Open multiple independent connections at once — including several connections to the same server — and review every affected terminal, SFTP directory, transfer and tunnel before disconnecting

### Terminal

- VT terminal emulation based on the `xterm.dart` fork maintained by ServerBox author lollipopkit, with further mobile adaptations by OxideTerm
- Compact top-right terminal menu for tools, session settings and disconnect actions without obscuring output
- Vernier cursor dial for fine horizontal cursor movement without blocking the prompt
- Expandable two-row keybar with `Esc`, `Tab`, `Ctrl`, `Alt` (tap once for the next key, double-tap to lock), arrow keys, `Home`/`End`, `PgUp`/`PgDn` and common shell symbols; automatically hides on wide screens when using a hardware keyboard
- Multi-line paste confirmation before text containing newlines is sent to the shell
- Adjustable font family, font size (`8–32 pt`), cursor shape (block, underline or bar) and cursor blink
- **Terminal background image** (**Settings → Appearance**): pick a local image, adjust strength, choose from four fit modes (**Cover**, **Contain**, **Stretch**, **Tile**) and drag the interactive focal-point picker to frame the exact part of the photo
- **Terminal highlights** (**Settings → Terminal highlights**): prioritized keyword or regex rules plus semantic coloring, with per-session overrides from the terminal menu
- **Find in terminal**: search current output across soft wraps with case-sensitive and regex matching
- **Quick commands** (**Settings → Quick commands**): save single-line commands per host or globally with favorites; draft and **Insert** without sending Enter

### Files, bookmarks and remote text editing

- SFTP browser paired with an on-device local staging area, accessible from **Files** or directly from an active SSH connection
- Breadcrumb navigation, symlink resolution, POSIX permission display, file size and modification timestamps
- **Per-host directory bookmarks**: star any remote directory to jump straight back to it from the **Files** tab (reusing open sessions or connecting automatically) or from the quick-jump strip inside SFTP
- **Remote text preview and in-place editor** (up to `4 MiB` UTF-8): opens in read-only preview to avoid accidental edits while scrolling, then switches in place to edit with find & replace, undo/redo and symbol bar, lightweight config highlighting, word-wrap toggle, `UTF-8 BOM` and `LF`/`CRLF` preservation, remote version conflict detection, and atomic temp-file rename with direct-write fallback
- Transfer queue for uploads and downloads with live speed, progress, cancel, restart, offset resume (verified against file metadata and host key) and recovery after app restart
- Overwrite or keep-both (`name (1).ext`) conflict handling on upload, system file import and native share-sheet export

### Port forwarding

- Local (`-L`), remote (`-R`) and dynamic (`-D` SOCKS5) forwarding bound to an active SSH connection
- Saved per-host rules (synced via cloud sync) alongside temporary rules for the current connection
- Loopback binding (`127.0.0.1` / `::1`) by default; local and remote rules can opt in to external interfaces (`0.0.0.0` / `::`), while dynamic SOCKS5 stays loopback-only
- Port-conflict detection, target-reachability status and one-tap endpoint copy

### Keys and security

- Import PEM and OpenSSH private keys (`Ed25519`, `RSA` and `ECDSA P-256 / P-384 / P-521`), encrypted or unencrypted, or generate `Ed25519` key pairs offline on the device
- View `SHA256` fingerprints and algorithms, and copy the OpenSSH public key in one tap
- Separate choices for saving a host profile, saving an account password and saving a key passphrase
- **Biometric lock** (**Settings → Biometric lock**): protect app launch and foreground resume with Face ID or fingerprint, with system passcode fallback

### Personalization and adaptive layout

- 33 built-in dark and light themes shared with OxideTerm Desktop, with read-only previews for terminal, host list and SFTP
- Adjustable glass translucency and automatic respect for the system's reduced-motion setting
- Four bundled terminal fonts (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF` and `CaskaydiaCove NF`) with CJK and Nerd Font glyph coverage
- **Adaptive wide-screen layout** (`>= 840dp` on iPad and landscape tablets): replaces the bottom dock with a left sidebar and active session switcher, centers sheets as compact dialogs, constrains list and form width, and expands terminal/SFTP session pills into inline tab strips
- 12 interface locale catalogs (English, Simplified Chinese, Traditional Chinese, Japanese, Korean, French, German, Italian, Spanish, Portuguese, Brazilian Portuguese and Vietnamese), or follow the system language

---

## Privacy and security

- Saved passwords, private keys and key passphrases are stored in the system keystore (iOS Keychain or Android Keystore). Host profiles and workspace files store only non-sensitive metadata and key IDs.
- One-time passwords, `keyboard-interactive` answers, Mosh bootstrap session keys and unsaved passphrases are never written to host profiles, logs or history, and references are dropped once authentication completes or is cancelled. (Dart strings are managed by the garbage collector and cannot guarantee in-place memory zeroization.)
- Host keys are checked against a shared `known_hosts` store across SSH terminals, Mosh SSH bootstrap, SFTP, jump hosts and port forwards. A changed host key blocks the connection until you explicitly confirm replacement.
- Port-forwarding rules bind to loopback by default so forwarded services aren't exposed on local networks unless you opt in per rule.
- All SSH, Mosh, Telnet, SFTP and forwarding operations run in process through typed APIs without shelling out to local commands.

---

## Build from source

You need Flutter (`>=3.50.0`, Dart `^3.14.0`) and Rust with the targets you build for, plus Xcode for iOS or the Android SDK and NDK for Android. Flutter builds the Rust native libraries automatically via `hook/build.dart`.

```bash
# Install dependencies and generate localizations
flutter pub get
flutter gen-l10n

# Run on a simulator, emulator or connected device
flutter run

# Run static analysis and tests
flutter analyze
flutter test
```

### How it fits together

`SshConnections` manages live connections by runtime UUID rather than tying connections to a page or hostname. SSH terminal sessions, SFTP directory views, active file transfers and port-forwarding rules each hold independent references on a connection; closing one consumer never disrupts the others. Mosh and Telnet sessions own isolated carriers so closing them never touches active SSH sessions on the same host.

```text
lib/
├── ssh/            # Connection registry, jump hosts, known_hosts, credentials, -L/-R/-D forwards
├── protocols/      # Pure-Dart RFC 854 Telnet client and Mosh UDP session manager
├── terminal/       # Mobile terminal controller, highlights, find and VT integration
├── files/          # SFTP transfer queue, conflict/resume checks, remote text I/O, local staging
├── cloud_sync/     # Encrypted v3 cloud storage adapters, FFI replica bridge and sync worker
├── workspace/      # SSH, Mosh, Telnet profiles, groups, bookmarks, quick commands, tunnel rules
├── screens/        # Hosts, Files, Keys, Settings, Terminal, SFTP, Remote Editor and Tunnels views
├── design/         # 33 color palettes, glass surfaces, adaptive layout, dock and motion
├── settings/       # App preferences, biometric lock gate and background image storage
└── l10n/           # ARB catalogs for all supported interface languages
native/
├── cloud_sync/     # Rust v3 encrypted CRDT sync core and FFI bridge
└── terminal_regex/ # Rust regex engine for terminal search and highlights
third_party/
└── xterm/          # lollipopkit's xterm.dart fork, with local patches
```

---

## Credits

OxideTerm Mobile builds on these open-source projects and fonts:

- [dartssh2](https://pub.dev/packages/dartssh2): SSHv2, SFTP and port forwarding in pure Dart
- [dart_mosh](https://pub.dev/packages/dart_mosh): pure-Dart Mosh mobile shell transport
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) by xuty and [lollipopkit's fork used by ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): our terminal engine is based on this fork and includes [local patches](third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): Ed25519 cryptography in Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): iOS Keychain and Android Keystore storage
- [local_auth](https://pub.dev/packages/local_auth): Face ID, fingerprint and device passcode authentication
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) and [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): bundled terminal fonts

---

## License and notices

OxideTerm Mobile's own application code is licensed under the [Mozilla Public License 2.0 (MPL-2.0)](LICENSE). Third-party components are distributed under their respective licenses.

In **Settings → About → Open-source licenses**, search by component name to read bundled license texts offline. For example, search for `ServerBox` to find the xterm.dart fork's [MIT license and copyright notice](third_party/xterm/LICENSE). See [third-party notices](assets/licenses/NOTICE.txt) for component and font attribution.

Use OxideTerm Mobile only on systems you own or are authorized to access.
