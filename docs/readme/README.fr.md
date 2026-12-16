<div align="center">

# OxideTerm Mobile

**Un client SSH natif pour iOS, iPadOS et Android.**

SSH · Mosh · Telnet · SFTP · édition distante · redirection de ports · synchronisation cloud

[![Dernière version](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Plateformes](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![Licence](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![Communauté LINUX DO](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![Communauté WeChat](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Télécharger**](#install) ·
[**Guide de synchronisation**](#desktop-sync) ·
[**Documentation**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Signaler un problème**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile : hôtes, terminal et SFTP" width="920">

</div>

---

## Qu'est-ce qu'OxideTerm Mobile

OxideTerm Mobile est le compagnon iOS, iPadOS et Android de la famille [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm), conçu avec Flutter et Rust. Il sépare les hôtes, les fichiers, les clés et les réglages dans des vues dédiées tout en partageant les connexions SSH actives en arrière-plan, et s'adapte naturellement du smartphone à la tablette en mode paysage.

## Pourquoi choisir OxideTerm Mobile

- **Une seule connexion pour tout faire.** Les terminaux SSH, les répertoires SFTP, les transferts de fichiers et les redirections de ports partagent une même connexion SSH identifiée par son ID d'exécution. Fermer un terminal n'interrompt ni les transferts ni les tunnels, et revenir à la liste des hôtes ne vous déconnecte pas.
- **Pensé pour les réseaux mobiles.** Utilisez SSH standard avec sondes heartbeat, ou ouvrez une session UDP **Mosh** qui résiste aux bascules Wi-Fi / cellulaire et affiche clairement l'état d'attente réseau.
- **Conçu pour le tactile, les tablettes et les claviers physiques.** Faites glisser la molette vernier pour déplacer le curseur caractère par caractère sans masquer la ligne, déployez la barre de touches à deux rangées pour les modificateurs et symboles, ou laissez les grands écrans (`>= 840dp`) passer automatiquement en barre latérale gauche, dialogues centrés et onglets de session en ligne.
- **Synchronisation bidirectionnelle avec OxideTerm Desktop.** Synchronisez hôtes, groupes, chemins de rebond, redirections de ports, commandes rapides et profils Mosh / Telnet sur huit services cloud avec le même format chiffré v3 — sans jamais envoyer vos mots de passe locaux ni vos clés privées.
- **L'apparence et les polices d'OxideTerm.** Intègre hors ligne les 33 thèmes de couleurs d'OxideTerm et quatre polices Nerd Fonts.

---

## Captures d'écran

### Éditeur distant, redirection de ports et thèmes

![Éditeur de texte distant, redirection de ports et 33 thèmes OxideTerm](../screenshots/editor-tunnels-themes.png)

### Mise en page adaptative grand écran (iPad et tablettes)

![Barre latérale gauche et onglets terminal en ligne sur iPad](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Installation

- **Android (ARM64)** : Téléchargez [OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk) ou parcourez [toutes les versions](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases).
- <a id="ios-install"></a>**iOS / iPadOS** : Téléchargez l’[IPA non signé](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa) et signez-le avec votre identifiant Apple dans AltStore, SideStore ou Sideloadly avant de l’installer.

<a id="desktop-sync"></a>

## Synchronisation manuelle avec OxideTerm Desktop

1. Sur ordinateur, synchronisez une première fois vers un espace v3 de votre choix. Sur mobile, dans **Réglages → Synchronisation cloud**, utilisez les mêmes service, compte, espace de noms et mot de passe de synchronisation. Le jeton ou mot de passe du service est distinct.
2. Pour importer certains hôtes SSH, sélectionnez-les dans l’aperçu et ajoutez-les. Les hôtes existants et le cloud restent inchangés.
3. Pour synchroniser dans les deux sens, autorisez la lecture et l’écriture. Vérifiez les changements et suppressions des deux côtés, résolvez les conflits et confirmez. Relancez la synchronisation sur ordinateur.

Choisissez les clés des hôtes et des rebonds sur chaque appareil. Les mots de passe de connexion enregistrés et clés privées restent locaux. Les commandes rapides sont synchronisées : n’y mettez aucun secret.

Dans **Clés**, associez une clé locale à plusieurs hôtes SSH, rebonds ou profils Mosh.

---

## Fonctionnalités

### Hôtes, protocoles et synchronisation cloud

- Organisez vos profils **SSH**, **Mosh** et **Telnet** par groupes, recherchez et filtrez la liste des hôtes, ou ouvrez une connexion SSH temporaire sans l'enregistrer
- **SSH** : authentification par mot de passe (enregistré, demandé à chaque connexion ou mot de passe vide explicite), clés privées gérées et dialogues `keyboard-interactive` multi-étapes (2FA / OTP)
- **Hôtes de rebond (Jump hosts)** : configurez un chemin ordonné de rebonds avant la connexion, avec authentification distincte par saut et test de chemin identifiant précisément le saut en échec
- **Mosh** : connectez-vous via un profil Mosh dédié ou via **Ouvrir avec Mosh** depuis n'importe quel hôte SSH direct ; lance `mosh-server` sur un canal SSH éphémère, garde la clé de session uniquement en mémoire, réassocie les sockets UDP locaux à la reprise du réseau et propose un basculement explicite **Passer en SSH** si le lancement ou l'UDP échoue
- **Telnet** : client RFC 854 pur Dart (`NAWS`, `TTYPE`, `ECHO`, `SGA`) avec fins de ligne d'entrée/sortie configurables (`LF`, `CRLF`, `CR` ou inchangé)
- **Synchronisation cloud** (**Réglages → Synchronisation cloud**) : l’import en lecture seule ajoute les hôtes SSH, leurs groupes et chemins de rebond. La synchronisation manuelle bidirectionnelle inclut aussi les redirections de ports, commandes rapides et profils Mosh et Telnet. Préparez chaque résolution de conflit avant de confirmer, et reprenez les envois interrompus dans le même espace. Prend en charge HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (API compatible GitHub), GitHub Gist, Dropbox, OneDrive et Google Drive. Les mots de passe, jetons et clés privées locaux ne sont jamais publiés.

  Dropbox, OneDrive et Google Drive utilisent un jeton d'accès saisi manuellement. Pour un dossier d'application, utilisez un jeton émis pour la même application cloud et le même compte que sur la version bureau.
- Maintenez plusieurs connexions indépendantes en parallèle — y compris plusieurs connexions vers le même serveur — et vérifiez chaque terminal, vue SFTP, transfert et tunnel impacté avant de déconnecter

### Terminal

- Émulation VT basée sur le fork `xterm.dart` maintenu par lollipopkit (auteur de ServerBox), enrichi des adaptations mobiles d'OxideTerm
- Menu supérieur droit compact regroupant outils, réglages de session et déconnexion sans masquer la sortie
- Molette de curseur vernier pour un déplacement horizontal précis sans cacher l'invite
- Barre de touches extensible sur deux rangées avec `Esc`, `Tab`, `Ctrl`, `Alt` (appui simple pour la touche suivante, double appui pour verrouiller), flèches, `Home`/`End`, `PgUp`/`PgDn` et symboles shell courants ; masquée automatiquement sur grand écran avec un clavier physique
- Confirmation préalable avant de coller un texte contenant des sauts de ligne
- Police, taille (`8–32 pt`), forme du curseur (bloc, souligné, barre) et clignotement réglables
- **Image de fond du terminal** (**Réglages → Apparence**) : choisissez une image locale, réglez l'intensité, sélectionnez l'un des quatre modes d'ajustement (**Couvrir**, **Contenir**, **Étirer**, **Mosaïque**) et déplacez le point focal interactif pour cadrer la zone exacte à afficher
- **Surlignage du terminal** (**Réglages → Surlignage du terminal**) : règles par mots-clés ou expressions régulières avec priorités et coloration sémantique, surchargeables par session depuis le menu du terminal
- **Rechercher dans le terminal** : recherche dans la sortie actuelle à travers les retours à la ligne automatiques, avec sensibilité à la casse et regex
- **Commandes rapides** (**Réglages → Commandes rapides**) : enregistrez des commandes sur une ligne globales ou par hôte avec favoris ; préremplissez un brouillon et appuyez sur **Insérer** sans envoyer Entrée

### Fichiers, favoris et édition de texte à distance

- Explorateur SFTP associé à une zone locale de transit sur l'appareil, accessible depuis **Fichiers** ou directement depuis une connexion SSH active
- Fil d'Ariane, résolution des liens symboliques, affichage des permissions POSIX, tailles et dates de modification
- **Favoris de répertoires par hôte** : ajoutez une étoile à n'importe quel dossier distant pour y accéder directement depuis l'onglet **Fichiers** (en réutilisant une session ouverte ou en connectant automatiquement) ou depuis la barre d'accès rapide SFTP
- **Aperçu et édition de texte distant sur place** (jusqu'à `4 MiB` UTF-8) : s'ouvre en lecture seule pour éviter toute modification accidentelle au défilement, puis bascule sur place en édition avec rechercher/remplacer, annuler/rétablir, barre de symboles, coloration légère des fichiers de configuration, retour à la ligne, conservation du `UTF-8 BOM` et des fins de ligne `LF`/`CRLF`, détection de conflit de version distante et renommage atomique via fichier temporaire avec repli en écriture directe
- File de transferts pour envois et téléchargements avec débit en direct, progression, annulation, redémarrage, reprise par décalage (vérifiée via métadonnées et clé d'hôte) et récupération après redémarrage de l'application
- Gestion des conflits d'envoi (écraser ou conserver les deux, `name (1).ext`), import depuis le sélecteur système et export via la feuille de partage native

### Redirection de ports

- Redirections locale (`-L`), distante (`-R`) et dynamique (`-D` SOCKS5) liées à une connexion SSH active
- Règles enregistrées par hôte (synchronisées dans le cloud) et règles temporaires propres à la connexion en cours
- Écoute sur loopback (`127.0.0.1` / `::1`) par défaut ; les règles locales et distantes peuvent autoriser les interfaces externes (`0.0.0.0` / `::`), tandis que SOCKS5 dynamique reste strictement en loopback
- Détection de conflit de port, état d'accessibilité de la cible et copie en un geste de l'adresse d'écoute

### Clés et sécurité

- Importation de clés privées PEM et OpenSSH (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`), chiffrées ou non, ou génération hors ligne de paires de clés `Ed25519` sur l'appareil
- Affichage des empreintes `SHA256` et algorithmes, copie en un geste de la clé publique OpenSSH
- Choix indépendants pour enregistrer le profil d'hôte, le mot de passe du compte et la phrase secrète de la clé
- **Verrouillage biométrique** (**Réglages → Verrouillage biométrique**) : protège l'ouverture et le retour au premier plan avec Face ID ou empreinte digitale, avec repli sur le code système

### Personnalisation et mise en page adaptative

- 33 thèmes sombres et clairs partagés avec OxideTerm Desktop, avec aperçus en lecture seule du terminal, de la liste d'hôtes et du SFTP
- Transparence du verre réglable et respect automatique du réglage système « Réduire les animations »
- Quatre polices terminal intégrées (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) couvrant les caractères CJK et les icônes Nerd Fonts
- **Mise en page adaptative grand écran** (`>= 840dp` sur iPad et tablettes paysage) : remplace le dock inférieur par une barre latérale gauche avec sélecteur de sessions actives, centre les feuilles en dialogues compacts, limite la largeur des listes/formulaires et déploie les capsules de session en onglets en ligne
- 12 langues d'interface intégrées (anglais, chinois simplifié, chinois traditionnel, japonais, coréen, français, allemand, italien, espagnol, portugais, portugais brésilien, vietnamien) ou suivi de la langue système

---

## Confidentialité et sécurité

- Les mots de passe enregistrés, clés privées et phrases secrètes sont conservés dans le trousseau système (iOS Keychain ou Android Keystore). Les profils d'hôtes et fichiers d'espace de travail ne stockent que des métadonnées non sensibles et des identifiants de clés.
- Les mots de passe à usage unique, réponses `keyboard-interactive`, clés de session d'amorçage Mosh et phrases secrètes non enregistrées ne sont jamais écrits dans les profils, journaux ou historiques, et leurs références sont libérées dès la fin ou l'annulation de l'authentification. (Les chaînes Dart étant gérées par le ramasse-miettes, la mise à zéro en place de la mémoire ne peut être garantie.)
- Les clés d'hôte sont vérifiées dans un registre `known_hosts` partagé entre terminaux SSH, amorçage SSH de Mosh, SFTP, rebonds et redirections de ports. Toute clé d'hôte modifiée bloque la connexion jusqu'à confirmation explicite.
- Les règles de redirection de ports écoutent par défaut uniquement sur loopback afin de ne pas exposer vos services sur le réseau local sans choix explicite.
- Toutes les opérations SSH, Mosh, Telnet, SFTP et de redirection s'exécutent dans le processus via des API typées, sans jamais invoquer de commande shell locale.

---

## Compiler depuis les sources

Vous avez besoin de Flutter (`>=3.50.0`, Dart `^3.14.0`) et de Rust avec les cibles visées, ainsi que de Xcode pour iOS ou du SDK/NDK Android pour Android. Flutter compile automatiquement les bibliothèques natives Rust via `hook/build.dart`.

```bash
# Installer les dépendances et générer les traductions
flutter pub get
flutter gen-l10n

# Lancer sur simulateur, émulateur ou appareil connecté
flutter run

# Lancer l'analyse statique et les tests
flutter analyze
flutter test
```

### Architecture

`SshConnections` gère les connexions actives par UUID d'exécution plutôt que par page ou nom d'hôte. Les sessions terminal SSH, vues SFTP, transferts actifs et règles de redirection détiennent chacun une référence indépendante ; fermer un consommateur n'affecte jamais les autres. Les sessions Mosh et Telnet possèdent des transporteurs isolés et leur fermeture n'affecte jamais les sessions SSH sur le même hôte.

```text
lib/
├── ssh/            # Registre de connexions, jump hosts, known_hosts, identifiants, redirections -L/-R/-D
├── protocols/      # Client Telnet RFC 854 pur Dart et gestionnaire de sessions UDP Mosh
├── terminal/       # Contrôleur terminal mobile, surlignage, recherche et intégration VT
├── files/          # File SFTP, vérifications de conflits/reprise, E/S texte distant, transit local
├── cloud_sync/     # Adaptateurs cloud chiffrés v3, pont FFI et worker de synchronisation
├── workspace/      # Profils SSH / Mosh / Telnet, groupes, favoris, commandes rapides, tunnels
├── screens/        # Vues Hôtes, Fichiers, Clés, Réglages, Terminal, SFTP, Éditeur distant et Tunnels
├── design/         # 33 palettes, surfaces en verre, mise en page adaptative, dock et animations
├── settings/       # Préférences, verrouillage biométrique et stockage d'image de fond
└── l10n/           # Catalogues ARB pour toutes les langues d'interface
native/
├── cloud_sync/     # Noyau Rust de synchronisation CRDT chiffré v3 et pont FFI
└── terminal_regex/ # Moteur regex Rust pour la recherche et le surlignage terminal
third_party/
└── xterm/          # Fork xterm.dart de lollipopkit avec correctifs locaux
```

---

## Crédits

OxideTerm Mobile s'appuie sur ces projets open source et polices :

- [dartssh2](https://pub.dev/packages/dartssh2) : SSHv2, SFTP et redirection de ports en pur Dart
- [dart_mosh](https://pub.dev/packages/dart_mosh) : transport Mosh en pur Dart
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) par xuty et [le fork de lollipopkit utilisé par ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272) : notre moteur terminal repose sur ce fork avec des [correctifs locaux](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl) : cryptographie Ed25519 en Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage) : stockage sécurisé iOS Keychain et Android Keystore
- [local_auth](https://pub.dev/packages/local_auth) : authentification Face ID, empreinte digitale et code de l'appareil
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) et [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) : polices terminal intégrées

---

## Licence et mentions

Le code applicatif propre à OxideTerm Mobile est publié sous licence [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE). Les composants tiers sont distribués selon leurs licences respectives.

Dans **Réglages → À propos → Licences open source**, recherchez un composant par son nom pour lire le texte complet de sa licence hors ligne. Par exemple, recherchez `ServerBox` pour consulter la [licence MIT et mention de copyright](../../third_party/xterm/LICENSE) du fork xterm.dart. Consultez les [mentions tierces](../../assets/licenses/NOTICE.txt) pour l'attribution des composants et polices.

Utilisez OxideTerm Mobile uniquement sur des systèmes qui vous appartiennent ou auxquels vous êtes autorisé à accéder.
