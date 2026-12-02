# OxideTerm Mobile Changelog

Releases are listed newest first. The release workflow extracts the matching `## <version>` section into the GitHub Release body.

## 0.1.0

### 中文

OxideTerm Mobile `0.1.0` 正式发布。这是 [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) 系列的 iOS、iPadOS 与 Android 移动客户端首个公开版本，基于 Flutter 与 Rust 构建，延续桌面端的连接复用模型、33 套主题与加密 v3 双向云同步，并针对触屏操作、移动弱网与宽屏平板做了独立打磨。

#### 🔌 连接、协议与多级跳板

- **多协议主机管理**：按分组整理已保存的 **SSH**、**Mosh** 与 **Telnet** 配置，支持搜索与筛选，也可不保存直接发起临时 SSH 连接。
- **SSH 与多轮交互认证**：支持保存密码、每次连接询问密码与显式空密码，支持托管私钥，以及多轮 `keyboard-interactive` 交互式验证（2FA / 动态口令）。
- **多级跳板机**：支持在连接前配置有序跳板路径，每一跳可单独配置认证方式，并提供整条链路测试与失败跳点定位。
- **Mosh 移动漫游会话**：支持独立 Mosh 配置及无跳板 SSH 主机菜单一键「用 Mosh 打开」；通过短命 SSH 通道启动 `mosh-server`，会话密钥仅驻留内存，切网或返回前台时自动重绑本地 UDP 端口，启动或 UDP 失败时提供明确的「改用 SSH」回退。
- **Telnet 客户端**：纯 Dart RFC 854 实现（`NAWS`、`TTYPE`、`ECHO`、`SGA`），可分别设置输入/输出换行符（`LF`、`CRLF`、`CR` 或保持原样）。
- **运行时共享连接模型**：SSH 终端、SFTP 目录、文件传输与端口转发按运行时连接 UUID 共用同一条底层 SSH 连接。关闭终端不会中断进行中的传输或转发，返回主机列表也不会断开；断开整条连接前会列出所有受影响的消费者。

#### 💻 终端体验与个性化

- **移动端终端交互**：基于 lollipopkit 维护的 `xterm.dart` 分支并补充移动端适配；提供右上角紧凑菜单、不遮挡命令行的 **游标拨轮（Vernier）**、可展开双排扩展键栏（含 `Esc`、`Tab`、`Ctrl`/`Alt` 单击作用下一键或双击锁定、方向键与常用 Shell 符号），并在多行粘贴前弹出确认预览。
- **终端查找与语义高亮**：支持跨自动折行搜索（大小写敏感与正则表达式），以及基于 Rust 正则引擎的优先级高亮规则与会话级覆盖。
- **快捷命令**：支持全局与按主机绑定的单行命令与收藏，选中后先进入草稿，点「插入」才写入终端且不自动附带回车。
- **终端背景图片**：支持从相册选图、调节背景强度、切换 **铺满 / 适应 / 拉伸 / 平铺** 4 种适应方式，以及拖动交互式取景器精确裁剪显示区域。

#### 📂 SFTP 文件、目录收藏与远程文本编辑

- **SFTP 与本机暂存区**：独立「文件」视图与活跃 SSH 会话直达入口，支持路径面包屑导航、符号链接解析、POSIX 权限、文件大小与修改时间展示。
- **按主机区分的目录收藏**：可对任意远端目录点星标收藏，从「文件」页一键直达（自动复用已有会话或发起连接）或从 SFTP 顶部快捷条跳转。
- **远程文本只读预览与原地编辑**：支持最大 `4 MiB` UTF-8 文本文件；默认只读预览防止滑动误改，点「编辑」原地切换编辑态，内置查找替换、撤销/重做、常用符号栏、轻量配置着色、自动换行切换，原样保留 `UTF-8 BOM` 与 `LF`/`CRLF` 换行符，保存前校验远端版本防覆盖，并优先使用原子重命名（不支持时回退直写）。
- **可靠传输队列**：支持实时速率与进度显示、取消、重新开始、核对元数据与主机密钥的断点续传、重启 App 后恢复未完成任务，以及上传冲突处理、系统文件导入与分享导出。

#### 🌐 端口转发与双向云同步

- **端口转发（`-L` / `-R` / `-D`）**：支持随主机保存与仅本次连接有效的临时规则；默认仅监听回环地址（`127.0.0.1` / `::1`），支持端口冲突检测、目标可达性提示与一键复制监听地址。
- **与桌面版双向云同步**：基于 Rust CRDT 与加密 v3 格式，支持与 OxideTerm 桌面版双向同步或只读导入主机、分组、跳板路径、端口转发、快捷命令、Mosh 与 Telnet 配置；冲突可逐项暂存后再统一确认写入，支持 HTTP JSON、WebDAV、S3 / 阿里云 OSS、Git（兼容 GitHub API）、GitHub Gist、Dropbox、OneDrive 与 Google Drive，本地密码、令牌与私钥绝不上传。

#### 🔐 密钥、安全与多屏自适应

- **私钥管理与生成**：支持导入加密或未加密的 PEM / OpenSSH 私钥（`Ed25519`、`RSA`、`ECDSA P-256 / P-384 / P-521`），或离线生成 `Ed25519` 密钥对，支持一键复制 OpenSSH 公钥与 `SHA256` 指纹查看。
- **安全存储与生物识别锁定**：密码、私钥与口令存放在 iOS Keychain / Android Keystore；支持 Face ID / 指纹锁定冷启动与切回前台（支持系统密码回退），SSH / Mosh / SFTP / 跳板 / 转发共用 `known_hosts` 主机信任校验。
- **主题、字体与宽屏自适应**：离线内置 33 套 OxideTerm 深浅色主题、4 款 Nerd Fonts（含 CJK 字符）与 12 份界面语言包；在 iPad 与横屏平板（`>= 840dp`）下自动切换左侧侧栏、居中卡片弹窗、限宽表单与平铺会话标签条，接入外接键盘时自动收起虚拟扩展键栏。

---

### English

OxideTerm Mobile `0.1.0` is the first public release of the iOS, iPadOS and Android companion in the [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) family, built with Flutter and Rust. It brings desktop OxideTerm's shared connection model, 33 themes and encrypted v3 two-way cloud sync to mobile, tailored for touchscreens, cellular roaming and wide-screen tablets.

#### 🔌 Connections, Protocols & Jump Hosts

- **Multi-protocol host management**: organize saved **SSH**, **Mosh** and **Telnet** profiles in groups, search and filter hosts, or open a temporary SSH connection without saving it.
- **SSH & multi-round auth**: supports saved passwords, ask-on-connect, explicit empty passwords, managed private keys, and multi-round `keyboard-interactive` prompts (2FA / OTP).
- **Ordered jump hosts**: configure multi-hop jump paths before connecting with per-hop credentials and a path tester that pinpoints failing hops.
- **Mosh roaming sessions**: dedicated Mosh profiles plus **Open with Mosh** from direct SSH hosts; bootstraps `mosh-server` over a short-lived SSH channel, keeps session keys in memory only, rebinds local UDP sockets on network resume, and provides an explicit **Switch to SSH** fallback.
- **Telnet client**: pure-Dart RFC 854 implementation (`NAWS`, `TTYPE`, `ECHO`, `SGA`) with configurable input/output line endings (`LF`, `CRLF`, `CR`, or unchanged).
- **Shared runtime connection model**: SSH terminals, SFTP views, file transfers and port forwards share a live SSH connection by runtime UUID. Closing a terminal leaves transfers and forwards running, and returning to the host list does not disconnect; disconnecting a full connection lists every affected consumer beforehand.

#### 💻 Terminal & Personalization

- **Mobile-first terminal UX**: built on lollipopkit's `xterm.dart` fork with mobile adaptations; includes a compact top-right menu, **vernier cursor dial** for precise horizontal movement without covering the prompt, expandable two-row keybar (`Esc`, `Tab`, tap-once/double-tap-lock `Ctrl`/`Alt`, arrow keys, shell symbols), and multi-line paste confirmation.
- **Find & semantic highlights**: search across soft wraps with case sensitivity and regex, paired with a Rust regex engine for prioritized keyword/regex highlights and per-session overrides.
- **Quick commands**: save global or per-host one-line commands and favorites; preview as a draft and **Insert** without sending Enter.
- **Terminal background image**: pick a local image, adjust strength, choose from four fit modes (**Cover**, **Contain**, **Stretch**, **Tile**), and frame the exact crop with an interactive focal-point picker.

#### 📂 SFTP, Bookmarks & Remote Text Editing

- **SFTP & local staging**: accessible from the **Files** tab or active SSH connections, with breadcrumb navigation, symlink resolution, POSIX permissions, sizes and timestamps.
- **Per-host directory bookmarks**: star any remote folder to jump directly from **Files** (reusing open sessions or connecting automatically) or from SFTP's quick-jump strip.
- **Read-only preview & in-place remote editor** (up to `4 MiB` UTF-8): opens read-only to prevent accidental scroll edits, then switches in place to edit with find & replace, undo/redo, symbol bar, lightweight config highlighting, word-wrap toggle, `UTF-8 BOM` and `LF`/`CRLF` preservation, remote version conflict detection, and atomic temp-file rename with direct-write fallback.
- **Resumable transfer queue**: live speed and progress, cancel, restart, offset resume verified against metadata and host key, recovery after app restart, upload conflict handling, system file import and native share-sheet export.

#### 🌐 Port Forwarding & Cloud Sync

- **Port forwarding (`-L` / `-R` / `-D`)**: saved per-host rules alongside temporary session rules; binds to loopback (`127.0.0.1` / `::1`) by default, with port-conflict detection, reachability status and one-tap endpoint copy.
- **Two-way sync with OxideTerm Desktop**: powered by the Rust encrypted v3 CRDT core across HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (GitHub-compatible API), GitHub Gist, Dropbox, OneDrive and Google Drive; stage conflict choices before confirming, and never upload local passwords, tokens or private keys.

#### 🔐 Keys, Security & Adaptive Layout

- **Key management**: import encrypted or unencrypted PEM / OpenSSH private keys (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`), or generate `Ed25519` pairs offline; view `SHA256` fingerprints and copy OpenSSH public keys in one tap.
- **Secure storage & biometric lock**: credentials are stored in iOS Keychain / Android Keystore; protect app launch and foreground resume with Face ID or fingerprint (with system passcode fallback), and verify host keys against a shared `known_hosts` store.
- **Themes, fonts & wide-screen layout**: ships offline with 33 OxideTerm themes, 4 Nerd Fonts (with CJK coverage) and 12 interface locales; wide screens (`>= 840dp` on iPad and landscape tablets) switch automatically to a left sidebar, centered dialogs, width-constrained forms and inline session tabs, hiding the virtual keybar when using a hardware keyboard.
