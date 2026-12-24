<div align="center">

# OxideTerm Mobile

**適用於 iOS、iPadOS 與 Android 的原生 SSH 用戶端。**

SSH · Mosh · Telnet · SFTP · 遠端編輯 · 連接埠轉發 · 雙向雲端同步

[![最新版本](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![支援平台](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![授權條款](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![LINUX DO 社群](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![微信交流群](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm 桌面版](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**下載安裝**](#install) ·
[**同步教學**](#desktop-sync) ·
[**文件**](https://oxideterm.app) ·
[**OxideTerm 桌面版**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**問題回報**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile：主機清單、終端機與 SFTP" width="920">

</div>

---

## OxideTerm Mobile 是什麼

OxideTerm Mobile 是 [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) 系列的 iOS、iPadOS 與 Android 用戶端，以 Flutter 與 Rust 建構。它將主機、檔案、金鑰與設定拆分為清楚的獨立檢視，底層共用活躍的 SSH 連線，並能依視窗寬度在手機與橫向平板之間平滑切換版面。

## 為什麼選擇 OxideTerm Mobile

- **連線一次，處處可用。** SSH 終端機、SFTP 目錄、檔案傳輸與連接埠轉發依執行階段連線識別共用同一條 SSH 工作階段。關閉終端機不會中斷進行中的傳輸與轉發，返回主機清單也不會斷線。
- **專為行動網路設計。** 一般 SSH 透過心跳持續探測連線狀態；需要跨 Wi-Fi / 行動網路漫遊時可使用 **Mosh** UDP 工作階段，斷網時保留畫面並提示等待網路，恢復後繼續原工作階段。
- **兼顧觸控螢幕、平板與外接鍵盤。** 拖曳游標撥輪可逐字微調游標且不遮擋命令列；展開雙排擴充鍵列即可輸入修飾鍵與常用符號；在 iPad 等寬螢幕視窗（`>= 840dp`）下自動切換為左側邊欄、置中彈窗與平鋪分頁列。
- **與 OxideTerm 桌面版雙向雲端同步。** 使用同一套加密 v3 格式，支援在 8 種雲端儲存上雙向同步主機、群組、跳板路徑、連接埠轉發、快捷命令、Mosh 與 Telnet 設定。
- **延續桌面端主題與字體。** 離線內建 OxideTerm 全部 33 套配色主題，以及 4 款常用 Nerd Fonts 終端機字體。

---

## 介面截圖

### 遠端文字編輯、連接埠轉發與主題

![遠端文字編輯、連接埠轉發與 33 套 OxideTerm 主題](../screenshots/editor-tunnels-themes.png)

### 寬螢幕自適應版面（iPad 與橫向平板）

![iPad 寬螢幕左側邊欄與平鋪終端機分頁列](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## 下載與安裝

- **Android（ARM64）**：下載 [OxideTerm-Mobile-v0.1.3-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.3/OxideTerm-Mobile-v0.1.3-android-arm64-v8a.apk)，或檢視[所有版本](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases)。
- <a id="ios-install"></a>**iOS / iPadOS**：下載[未簽署的 IPA](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.3/OxideTerm-Mobile-v0.1.3-ios-unsigned.ipa)，匯入 AltStore、SideStore 或 Sideloadly，以自己的 Apple ID 簽署後安裝。

<a id="desktop-sync"></a>

## 與桌面版手動同步

1. 先在桌面版使用自選儲存服務完成一次 v3 同步。在手機開啟「設定 → 雲端同步」，使用相同的服務、帳號、命名空間與同步密碼。儲存服務的密碼或權杖與同步密碼不同。
2. 只需幾台 SSH 主機？預覽主機，勾選後加入即可。不覆寫現有主機，也不回寫雲端。
3. 雙向同步需要讀寫權限。預覽兩端的變更與刪除，選擇要保留的版本後確認同步。回到桌面版再次同步以取得手機上的變更。

登入密碼預設不同步。若要同步已儲存的 SSH、跳板機與 Mosh 登入密碼，先在桌面版開啟「同步敏感憑證」並同步，再於手機上為本次操作開啟「同步登入密碼」。密碼隨 v3 快照端對端加密。關閉開關不會刪除歷史快照。私鑰仍需在本機選取。快捷指令的內容會同步，請勿寫入密碼或權杖。

匯入後可在金鑰頁勾選多台 SSH 主機、個別跳點或 Mosh 設定，綁定本機金鑰。

---

## 功能

### 主機、通訊協定與雙向雲端同步

- 依群組整理已儲存的 **SSH**、**Mosh** 與 **Telnet** 設定，支援搜尋與篩選，也可以不儲存直接發起暫時 SSH 連線
- **SSH**：支援密碼（儲存密碼、每次連線詢問或明確空密碼）、受管私鑰，以及多輪 `keyboard-interactive` 互動式驗證（2FA / 動態密碼）
- **多級跳板機**：連線前設定有序跳板路徑，每一跳獨立驗證，支援測試整條路徑並定位失敗跳點
- **Mosh**：支援獨立 Mosh 設定，也可在無跳板的 SSH 主機選單一鍵「以 Mosh 開啟」；透過短命 SSH 通道啟動 `mosh-server`，工作階段金鑰僅駐留記憶體，切換網路或返回前景時自動重繫結本機 UDP 連接埠，啟動或 UDP 失敗時提供明確的「改用 SSH」回退
- **Telnet**：純 Dart RFC 854 用戶端（支援 `NAWS`、`TTYPE`、`ECHO`、`SGA`），可分別設定輸入／輸出換行符號（`LF`、`CRLF`、`CR` 或保持原樣）
- **雙向雲端同步**（**設定 → 雲端同步**）：唯讀匯入只加入 SSH 主機、所屬群組與跳板路徑。與桌面版手動雙向同步還包括連接埠轉發、快捷命令、Mosh 與 Telnet 設定。所有衝突可先暫存選擇再統一確認寫入，中斷的上傳可在同一空間續傳。支援 HTTP JSON、WebDAV、S3 / 阿里雲 OSS、Git（相容 GitHub API）、GitHub Gist、Dropbox、OneDrive 與 Google Drive。

  Dropbox、OneDrive 與 Google Drive 使用手動輸入的存取權杖。若同步空間位於應用程式專用資料夾，權杖須由桌面端使用的同一雲端應用程式為同一帳號簽發。
- 支援同時保持多條獨立連線（包括同一台伺服器的多條連線）；中斷整條連線前會列出所有受影響的終端機、SFTP 目錄、進行中傳輸與執行中的連接埠轉發

### 終端機

- VT 終端機基於 ServerBox 作者 lollipopkit 維護的 `xterm.dart` 分支，OxideTerm 在此基礎上持續進行行動端適配
- 右上角精巧窄選單集中收納終端機工具、工作階段設定與斷線操作，不遮擋左側終端機輸出
- 游標撥輪（Vernier）支援精細橫向移動游標，手指不遮擋提示字元
- 可展開的雙排擴充鍵列：包含 `Esc`、`Tab`、`Ctrl`、`Alt`（單擊作用於下一鍵，雙擊鎖定）、方向鍵、`Home`/`End`、`PgUp`/`PgDn` 與常用 Shell 符號；寬螢幕搭配外接鍵盤時自動收合虛擬鍵列
- 貼上多行內容前先跳出確認預覽，避免換行直接觸發執行
- 可調字體家族、字級（`8–32 pt`）、游標形狀（方塊、底線、直線）與游標閃爍
- **終端機背景圖片**（**設定 → 外觀主題**）：從系統相簿選圖、調整強度，支援 **填滿 / 適應 / 拉伸 / 並排** 4 種適應方式，並可透過互動式取景器拖曳選擇要顯示圖片的區域
- **終端機高亮**（**設定 → 終端機高亮**）：依優先順序管理關鍵字或正規表示式規則，支援語意著色，可在終端機選單中依工作階段個別覆寫
- **在終端機尋找**：跨自動折行搜尋目前輸出並跳至前後符合項目，支援區分大小寫與正規表示式
- **快捷命令**（**設定 → 快捷命令**）：儲存全域或綁定主機的單行命令與收藏；選取後先進入草稿，點 **插入** 才貼到終端機，不附帶 Enter

### 檔案、目錄收藏與遠端文字編輯

- SFTP 遠端目錄與本機暫存檔案分區管理，可從「檔案」進入，也可從目前 SSH 連線直接開啟
- 支援路徑麵包屑導覽、符號連結解析，並顯示 POSIX 權限字串、檔案大小與修改時間
- **依主機區分的目錄收藏**：在遠端目錄點星號收藏，下次可從「檔案」頁一鍵直達該目錄（自動重用既有工作階段或發起連線），也可在 SFTP 內透過頂部快捷標籤快速跳轉
- **遠端文字預覽與原地編輯**（上限 `4 MiB` UTF-8）：預設唯讀預覽防止捲動誤改，點「編輯」原地切入編輯狀態；提供尋找與取代、復原／重做與常用符號輔助列、輕量設定檔著色、自動換行切換，原樣保留 `UTF-8 BOM` 與 `LF`/`CRLF` 換行符號，儲存前驗證遠端版本防止覆寫，並優先使用原子重新命名（不支援時回退直寫）
- 上傳與下載傳輸佇列顯示即時速率與進度，支援取消、重新開始、斷點續傳（續傳前核對中繼資料與主機金鑰）及重啟 App 後找回未完成傳輸
- 上傳同名衝突支援覆寫或保留兩者（如 `name (1).ext`），支援系統檔案選擇器匯入與系統分享面板匯出

### 連接埠轉發

- 支援綁定至活躍 SSH 連線的本機轉發（`-L`）、遠端轉發（`-R`）與動態轉發（`-D` SOCKS5）
- 同時支援隨主機儲存的規則（參與雲端同步）以及僅目前連線有效的暫時規則
- 預設僅監聽迴路位址（`127.0.0.1` / `::1`）；本機與遠端轉發可依規則開啟外部介面（`0.0.0.0` / `::`），動態 SOCKS5 始終限制於迴路位址
- 提供連接埠衝突偵測、目標可達性狀態提示與監聽位址一鍵複製

### 金鑰與安全

- 匯入加密或未加密的 PEM 與 OpenSSH 私鑰（`Ed25519`、`RSA`、`ECDSA P-256 / P-384 / P-521`），或離線本機產生 `Ed25519` 金鑰對
- 檢視金鑰演算法與 `SHA256` 指紋，一鍵複製 OpenSSH 公鑰
- 儲存主機設定、儲存帳號密碼與儲存私鑰密碼彼此獨立
- **生物辨識鎖定**（**設定 → 生物辨識鎖定**）：支援 Face ID / 指紋鎖定冷啟動與切回前景，支援系統鎖定畫面密碼回退

### 個人化與多螢幕自適應

- 內建與桌面版一致的 33 套深淺色主題，提供終端機、主機清單與 SFTP 的唯讀預覽樣張
- 可調玻璃材質透明度，並自動跟隨系統的「減少動態效果」設定
- 離線打包 4 款終端機字體（`JetBrains Mono NF`、`Maple Mono NF CN`、`MesloLGM NF`、`CaskaydiaCove NF`），涵蓋中日韓字元與 Nerd Fonts 圖示
- **寬螢幕自適應版面**（iPad 與橫向平板 `>= 840dp`）：自動將底欄切換為左側邊欄與活動工作階段快切、彈層置中為精巧卡片、表單／清單限寬置中，並將終端機與 SFTP 頂欄展開為平鋪工作階段分頁列
- 內建 12 份介面語言包（簡體中文、繁體中文、English、日本語、한국어、Français、Deutsch、Italiano、Español、Português、Português (Brasil)、Tiếng Việt），也可跟隨系統語言

---

## 隱私與安全

- 儲存的密碼、私鑰與私鑰密碼存放於系統安全儲存空間（iOS Keychain 或 Android Keystore）；主機設定與工作區檔案僅儲存非敏感中繼資料與金鑰 ID 參照。
- 暫時輸入的密碼、`keyboard-interactive` 回應、Mosh 啟動工作階段金鑰與未儲存的密碼不會寫入主機設定、日誌或歷史紀錄，驗證結束或取消後立即釋放參照（註：Dart 字串由虛擬機器垃圾回收管理，無法保證原地記憶體清零）。
- SSH 終端機、Mosh SSH 引導、SFTP、跳板機與連接埠轉發共用同一份 `known_hosts` 主機信任紀錄；主機金鑰變更時會阻斷連線，須明確確認後才能替換。
- 連接埠轉發規則預設僅監聽本機迴路位址，除非你為單一規則明確開啟外部存取。
- 所有 SSH、Mosh、Telnet、SFTP 與連接埠轉發皆透過處理程序內介面完成，不拼接或呼叫本機 Shell 命令。

---

## 從原始碼建構

需要安裝 Flutter（`>=3.50.0`，Dart `^3.14.0`）及對應目標的 Rust 工具鏈。建構 iOS 需要 Xcode，建構 Android 需要 Android SDK 與 NDK。Flutter 會透過 `hook/build.dart` 自動編譯 Rust 原生函式庫。

```bash
# 安裝相依套件並產生多語言程式碼
flutter pub get
flutter gen-l10n

# 在模擬器或實機上執行
flutter run

# 執行靜態分析與測試
flutter analyze
flutter test
```

### 整體結構

`SshConnections` 依執行階段 UUID 持有每條連線，連線不由單一頁面隱式擁有。SSH 終端機、SFTP 目錄、檔案傳輸與連接埠轉發各自持有獨立參照；關閉任一消費者不會影響其他正在使用同一連線的功能。Mosh 與 Telnet 工作階段使用獨立載體，關閉時不會影響同主機上的 SSH 工作階段。

```text
lib/
├── ssh/            # 連線登錄表、跳板鏈路、known_hosts、憑證儲存、-L/-R/-D 連接埠轉發
├── protocols/      # 純 Dart RFC 854 Telnet 用戶端與 Mosh UDP 工作階段管理
├── terminal/       # 行動端終端機控制器、高亮、尋找與 VT 接入
├── files/          # SFTP 傳輸佇列、衝突與續傳驗證、遠端文字讀寫、本機檔案暫存
├── cloud_sync/     # 加密 v3 雲端儲存配接器、FFI 副本橋接與同步背景工作區
├── workspace/      # SSH / Mosh / Telnet 設定、群組、目錄收藏、快捷命令與通道規則
├── screens/        # 主機、檔案、金鑰、設定、終端機、SFTP、遠端編輯器與通道頁面
├── design/         # 33 套配色主題、玻璃表面、寬螢幕自適應、底欄導覽與動效
├── settings/       # 應用程式偏好設定、生物辨識門禁與終端機背景圖片儲存
└── l10n/           # 多語言 ARB 語言包
native/
├── cloud_sync/     # Rust v3 加密 CRDT 雲端同步核心與 FFI 橋接
└── terminal_regex/ # Rust 終端機尋找與高亮正規表示式引擎
third_party/
└── xterm/          # lollipopkit 的 xterm.dart 分支及本專案補丁
```

---

## 致謝

OxideTerm Mobile 基於以下開源專案與字體建構：

- [dartssh2](https://pub.dev/packages/dartssh2)：純 Dart 實作的 SSHv2、SFTP 與連接埠轉發通訊協定堆疊
- [dart_mosh](https://pub.dev/packages/dart_mosh)：純 Dart 實作的 Mosh 傳輸通訊協定函式庫
- [xuty 開發的 xterm.dart](https://github.com/TerminalStudio/xterm.dart) 與 [lollipopkit 為 ServerBox 維護的分支](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272)：本專案以此分支為基礎，並保留[本機修改說明](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl)：純 Dart Ed25519 密碼學實作
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)：iOS Keychain 與 Android Keystore 安全儲存封裝
- [local_auth](https://pub.dev/packages/local_auth)：Face ID、指紋與系統鎖定畫面密碼驗證
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/)、[Maple Mono](https://github.com/subframe7536/maple-font)、[Meslo-Font](https://github.com/andreberg/Meslo-Font)、[Cascadia Code](https://github.com/microsoft/cascadia-code) 與 [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts)：內建終端機字體

---

## 授權與第三方聲明

OxideTerm Mobile 自有應用程式程式碼採用 [Mozilla Public License 2.0（MPL-2.0）](../../LICENSE) 開源。第三方元件依各自的授權條款散佈。

在 **設定 → 關於 → 開源授權** 中，可依元件名稱搜尋並離線檢視授權原文。例如搜尋 `ServerBox`，即可找到 xterm.dart 分支的 [MIT 授權與版權聲明](../../third_party/xterm/LICENSE)。元件與字體的來源見[第三方聲明](../../assets/licenses/NOTICE.txt)。

請僅在你擁有或已獲授權存取的系統上使用 OxideTerm Mobile。
