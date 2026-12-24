<div align="center">

# OxideTerm Mobile

**Um cliente SSH nativo para iOS, iPadOS e Android.**

SSH · Mosh · Telnet · SFTP · edição remota · encaminhamento de portas · sincronização na nuvem

[![Última versão](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Plataformas](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![Licença](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![Comunidade LINUX DO](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![Comunidade WeChat](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Download**](#install) ·
[**Guia de sincronização**](#desktop-sync) ·
[**Documentação**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Relatar problema**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile: hosts, terminal e SFTP" width="920">

</div>

---

## O que é o OxideTerm Mobile

O OxideTerm Mobile é o companheiro para iOS, iPadOS e Android da família [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm), construído com Flutter e Rust. Ele organiza hosts, arquivos, chaves e ajustes em visualizações focadas enquanto compartilha conexões SSH ativas por baixo dos panos, adaptando-se com fluidez de celulares a tablets na horizontal.

## Por que escolher o OxideTerm Mobile

- **Conecte uma vez, use tudo.** Terminais SSH, diretórios SFTP, transferências de arquivos e encaminhamentos de porta compartilham uma única conexão SSH por ID de execução. Fechar um terminal mantém transferências e túneis em andamento, e voltar para a lista de hosts não desconecta você.
- **Feito para redes móveis.** Use SSH padrão com verificação heartbeat ou abra uma sessão UDP **Mosh** que sobrevive a trocas entre Wi-Fi e dados móveis exibindo um status claro enquanto aguarda a rede.
- **Projetado para telas sensíveis ao toque, tablets e teclados físicos.** Arraste o dial vernier para mover o cursor caractere por caractere sem cobrir a linha, expanda a barra de teclas em duas linhas para modificadores e símbolos, ou deixe telas largas (`>= 840dp`) alternarem automaticamente para barra lateral esquerda, diálogos centralizados e abas de sessão em linha.
- **Sincronização bidirecional com o OxideTerm Desktop.** Sincronize hosts, grupos, rotas de salto, encaminhamentos de porta, comandos rápidos e perfis Mosh e Telnet em oito provedores de nuvem usando o mesmo formato criptografado v3.
- **Mesmo visual e fontes do OxideTerm.** Traz offline todos os 33 temas de cores do OxideTerm e quatro fontes Nerd Fonts.

---

## Capturas de tela

### Editor de texto remoto, encaminhamento de portas e temas

![Editor de texto remoto, encaminhamento de portas e 33 temas OxideTerm](../screenshots/editor-tunnels-themes.png)

### Layout adaptativo para telas largas (iPad e tablets)

![Barra lateral esquerda e abas de terminal em linha no iPad](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Instalação

- **Android (ARM64)**: Baixe [OxideTerm-Mobile-v0.1.3-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.3/OxideTerm-Mobile-v0.1.3-android-arm64-v8a.apk) ou veja [todas as versões](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases).
- <a id="ios-install"></a>**iOS / iPadOS**: Baixe o [IPA não assinado](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.3/OxideTerm-Mobile-v0.1.3-ios-unsigned.ipa) e assine-o com seu ID Apple no AltStore, SideStore ou Sideloadly antes de instalar.

<a id="desktop-sync"></a>

## Sincronização manual com o OxideTerm Desktop

1. No computador, sincronize uma vez com um espaço v3 de sua escolha. No celular, em **Ajustes → Sincronização na nuvem**, use o mesmo serviço, conta, namespace e senha de sincronização. O token ou a senha do serviço é informado separadamente.
2. Para importar apenas alguns hosts SSH, selecione-os na prévia e adicione-os. Os hosts existentes e a nuvem não mudam.
3. Para sincronizar nos dois sentidos, permita leitura e gravação. Confira as alterações e exclusões nos dois lados, resolva os conflitos e confirme. Sincronize novamente no computador.

A sincronização de senhas com criptografia de ponta a ponta vem desativada. Ative as credenciais sensíveis no computador e sincronize. Depois, ative **Sincronizar senhas de acesso** no celular para esta operação. As chaves privadas ficam no dispositivo. Não inclua segredos nos comandos rápidos sincronizados.

Em **Chaves** você pode vincular uma chave local a vários hosts SSH, saltos e perfis Mosh.

---

## Recursos

### Hosts, protocolos e sincronização na nuvem

- Organize perfis salvos de **SSH**, **Mosh** e **Telnet** em grupos, pesquise e filtre a lista de hosts ou abra uma conexão SSH temporária sem salvar
- **SSH**: entre com senha (salva, perguntada a cada conexão ou senha vazia explícita), chaves privadas gerenciadas e prompts `keyboard-interactive` em múltiplas etapas (2FA / OTP)
- **Jump hosts**: configure um caminho ordenado de saltos antes de conectar, com autenticação separada em cada salto e teste de caminho que aponta exatamente onde ocorre a falha
- **Mosh**: conecte usando perfis Mosh dedicados ou **Abrir com Mosh** a partir de qualquer host SSH direto; inicializa o `mosh-server` por um canal SSH curto, mantém a chave de sessão apenas em memória, reassocia sockets UDP locais ao retomar a rede e oferece um fallback explícito **Mudar para SSH** caso a inicialização ou o UDP falhem
- **Telnet**: cliente RFC 854 em Dart puro (`NAWS`, `TTYPE`, `ECHO`, `SGA`) com quebras de linha de entrada e saída configuráveis (`LF`, `CRLF`, `CR` ou inalterado)
- **Sincronização na nuvem** (**Ajustes → Sincronização na nuvem**): a importação somente leitura adiciona hosts SSH, grupos e caminhos de salto. A sincronização manual bidirecional também inclui encaminhamentos de porta, comandos rápidos e perfis Mosh e Telnet. Prepare cada escolha de conflito antes de confirmar e retome envios interrompidos no mesmo espaço. Suporta HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (API compatível com GitHub), GitHub Gist, Dropbox, OneDrive e Google Drive.

  Dropbox, OneDrive e Google Drive usam um token de acesso informado manualmente. Para pasta de aplicativo, use um token emitido para o mesmo aplicativo na nuvem e a mesma conta usados no desktop.
- Mantenha várias conexões independentes ao mesmo tempo — incluindo várias para o mesmo servidor — e revise cada terminal, diretório SFTP, transferência e túnel afetado antes de desconectar

### Terminal

- Emulação VT baseada no fork de `xterm.dart` mantido por lollipopkit (autor do ServerBox), com adaptações móveis adicionais do OxideTerm
- Menu compacto no canto superior direito para ferramentas, ajustes de sessão e desconexão sem cobrir a saída
- Dial vernier para movimentação horizontal precisa do cursor sem tampar o prompt
- Barra de teclas expansível de duas linhas com `Esc`, `Tab`, `Ctrl`, `Alt` (um toque para a próxima tecla, toque duplo para travar), setas, `Home`/`End`, `PgUp`/`PgDn` e símbolos comuns de shell; oculta automaticamente em telas largas ao usar teclado físico
- Confirmação antes de colar texto que contenha quebras de linha
- Família e tamanho da fonte (`8–32 pt`), formato do cursor (bloco, sublinhado ou barra) e piscar ajustáveis
- **Imagem de fundo do terminal** (**Ajustes → Aparência**): escolha uma imagem local, ajuste a intensidade, selecione entre quatro modos de ajuste (**Preencher**, **Conter**, **Esticar**, **Ladrilhar**) e arraste o seletor interativo de ponto focal para enquadrar a parte exata da foto
- **Destaques do terminal** (**Ajustes → Destaques do terminal**): regras por palavra-chave ou regex com prioridade e coloração semântica, com substituição por sessão no menu do terminal
- **Localizar no terminal**: pesquise na saída atual através de quebras suaves, com diferenciação entre maiúsculas/minúsculas e regex
- **Comandos rápidos** (**Ajustes → Comandos rápidos**): salve comandos de uma linha por host ou globais com favoritos; revise no rascunho e toque em **Inserir** sem enviar Enter

### Arquivos, favoritos e edição remota de texto

- Navegador SFTP combinado a uma área local de staging no dispositivo, acessível em **Arquivos** ou diretamente de uma conexão SSH ativa
- Navegação por breadcrumbs, resolução de links simbólicos, permissões POSIX, tamanho e data de modificação
- **Favoritos de diretórios por host**: marque qualquer pasta remota com estrela para saltar direto para ela pela aba **Arquivos** (reaproveitando sessões abertas ou conectando automaticamente) ou pela faixa rápida dentro do SFTP
- **Prévia e edição remota de texto no local** (até `4 MiB` UTF-8): abre em prévia somente leitura para evitar edições acidentais ao rolar e alterna no local para edição com localizar e substituir, desfazer/refazer, barra de símbolos, destaque leve de arquivos de configuração, quebra de linha, preservação de `UTF-8 BOM` e `LF`/`CRLF`, detecção de conflito de versão remota e renomeação atômica via arquivo temporário com fallback de escrita direta
- Fila de transferências para uploads e downloads com velocidade ao vivo, progresso, cancelar, reiniciar, retomada por offset (verificada com metadados e chave do host) e recuperação após reiniciar o app
- Tratamento de conflito no upload (sobrescrever ou manter ambos, `name (1).ext`), importação pelo seletor do sistema e exportação pela folha de compartilhamento nativa

### Encaminhamento de portas

- Encaminhamento local (`-L`), remoto (`-R`) e dinâmico (`-D` SOCKS5) vinculado a uma conexão SSH ativa
- Regras salvas por host (sincronizadas na nuvem) ao lado de regras temporárias para a conexão atual
- Vinculação em loopback (`127.0.0.1` / `::1`) por padrão; regras locais e remotas podem habilitar interfaces externas (`0.0.0.0` / `::`), enquanto SOCKS5 dinâmico permanece somente em loopback
- Detecção de conflito de porta, status de alcançabilidade do destino e cópia do endereço com um toque

### Chaves e segurança

- Importe chaves privadas PEM e OpenSSH (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`), criptografadas ou não, ou gere pares `Ed25519` offline no dispositivo
- Veja impressões digitais `SHA256` e algoritmos, e copie a chave pública OpenSSH com um toque
- Escolhas independentes para salvar perfil de host, senha da conta e frase secreta da chave
- **Bloqueio biométrico** (**Ajustes → Bloqueio biométrico**): proteja a abertura e o retorno ao primeiro plano com Face ID ou impressão digital, com fallback para a senha do dispositivo

### Personalização e layout adaptativo

- 33 temas escuros e claros compartilhados com o OxideTerm Desktop, com prévias somente leitura de terminal, lista de hosts e SFTP
- Translucidez de vidro ajustável e respeito automático à configuração do sistema «Reduzir movimento»
- Quatro fontes de terminal integradas (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) com suporte CJK e glifos Nerd Fonts
- **Layout adaptativo para telas largas** (`>= 840dp` no iPad e tablets na horizontal): substitui o dock inferior por uma barra lateral esquerda com alternador de sessões ativas, centraliza folhas como diálogos compactos, limita a largura de listas e formulários e expande cápsulas de sessão de terminal/SFTP em abas em linha
- 12 catálogos de idioma da interface (inglês, chinês simplificado, chinês tradicional, japonês, coreano, francês, alemão, italiano, espanhol, português, português do Brasil e vietnamita) ou seguir o idioma do sistema

---

## Privacidade e segurança

- Senhas salvas, chaves privadas e frases secretas ficam armazenadas no keystore do sistema (iOS Keychain ou Android Keystore). Perfis de host e arquivos do workspace guardam apenas metadados não sensíveis e IDs de chaves.
- Senhas descartáveis, respostas `keyboard-interactive`, chaves de sessão de inicialização Mosh e frases não salvas nunca são gravadas em perfis, logs ou histórico, e as referências são descartadas assim que a autenticação termina ou é cancelada. (Strings em Dart são gerenciadas pelo coletor de lixo e não garantem zeragem de memória no local.)
- Chaves de host são verificadas em um registro `known_hosts` compartilhado entre terminais SSH, bootstrap SSH do Mosh, SFTP, jump hosts e encaminhamentos de porta. Uma chave alterada bloqueia a conexão até confirmação explícita.
- Regras de encaminhamento de portas escutam apenas em loopback por padrão, evitando expor serviços na rede local sem opt-in por regra.
- Todas as operações de SSH, Mosh, Telnet, SFTP e encaminhamento executam no processo por meio de APIs tipadas, sem invocar comandos de shell locais.

---

## Compilar a partir do código-fonte

Você precisa do Flutter (`>=3.50.0`, Dart `^3.14.0`) e do Rust com os alvos desejados, além do Xcode para iOS ou Android SDK e NDK para Android. O Flutter compila automaticamente as bibliotecas nativas em Rust via `hook/build.dart`.

```bash
# Instalar dependências e gerar traduções
flutter pub get
flutter gen-l10n

# Executar no simulador, emulador ou dispositivo conectado
flutter run

# Executar análise estática e testes
flutter analyze
flutter test
```

### Arquitetura

`SshConnections` gerencia conexões ativas por UUID de execução em vez de vinculá-las a uma página ou nome de host. Sessões de terminal SSH, visualizações SFTP, transferências ativas e regras de encaminhamento mantêm referências independentes; fechar um consumidor nunca interrompe os demais. Sessões Mosh e Telnet usam transportes isolados para que fechá-las não afete sessões SSH no mesmo host.

```text
lib/
├── ssh/            # Registro de conexões, jump hosts, known_hosts, credenciais, encaminhamentos -L/-R/-D
├── protocols/      # Cliente Telnet RFC 854 em Dart puro e gerenciador de sessões UDP Mosh
├── terminal/       # Controlador de terminal móvel, destaques, busca e integração VT
├── files/          # Fila SFTP, verificações de conflito/retomada, E/S de texto remoto, staging local
├── cloud_sync/     # Adaptadores cloud criptografados v3, ponte FFI e worker de sincronização
├── workspace/      # Perfis SSH / Mosh / Telnet, grupos, favoritos, comandos rápidos e túneis
├── screens/        # Telas de Hosts, Arquivos, Chaves, Ajustes, Terminal, SFTP, Editor remoto e Túneis
├── design/         # 33 paletas, superfícies de vidro, layout adaptativo, dock e animações
├── settings/       # Preferências do app, bloqueio biométrico e armazenamento de imagem de fundo
└── l10n/           # Catálogos ARB para todos os idiomas de interface suportados
native/
├── cloud_sync/     # Núcleo Rust de sincronização CRDT criptografada v3 e ponte FFI
└── terminal_regex/ # Motor regex em Rust para busca e destaques do terminal
third_party/
└── xterm/          # Fork do xterm.dart de lollipopkit com patches locais
```

---

## Créditos

O OxideTerm Mobile é construído sobre estes projetos open source e fontes:

- [dartssh2](https://pub.dev/packages/dartssh2): SSHv2, SFTP e encaminhamento de portas em Dart puro
- [dart_mosh](https://pub.dev/packages/dart_mosh): transporte Mosh em Dart puro
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) por xuty e [o fork de lollipopkit usado no ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): nosso motor de terminal baseia-se nesse fork e inclui [patches locais](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): criptografia Ed25519 em Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): armazenamento no iOS Keychain e Android Keystore
- [local_auth](https://pub.dev/packages/local_auth): autenticação por Face ID, impressão digital e senha do dispositivo
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) e [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): fontes de terminal integradas

---

## Licença e avisos

O código próprio do aplicativo OxideTerm Mobile é licenciado sob a [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE). Componentes de terceiros são distribuídos sob suas respectivas licenças.

Em **Ajustes → Sobre → Licenças de código aberto**, pesquise pelo nome do componente para ler os textos completos offline. Por exemplo, pesquise `ServerBox` para ver a [licença MIT e o aviso de copyright](../../third_party/xterm/LICENSE) do fork do xterm.dart. Veja os [avisos de terceiros](../../assets/licenses/NOTICE.txt) para a atribuição de componentes e fontes.

Use o OxideTerm Mobile apenas em sistemas que você possui ou tem autorização para acessar.
