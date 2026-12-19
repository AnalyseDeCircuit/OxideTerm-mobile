<div align="center">

# OxideTerm Mobile

**适用于 iOS、iPadOS 和 Android 的原生 SSH 客户端。**

SSH · Mosh · Telnet · SFTP · 远程编辑 · 端口转发 · 双向云同步

[![最新版本](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![支持平台](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![许可证](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![LINUX DO 社区](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![微信交流群](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm 桌面版](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**下载安装**](#install) ·
[**同步教程**](#desktop-sync) ·
[**文档**](https://oxideterm.app) ·
[**OxideTerm 桌面版**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**问题反馈**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile：主机列表、终端与 SFTP" width="920">

</div>

---

## OxideTerm Mobile 是什么

OxideTerm Mobile 是 [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) 系列的 iOS、iPadOS 与 Android 客户端，基于 Flutter 与 Rust 构建。它将主机、文件、密钥和设置拆分为清晰的独立视图，底层共用活跃的 SSH 连接，并能根据窗口宽度在手机与横屏平板之间平滑切换布局。

## 为什么选择 OxideTerm Mobile

- **连接一次，处处可用。** SSH 终端、SFTP 目录、文件传输和端口转发按运行时连接身份共用同一条 SSH 会话。关闭终端不会中断正在进行的传输和转发，返回主机列表也不会断开连接。
- **为移动网络设计。** 常规 SSH 通过心跳持续探测链路状态；需要跨 Wi-Fi / 蜂窝漫游时可使用 **Mosh** UDP 会话，断网时保留画面并提示等待网络，恢复后继续原会话。
- **兼顾触屏、平板与外接键盘。** 拖动游标拨轮可逐字符微调光标且不遮挡命令行；展开双排扩展键栏即可输入修饰键与常用符号；在 iPad 等宽屏窗口（`>= 840dp`）下自动切换为左侧侧栏、居中弹窗和平铺标签条。
- **与 OxideTerm 桌面版双向云同步。** 使用同一套加密 v3 格式，支持在 8 种云端存储上双向同步主机、分组、跳板路径、端口转发、快捷命令、Mosh 与 Telnet 配置。
- **延续桌面端主题与字体。** 离线内置 OxideTerm 全部 33 套配色主题，以及 4 款常用 Nerd Fonts 终端字体。

---

## 界面截图

### 远程文本编辑、端口转发与主题

![远程文本编辑、端口转发与 33 套 OxideTerm 主题](../screenshots/editor-tunnels-themes.png)

### 宽屏自适应布局（iPad 与横屏平板）

![iPad 宽屏左侧导航栏与平铺终端标签条](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## 下载与安装

- **Android（ARM64）**：下载 [OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk)，或查看[全部版本](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases)。
- <a id="ios-install"></a>**iOS / iPadOS**：下载[未签名 IPA](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa)，导入 AltStore、SideStore 或 Sideloadly，用自己的 Apple ID 签名后安装。

<a id="desktop-sync"></a>

## 与桌面端手动同步

1. 先在桌面端用自选存储完成一次 v3 同步。手机打开「设置 → 云同步」，使用相同的存储服务、账号、命名空间和同步密码。存储服务的密码或令牌与同步密码是两回事。
2. 只想带走几台 SSH 主机？预览主机，勾选后添加即可。已有主机不会被覆盖，也不会写回云端。
3. 需要双向同步时，先授予读写权限。点「预览双向同步」，分别核对手机和云端的增删改，选好冲突版本，再点「确认同步」。回到桌面端再同步一次，就能收到手机上的修改。

登录密码默认不同步。若要同步已保存的 SSH、跳板机和 Mosh 登录密码，先在桌面端开启「同步敏感凭据」并同步，再在手机上为本次操作开启「同步登录密码」。密码随 v3 快照端到端加密。关闭开关不会删除历史快照。私钥仍需在本机选择。快捷命令正文会同步，请勿写入密码或令牌。

导入后，可在「密钥 → 绑定本机密钥」中勾选多台 SSH 主机、单独的跳点或 Mosh 配置。

---

## 功能

### 主机、协议与双向云同步

- 按分组整理已保存的 **SSH**、**Mosh** 和 **Telnet** 配置，支持搜索和筛选，也可以不保存直接发起临时 SSH 连接
- **SSH**：支持密码（保存密码、每次连接询问或显式空密码）、托管私钥，以及多轮 `keyboard-interactive` 交互式验证（2FA / 动态口令）
- **多级跳板机**：连接前配置有序跳板路径，每一跳独立认证，支持测试整条路径并定位失败跳点
- **Mosh**：支持独立 Mosh 配置，也可在无跳板的 SSH 主机菜单一键「用 Mosh 打开」；通过短命 SSH 通道启动 `mosh-server`，会话密钥仅驻留内存，切网/回前台自动重绑本地 UDP 端口，启动或 UDP 失败时提供明确的「改用 SSH」回退
- **Telnet**：纯 Dart RFC 854 客户端（支持 `NAWS`、`TTYPE`、`ECHO`、`SGA`），可分别配置输入/输出换行符（`LF`、`CRLF`、`CR` 或保持原样）
- **双向云同步**（**设置 → 云同步**）：只读导入仅添加 SSH 主机、所属分组和跳板路径。与桌面版手动双向同步还包括端口转发、快捷命令、Mosh 与 Telnet 配置。所有冲突可先暂存选择再统一确认写入，中断的上传可在同一空间续传。支持 HTTP JSON、WebDAV、S3 / 阿里云 OSS、Git（兼容 GitHub API）、GitHub Gist、Dropbox、OneDrive 和 Google Drive。

  Dropbox、OneDrive 和 Google Drive 使用手动填写的访问令牌。如果同步空间位于应用专用文件夹，令牌须由桌面端使用的同一云端应用为同一个账号签发。
- 支持同时保持多条独立连接（包括同一台服务器的多条连接）；断开整条连接前会列出所有受影响的终端、SFTP 目录、活动传输与运行中的端口转发

### 终端

- VT 终端基于 ServerBox 作者 lollipopkit 维护的 `xterm.dart` 分支，OxideTerm 在此基础上继续做了移动端适配
- 右上角紧凑窄菜单集中收纳终端工具、会话配置与断开操作，不遮挡左侧终端输出
- 游标拨轮（Vernier）支持精细横向移动光标，手指不遮挡提示符
- 可展开的双排扩展键栏：包含 `Esc`、`Tab`、`Ctrl`、`Alt`（单击作用于下一键，双击锁定）、方向键、`Home`/`End`、`PgUp`/`PgDn` 及常用 Shell 符号；宽屏配合外接键盘时自动收起虚拟键栏
- 粘贴多行内容前先弹出确认预览，避免换行直接触发执行
- 可调字体家族、字号（`8–32 pt`）、光标形状（块状、下划线、竖线）与光标闪烁
- **终端背景图片**（**设置 → 外观主题**）：从系统相册选图、调整强度，支持 **铺满 / 适应 / 拉伸 / 平铺** 4 种适应方式，并可通过交互式取景器拖动选择要显示图片的那一部分
- **终端高亮**（**设置 → 终端高亮**）：按优先级管理关键词或正则规则，支持语义着色，可在终端菜单中按会话单独覆盖
- **在终端查找**：跨自动折行搜索当前输出并跳到前后匹配，支持区分大小写与正则表达式
- **快捷命令**（**设置 → 快捷命令**）：保存全局或绑定主机的单行命令与收藏；选中后先进入草稿，点 **插入** 才粘贴到终端，不附带回车

### 文件、目录收藏与远程文本编辑

- SFTP 远程目录与本机暂存文件分区管理，可从「文件」进入，也可从当前 SSH 连接直接打开
- 支持路径面包屑导航、符号链接解析，并展示 POSIX 权限串、文件大小和修改时间
- **按主机区分的目录收藏**：在远端目录点星标收藏，下次可从「文件」页一键直达该目录（自动复用已有会话或发起连接），也可在 SFTP 内通过顶部快捷标签快速跳转
- **远程文本预览与原地编辑**（上限 `4 MiB` UTF-8）：默认只读预览防止滑动误改，点「编辑」原地切入编辑态；提供查找替换、撤销/重做与常用符号辅助条、轻量配置着色、自动换行切换，原样保留 `UTF-8 BOM` 与 `LF`/`CRLF` 换行符，保存前校验远端版本防覆盖，并优先使用原子重命名（不支持时回退直写）
- 上传与下载传输队列显示实时速率与进度，支持取消、重新开始、断点续传（续传前核对元数据与主机密钥）及重启 App 后找回未完成传输
- 上传同名冲突支持覆盖或保留两者（如 `name (1).ext`），支持系统文件选择器导入与系统分享面板导出

### 端口转发

- 支持绑定到活跃 SSH 连接的本地转发（`-L`）、远程转发（`-R`）和动态转发（`-D` SOCKS5）
- 同时支持随主机保存的规则（参与云同步）以及仅当前连接有效的临时规则
- 默认仅监听回环地址（`127.0.0.1` / `::1`）；本地与远程转发可按规则开启外部接口（`0.0.0.0` / `::`），动态 SOCKS5 始终限制在回环地址
- 提供端口占用检测、目标可达性状态提示与监听地址一键复制

### 密钥与安全

- 导入加密或未加密的 PEM 与 OpenSSH 私钥（`Ed25519`、`RSA`、`ECDSA P-256 / P-384 / P-521`），或离线本地生成 `Ed25519` 密钥对
- 查看密钥算法与 `SHA256` 指纹，一键复制 OpenSSH 公钥
- 保存主机配置、保存账号密码与保存私钥口令彼此独立
- **生物识别锁定**（**设置 → 生物识别锁定**）：支持 Face ID / 指纹锁定冷启动与切回前台，支持系统锁屏密码回退

### 个性化与多屏自适应

- 内置与桌面版一致的 33 套深浅色主题，提供终端、主机列表与 SFTP 的只读预览样张
- 可调玻璃材质透明度，并自动跟随系统的「减少动态效果」设置
- 离线打包 4 款终端字体（`JetBrains Mono NF`、`Maple Mono NF CN`、`MesloLGM NF`、`CaskaydiaCove NF`），覆盖中日韩字符与 Nerd Fonts 图标
- **宽屏自适应布局**（iPad 与横屏平板 `>= 840dp`）：自动将底栏切换为左侧侧栏与活动会话快切、弹层居中为紧凑卡片、表单/列表限宽居中，并将终端与 SFTP 顶栏展开为平铺会话标签条
- 内置 12 份界面语言包（简体中文、繁体中文、English、日本語、한국어、Français、Deutsch、Italiano、Español、Português、Português (Brasil)、Tiếng Việt），也可跟随系统语言

---

## 隐私与安全

- 保存的密码、私钥和私钥口令存放在系统安全存储中（iOS Keychain 或 Android Keystore）；主机配置与工作区文件只保存非敏感元数据和密钥 ID 引用。
- 临时输入的密码、`keyboard-interactive` 回答、Mosh 启动会话密钥和未保存的口令不会写入主机配置、日志或历史记录，认证结束或取消后立即释放引用（注：Dart 字符串由虚拟机垃圾回收托管，无法保证原地内存清零）。
- SSH 终端、Mosh SSH 引导、SFTP、跳板机与端口转发共用同一份 `known_hosts` 主机信任记录；主机密钥变化时会阻断连接，需明确确认后才能替换。
- 端口转发规则默认仅监听本机回环地址，除非你为单条规则显式开启外部访问。
- 所有 SSH、Mosh、Telnet、SFTP 与端口转发均通过进程内接口完成，不拼接或调用本地 Shell 命令。

---

## 从源码构建

需要安装 Flutter（`>=3.50.0`，Dart `^3.14.0`）及对应目标的 Rust 工具链。构建 iOS 需要 Xcode，构建 Android 需要 Android SDK 和 NDK。Flutter 会通过 `hook/build.dart` 自动编译 Rust 原生库。

```bash
# 安装依赖并生成多语言代码
flutter pub get
flutter gen-l10n

# 在模拟器或真机上运行
flutter run

# 运行静态分析与测试
flutter analyze
flutter test
```

### 整体结构

`SshConnections` 按运行时 UUID 持有每条连接，连接不由单个页面隐式拥有。SSH 终端、SFTP 目录、文件传输和端口转发各自持有独立引用；关闭任一消费者不会影响其他正在使用同一连接的功能。Mosh 与 Telnet 会话使用独立载体，关闭时不会影响同主机上的 SSH 会话。

```text
lib/
├── ssh/            # 连接注册表、跳板链路、known_hosts、凭据存储、-L/-R/-D 端口转发
├── protocols/      # 纯 Dart RFC 854 Telnet 客户端与 Mosh UDP 会话管理
├── terminal/       # 移动端终端控制器、高亮、查找与 VT 接入
├── files/          # SFTP 传输队列、冲突与续传校验、远程文本读写、本地文件暂存
├── cloud_sync/     # 加密 v3 云存储适配器、FFI 副本桥接与同步工作隔离区
├── workspace/      # SSH / Mosh / Telnet 配置、分组、目录收藏、快捷命令与隧道规则
├── screens/        # 主机、文件、密钥、设置、终端、SFTP、远程编辑器与隧道页面
├── design/         # 33 套配色主题、玻璃表面、宽屏自适应、底栏导航与动效
├── settings/       # 应用偏好设置、生物识别门禁与终端背景图片存储
└── l10n/           # 多语言 ARB 语言包
native/
├── cloud_sync/     # Rust v3 加密 CRDT 云同步内核与 FFI 桥接
└── terminal_regex/ # Rust 终端查找与高亮正则引擎
third_party/
└── xterm/          # lollipopkit 的 xterm.dart 分支及本项目补丁
```

---

## 致谢

OxideTerm Mobile 基于以下开源项目与字体构建：

- [dartssh2](https://pub.dev/packages/dartssh2)：纯 Dart 实现的 SSHv2、SFTP 与端口转发协议栈
- [dart_mosh](https://pub.dev/packages/dart_mosh)：纯 Dart 实现的 Mosh 传输协议库
- [xuty 开发的 xterm.dart](https://github.com/TerminalStudio/xterm.dart) 与 [lollipopkit 为 ServerBox 维护的分支](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272)：本项目以该分支为基础，并保留[本地修改说明](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl)：纯 Dart Ed25519 密码学实现
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)：iOS Keychain 与 Android Keystore 安全存储封装
- [local_auth](https://pub.dev/packages/local_auth)：Face ID、指纹与系统锁屏密码认证
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/)、[Maple Mono](https://github.com/subframe7536/maple-font)、[Meslo-Font](https://github.com/andreberg/Meslo-Font)、[Cascadia Code](https://github.com/microsoft/cascadia-code) 与 [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts)：内置终端字体

---

## 许可与第三方声明

OxideTerm Mobile 自有应用代码采用 [Mozilla Public License 2.0（MPL-2.0）](../../LICENSE) 开源。第三方组件按各自的许可证分发。

在 **设置 → 关于 → 开源许可证** 中，可按组件名搜索并离线查看许可证原文。比如搜索 `ServerBox`，就能找到 xterm.dart 分支的 [MIT 许可证和版权声明](../../third_party/xterm/LICENSE)。组件与字体的来源见[第三方声明](../../assets/licenses/NOTICE.txt)。

请只在你拥有或已获授权访问的系统上使用 OxideTerm Mobile。
