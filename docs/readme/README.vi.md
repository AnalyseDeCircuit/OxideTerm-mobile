<div align="center">

# OxideTerm Mobile

**Ứng dụng SSH gốc cho iOS, iPadOS và Android.**

SSH · Mosh · Telnet · SFTP · chỉnh sửa từ xa · chuyển tiếp cổng · đồng bộ đám mây

[![Phiên bản mới nhất](https://img.shields.io/github/v/release/AnalyseDeCircuit/OxideTerm-mobile?label=release)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/latest)
[![Nền tảng](https://img.shields.io/badge/platform-iOS%20%7C%20iPadOS%20%7C%20Android-blue)](#install)
[![Giấy phép](https://img.shields.io/badge/license-MPL--2.0-blue)](../../LICENSE)
[![Cộng đồng LINUX DO](https://img.shields.io/badge/LINUX-DO-FFB003.svg)](https://linux.do/)
[![Cộng đồng WeChat](https://img.shields.io/badge/WeChat-Join-07C160?logo=wechat&logoColor=white)](https://github.com/AnalyseDeCircuit/oxideterm/issues/752)
[![OxideTerm Desktop](https://img.shields.io/badge/OxideTerm%20Desktop-macOS%20%7C%20Windows%20%7C%20Linux-E26722?logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI%2BPHBhdGggZmlsbD0iI2ZmZmZmZiIgZD0iTTguNSAyaDdsMS44IDEuOC00LjEgNC4xSDkuOEw2LjIgNC4zIDguNSAyem0xMC4yIDMuMkwyMC41IDd2OC41bC00LjItMi40VjguNWwyLjQtMy4zek0zLjUgOC41bDQuMiAyLjR2NC42bC0yLjQgMy4zTDMuNSAxN1Y4LjV6bTE0LjMgMTEuMkwxNS41IDIyaC03bC0xLjgtMS44IDQuMS00LjFoMy40bDMuNiAzLjZ6Ii8%2BPC9zdmc%2B)](https://github.com/AnalyseDeCircuit/oxideterm)
[![Stars](https://img.shields.io/github/stars/AnalyseDeCircuit/OxideTerm-mobile?style=social)](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/stargazers)

[**Tải xuống**](#install) ·
[**Hướng dẫn đồng bộ**](#desktop-sync) ·
[**Tài liệu**](https://oxideterm.app) ·
[**OxideTerm Desktop**](https://github.com/AnalyseDeCircuit/oxideterm) ·
[**Phản hồi**](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues)

[English](../../README.md) | [简体中文](README.zh-Hans.md) | [繁體中文](README.zh-Hant.md) | [日本語](README.ja.md) | [한국어](README.ko.md) | [Français](README.fr.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [Italiano](README.it.md) | [Português](README.pt-BR.md) | [Tiếng Việt](README.vi.md)

<img src="../screenshots/hero.png" alt="OxideTerm Mobile: máy chủ, terminal và SFTP" width="920">

</div>

---

## OxideTerm Mobile là gì

OxideTerm Mobile là ứng dụng đồng hành trên iOS, iPadOS và Android thuộc hệ sinh thái [OxideTerm](https://github.com/AnalyseDeCircuit/oxideterm), được xây dựng bằng Flutter và Rust. Ứng dụng tách máy chủ, tệp, khóa và cài đặt thành các màn hình gọn gàng trong khi dùng chung kết nối SSH đang hoạt động bên dưới, đồng thời tự thích ứng mượt mà từ điện thoại đến máy tính bảng xoay ngang.

## Vì sao chọn OxideTerm Mobile

- **Kết nối một lần, dùng cho mọi công cụ.** Terminal SSH, thư mục SFTP, hàng đợi truyền tệp và chuyển tiếp cổng dùng chung một kết nối SSH theo ID phiên chạy. Đóng terminal không làm gián đoạn truyền tệp hay tunnel, và quay lại danh sách máy chủ cũng không ngắt kết nối.
- **Thiết kế cho mạng di động.** Dùng SSH tiêu chuẩn với kiểm tra heartbeat, hoặc mở phiên UDP **Mosh** chịu được chuyển đổi Wi-Fi / mạng di động và hiển thị rõ trạng thái chờ mạng.
- **Tối ưu cho màn hình cảm ứng, máy tính bảng và bàn phím rời.** Kéo vòng xoay vernier để dịch con trỏ từng ký tự mà không che dòng lệnh, mở rộng thanh phím hai hàng cho phím bổ trợ và ký hiệu, hoặc để màn hình rộng (`>= 840dp`) tự chuyển sang thanh bên trái, hộp thoại căn giữa và thanh thẻ phiên trực tiếp.
- **Đồng bộ hai chiều với OxideTerm Desktop.** Đồng bộ máy chủ, nhóm, đường dẫn nhảy (jump path), chuyển tiếp cổng, lệnh nhanh, cấu hình Mosh và Telnet qua tám dịch vụ đám mây bằng cùng định dạng mã hóa v3 — không bao giờ tải lên mật khẩu cục bộ hay khóa riêng tư.
- **Giữ nguyên giao diện và phông chữ của OxideTerm.** Tích hợp sẵn ngoại tuyến toàn bộ 33 giao diện màu OxideTerm và bốn phông chữ Nerd Fonts.

---

## Ảnh chụp màn hình

### Trình chỉnh sửa văn bản từ xa, chuyển tiếp cổng và giao diện

![Trình chỉnh sửa văn bản từ xa, chuyển tiếp cổng và 33 giao diện OxideTerm](../screenshots/editor-tunnels-themes.png)

### Bố cục thích ứng màn hình rộng (iPad và máy tính bảng)

![Thanh bên trái và thanh thẻ terminal trực tiếp trên iPad](../screenshots/ipad-adaptive.png)

---

<a id="install"></a>

## Cài đặt

- **Android (ARM64)**: Tải [OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-android-arm64-v8a.apk) hoặc xem [tất cả phiên bản](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases).
- <a id="ios-install"></a>**iOS / iPadOS**: Tải [IPA chưa ký](https://github.com/AnalyseDeCircuit/OxideTerm-mobile/releases/download/v0.1.1/OxideTerm-Mobile-v0.1.1-ios-unsigned.ipa) và ký bằng Apple ID của bạn qua AltStore, SideStore hoặc Sideloadly trước khi cài đặt.

<a id="desktop-sync"></a>

## Đồng bộ thủ công với OxideTerm Desktop

1. Trên máy tính, đồng bộ một lần với không gian v3 trên dịch vụ lưu trữ bạn chọn. Trên điện thoại, mở **Cài đặt → Đồng bộ đám mây** và dùng cùng dịch vụ, tài khoản, không gian tên và mật khẩu đồng bộ. Nhập riêng mật khẩu hoặc mã truy cập dịch vụ.
2. Để chỉ nhập một số máy chủ SSH, chọn và thêm chúng trong bản xem trước. Máy chủ hiện có và dữ liệu đám mây không thay đổi.
3. Đồng bộ hai chiều cần quyền đọc và ghi. Xem các thay đổi và mục bị xóa ở cả hai bên, giải quyết xung đột rồi xác nhận. Đồng bộ lại trên máy tính để nhận thay đổi.

Chọn khóa cho từng máy chủ và máy trung chuyển trên thiết bị. Mật khẩu đăng nhập đã lưu và khóa riêng không được đồng bộ. Nội dung lệnh nhanh được đồng bộ nên đừng nhập bí mật vào lệnh.

Trong mục khóa, bạn có thể gán cùng một khóa cho nhiều máy chủ SSH, máy trung chuyển và cấu hình Mosh.

---

## Tính năng

### Máy chủ, giao thức và đồng bộ đám mây

- Sắp xếp cấu hình **SSH**, **Mosh** và **Telnet** đã lưu theo nhóm, tìm kiếm và lọc danh sách máy chủ, hoặc mở kết nối SSH tạm thời mà không cần lưu
- **SSH**: đăng nhập bằng mật khẩu (đã lưu, hỏi mỗi lần kết nối hoặc mật khẩu rỗng tường minh), khóa riêng tư được quản lý và xác thực `keyboard-interactive` nhiều vòng (2FA / OTP)
- **Máy chủ nhảy (Jump hosts)**: cấu hình đường dẫn nhảy có thứ tự trước khi kết nối, xác thực riêng từng chặng và kiểm tra đường dẫn để chỉ rõ chặng gặp lỗi
- **Mosh**: kết nối bằng cấu hình Mosh riêng hoặc chọn **Mở bằng Mosh** từ bất kỳ máy chủ SSH trực tiếp nào; khởi chạy `mosh-server` qua kênh SSH ngắn hạn, chỉ giữ khóa phiên trong bộ nhớ, tự gắn lại socket UDP cục bộ khi có mạng trở lại và cung cấp tùy chọn **Chuyển sang SSH** rõ ràng nếu khởi chạy hoặc UDP thất bại
- **Telnet**: trình khách RFC 854 thuần Dart (`NAWS`, `TTYPE`, `ECHO`, `SGA`) hỗ trợ cấu hình ký tự xuống dòng đầu vào/đầu ra (`LF`, `CRLF`, `CR` hoặc giữ nguyên)
- **Đồng bộ đám mây** (**Cài đặt → Đồng bộ đám mây**): chế độ chỉ đọc nhập máy chủ SSH, nhóm và đường dẫn nhảy. Đồng bộ thủ công hai chiều còn bao gồm chuyển tiếp cổng, lệnh nhanh, cấu hình Mosh và Telnet. Chọn trước phương án xử lý mọi xung đột rồi xác nhận một lần, và tiếp tục các lần tải lên bị gián đoạn trong cùng không gian. Hỗ trợ HTTP JSON, WebDAV, S3 / Alibaba Cloud OSS, Git (API tương thích GitHub), GitHub Gist, Dropbox, OneDrive và Google Drive. Mật khẩu, token và khóa riêng tư cục bộ không bao giờ được tải lên.

  Dropbox, OneDrive và Google Drive sử dụng access token nhập thủ công. Nếu dùng thư mục ứng dụng, hãy dùng token cấp cho cùng ứng dụng đám mây và cùng tài khoản như trên bản desktop.
- Giữ nhiều kết nối độc lập cùng lúc — bao gồm nhiều kết nối tới cùng một máy chủ — và xem trước toàn bộ terminal, thư mục SFTP, tác vụ truyền và tunnel bị ảnh hưởng trước khi ngắt kết nối

### Terminal

- Mô phỏng VT dựa trên nhánh `xterm.dart` do lollipopkit (tác giả ServerBox) duy trì, kết hợp các tối ưu di động của OxideTerm
- Menu góc trên bên phải gọn hẹp cho công cụ, cài đặt phiên và ngắt kết nối mà không che nội dung hiển thị
- Vòng xoay con trỏ vernier giúp di chuyển ngang chính xác từng ký tự mà ngón tay không che dấu nhắc
- Thanh phím hai hàng có thể mở rộng gồm `Esc`, `Tab`, `Ctrl`, `Alt` (chạm một lần cho phím kế tiếp, chạm đúp để khóa), phím mũi tên, `Home`/`End`, `PgUp`/`PgDn` và các ký hiệu shell thông dụng; tự động ẩn trên màn hình rộng khi dùng bàn phím rời
- Hộp thoại xác nhận trước khi dán văn bản có chứa ký tự xuống dòng
- Tùy chỉnh phông chữ, cỡ chữ (`8–32 pt`), hình dạng con trỏ (khối, gạch chân, thanh dọc) và nhấp nháy con trỏ
- **Ảnh nền terminal** (**Cài đặt → Giao diện**): chọn ảnh cục bộ, chỉnh độ đậm, chọn bốn chế độ hiển thị (**Lấp đầy**, **Vừa khung**, **Kéo giãn**, **Lặp ô**) và kéo điểm lấy nét trực quan để căn đúng phần ảnh muốn hiển thị
- **Tô sáng terminal** (**Cài đặt → Tô sáng terminal**): quy tắc từ khóa hoặc regex theo độ ưu tiên kèm tô màu ngữ nghĩa, có thể ghi đè theo từng phiên ngay trong menu terminal
- **Tìm trong terminal**: tìm kiếm trên đầu ra hiện tại xuyên qua dòng tự xuống, hỗ trợ phân biệt hoa/thường và regex
- **Lệnh nhanh** (**Cài đặt → Lệnh nhanh**): lưu lệnh một dòng theo máy chủ hoặc toàn cục cùng mục yêu thích; xem trước ở bản nháp và bấm **Chèn** mà không gửi Enter

### Tệp, dấu trang thư mục và chỉnh sửa văn bản từ xa

- Trình duyệt SFTP đi kèm vùng lưu tạm cục bộ trên thiết bị, truy cập từ tab **Tệp** hoặc mở trực tiếp từ kết nối SSH đang hoạt động
- Điều hướng breadcrumb, phân giải liên kết tượng trưng (symlink), hiển thị quyền POSIX, kích thước và thời gian sửa đổi
- **Dấu trang thư mục theo máy chủ**: gắn sao bất kỳ thư mục từ xa nào để nhảy thẳng vào từ tab **Tệp** (tự dùng lại phiên đang mở hoặc tự kết nối) hoặc từ dải truy cập nhanh trong SFTP
- **Xem trước và chỉnh sửa văn bản từ xa tại chỗ** (tối đa `4 MiB` UTF-8): mở ở chế độ xem chỉ đọc để tránh sửa nhầm khi cuộn, rồi chuyển tại chỗ sang chỉnh sửa với tìm & thay thế, hoàn tác/làm lại, thanh ký hiệu, tô màu nhẹ tệp cấu hình, bật/tắt ngắt dòng, giữ nguyên `UTF-8 BOM` và `LF`/`CRLF`, phát hiện xung đột phiên bản từ xa và đổi tên nguyên tử qua tệp tạm (tự dự phòng ghi trực tiếp nếu máy chủ không hỗ trợ)
- Hàng đợi tải lên/tải xuống hiển thị tốc độ và tiến trình trực tiếp, hỗ trợ hủy, chạy lại, tiếp tục từ vị trí dở (kiểm tra đối chiếu siêu dữ liệu và khóa máy chủ) và khôi phục sau khi khởi động lại ứng dụng
- Xử lý trùng tên khi tải lên (ghi đè hoặc giữ cả hai `name (1).ext`), nhập tệp từ trình chọn hệ thống và xuất qua bảng chia sẻ gốc

### Chuyển tiếp cổng

- Hỗ trợ chuyển tiếp cục bộ (`-L`), từ xa (`-R`) và động (`-D` SOCKS5) gắn vào kết nối SSH đang hoạt động
- Lưu quy tắc theo máy chủ (tham gia đồng bộ đám mây) song song với quy tắc tạm thời cho phiên hiện tại
- Mặc định chỉ lắng nghe trên loopback (`127.0.0.1` / `::1`); quy tắc cục bộ và từ xa có thể bật giao diện ngoài (`0.0.0.0` / `::`) theo từng quy tắc, còn SOCKS5 động luôn giữ nguyên loopback
- Phát hiện trùng cổng, kiểm tra khả năng kết nối tới đích và sao chép địa chỉ lắng nghe chỉ với một chạm

### Khóa và bảo mật

- Nhập khóa riêng tư PEM và OpenSSH (`Ed25519`, `RSA`, `ECDSA P-256 / P-384 / P-521`), có hoặc không có mật khẩu bảo vệ, hoặc tạo cặp khóa `Ed25519` ngoại tuyến ngay trên thiết bị
- Xem thuật toán và dấu vân tay `SHA256`, sao chép khóa công khai OpenSSH trong một chạm
- Tùy chọn độc lập giữa lưu hồ sơ máy chủ, lưu mật khẩu tài khoản và lưu cụm mật khẩu khóa
- **Khóa sinh trắc học** (**Cài đặt → Khóa sinh trắc học**): bảo vệ lúc khởi chạy và khi quay lại tiền cảnh bằng Face ID hoặc vân tay, hỗ trợ dự phòng bằng mã khóa thiết bị

### Cá nhân hóa và bố cục thích ứng

- 33 giao diện sáng và tối dùng chung với OxideTerm Desktop, có bản xem trước chỉ đọc cho terminal, danh sách máy chủ và SFTP
- Tùy chỉnh độ mờ kính và tự động tôn trọng thiết lập hệ thống «Giảm chuyển động»
- Bốn phông chữ terminal tích hợp sẵn (`JetBrains Mono NF`, `Maple Mono NF CN`, `MesloLGM NF`, `CaskaydiaCove NF`) hỗ trợ ký tự CJK và biểu tượng Nerd Fonts
- **Bố cục thích ứng màn hình rộng** (`>= 840dp` trên iPad và máy tính bảng ngang): thay thanh dock dưới bằng thanh bên trái có trình chuyển phiên nhanh, căn giữa các trang bật lên thành hộp thoại gọn, giới hạn chiều rộng danh sách/biểu mẫu và mở rộng viên chọn phiên terminal/SFTP thành thanh thẻ trực tiếp
- 12 gói ngôn ngữ giao diện (tiếng Anh, tiếng Trung giản thể, tiếng Trung phồn thể, tiếng Nhật, tiếng Hàn, tiếng Pháp, tiếng Đức, tiếng Ý, tiếng Tây Ban Nha, tiếng Bồ Đào Nha, tiếng Bồ Đào Nha Brazil và tiếng Việt) hoặc theo ngôn ngữ hệ thống

---

## Quyền riêng tư và bảo mật

- Mật khẩu đã lưu, khóa riêng tư và cụm mật khẩu khóa được lưu trong kho khóa hệ thống (iOS Keychain hoặc Android Keystore). Hồ sơ máy chủ và tệp không gian làm việc chỉ lưu siêu dữ liệu không nhạy cảm và ID khóa.
- Mật khẩu dùng một lần, câu trả lời `keyboard-interactive`, khóa phiên khởi tạo Mosh và cụm mật khẩu không lưu không bao giờ được ghi vào hồ sơ máy chủ, nhật ký hay lịch sử, và tham chiếu được giải phóng ngay khi xác thực xong hoặc bị hủy. (Chuỗi Dart do bộ thu gom rác quản lý nên không thể đảm bảo xóa về 0 tại chỗ trong bộ nhớ.)
- Khóa máy chủ được kiểm tra qua kho `known_hosts` dùng chung giữa terminal SSH, bước khởi tạo SSH của Mosh, SFTP, máy chủ nhảy và chuyển tiếp cổng. Khi khóa máy chủ thay đổi, kết nối bị chặn cho đến khi bạn xác nhận thay thế rõ ràng.
- Quy tắc chuyển tiếp cổng mặc định chỉ gắn trên loopback để dịch vụ không bị lộ ra mạng cục bộ trừ khi bạn bật thủ công cho từng quy tắc.
- Mọi thao tác SSH, Mosh, Telnet, SFTP và chuyển tiếp cổng đều chạy trong tiến trình qua API có kiểu dữ liệu, không ghép hay gọi lệnh shell cục bộ.

---

## Biên dịch từ mã nguồn

Cần cài đặt Flutter (`>=3.50.0`, Dart `^3.14.0`) và Rust với các mục tiêu tương ứng, cùng Xcode cho iOS hoặc Android SDK và NDK cho Android. Flutter tự động biên dịch thư viện gốc Rust thông qua `hook/build.dart`.

```bash
# Cài đặt gói phụ thuộc và sinh mã đa ngôn ngữ
flutter pub get
flutter gen-l10n

# Chạy trên trình mô phỏng hoặc thiết bị thật
flutter run

# Chạy phân tích tĩnh và kiểm thử
flutter analyze
flutter test
```

### Cấu trúc mã nguồn

`SshConnections` quản lý các kết nối đang sống theo UUID phiên chạy thay vì gắn với một trang hay tên máy chủ. Phiên terminal SSH, khung SFTP, tác vụ truyền tệp và quy tắc chuyển tiếp cổng giữ các tham chiếu độc lập; đóng một thành phần không làm ảnh hưởng các thành phần còn lại. Phiên Mosh và Telnet dùng kênh truyền tách biệt nên khi đóng không tác động tới phiên SSH trên cùng máy chủ.

```text
lib/
├── ssh/            # Đăng ký kết nối, jump hosts, known_hosts, thông tin xác thực, chuyển tiếp -L/-R/-D
├── protocols/      # Trình khách Telnet RFC 854 thuần Dart và trình quản lý phiên UDP Mosh
├── terminal/       # Bộ điều khiển terminal di động, tô sáng, tìm kiếm và tích hợp VT
├── files/          # Hàng đợi SFTP, kiểm tra xung đột/tiếp tục, I/O văn bản từ xa, vùng tạm cục bộ
├── cloud_sync/     # Bộ chuyển đổi lưu trữ đám mây mã hóa v3, cầu FFI và worker đồng bộ
├── workspace/      # Hồ sơ SSH / Mosh / Telnet, nhóm, dấu trang, lệnh nhanh và quy tắc tunnel
├── screens/        # Màn hình Máy chủ, Tệp, Khóa, Cài đặt, Terminal, SFTP, Trình sửa từ xa và Tunnel
├── design/         # 33 bảng màu, bề mặt kính, bố cục thích ứng, dock và chuyển động
├── settings/       # Tùy chọn ứng dụng, cổng khóa sinh trắc học và lưu trữ ảnh nền
└── l10n/           # Tệp ARB cho toàn bộ ngôn ngữ giao diện được hỗ trợ
native/
├── cloud_sync/     # Lõi Rust đồng bộ CRDT mã hóa v3 và cầu nối FFI
└── terminal_regex/ # Bộ máy regex Rust cho tìm kiếm và tô sáng terminal
third_party/
└── xterm/          # Nhánh xterm.dart của lollipopkit kèm bản vá cục bộ
```

---

## Ghi công

OxideTerm Mobile được xây dựng dựa trên các dự án mã nguồn mở và phông chữ sau:

- [dartssh2](https://pub.dev/packages/dartssh2): ngăn xếp SSHv2, SFTP và chuyển tiếp cổng thuần Dart
- [dart_mosh](https://pub.dev/packages/dart_mosh): giao thức truyền tải Mosh thuần Dart
- [xterm.dart](https://github.com/TerminalStudio/xterm.dart) của xuty và [nhánh của lollipopkit dùng trong ServerBox](https://github.com/lollipopkit/xterm.dart/tree/3e380e70dce3fc33e10f8bffb4b9ab97dd228272): bộ máy terminal của chúng tôi dựa trên nhánh này kèm [các bản vá cục bộ](../../third_party/xterm/README.oxideterm.md)
- [PineNaCl](https://pub.dev/packages/pinenacl): mật mã Ed25519 bằng Dart
- [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage): lưu trữ iOS Keychain và Android Keystore
- [local_auth](https://pub.dev/packages/local_auth): xác thực Face ID, vân tay và mã khóa thiết bị
- [JetBrains Mono](https://www.jetbrains.com/lp/mono/), [Maple Mono](https://github.com/subframe7536/maple-font), [Meslo-Font](https://github.com/andreberg/Meslo-Font), [Cascadia Code](https://github.com/microsoft/cascadia-code) và [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts): phông chữ terminal tích hợp sẵn

---

## Giấy phép và thông báo

Mã ứng dụng riêng của OxideTerm Mobile được phát hành theo giấy phép [Mozilla Public License 2.0 (MPL-2.0)](../../LICENSE). Các thành phần bên thứ ba được phân phối theo giấy phép tương ứng của chúng.

Trong **Cài đặt → Giới thiệu → Giấy phép mã nguồn mở**, tìm theo tên thành phần để đọc toàn văn giấy phép ngoại tuyến. Ví dụ, tìm `ServerBox` để xem [giấy phép MIT và thông báo bản quyền](../../third_party/xterm/LICENSE) của nhánh xterm.dart. Xem [thông báo bên thứ ba](../../assets/licenses/NOTICE.txt) để biết thông tin ghi công thành phần và phông chữ.

Chỉ sử dụng OxideTerm Mobile trên các hệ thống thuộc quyền sở hữu của bạn hoặc bạn được cấp phép truy cập.
