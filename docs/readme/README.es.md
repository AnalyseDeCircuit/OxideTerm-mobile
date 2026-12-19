<div align="center">

# OxideTerm Mobile

**Un cliente SSH nativo para iOS, iPadOS y Android.**

SSH · Mosh · Telnet · SFTP · edición remota · reenvío de puertos · sincronización en la nube

[![Última versión](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Plataformas](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![Licencia](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![Comunidad LINUX DO](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![Comunidad WeChat](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Descargar**](#install) ·
[**Guía de sincronización**](#desktop-sync) ·
[**Documentación**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Comentarios**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile: hosts, terminal y SFTP" width="920">

</div>

---

## Qué es OxideTerm Mobile

OxideTerm Mobile es la aplicación compañera para iOS, iPadOS y Android de la familia [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm), construida con Flutter y Rust. Separa hosts, archivos, claves y ajustes en vistas claras mientras comparte las conexiones SSH activas por debajo, y se adapta de forma fluida del teléfono a la tableta en horizontal.

## Por qué OxideTerm Mobile

- **Conéctate una vez y úsalo todo.** Los terminales SSH, directorios SFTP, transferencias de archivos y reenvíos de puertos comparten una misma conexión SSH por ID de ejecución. Cerrar un terminal no detiene transferencias ni túneles, y volver a la lista de hosts no te desconecta.
- **Pensado para redes móviles.** Usa SSH estándar con sondeo heartbeat o abre una sesión UDP **Mosh** que resiste cambios entre Wi-Fi y datos móviles mostrando un estado claro mientras espera la red.
- **Diseñado para pantalla táctil, tabletas y teclados físicos.** Arrastra el dial vernier para mover el cursor carácter a carácter sin tapar la línea, despliega la barra de teclas de dos filas para modificadores y símbolos, o deja que las pantallas anchas (`>= 840dp`) cambien automáticamente a barra lateral izquierda, diálogos centrados y pestañas de sesión en línea.
- **Sincronización bidireccional con OxideTerm Desktop.** Sincroniza hosts, grupos, rutas de salto, reenvíos de puertos, comandos rápidos y perfiles Mosh y Telnet en ocho proveedores en la nube con el mismo formato cifrado v3.
- **Comparte el aspecto y las fuentes de OxideTerm.** Incluye sin conexión los 33 temas de color de OxideTerm y cuatro fuentes Nerd Fonts.

---

## Capturas de pantalla

### Editor de texto remoto, reenvío de puertos y temas

![Editor de texto remoto, reenvío de puertos y 33 temas de OxideTerm](../screenshots/editor-tunnels-themes.png)

### Diseño adaptable para pantalla ancha (iPad y tabletas)

![Barra lateral izquierda y pestañas de terminal en línea en iPad](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Instalación

- **Android (ARM64)**: Descarga [OxideTerm-Mobile-v0.1.2-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.2/OxideTerm-Mobile-v0.1.2-android-arm64-v8a.apk) o consulta [todas las versiones](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases).
- <a id="ios-install"></a>**iOS / iPadOS**: Descarga la [IPA sin firmar](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.2/OxideTerm-Mobile-v0.1.2-ios-unsigned.ipa) y fírmala con tu Apple ID en AltStore, SideStore o Sideloadly antes de instalarla.

<a id="desktop-sync"></a>

## Sincronización manual con OxideTerm Desktop

1. Sincroniza una vez en el escritorio con un espacio v3 de tu elección. En **Ajustes → Sincronización en la nube**, usa el mismo servicio, cuenta, espacio de nombres y contraseña de sincronización. El token o la contraseña del servicio se introduce por separado.
2. Para importar solo algunos hosts SSH, selecciónalos en la vista previa y añádelos. No se modifican los hosts existentes ni la nube.
3. Para sincronizar en ambos sentidos, concede acceso de lectura y escritura. Revisa los cambios y borrados de ambos lados, resuelve los conflictos y confirma. Vuelve a sincronizar en el escritorio.

La sincronización de contraseñas con cifrado de extremo a extremo está desactivada por defecto. Activa las credenciales sensibles en el escritorio, sincroniza y elige **Sincronizar contraseñas de acceso** en el móvil para esta ocasión. Las claves privadas no se transfieren. No incluyas secretos en los comandos rápidos sincronizados.

En **Claves** puedes asociar una clave local a varios hosts SSH, saltos o perfiles Mosh.

---

## Características

### Hosts, protocolos y sincronización en la nube

- Organiza perfiles guardados de **SSH**, **Mosh** y **Telnet** en grupos, busca y filtra la lista de hosts, o abre una conexión SSH temporal sin guardarla
- **SSH**: inicio de sesión con contraseña (guardada, solicitada en cada conexión o contraseña vacía explícita), claves privadas gestionadas y autenticación `keyboard-interactive` de varias rondas (2FA / OTP)
- **Hosts de salto (Jump hosts)**: configura una ruta ordenada antes de conectar, con autenticación independiente por salto y una prueba de ruta que señala exactamente dónde falla
- **Mosh**: conéctate con perfiles Mosh dedicados o mediante **Abrir con Mosh** desde cualquier host SSH directo; inicia `mosh-server` sobre un canal SSH efímero, mantiene la clave de sesión solo en memoria, reasocia sockets UDP locales al volver la red y ofrece un cambio explícito **Cambiar a SSH** si falla el inicio o UDP
- **Telnet**: cliente RFC 854 en Dart puro (`NAWS`, `TTYPE`, `ECHO`, `SGA`) con saltos de línea configurables para entrada y salida (`LF`, `CRLF`, `CR` o sin cambios)
- **Sincronización en la nube** (**Ajustes → Sincronización en la nube**): la importación de solo lectura añade hosts SSH, grupos y rutas de salto. La sincronización bidireccional manual también incluye reenvíos de puertos, comandos rápidos y perfiles Mosh y Telnet. Prepara cada decisión de conflicto antes de confirmar y reanuda cargas interrumpidas en el mismo espacio. Compatible con HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (API compatible con GitHub), GitHub Gist, Dropbox, OneDrive y Google Drive.

  Dropbox, OneDrive y Google Drive usan un token de acceso introducido manualmente. Para una carpeta de aplicación, usa un token emitido para la misma aplicación en la nube y la misma cuenta que en el escritorio.
- Mantén varias conexiones independientes a la vez — incluidas varias hacia el mismo servidor — y revisa cada terminal, directorio SFTP, transferencia y túnel afectado antes de desconectar

### Terminal

- Emulación VT basada en el fork de `xterm.dart` mantenido por lollipopkit (autor de ServerBox), con adaptaciones móviles adicionales de OxideTerm
- Menú superior derecho compacto para herramientas, ajustes de sesión y desconexión sin tapar la salida
- Dial vernier para mover el cursor horizontalmente con precisión sin ocultar el prompt
- Barra de teclas desplegable de dos filas con `Esc`, `Tab`, `Ctrl`, `Alt` (un toque para la siguiente tecla, doble toque para bloquear), flechas, `Home`/`End`, `PgUp`/`PgDn` y símbolos habituales de shell; se oculta automáticamente en pantallas anchas al usar teclado físico
- Confirmación previa antes de pegar texto que contenga saltos de línea
- Familia y tamaño de fuente (`8–32 pt`), forma del cursor (bloque, subrayado o barra) y parpadeo ajustables
- **Imagen de fondo del terminal** (**Ajustes → Apariencia**): elige una imagen local, ajusta la intensidad, selecciona uno de cuatro modos (**Cubrir**, **Contener**, **Estirar**, **Mosaico**) y arrastra el selector interactivo de punto focal para encuadrar la parte exacta de la foto
- **Resaltado del terminal** (**Ajustes → Resaltado del terminal**): reglas por palabra clave o regex con prioridad y coloreado semántico, sobrescribibles por sesión desde el menú del terminal
- **Buscar en el terminal**: busca en la salida actual a través de saltos de línea suaves con distinción de mayúsculas y regex
- **Comandos rápidos** (**Ajustes → Comandos rápidos**): guarda comandos de una línea por host o globales con favoritos; revisa el borrador y pulsa **Insertar** sin enviar Intro

### Archivos, marcadores y edición de texto remota

- Navegador SFTP acompañado de un área local de preparación en el dispositivo, accesible desde **Archivos** o directamente desde una conexión SSH activa
- Navegación por ruta, resolución de enlaces simbólicos, permisos POSIX, tamaño y fecha de modificación
- **Marcadores de directorios por host**: marca con estrella cualquier carpeta remota para volver directo desde la pestaña **Archivos** (reutilizando sesiones abiertas o conectando automáticamente) o desde la franja rápida dentro de SFTP
- **Vista previa y edición remota de texto en el sitio** (hasta `4 MiB` UTF-8): se abre en vista previa de solo lectura para evitar cambios accidentales al desplazarse y cambia en el sitio a edición con buscar y reemplazar, deshacer/rehacer, barra de símbolos, resaltado ligero de configuración, ajuste de línea, conservación de `UTF-8 BOM` y `LF`/`CRLF`, detección de conflictos de versión remota y renombrado atómico vía archivo temporal con alternativa de escritura directa
- Cola de transferencias para subidas y descargas con velocidad en tiempo real, progreso, cancelar, reiniciar, reanudación por desplazamiento (verificada con metadatos y clave de host) y recuperación tras reiniciar la app
- Resolución de conflictos al subir (sobrescribir o conservar ambos, `name (1).ext`), importación desde el selector del sistema y exportación con la hoja de compartir nativa

### Reenvío de puertos

- Reenvío local (`-L`), remoto (`-R`) y dinámico (`-D` SOCKS5) vinculado a una conexión SSH activa
- Reglas guardadas por host (sincronizadas en la nube) junto con reglas temporales para la conexión actual
- Vinculación a loopback (`127.0.0.1` / `::1`) por defecto; las reglas locales y remotas pueden habilitar interfaces externas (`0.0.0.0` / `::`), mientras que SOCKS5 dinámico permanece solo en loopback
- Detección de conflicto de puerto, estado de accesibilidad del destino y copia del punto de escucha con un toque

### Claves y seguridad

- Importa claves privadas PEM y OpenSSH (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`), cifradas o sin cifrar, o genera pares de claves `Ed25519` sin conexión en el dispositivo
- Consulta huellas `SHA256` y algoritmos, y copia la clave pública OpenSSH con un toque
- Opciones independientes para guardar perfil de host, contraseña de cuenta y frase de contraseña de la clave
- **Bloqueo biométrico** (**Ajustes → Bloqueo biométrico**): protege el inicio y el regreso a primer plano con Face ID o huella digital, con respaldo del código del dispositivo

### Personalización y diseño adaptable

- 33 temas oscuros y claros compartidos con OxideTerm Desktop, con vistas previas de solo lectura para terminal, lista de hosts y SFTP
- Translucidez de vidrio ajustable y respeto automático del ajuste del sistema «Reducir movimiento»
- Cuatro fuentes de terminal integradas (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) con cobertura CJK y glifos Nerd Fonts
- **Diseño adaptable para pantalla ancha** (`>= 840dp` en iPad y tabletas en horizontal): sustituye la barra inferior por una barra lateral izquierda con selector de sesiones activas, centra las hojas como diálogos compactos, limita el ancho de listas y formularios y expande las cápsulas de terminal/SFTP en pestañas en línea
- 12 catálogos de idioma de interfaz (inglés, chino simplificado, chino tradicional, japonés, coreano, francés, alemán, italiano, español, portugués, portugués de Brasil y vietnamita) o seguir el idioma del sistema

---

## Privacidad y seguridad

- Las contraseñas guardadas, claves privadas y frases de contraseña se guardan en el almacén seguro del sistema (iOS Keychain o Android Keystore). Los perfiles de host y archivos del espacio de trabajo solo guardan metadatos no sensibles e IDs de clave.
- Las contraseñas de un solo uso, respuestas `keyboard-interactive`, claves de sesión de arranque de Mosh y frases no guardadas nunca se escriben en perfiles, registros ni historial, y sus referencias se liberan al finalizar o cancelar la autenticación. (Las cadenas de Dart las gestiona el recolector de basura y no garantizan borrado a cero en sitio.)
- Las claves de host se comprueban contra un almacén `known_hosts` compartido entre terminales SSH, arranque SSH de Mosh, SFTP, hosts de salto y reenvíos de puertos. Si una clave cambia, la conexión se bloquea hasta confirmación explícita.
- Las reglas de reenvío de puertos escuchan por defecto solo en loopback para no exponer servicios en la red local salvo activación explícita por regla.
- Todas las operaciones SSH, Mosh, Telnet, SFTP y de reenvío se ejecutan en proceso mediante APIs tipadas sin invocar comandos de shell locales.

---

## Compilar desde el código fuente

Necesitas Flutter (`>=3.50.0`, Dart `^3.14.0`) y Rust con los destinos correspondientes, además de Xcode para iOS o Android SDK y NDK para Android. Flutter compila automáticamente las bibliotecas nativas en Rust mediante `hook/build.dart`.

```bash
# Instalar dependencias y generar traducciones
flutter pub get
flutter gen-l10n

# Ejecutar en simulador, emulador o dispositivo conectado
flutter run

# Ejecutar análisis estático y pruebas
flutter analyze
flutter test
```

### Arquitectura

`SshConnections` gestiona conexiones vivas por UUID de ejecución en lugar de vincularlas a una página o nombre de host. Las sesiones de terminal SSH, vistas SFTP, transferencias activas y reglas de reenvío mantienen referencias independientes; cerrar un consumidor nunca interrumpe a los demás. Las sesiones Mosh y Telnet usan portadores aislados para que cerrarlas no afecte a las sesiones SSH del mismo host.

```text
lib/
├── ssh/            # Registro de conexiones, jump hosts, known_hosts, credenciales, reenvíos -L/-R/-D
├── protocols/      # Cliente Telnet RFC 854 en Dart puro y gestor de sesiones UDP Mosh
├── terminal/       # Controlador de terminal móvil, resaltado, búsqueda e integración VT
├── files/          # Cola SFTP, comprobación de conflictos/reanudación, E/S de texto remoto, área local
├── cloud_sync/     # Adaptadores cloud cifrados v3, puente FFI y worker de sincronización
├── workspace/      # Perfiles SSH / Mosh / Telnet, grupos, marcadores, comandos rápidos y túneles
├── screens/        # Vistas de Hosts, Archivos, Claves, Ajustes, Terminal, SFTP, Editor remoto y Túneles
├── design/         # 33 paletas, superficies de vidrio, diseño adaptable, dock y animaciones
├── settings/       # Preferencias, bloqueo biométrico y almacenamiento de imagen de fondo
└── l10n/           # Catálogos ARB para todos los idiomas de interfaz
native/
├── cloud_sync/     # Núcleo Rust de sincronización CRDT cifrada v3 y puente FFI
└── terminal_regex/ # Motor regex en Rust para búsqueda y resaltado del terminal
third_party/
└── xterm/          # Fork de xterm.dart de lollipopkit con parches locales
```

---

## Créditos

OxideTerm Mobile se apoya en estos proyectos de código abierto y fuentes:

- [dartssh2](https://pub.dev/packages/dartssh2): SSHv2, SFTP y reenvío de puertos en Dart puro
- [dart_mosh](https://pub.dev/packages/dart_mosh): transporte Mosh en Dart puro
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) de xuty y [el fork de lollipopkit usado por ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): nuestro motor de terminal se basa en este fork e incluye [parches locales](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): criptografía Ed25519 en Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): almacenamiento en iOS Keychain y Android Keystore
- [local_auth](https://pub.dev/packages/local_auth): autenticación con Face ID, huella y código del dispositivo
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) y [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): fuentes de terminal integradas

---

## Licencia y avisos

El código propio de la aplicación OxideTerm Mobile se distribuye bajo la licencia [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE). Los componentes de terceros se distribuyen bajo sus respectivas licencias.

En **Ajustes → Acerca de → Licencias de código abierto**, busca por nombre de componente para leer los textos completos sin conexión. Por ejemplo, busca `ServerBox` para ver la [licencia MIT y el aviso de copyright](../../third_party/xterm/LICENSE) del fork de xterm.dart. Consulta los [avisos de terceros](../../assets/licenses/NOTICE.txt) para la atribución de componentes y fuentes.

Usa OxideTerm Mobile únicamente en sistemas propios o en aquellos a los que tengas autorización para acceder.
