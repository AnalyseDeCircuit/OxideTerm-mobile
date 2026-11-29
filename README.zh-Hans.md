<div align="center">

# ⚡ OxideTerm Mobile

**适用于 iOS 和 Android 的原生 SSH 与 SFTP 客户端。**

SSH · SFTP · 端口转发 · 密钥管理

无需账号。无需订阅。没有遥测。

[**文档**](https://oxideterm.app) ·
[**OxideTerm 桌面版**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**微信交流群**](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)

[English](README.md) | [简体中文](README.zh-Hans.md)

</div>

---

## OxideTerm Mobile 是什么

OxideTerm Mobile 是 [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) 系列的 iOS 和 Android 客户端，使用 Flutter 构建。它没有把桌面端的多窗格窗口硬缩进手机屏幕，而是将主机、文件、密钥和设置分成各自独立的页面，在底层共用活跃的 SSH 连接。

## 为什么选择 OxideTerm Mobile

- **连接一次，处处可用。** 终端、SFTP 目录、文件传输和端口转发按运行时连接身份共用同一条 SSH 会话。关闭终端不会中断正在进行的传输和转发，返回主机列表也不会断开连接。
- **兼顾触屏手势与外接键盘。** 左右拖动游标拨轮可以逐字符微调光标位置，不会遮挡正在编辑的命令行；展开双排扩展键栏即可输入修饰键、方向键与常用符号，接上实体键盘后则自动收起为紧凑栏。
- **移动网络波动时行为明确。** 连接通过心跳持续探测状态。网络中断后，终端缓冲区和当前 SFTP 目录会保留在屏幕上；重连会重新认证，不会重放旧命令，中断的传输也保持暂停，等你决定继续或重新开始。
- **纯 Dart SSH。** SSH、SFTP 和端口转发基于 `dartssh2` 与 `pinenacl` 在进程内运行，密钥生成、解析和签名放在后台 Isolate 中完成，不阻塞界面渲染。
- **延续桌面端主题与字体。** 离线内置 OxideTerm 全部 33 套配色主题，以及 4 款常用 Nerd Fonts 终端字体。

---

## 功能

### 主机与连接

- 按分组整理已保存的服务器，支持搜索和筛选，也可以不保存直接发起临时连接
- SSH 登录支持密码（保存密码、每次连接询问，或显式空密码）、托管私钥，以及多轮 `keyboard-interactive` 交互式验证（2FA / 动态口令）
- 连接前可配置多级跳板机，每一跳独立认证，可测试整条路径并定位失败的跳点
- 在 **设置 → 云同步** 中，选择只读导入或双向同步 SSH 主机、分组归属和跳板路径。双向预览会分别列出手机和云端的变更；选定冲突版本并确认后才会写入。中断的上传可在同一空间继续。支持 HTTP JSON、WebDAV、S3 / 阿里云 OSS、Git（兼容 GitHub API）、GitHub Gist、Dropbox、OneDrive 和 Google Drive。密码、令牌和私钥不会从手机上传。

  Dropbox、OneDrive 和 Google Drive 使用手动填写的访问令牌。如果同步空间位于应用专用文件夹，令牌须由桌面端使用的同一云端应用为同一个账号签发。
- 支持同时保持多条连接（包括同一台服务器的多条独立连接），可在会话浮层中快速切换
- 断开整条连接前会列出受影响的终端、SFTP 目录、正在进行的传输和运行中的端口转发

### 终端

- VT 终端基于 ServerBox 作者 lollipopkit 维护的 `xterm.dart` 分支，OxideTerm 在此基础上继续做了移动端适配
- 游标拨轮（Vernier）支持精细横向移动光标，手指不遮挡提示符
- 可展开的双排扩展键栏：包含 `Esc`、`Tab`、`Ctrl`、`Alt`（单击作用于下一键，双击锁定）、方向键、`Home`/`End`、`PgUp`/`PgDn` 及常用 Shell 符号
- 连接蓝牙键盘或妙控键盘时可切换为紧凑辅助栏模式
- 粘贴多行内容前先弹出确认预览，避免换行直接触发执行
- 可调字体家族、字号（`8–32 pt`）、光标形状（块状、下划线、竖线）与光标闪烁
- 在 **设置 → 外观主题** 从系统相册为终端选择图片，实时预览、调整强度或恢复主题纯色
- 在 **设置 → 终端高亮** 按优先级管理关键词或正则规则，并选择是否打开语义着色。终端右上角菜单可单独调整当前会话。
- 用 **… → 在终端查找** 搜索当前会话输出并跳到前后匹配，支持区分大小写、正则和跨自动折行匹配。
- 在 **设置 → 快捷命令** 保存单行命令，可指定主机和收藏。在终端的 **… → 快捷命令** 选中命令后先填入草稿，点 **插入** 才粘贴到终端，不附带回车。

### 文件与传输

- SFTP 远程目录与本机暂存文件分区管理，可从底栏「文件」进入，也可从当前连接直接打开
- 支持路径面包屑导航、符号链接解析，并展示 POSIX 权限串、文件大小和修改时间
- 内置远程文件与本地暂存文件的文本预览，自动识别二进制文件
- 上传与下载传输队列显示实时速率和进度，支持取消、重新开始和断点续传（续传前会核对源文件元数据与服务器主机密钥）
- 重开 App 后，可在 **文件** 找回未完成的 SFTP 上传和下载；重新连接后由你选择是否续传
- 上传同名文件时可选择覆盖或保留两者（如 `name (1).ext`）
- 支持从系统文件选择器导入文件，并通过系统分享面板导出已下载的文件

### 端口转发

- 支持绑定到活跃 SSH 连接的本地转发（`-L`）、远程转发（`-R`）和动态转发（`-D` SOCKS5）
- 同时支持随主机保存的规则，以及仅在当前连接生命周期内有效的临时规则
- 默认仅绑定回环地址（`127.0.0.1` / `::1`）；本地与远程转发可按规则显式开启外部网卡监听（`0.0.0.0` / `::`），动态 SOCKS5 始终限制在回环地址
- 提供端口占用检测、目标可达性状态提示与监听地址一键复制

### 密钥

- 导入加密或未加密的 PEM 与 OpenSSH 私钥（支持 `Ed25519`、`RSA` 及 `ECDSA P-256 / P-384 / P-521`）
- 在设备本地离线生成 `Ed25519` 密钥对，可选设置私钥口令
- 查看密钥算法与 `SHA256` 指纹，一键复制 OpenSSH 公钥
- 保存主机配置、保存账号密码与保存私钥口令彼此独立，互不捆绑

### 个性化

- 内置与 OxideTerm 桌面版一致的 33 套深浅色主题，提供终端、主机列表与 SFTP 的只读预览样张
- 可调玻璃材质透明度，并自动跟随系统的「减少动态效果」设置
- 离线打包 4 款终端字体（`JetBrains Mono NF`、`Maple Mono NF CN`、`MesloLGM NF`、`CaskaydiaCove NF`），覆盖中日韩字符与 Nerd Fonts 图标
- 支持 11 种界面语言（简体中文、繁体中文、English、日本語、한국어、Français、Deutsch、Italiano、Español、Português (Brasil)、Tiếng Việt），也可跟随系统语言

---

## 隐私与安全

- 选择保存的密码、私钥和私钥口令存放在系统安全存储中（iOS Keychain 或 Android Keystore）；主机配置与工作区文件只保存非敏感元数据和密钥 ID 引用。
- 临时输入的密码、`keyboard-interactive` 回答和未保存的口令不会写入主机配置、日志或历史记录，认证结束或取消后立即释放引用（注：Dart 字符串由虚拟机垃圾回收托管，无法保证原地内存清零）。
- SSH 终端、SFTP、跳板机与端口转发共用同一份 `known_hosts` 主机信任记录。首次连接可选择「仅本次信任」或「信任并保存」；主机密钥发生变化时会阻断连接，需明确确认后才能替换。
- 端口转发规则默认只监听本机回环地址，除非你为单条规则主动开启外部访问，否则不会向局域网暴露转发端口。
- 所有 SSH、SFTP 与端口转发均通过进程内 Dart 接口完成，不拼接或调用本地 Shell 命令。

---

## 从源码构建

需要安装 Flutter（`>=3.50.0`，Dart `^3.14.0`）及对应目标的 Rust 工具链。构建 iOS 需要 Xcode，构建 Android 需要 Android SDK 和 NDK。Flutter 会自动编译 Rust 云同步核心。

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

`SshConnections` 按运行时 UUID 持有每条 `SshConnection`，连接不由单个页面隐式拥有，也不按主机名推断。终端会话、SFTP 目录视图、正在进行的传输和运行中的端口转发各自持有连接引用；只有当最后一个消费者释放后（或你主动断开整条连接时），底层 SSH 连接才会关闭。

多级跳板机按配置顺序连接，每一跳通过 SSH `direct-tcpip` 通道访问下一跳。每条连接用代数计数区分新旧连接，避免已取消的握手、过期的心跳探测或超时的 `tcpip-forward` 请求影响新连接。重连后会重新打开 SFTP 会话，中断的文件传输仍需手动继续。

```text
lib/
├── ssh/            # 连接注册表、跳板链路、known_hosts、凭据存储、-L/-R/-D 端口转发
├── terminal/       # 移动端终端控制器与 VT 接入
├── files/          # SFTP 传输队列、冲突与续传校验、本地文件暂存
├── workspace/      # 主机配置、分组、会话模型、持久化隧道规则
├── screens/        # 主机、文件、密钥、设置及终端、SFTP、端口隧道页面
├── design/         # 33 套配色主题、玻璃表面、底栏导航与动效
├── settings/       # 应用偏好设置与控件
└── l10n/           # 11 种界面语言的 ARB 语言包
third_party/
└── xterm/          # lollipopkit 的 xterm.dart 分支及本项目补丁
```

---

## 致谢

OxideTerm Mobile 基于以下开源项目与字体构建：

- [dartssh2](https://pub.dev/packages/dartssh2)：纯 Dart 实现的 SSHv2、SFTP 与端口转发协议栈
- [xuty 开发的 xterm.dart](https://github.com/TerminalStudio/xterm.dart) 与 [lollipopkit 为 ServerBox 维护的分支](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272)：本项目以该分支为基础，并保留[本地修改说明](third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl)：纯 Dart Ed25519 密码学实现
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)：iOS Keychain 与 Android Keystore 安全存储封装
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/)、[Maple Mono](https://github.com/subframe7536/maple-font)、[Meslo-Font](https://github.com/andreberg/Meslo-Font)、[Cascadia Code](https://github.com/microsoft/cascadia-code) 与 [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts)：内置终端字体

---

## 许可与第三方声明

OxideTerm Mobile 自有应用代码保留所有权利。第三方组件按各自的许可证分发。

在 **设置 → 关于 → 开源许可证** 中，可按组件名搜索并离线查看许可证原文。比如搜索 `ServerBox`，就能找到 xterm.dart 分支的 [MIT 许可证和版权声明](third_party/xterm/LICENSE)。组件与字体的来源见[第三方声明](assets/licenses/NOTICE.txt)。

请只在你拥有或已获授权访问的系统上使用 OxideTerm Mobile。
