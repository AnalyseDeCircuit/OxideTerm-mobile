<div align="center">

# ⚡ OxideTerm Mobile

**A native SSH and SFTP client for iOS and Android.**

SSH · SFTP · port forwarding · key management

No account. No subscription. No telemetry.

[**Documentation**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**WeChat community**](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)

[English](README.md) | [简体中文](README.zh-Hans.md)

</div>

---

## What is OxideTerm Mobile

OxideTerm Mobile is an SSH and SFTP client for iOS and Android in the [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) family, built with Flutter. Instead of shrinking a desktop multi-pane window onto a phone screen, it separates hosts, files, keys and settings into dedicated views while sharing live SSH connections underneath.

## Why OxideTerm Mobile

- **Connect once, use everything.** Terminals, SFTP directories, file transfers and port forwards share one SSH connection by runtime ID. Closing a terminal leaves your transfers and forwards running, and returning to the host list doesn't disconnect you.
- **Built for touchscreens and external keyboards.** Drag the vernier dial to move the cursor character by character without covering the line you're editing, or expand the two-row keybar for modifiers, navigation keys and symbols. Connect a hardware keyboard and it switches to a compact bar.
- **Predictable when mobile networks drop.** Connections are probed with heartbeats. When a link drops, your terminal output and SFTP directory stay on screen; reconnecting signs in afresh without replaying commands, and interrupted transfers wait for you to resume or restart them.
- **Pure-Dart SSH.** SSH, SFTP and port forwarding run in process on `dartssh2` and `pinenacl`, with key generation, parsing and signing offloaded to background isolates so the UI stays responsive.
- **Shares OxideTerm's look and fonts.** Ships offline with all 33 OxideTerm color themes and four bundled Nerd Fonts.

---

## Features

### Hosts and connections

- Organize saved servers in groups, search and filter the host list, or open a temporary connection without saving it
- SSH sign-in with passwords (saved, asked on every connect, or an explicit empty password), managed private keys, and multi-round `keyboard-interactive` prompts (2FA / OTP)
- Configure a jump-host path before connecting, with separate sign-in for each hop and a test that pinpoints connection failures
- Under **Settings → Cloud sync**, import SSH hosts without writing to the cloud, or preview two-way changes to hosts, group membership and jump paths. Choose a version for each conflict before confirming. Interrupted uploads can resume in the same space. Supports HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (GitHub-compatible API), GitHub Gist, Dropbox, OneDrive and Google Drive. Local passwords, tokens and private keys are not published.

  Dropbox, OneDrive, and Google Drive use an access token entered manually. For an app folder, use a token issued for the same cloud app and account as on desktop.
- Open several connections at once — including independent connections to the same server — and switch between them from the session popover
- Disconnect confirmation that lists every open terminal, SFTP directory, active transfer and running port forward on that connection before closing it

### Terminal

- VT terminal emulation based on the `xterm.dart` fork maintained by ServerBox author lollipopkit, with further mobile adaptations by OxideTerm
- Vernier cursor dial for fine horizontal cursor movement without blocking the prompt
- Expandable two-row keybar with `Esc`, `Tab`, `Ctrl`, `Alt` (tap once for the next key, double-tap to lock), arrow keys, `Home`/`End`, `PgUp`/`PgDn` and common shell symbols
- Compact accessory bar mode for external Bluetooth and Smart Connector keyboards
- Multi-line paste confirmation before text containing newlines is sent to the shell
- Adjustable font family, font size (`8–32 pt`), cursor shape (block, underline or bar) and cursor blink
- In **Settings → Appearance**, choose a local image for the terminal from the system photo picker, preview and adjust its strength, or restore the theme’s solid color
- In **Settings → Terminal highlights**, set keyword or regex rules in priority order and enable semantic coloring. Use the terminal menu to change highlighting for just that session.
- Choose **… → Find in terminal** to search the current session’s output and jump between matches. Case-sensitive and regex searches work across soft wraps.
- Save single-line commands under **Settings → Quick commands**, set which host they are for, and mark favorites. In a terminal, **… → Quick commands** opens a draft; **Insert** pastes it without pressing Enter.

### Files and transfers

- SFTP browser paired with an on-device local staging area, accessible from the `Files` tab or directly from an active session
- Breadcrumb navigation, symlink resolution, POSIX permission display, file size and modification timestamps
- Built-in text preview for remote and local staged files, with binary detection
- Transfer queue for uploads and downloads with live speed, progress, cancel, restart and offset resume (checked against file metadata and the server's host key before continuing)
- Unfinished SFTP transfers return in **Files** after restarting the app; reconnect and choose when to resume
- Overwrite or keep-both (`name (1).ext`) conflict handling on upload
- Import files from the system picker and export downloaded files through the native share sheet

### Port forwarding

- Local (`-L`), remote (`-R`) and dynamic (`-D` SOCKS5) forwarding bound to an active SSH connection
- Saved per-host rules alongside temporary rules that live only for the current connection
- Loopback binding (`127.0.0.1` / `::1`) by default; local and remote rules can opt in to external interfaces (`0.0.0.0` / `::`), while dynamic SOCKS5 stays loopback-only
- Port-conflict detection, target-reachability status and one-tap endpoint copy

### Keys

- Import PEM and OpenSSH private keys (`Ed25519`, `RSA` and `ECDSA P-256 / P-384 / P-521`), encrypted or unencrypted
- Generate `Ed25519` key pairs offline on the device, with an optional passphrase
- View `SHA256` fingerprints and key algorithms, and copy the OpenSSH public key in one tap
- Separate choices for saving a host profile, saving an account password and saving a key passphrase

### Personalization

- 33 built-in dark and light themes shared with OxideTerm Desktop, with read-only previews for terminal, host list and SFTP
- Adjustable glass translucency and automatic respect for the system's reduced-motion setting
- Four bundled terminal fonts (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF` and `CaskaydiaCove NF`) with CJK and Nerd Font glyph coverage
- 11 interface languages (English, Simplified Chinese, Traditional Chinese, Japanese, Korean, French, German, Italian, Spanish, Brazilian Portuguese and Vietnamese), or follow the system language

---

## Privacy and security

- Saved passwords, private keys and key passphrases are stored in the system keystore (iOS Keychain or Android Keystore). Host profiles and workspace files store only non-sensitive metadata and key IDs.
- One-time passwords, `keyboard-interactive` answers and unsaved passphrases are never written to host profiles, logs or history, and references are dropped once authentication completes or is cancelled. (Dart strings are managed by the garbage collector and cannot guarantee in-place memory zeroization.)
- Host keys are checked against a shared `known_hosts` store across SSH terminals, SFTP, jump hosts and port forwards. You can trust a new key once for the current session or save it; a changed host key blocks the connection until you explicitly confirm replacement.
- Port-forwarding rules bind to loopback by default so forwarded services aren't exposed on local networks unless you enable external binding for a rule.
- All SSH, SFTP and forwarding operations run in process through typed Dart APIs without shelling out to local commands.

---

## Build from source

You need Flutter (`>=3.50.0`, Dart `^3.14.0`) and Rust with the targets you build for, plus Xcode for iOS or the Android SDK and NDK for Android. Flutter builds the Rust sync core automatically.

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

`SshConnections` manages live `SshConnection` instances by runtime UUID rather than tying connections to a page or hostname. Terminal sessions, SFTP directory views, active file transfers and port-forwarding rules each hold independent references on a connection; a connection closes automatically only when its last consumer is released, or when you disconnect it explicitly.

Jump hosts are connected in order, with each SSH hop opening a `direct-tcpip` channel to the next. Each connection tracks a generation counter so cancelled handshakes, stale heartbeat probes or timed-out `tcpip-forward` requests never affect a newer connection. After a reconnect, SFTP clients are reacquired on the new connection, and interrupted transfers stay paused until you choose to resume or restart them.

```text
lib/
├── ssh/            # Connection registry, jump hosts, known_hosts, credentials, -L/-R/-D forwards
├── terminal/       # Mobile terminal controller and VT integration
├── files/          # SFTP transfer queue, conflict/resume checks, local file staging
├── workspace/      # Host profiles, groups, session models, saved tunnel rules
├── screens/        # Hosts, Files, Keys, Settings, Terminal, SFTP and Tunnels views
├── design/         # 33 color palettes, glass surfaces, navigation dock and motion
├── settings/       # App preferences and settings controls
└── l10n/           # ARB catalogs for the 11 interface languages
third_party/
└── xterm/          # lollipopkit's xterm.dart fork, with local patches
```

---

## Credits

OxideTerm Mobile builds on these open-source projects and fonts:

- [dartssh2](https://pub.dev/packages/dartssh2): SSHv2, SFTP and port forwarding in pure Dart
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) by xuty and [lollipopkit's fork used by ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): our terminal engine is based on this fork and includes [local patches](third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): Ed25519 cryptography in Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): iOS Keychain and Android Keystore storage
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) and [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): bundled terminal fonts

---

## License and notices

OxideTerm Mobile's own application code is all rights reserved. Third-party components are distributed under their respective licenses.

In **Settings → About → Open-source licenses**, search by component name to read bundled license texts offline. For example, search for `ServerBox` to find the xterm.dart fork's [MIT license and copyright notice](third_party/xterm/LICENSE). See [third-party notices](assets/licenses/NOTICE.txt) for component and font attribution.

Use OxideTerm Mobile only on systems you own or are authorized to access.
