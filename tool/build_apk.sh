#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: tool/build_apk.sh <debug|release>

Build an Android APK for OxideTerm-mobile.
Release builds are signed after the Flutter build using android/key.properties.
EOF
}

if [[ $# -ne 1 ]]; then
  usage >&2
  exit 2
fi

case "$1" in
  -h | --help)
    usage
    exit 0
    ;;
  debug | release)
    mode="$1"
    ;;
  *)
    echo "Unknown build mode: $1" >&2
    usage >&2
    exit 2
    ;;
esac

if ! command -v flutter >/dev/null 2>&1; then
  echo "flutter was not found in PATH. Open a shell with Flutter configured first." >&2
  exit 1
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."

find_apksigner() {
  local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  if [[ -z "$sdk" && -f android/local.properties ]]; then
    sdk="$(sed -n 's/^sdk\.dir=//p' android/local.properties | head -n 1 | tr -d '\r')"
  fi

  local candidates=()
  if [[ -n "$sdk" ]]; then
    shopt -s nullglob
    candidates=("$sdk"/build-tools/*/apksigner)
    shopt -u nullglob
  fi
  if [[ ${#candidates[@]} -gt 0 ]]; then
    printf '%s\n' "${candidates[@]}" | sort -V | tail -n 1
    return 0
  fi
  if command -v apksigner >/dev/null 2>&1; then
    command -v apksigner
    return 0
  fi
  return 1
}

load_signing_properties() {
  local props="android/key.properties"
  if [[ ! -f "$props" ]]; then
    echo "Missing $props; release builds require signing configuration." >&2
    exit 1
  fi

  local key value
  while IFS='=' read -r key value || [[ -n "$key" ]]; do
    key="${key#"${key%%[![:space:]]*}"}"
    key="${key%"${key##*[![:space:]]}"}"
    value="${value%$'\r'}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    [[ -z "$key" || "$key" == \#* ]] && continue
    case "$key" in
      storePassword) store_password="$value" ;;
      keyPassword) key_password="$value" ;;
      keyAlias) key_alias="$value" ;;
      storeFile) store_file="$value" ;;
    esac
  done <"$props"

  if [[ -z "${store_password:-}" || -z "${key_password:-}" || -z "${key_alias:-}" || -z "${store_file:-}" ]]; then
    echo "Incomplete signing configuration in $props." >&2
    exit 1
  fi

  if [[ "$store_file" = /* ]]; then
    keystore="$store_file"
  else
    keystore="android/$store_file"
  fi
  if [[ ! -f "$keystore" ]]; then
    echo "Keystore not found: $keystore" >&2
    exit 1
  fi
}

sign_release_apk() {
  local apk="$1"
  local signed="${apk}.signed"
  rm -f "$signed"
  if ! OXIDETERM_KS_PASS="$store_password" OXIDETERM_KEY_PASS="$key_password" \
    "$apksigner" sign \
    --ks "$keystore" \
    --ks-key-alias "$key_alias" \
    --ks-pass env:OXIDETERM_KS_PASS \
    --key-pass env:OXIDETERM_KEY_PASS \
    --out "$signed" \
    "$apk"; then
    rm -f "$signed"
    echo "Failed to sign $apk" >&2
    exit 1
  fi
  mv "$signed" "$apk"
  if ! "$apksigner" verify "$apk" >/dev/null 2>&1; then
    echo "Signature verification failed for $apk" >&2
    exit 1
  fi
}

apksigner=""
if [[ "$mode" == "release" ]]; then
  load_signing_properties
  if ! apksigner="$(find_apksigner)"; then
    echo "apksigner was not found in Android SDK build-tools." >&2
    exit 1
  fi
fi

echo "Building Android $mode APK..."
flutter build apk "--$mode"

shopt -s nullglob
apks=(build/app/outputs/flutter-apk/app-"$mode"*.apk)
shopt -u nullglob

if [[ ${#apks[@]} -eq 0 ]]; then
  echo "Build finished, but no APK matched build/app/outputs/flutter-apk/app-$mode*.apk" >&2
  exit 1
fi

if [[ "$mode" == "release" ]]; then
  for apk in "${apks[@]}"; do
    sign_release_apk "$apk"
  done
fi

echo
if [[ "$mode" == "release" ]]; then
  echo "Signed APK:"
else
  echo "Built APK:"
fi
for apk in "${apks[@]}"; do
  echo "  $PWD/$apk"
done
