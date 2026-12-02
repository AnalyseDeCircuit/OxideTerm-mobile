<!-- RELEASE_CHANGELOG -->

<details open>
<summary><b>📦 产物说明与安装指南 / Artifacts &amp; Installation</b></summary>

### Android (`.apk`)

所有 APK 均已通过发布密钥签名（`zipalign` + `apksigner`），后续版本可直接覆盖安装：

- `OxideTerm-Mobile-*-android-arm64-v8a.apk`：**绝大多数现代 Android 手机与平板首选**（ARM64）。
- `OxideTerm-Mobile-*-android-armeabi-v7a.apk`：适用于较老的 32 位 ARM 设备。
- `OxideTerm-Mobile-*-android-x86_64.apk`：适用于 x86_64 模拟器、WSA 或平板设备。

**安装步骤**：下载对应架构的 `.apk` → 在手机上打开 → 如系统提示「禁止安装未知来源应用」，允许当前浏览器或文件管理器安装后完成即可。

All APKs are signed with the release key (`zipalign` + `apksigner`) and support in-place upgrades across releases:

- `OxideTerm-Mobile-*-android-arm64-v8a.apk`: **Recommended for most modern Android phones and tablets** (ARM64).
- `OxideTerm-Mobile-*-android-armeabi-v7a.apk`: For older 32-bit ARM devices.
- `OxideTerm-Mobile-*-android-x86_64.apk`: For x86_64 emulators, WSA, or tablets.

**Install**: Download the matching `.apk` → open it on your device → allow installing from unknown sources for your browser or file manager if prompted.

---

### iOS / iPadOS (`*-ios-unsigned.ipa`)

该 IPA 为未签名构建（`--no-codesign`），可直接配合常见安装/自签工具使用：

- **TrollStore（推荐，免 7 天重签）**：用 TrollStore 直接打开 `.ipa` 安装。
- **AltStore / SideStore / Sideloadly / 爱思等自签工具**：导入 `.ipa`，使用你的 Apple ID 签名并安装到 iPhone 或 iPad（免费开发者账号需每 7 天续签一次；部分工具需要随签名重新生成描述文件，Face ID 生物识别与系统钥匙串在合法签名后即可正常使用）。

This IPA is built unsigned (`--no-codesign`) for TrollStore or personal sideloading tools:

- **TrollStore (recommended, no 7-day re-signing)**: Open the `.ipa` directly in TrollStore to install.
- **AltStore / SideStore / Sideloadly**: Import the `.ipa` and sign it with your Apple ID to install on iPhone or iPad (free Apple IDs require re-signing every 7 days; Face ID and Keychain work once signed with a valid provisioning profile).

---

### 校验和 / Checksums (`sha256sums.txt`)

```bash
sha256sum -c sha256sums.txt   # Linux
shasum -a 256 -c sha256sums.txt  # macOS
```

</details>

### 🔗 Links / 相关链接

- Documentation / 文档：https://oxideterm.app
- OxideTerm Desktop / 桌面版：https://github.com/AnalyseDeCircuit/oxideterm
- Changelog / 更新日志：https://github.com/AnalyseDeCircuit/OxideTerm-mobile/blob/main/.github/release-notes/changelog.md
- Issues / 问题反馈：https://github.com/AnalyseDeCircuit/OxideTerm-mobile/issues
