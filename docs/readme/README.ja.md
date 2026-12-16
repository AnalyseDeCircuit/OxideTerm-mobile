<div align="center">

# OxideTerm Mobile

**iOS、iPadOS、Android 向けのネイティブ SSH クライアント。**

SSH · Mosh · Telnet · SFTP · リモート編集 · ポート転送 · 双方向クラウド同期

[![最新リリース](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![対応プラットフォーム](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![ライセンス](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![LINUX DO コミュニティ](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![WeChat 交流グループ](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm デスクトップ版](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**ダウンロード**](#install) ·
[**同期ガイド**](#desktop-sync) ·
[**ドキュメント**](https://oxideterm.app) ·
[**OxideTerm デスクトップ版**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**問題を報告**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile：ホスト一覧・ターミナル・SFTP" width="920">

</div>

---

## OxideTerm Mobile とは

OxideTerm Mobile は Flutter と Rust で構築された、[OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) ファミリーの iOS、iPadOS、Android 向けクライアントです。ホスト、ファイル、鍵、設定をすっきりとした独立ビューに分けつつ、裏側ではアクティブな SSH 接続を共有し、ウィンドウ幅に応じてスマートフォンから横向きタブレットまで滑らかにレイアウトを切り替えます。

## OxideTerm Mobile を選ぶ理由

- **一度接続すれば、すべてに使える。** SSH ターミナル、SFTP ディレクトリ、ファイル転送、ポート転送はランタイム接続 ID ごとに 1 本の SSH 接続を共有します。ターミナルを閉じても進行中の転送やポート転送は止まらず、ホスト一覧へ戻っても切断されません。
- **モバイル回線向けに設計。** 通常の SSH ではハートビートで接続状態を監視し、Wi-Fi／モバイル通信の切り替えが多い環境では **Mosh** の UDP セッションを利用できます。オフライン時も画面を保持し、回線復帰後に元のセッションへ戻れます。
- **タッチ操作・タブレット・外付けキーボードに対応。** バーニアダイヤルをドラッグすれば指でコマンド行を隠さずに 1 文字単位でカーソル移動でき、2 段展開の拡張キーバーで修飾キーや記号を素早く入力できます。iPad などのワイド画面（`>= 840dp`）では自動的に左サイドバー、中央ダイアログ、インラインタブ表示へ切り替わります。
- **OxideTerm デスクトップ版との双方向クラウド同期。** デスクトップ版と同じ暗号化 v3 フォーマットを使い、8 種類のクラウドバックエンドでホスト、グループ、踏み台経路、ポート転送、クイックコマンド、Mosh／Telnet プロファイルを双方向同期できます。ローカルのパスワードや秘密鍵は一切アップロードされません。
- **デスクトップ版のテーマとフォントをそのまま継承。** OxideTerm の全 33 カラーテーマと 4 種類の Nerd Fonts をオフライン同梱しています。

---

## スクリーンショット

### リモートテキスト編集・ポート転送・テーマ

![リモートテキスト編集・ポート転送・33種類の OxideTerm テーマ](../screenshots/editor-tunnels-themes.png)

### ワイド画面アダプティブレイアウト（iPad・タブレット）

![iPad 向け左サイドバーとインラインターミナルタブ](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## インストール

- **Android（ARM64）**：[OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk) をダウンロードするか、[すべてのリリース](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases)をご覧ください。
- <a id="ios-install"></a>**iOS / iPadOS**：[未署名の IPA](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa) をダウンロードし、AltStore、SideStore、Sideloadly などで自分の Apple ID を使って署名してからインストールします。

<a id="desktop-sync"></a>

## デスクトップ版と手動で同期する

1. デスクトップ版で任意のストレージに一度 v3 同期します。モバイルの「設定 → クラウド同期」で同じサービス、アカウント、名前空間、同期パスワードを指定します。ストレージのパスワードやトークンは別に入力します。
2. 一部の SSH ホストだけを取り込むには、プレビューで選択して追加します。既存ホストとクラウドは変更されません。
3. 双方向同期には読み書き権限が必要です。両側の変更と削除を確認し、競合を解決して確定します。デスクトップ版でもう一度同期すると、モバイルでの変更を受け取れます。

ホストや踏み台の鍵は端末ごとに選びます。保存済みのログインパスワードと秘密鍵は同期されません。クイックコマンドの本文は同期されるため、機密情報を含めないでください。

鍵の画面で複数の SSH ホスト、踏み台、Mosh プロファイルに端末の鍵を割り当てられます。

---

## 主な機能

### ホスト・プロトコル・クラウド同期

- 保存済みの **SSH**、**Mosh**、**Telnet** プロファイルをグループで整理し、検索・絞り込みが可能。保存せずに一時的な SSH 接続を開くこともできます
- **SSH**：パスワード認証（保存、接続ごとに入力、明示的な空パスワード）、管理済み秘密鍵、複数ラウンドの `keyboard-interactive` 認証（2FA / OTP）に対応
- **多段踏み台（Jump hosts）**：接続前に順序付き踏み台経路を構成でき、各ホップで個別に認証。経路テストで失敗したホップを特定可能
- **Mosh**：専用プロファイルに加え、直接続 SSH ホストのメニューから **Mosh で開く** を実行可能。短命の SSH チャネル経由で `mosh-server` を起動し、セッション鍵はメモリ上のみに保持。回線復帰時にローカル UDP ソケットを再バインドし、起動や UDP 失敗時には明示的な **SSH に切り替え** フォールバックを提供
- **Telnet**：純粋 Dart 製の RFC 854 クライアント（`NAWS`、`TTYPE`、`ECHO`、`SGA` 対応）。入出力それぞれの改行コード（`LF`、`CRLF`、`CR`、変換なし）を設定可能
- **双方向クラウド同期**（**設定 → クラウド同期**）：読み取り専用インポートでは SSH ホスト、所属グループと踏み台経路を追加します。手動の双方向同期ではポート転送、クイックコマンド、Mosh／Telnet プロファイルも対象になります。すべての競合選択をステージングしてから一括確定でき、中断したアップロードも同じスペースで再開可能。HTTP JSON、WebDAV、S3 / Alibaba Cloud OSS、Git（GitHub 互換 API）、GitHub Gist、Dropbox、OneDrive、Google Drive に対応。ローカルのパスワード、トークン、秘密鍵は公開されません。

  Dropbox、OneDrive、Google Drive は手動入力のアクセストークンを使用します。アプリ専用フォルダを使う場合は、デスクトップ版と同じクラウドアプリ・同じアカウントで発行したトークンを指定してください。
- 複数サーバーへの同時接続や同一サーバーへの複数独立接続に対応。接続全体を切断する際は、影響を受けるターミナル、SFTP ディレクトリ、転送タスク、ポート転送を一覧で確認できます

### ターミナル

- ServerBox の作者 lollipopkit 氏が保守する `xterm.dart` フォークをベースに、OxideTerm 独自のモバイル最適化を加えた VT ターミナル
- 左側の出力を隠さずにツール・セッション設定・切断操作へアクセスできるコンパクトな右上メニュー
- プロンプトを指で隠さず細かな横移動ができるバーニアカーソルダイヤル
- 展開可能な 2 段拡張キーバー：`Esc`、`Tab`、`Ctrl`、`Alt`（単押しで次のキーに適用、ダブルタップでロック）、矢印キー、`Home`/`End`、`PgUp`/`PgDn`、主要なシェル記号を収録。ワイド画面で外付けキーボード使用時は自動的に非表示
- 改行を含むテキストの貼り付け前に確認プレビューを表示し、意図しない実行を防止
- フォントファミリー、フォントサイズ（`8–32 pt`）、カーソル形状（ブロック／下線／縦線）、点滅設定を調整可能
- **ターミナル背景画像**（**設定 → 外観**）：ローカル画像を選択し、濃度調整や 4 種類の表示モード（**カバー**、**全体表示**、**引き伸ばし**、**タイル**）を選択可能。インタラクティブな焦点ピッカーで表示位置をドラッグ調整できます
- **ターミナルハイライト**（**設定 → ターミナルハイライト**）：優先度付きキーワード／正規表現ルールとセマンティックカラーリングに対応し、セッションごとにメニューから上書き可能
- **ターミナル内検索**：自動折り返しを跨いで現在の出力を検索し、大文字・小文字区別や正規表現に一致する前後へジャンプ
- **クイックコマンド**（**設定 → クイックコマンド**）：ホスト別またはグローバルに単行コマンドとお気に入りを保存。選択時は下書きに入り、**挿入** を押したときのみ改行なしでターミナルへ貼り付け

### ファイル・ブックマーク・リモートテキスト編集

- 端末内ローカルステージング領域を備えた SFTP ブラウザ。**ファイル** タブからもアクティブな SSH 接続からも直接開けます
- パンくずナビゲーション、シンボリックリンク解決、POSIX パーミッション、ファイルサイズ、更新日時の表示に対応
- **ホスト別ディレクトリブックマーク**：任意のリモートディレクトリにスターを付けて、**ファイル** タブ（既存セッションを再利用、なければ自動接続）や SFTP 内のクイックジャンプ帯から一発移動
- **リモートテキストプレビュー＆その場編集**（上限 `4 MiB` UTF-8）：スクロール中の誤編集を防ぐため最初は読み取り専用プレビューで開き、そのまま編集モードへ切り替え可能。検索＆置換、元に戻す／やり直し、記号バー、軽量な設定ファイル色分け、折り返し切替、`UTF-8 BOM` と `LF`/`CRLF` 保持、保存前のリモート更新競合検知、一時ファイルによるアトミック置換（非対応時は直接書き込みフォールバック）を実装
- アップロード／ダウンロード転送キューでリアルタイム速度・進捗を表示。キャンセル、再試行、オフセット再開（ファイルメタデータとホスト鍵を検証）、アプリ再起動後の未完了タスク復元に対応
- アップロード同名衝突時の上書き／両方保持（`name (1).ext`）、システムファイルピッカーからの取り込み、ネイティブ共有シートへの書き出しに対応

### ポート転送

- アクティブな SSH 接続に紐づくローカル（`-L`）、リモート（`-R`）、ダイナミック（`-D` SOCKS5）転送に対応
- ホスト単位の保存ルール（クラウド同期対象）と、現在の接続限定の一時ルールを併用可能
- デフォルトはループバック（`127.0.0.1` / `::1`）のみにバインド。ローカル／リモート転送はルールごとに外部インターフェース（`0.0.0.0` / `::`）を許可でき、ダイナミック SOCKS5 は常にループバック限定
- ポート競合検知、転送先の到達性ステータス、リスニングアドレスのワンタップコピーに対応

### 鍵とセキュリティ

- 暗号化・非暗号化の PEM / OpenSSH 秘密鍵（`Ed25519`、`RSA`、`ECDSA P-256 / P-384 / P-521`）をインポート、または端末上でオフラインの `Ed25519` 鍵ペアを生成
- アルゴリズムと `SHA256` フィンガープリントを確認し、OpenSSH 公開鍵をワンタップでコピー
- ホストプロファイル保存、アカウントパスワード保存、秘密鍵パスフレーズ保存はすべて独立して選択可能
- **生体認証ロック**（**設定 → 生体認証ロック**）：起動時やフォアグラウンド復帰時に Face ID／指紋認証で保護し、デバイスパスコードへのフォールバックにも対応

### カスタマイズとアダプティブレイアウト

- OxideTerm デスクトップ版と共通の 33 種類のダーク／ライトテーマを内蔵し、ターミナル・ホスト一覧・SFTP の読み取り専用プレビューを確認可能
- ガラス素材の透明度を調整でき、OS の「視差効果を減らす／アニメーション削減」設定を自動的に尊重
- 4 種類のターミナルフォント（`JetBrains Mono NF`、`Maple Mono NF CN`、`MesloLGM NF`、`CaskaydiaCove NF`）をオフライン同梱し、CJK 文字と Nerd Fonts アイコンをカバー
- **ワイド画面アダプティブレイアウト**（iPad および横向きタブレット `>= 840dp`）：下部ドックを左サイドバーとアクティブセッション切替へ変更し、シートを中央コンパクトダイアログ化、フォームや一覧の幅を最適化し、ターミナル／SFTP のセッションピルをインラインタブバーへ展開
- 12 種類の UI 言語カタログ（英語、簡体字中国語、繁体字中国語、日本語、韓国語、フランス語、ドイツ語、イタリア語、スペイン語、ポルトガル語、ブラジルポルトガル語、ベトナム語）を内蔵し、システム言語への追従にも対応

---

## プライバシーとセキュリティ

- 保存したパスワード、秘密鍵、パスフレーズは OS の安全なキーストア（iOS Keychain / Android Keystore）に格納されます。ホストプロファイルやワークスペースファイルには非機密メタデータと鍵 ID のみを保存します。
- ワンタイムパスワード、`keyboard-interactive` 応答、Mosh ブートストラップ用セッション鍵、未保存のパスフレーズはホスト設定・ログ・履歴へ書き出さず、認証完了またはキャンセル後に参照を破棄します（Dart の文字列は GC 管理のため、メモリ上のインプレース消去は保証されません）。
- SSH ターミナル、Mosh SSH ブートストラップ、SFTP、踏み台、ポート転送は共通の `known_hosts` ストアでホスト鍵を検証します。ホスト鍵が変化した場合は接続をブロックし、明示的な確認なしに置き換えません。
- ポート転送ルールはデフォルトでループバックのみにバインドし、ルールごとに許可しない限りローカルネットワークへ公開しません。
- SSH、Mosh、Telnet、SFTP、ポート転送はすべて型付き API によりプロセス内で実行され、ローカルのシェルコマンドを組み立てて呼び出すことはありません。

---

## ソースからのビルド

Flutter（`>=3.50.0`、Dart `^3.14.0`）と対象ターゲット向け Rust ツールチェーンに加え、iOS ビルドには Xcode、Android ビルドには Android SDK / NDK が必要です。Rust ネイティブライブラリは `hook/build.dart` 経由で自動ビルドされます。

```bash
# 依存関係の取得と多言語コード生成
flutter pub get
flutter gen-l10n

# シミュレータ、エミュレータ、または実機で実行
flutter run

# 静的解析とテストの実行
flutter analyze
flutter test
```

### 構成

`SshConnections` はページやホスト名ではなくランタイム UUID でライブ接続を管理します。SSH ターミナル、SFTP ビュー、転送タスク、ポート転送ルールはそれぞれ独立した参照を持つため、1 つのコンシューマーを閉じても他へ影響しません。Mosh と Telnet セッションは独立したキャリアを持ち、終了しても同一ホスト上の SSH 接続へ影響しません。

```text
lib/
├── ssh/            # 接続レジストリ、踏み台、known_hosts、認証情報、-L/-R/-D ポート転送
├── protocols/      # 純粋 Dart RFC 854 Telnet クライアントと Mosh UDP セッション管理
├── terminal/       # モバイルターミナル制御、ハイライト、検索、VT 統合
├── files/          # SFTP 転送キュー、競合・再開検証、リモートテキスト I/O、ローカルステージング
├── cloud_sync/     # 暗号化 v3 クラウドストレージアダプタ、FFI レプリカ橋渡し、同期ワーカー
├── workspace/      # SSH / Mosh / Telnet プロファイル、グループ、ブックマーク、クイックコマンド、トンネル規則
├── screens/        # ホスト、ファイル、鍵、設定、ターミナル、SFTP、リモートエディタ、トンネル画面
├── design/         # 33 カラーパレット、ガラス表現、アダプティブレイアウト、ドック、モーション
├── settings/       # アプリ設定、生体認証ロックゲート、背景画像ストレージ
└── l10n/           # 対応 UI 言語ごとの ARB カタログ
native/
├── cloud_sync/     # Rust v3 暗号化 CRDT 同期コアと FFI ブリッジ
└── terminal_regex/ # Rust ターミナル検索・ハイライト正規表現エンジン
third_party/
└── xterm/          # lollipopkit 氏の xterm.dart フォーク（ローカルパッチ含む）
```

---

## クレジット

OxideTerm Mobile は以下のオープンソースプロジェクトとフォントの上に構築されています：

- [dartssh2](https://pub.dev/packages/dartssh2)：純粋 Dart 実装の SSHv2、SFTP、ポート転送スタック
- [dart_mosh](https://pub.dev/packages/dart_mosh)：純粋 Dart 実装の Mosh トランスポート
- xuty 氏による [xterm.dart](https://github.com/TerminalStudio/xterm.dart) および [lollipopkit 氏が ServerBox 向けに保守するフォーク](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272)：本プロジェクトはこのフォークをベースに[ローカルパッチ](../../third_party/xterm/README.oxideterm.md)を適用しています
- [PineNaCl](https://pub.dev/packages/pinenacl)：Dart 製 Ed25519 暗号ライブラリ
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)：iOS Keychain / Android Keystore ストレージ
- [local_auth](https://pub.dev/packages/local_auth)：Face ID、指紋認証、デバイスパスコード認証
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/)、[Maple Mono](https://github.com/subframe7536/maple-font)、[Meslo-Font](https://github.com/andreberg/Meslo-Font)、[Cascadia Code](https://github.com/microsoft/cascadia-code)、[Nerd Fonts](https://github.com/ryanoasis/nerd-fonts)：同梱ターミナルフォント

---

## ライセンスと通知

OxideTerm Mobile 独自のアプリケーションコードは [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE) の下で公開されています。サードパーティ製コンポーネントはそれぞれのライセンスに従って配布されます。

**設定 → このアプリについて → オープンソースライセンス** でコンポーネント名を検索すると、同梱されたライセンス全文をオフラインで確認できます。たとえば `ServerBox` と検索すると xterm.dart フォークの [MIT ライセンスおよび著作権表示](../../third_party/xterm/LICENSE)を確認できます。コンポーネントとフォントの帰属については[サードパーティ通知](../../assets/licenses/NOTICE.txt)をご覧ください。

OxideTerm Mobile は、ご自身が所有するシステムまたは正当なアクセス権限を持つシステムでのみご利用ください。
