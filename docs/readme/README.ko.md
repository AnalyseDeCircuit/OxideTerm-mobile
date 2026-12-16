<div align="center">

# OxideTerm Mobile

**iOS, iPadOS 및 Android용 네이티브 SSH 클라이언트.**

SSH · Mosh · Telnet · SFTP · 원격 편집 · 포트 포워딩 · 양방향 클라우드 동기화

[![최신 릴리스](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![지원 플랫폼](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![라이선스](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![LINUX DO 커뮤니티](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![WeChat 커뮤니티](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm 데스크톱](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**다운로드**](#install) ·
[**동기화 안내**](#desktop-sync) ·
[**문서**](https://oxideterm.app) ·
[**OxideTerm 데스크톱**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**문제 신고**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile: 호스트, 터미널 및 SFTP" width="920">

</div>

---

## OxideTerm Mobile 소개

OxideTerm Mobile은 Flutter와 Rust로 만든 [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm) 제품군의 iOS, iPadOS 및 Android 클라이언트입니다. 호스트, 파일, 키, 설정을 깔끔한 개별 화면으로 분리하면서도 내부적으로는 활성 SSH 연결을 공유하며, 창 너비에 따라 스마트폰부터 가로 모드 태블릿까지 자연스럽게 레이아웃을 전환합니다.

## OxideTerm Mobile을 선택하는 이유

- **한 번 연결하면 모든 도구에서 공유.** SSH 터미널, SFTP 디렉터리, 파일 전송, 포트 포워딩이 런타임 연결 ID 기준으로 하나의 SSH 연결을 공유합니다. 터미널을 닫아도 전송과 포트 포워딩은 유지되며, 호스트 목록으로 돌아가도 연결이 끊어지지 않습니다.
- **모바일 네트워크 환경에 맞춘 설계.** 일반 SSH에서는 하트비트로 연결 상태를 계속 점검하고, Wi-Fi/셀룰러 전환이 잦을 때는 **Mosh** UDP 세션을 사용해 네트워크가 복구될 때 기존 세션을 그대로 이어갈 수 있습니다.
- **터치스크린, 태블릿, 외장 키보드 모두에 최적화.** 버니어 다이얼을 드래그해 명령줄을 가리지 않고 한 글자씩 커서를 이동할 수 있으며, 2줄 확장 키바로 조합 키와 기호를 빠르게 입력합니다. iPad 등 넓은 화면(`>= 840dp`)에서는 왼쪽 사이드바, 중앙 다이얼로그, 인라인 세션 탭으로 자동 전환됩니다.
- **OxideTerm 데스크톱과 양방향 클라우드 동기화.** 데스크톱과 동일한 암호화 v3 형식으로 8개 클라우드 백엔드에서 호스트, 그룹, 점프 경로, 포트 포워딩, 빠른 명령, Mosh 및 Telnet 프로필을 양방향 동기화하며, 로컬 비밀번호와 개인 키는 절대 업로드하지 않습니다.
- **데스크톱의 테마와 글꼴을 그대로 유지.** OxideTerm의 33개 색상 테마와 4종의 Nerd Fonts를 오프라인 내장했습니다.

---

## 스크린샷

### 원격 텍스트 편집기, 포트 포워딩 및 테마

![원격 텍스트 편집기, 포트 포워딩 및 33개 OxideTerm 테마](../screenshots/editor-tunnels-themes.png)

### 와이드 스크린 반응형 레이아웃 (iPad 및 태블릿)

![iPad 왼쪽 사이드바 및 인라인 터미널 탭](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## 설치

- **Android (ARM64)**: [OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk)을 다운로드하거나 [모든 버전](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases)을 확인하세요.
- <a id="ios-install"></a>**iOS / iPadOS**: [서명되지 않은 IPA](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa)를 다운로드하고 AltStore, SideStore 또는 Sideloadly에서 본인의 Apple ID로 서명한 뒤 설치하세요.

<a id="desktop-sync"></a>

## 데스크톱과 수동 동기화

1. 데스크톱에서 원하는 저장소에 v3 동기화를 한 번 실행하세요. 모바일의 **설정 → 클라우드 동기화**에서 같은 서비스, 계정, 네임스페이스 및 동기화 암호를 사용하세요. 저장소 암호 또는 토큰은 별도로 입력합니다.
2. 일부 SSH 호스트만 가져오려면 미리 보기에서 선택하고 추가하세요. 기존 호스트와 클라우드는 변경되지 않습니다.
3. 양방향 동기화에는 읽기 및 쓰기 권한이 필요합니다. 양쪽의 변경 및 삭제 항목을 확인하고 충돌을 해결한 뒤 확정하세요. 데스크톱에서 다시 동기화하면 변경 사항을 받을 수 있습니다.

호스트와 점프 서버의 키는 기기에서 선택하세요. 저장된 로그인 암호와 개인 키는 동기화되지 않습니다. 빠른 명령 내용은 동기화되므로 비밀 정보를 넣지 마세요.

키 화면에서 여러 SSH 호스트, 점프 서버 및 Mosh 프로필에 로컬 키를 연결할 수 있습니다.

---

## 주요 기능

### 호스트, 프로토콜 및 클라우드 동기화

- 저장된 **SSH**, **Mosh**, **Telnet** 프로필을 그룹으로 정리하고 검색·필터링하거나, 저장하지 않고 임시 SSH 연결을 바로 열 수 있습니다
- **SSH**: 비밀번호(저장, 매번 묻기, 명시적 빈 비밀번호), 관리형 개인 키, 다중 라운드 `keyboard-interactive` 인증(2FA / OTP) 지원
- **점프 호스트**: 연결 전에 순서가 지정된 점프 경로를 구성하고 각 홉마다 개별 인증하며, 경로 테스트로 실패 지점을 정확히 파악
- **Mosh**: 전용 Mosh 프로필 또는 직접 SSH 호스트 메뉴의 **Mosh로 열기** 지원. 짧은 SSH 채널로 `mosh-server`를 부트스트랩하고 세션 키는 메모리에만 보관하며, 네트워크 복귀 시 로컬 UDP 소켓을 다시 바인딩합니다. 실행 또는 UDP 실패 시 **SSH로 전환** 폴백을 제공합니다
- **Telnet**: 순수 Dart RFC 854 클라이언트(`NAWS`, `TTYPE`, `ECHO`, `SGA`)로 입력/출력 줄바꿈(`LF`, `CRLF`, `CR`, 변경 안 함)을 각각 설정 가능
- **클라우드 동기화**(**설정 → 클라우드 동기화**): 읽기 전용으로 SSH 호스트, 그룹, 점프 경로를 가져옵니다. 수동 양방향 동기화에는 포트 포워딩, 빠른 명령, Mosh 및 Telnet 프로필도 포함됩니다. 모든 충돌 선택을 먼저 스테이징한 뒤 일괄 확정할 수 있으며, 중단된 업로드를 같은 공간에서 이어서 진행할 수 있습니다. HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git(GitHub 호환 API), GitHub Gist, Dropbox, OneDrive, Google Drive를 지원하며 로컬 비밀번호·토큰·개인 키는 업로드되지 않습니다.

  Dropbox, OneDrive, Google Drive는 수동 입력 액세스 토큰을 사용합니다. 앱 전용 폴더를 사용할 경우 데스크톱과 동일한 클라우드 앱 및 계정에서 발급된 토큰을 입력하세요.
- 여러 독립 연결(같은 서버에 대한 다중 연결 포함)을 동시에 유지하고, 전체 연결을 끊기 전에 영향을 받는 터미널·SFTP 디렉터리·전송·포트 포워딩을 모두 확인할 수 있습니다

### 터미널

- ServerBox 개발자 lollipopkit이 유지보수하는 `xterm.dart` 포크를 기반으로 OxideTerm이 모바일 최적화를 더한 VT 터미널
- 왼쪽 출력을 가리지 않고 도구, 세션 설정, 연결 해제에 접근할 수 있는 컴팩트한 우측 상단 메뉴
- 프롬프트를 가리지 않고 정밀하게 좌우 커서를 이동하는 버니어 커서 다이얼
- 확장 가능한 2줄 키바: `Esc`, `Tab`, `Ctrl`, `Alt`(한 번 탭하면 다음 키에 적용, 두 번 탭하면 잠금), 방향키, `Home`/`End`, `PgUp`/`PgDn`, 주요 셸 기호 제공. 넓은 화면에서 외장 키보드 사용 시 자동 숨김
- 줄바꿈이 포함된 텍스트를 붙여넣기 전에 확인 미리보기를 표시해 실수 실행 방지
- 글꼴 패밀리, 글꼴 크기(`8–32 pt`), 커서 모양(블록, 밑줄, 세로선), 커서 깜빡임 조절
- **터미널 배경 이미지**(**설정 → 테마 및 외관**): 기기 이미지 선택, 강도 조절, 4가지 맞춤 모드(**채우기**, **맞춤**, **늘이기**, **타일**) 및 인터랙티브 초점 피커로 표시 영역을 직접 드래그 지정
- **터미널 하이라이트**(**설정 → 터미널 하이라이트**): 우선순위 기반 키워드·정규식 규칙과 시맨틱 색상 강조 지원, 터미널 메뉴에서 세션별 덮어쓰기 가능
- **터미널 내 찾기**: 자동 줄바꿈을 가로질러 현재 출력을 검색하며 대소문자 구분 및 정규식 지원
- **빠른 명령**(**설정 → 빠른 명령**): 호스트별 또는 전역 한 줄 명령과 즐겨찾기 저장. 선택 시 초안에 들어가며 **삽입**을 누를 때만 엔터 없이 터미널에 입력

### 파일, 디렉터리 북마크 및 원격 텍스트 편집

- 기기 내 로컬 스테이징 영역과 함께 제공되는 SFTP 브라우저(**파일** 탭 또는 활성 SSH 연결에서 바로 열기)
- 경로 브레드크럼 탐색, 심볼릭 링크 해석, POSIX 권한 문자열, 파일 크기, 수정 시각 표시
- **호스트별 디렉터리 북마크**: 원격 디렉터리에 별표를 눌러 **파일** 탭(기존 세션 재사용 또는 자동 연결)이나 SFTP 상단 빠른 이동 바에서 바로 이동
- **원격 텍스트 미리보기 및 제자리 편집**(최대 `4 MiB` UTF-8): 스크롤 중 실수 편집을 막기 위해 읽기 전용 미리보기로 먼저 열고, 제자리에서 편집 모드로 전환. 찾기 및 바꾸기, 실행 취소/다시 실행 및 기호 바, 경량 설정 파일 구문 강조, 자동 줄바꿈 토글, `UTF-8 BOM` 및 `LF`/`CRLF` 보존, 저장 전 원격 버전 충돌 감지, 임시 파일 원자적 이름 변경(미지원 시 직접 쓰기 폴백) 지원
- 업로드/다운로드 전송 큐에서 실시간 속도·진행률 표시, 취소, 재시작, 오프셋 이어받기(파일 메타데이터 및 호스트 키 검증), 앱 재시작 후 미완료 전송 복구 지원
- 업로드 이름 충돌 시 덮어쓰기 또는 모두 유지(`name (1).ext`), 시스템 파일 가져오기 및 기본 공유 시트 내보내기 지원

### 포트 포워딩

- 활성 SSH 연결에 바인딩되는 로컬(`-L`), 원격(`-R`), 동적(`-D` SOCKS5) 포워딩 지원
- 호스트별 저장 규칙(클라우드 동기화 대상)과 현재 연결용 임시 규칙 병행 사용
- 기본적으로 루프백(`127.0.0.1` / `::1`)에만 바인딩되며, 로컬·원격 규칙은 규칙별로 외부 인터페이스(`0.0.0.0` / `::`)를 허용할 수 있고 동적 SOCKS5는 항상 루프백 전용으로 유지
- 포트 충돌 감지, 대상 도달 가능성 상태 표시, 수신 주소 원탭 복사 지원

### 키 및 보안

- 암호화 또는 비암호화 PEM / OpenSSH 개인 키(`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`) 가져오기, 또는 기기에서 오프라인 `Ed25519` 키 쌍 생성
- 알고리즘과 `SHA256` 지문 확인 및 OpenSSH 공개 키 원탭 복사
- 호스트 프로필 저장, 계정 비밀번호 저장, 개인 키 암호 저장을 각각 독립 선택
- **생체 인증 잠금**(**설정 → 생체 인증 잠금**): 앱 실행 및 포그라운드 복귀 시 Face ID 또는 지문으로 보호하고 기기 암호 폴백 지원

### 개인화 및 반응형 레이아웃

- OxideTerm 데스크톱과 공유하는 33개의 다크/라이트 테마 내장(터미널, 호스트 목록, SFTP 읽기 전용 미리보기 제공)
- 글래스 투명도 조절 및 시스템의 동작 줄이기 설정 자동 반영
- CJK 문자와 Nerd Fonts 아이콘을 지원하는 4종의 터미널 글꼴(`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) 오프라인 내장
- **와이드 스크린 반응형 레이아웃**(iPad 및 가로 태블릿 `>= 840dp`): 하단 독을 왼쪽 사이드바와 활성 세션 전환기로 바꾸고, 시트를 중앙 컴팩트 다이얼로그로 표시하며, 목록/폼 너비를 제한하고 터미널·SFTP 세션 캡슐을 인라인 탭 스트립으로 확장
- 12개 인터페이스 언어 카탈로그(영어, 중국어 간체, 중국어 번체, 일본어, 한국어, 프랑스어, 독일어, 이탈리아어, 스페인어, 포르투갈어, 브라질 포르투갈어, 베트남어) 내장 또는 시스템 언어 따르기

---

## 개인정보 보호 및 보안

- 저장된 비밀번호, 개인 키, 키 암호는 시스템 키스토어(iOS Keychain 또는 Android Keystore)에 보관됩니다. 호스트 프로필과 워크스페이스 파일에는 민감하지 않은 메타데이터와 키 ID만 저장됩니다.
- 일회용 비밀번호, `keyboard-interactive` 응답, Mosh 부트스트랩 세션 키, 저장하지 않은 암호는 호스트 설정·로그·기록에 쓰이지 않으며 인증 완료 또는 취소 즉시 참조를 해제합니다. (Dart 문자열은 가비지 컬렉터가 관리하므로 메모리 제자리 제로화는 보장되지 않습니다.)
- SSH 터미널, Mosh SSH 부트스트랩, SFTP, 점프 호스트, 포트 포워딩은 공통 `known_hosts` 저장소로 호스트 키를 검증합니다. 호스트 키가 변경되면 명시적으로 교체를 확인하기 전까지 연결이 차단됩니다.
- 포트 포워딩 규칙은 규칙별로 외부 접근을 허용하지 않는 한 기본적으로 루프백에만 바인딩됩니다.
- 모든 SSH, Mosh, Telnet, SFTP 및 포트 포워딩 작업은 로컬 셸 명령을 호출하지 않고 프로세스 내 타입 안전 API로 실행됩니다.

---

## 소스에서 빌드하기

Flutter(`>=3.50.0`, Dart `^3.14.0`)와 빌드 대상용 Rust 툴체인, iOS용 Xcode 또는 Android용 Android SDK 및 NDK가 필요합니다. Rust 네이티브 라이브러리는 `hook/build.dart`를 통해 자동으로 빌드됩니다.

```bash
# 의존성 설치 및 다국어 코드 생성
flutter pub get
flutter gen-l10n

# 시뮬레이터, 에뮬레이터 또는 연결된 기기에서 실행
flutter run

# 정적 분석 및 테스트 실행
flutter analyze
flutter test
```

### 구조 개요

`SshConnections`는 페이지나 호스트 이름이 아니라 런타임 UUID로 활성 연결을 관리합니다. SSH 터미널, SFTP 디렉터리, 파일 전송, 포트 포워딩 규칙은 각자 독립적인 참조를 보유하므로 하나를 닫아도 다른 기능에 영향을 주지 않습니다. Mosh와 Telnet 세션은 독립된 캐리어를 사용해 종료 시 같은 호스트의 SSH 세션에 영향을 미치지 않습니다.

```text
lib/
├── ssh/            # 연결 레지스트리, 점프 호스트, known_hosts, 자격 증명, -L/-R/-D 포트 포워딩
├── protocols/      # 순수 Dart RFC 854 Telnet 클라이언트 및 Mosh UDP 세션 관리
├── terminal/       # 모바일 터미널 컨트롤러, 하이라이트, 찾기, VT 통합
├── files/          # SFTP 전송 큐, 충돌/이어받기 검증, 원격 텍스트 I/O, 로컬 스테이징
├── cloud_sync/     # 암호화 v3 클라우드 저장소 어댑터, FFI 복제 브리지, 동기화 워커
├── workspace/      # SSH / Mosh / Telnet 프로필, 그룹, 북마크, 빠른 명령, 터널 규칙
├── screens/        # 호스트, 파일, 키, 설정, 터미널, SFTP, 원격 편집기, 터널 화면
├── design/         # 33개 색상 팔레트, 글래스 표면, 반응형 레이아웃, 독, 모션
├── settings/       # 앱 환경설정, 생체 인증 잠금 게이트, 배경 이미지 저장소
└── l10n/           # 지원 UI 언어별 ARB 카탈로그
native/
├── cloud_sync/     # Rust v3 암호화 CRDT 동기화 코어 및 FFI 브리지
└── terminal_regex/ # Rust 터미널 검색·하이라이트 정규식 엔진
third_party/
└── xterm/          # lollipopkit의 xterm.dart 포크 및 로컬 패치
```

---

## 크레딧

OxideTerm Mobile은 다음 오픈소스 프로젝트와 글꼴을 기반으로 만들어졌습니다:

- [dartssh2](https://pub.dev/packages/dartssh2): 순수 Dart SSHv2, SFTP 및 포트 포워딩 스택
- [dart_mosh](https://pub.dev/packages/dart_mosh): 순수 Dart Mosh 전송 프로토콜
- xuty의 [xterm.dart](https://github.com/TerminalStudio/xterm.dart) 및 [ServerBox용 lollipopkit 포크](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): 이 포크를 기반으로 [로컬 패치](../../third_party/xterm/README.oxideterm.md)를 적용했습니다
- [PineNaCl](https://pub.dev/packages/pinenacl): Dart Ed25519 암호화 구현
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): iOS Keychain 및 Android Keystore 저장소
- [local_auth](https://pub.dev/packages/local_auth): Face ID, 지문 및 기기 암호 인증
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code), [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): 내장 터미널 글꼴

---

## 라이선스 및 고지

OxideTerm Mobile 고유 애플리케이션 코드는 [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE)에 따라 배포됩니다. 서드파티 구성 요소는 각자의 라이선스에 따라 배포됩니다.

**설정 → 정보 → 오픈소스 라이선스**에서 구성 요소 이름으로 검색해 내장된 라이선스 전문을 오프라인으로 확인할 수 있습니다. 예를 들어 `ServerBox`를 검색하면 xterm.dart 포크의 [MIT 라이선스 및 저작권 고지](../../third_party/xterm/LICENSE)를 볼 수 있습니다. 구성 요소와 글꼴 출처는 [서드파티 고지](../../assets/licenses/NOTICE.txt)를 참고하세요.

OxideTerm Mobile은 본인이 소유하거나 접근 권한을 부여받은 시스템에서만 사용하세요.
