#!/bin/bash
set -euo pipefail

# 从 assets/*.svg 和吉祥物 PNG 生成各平台品牌图标及插画。
# 依赖：ImageMagick（magick）、librsvg（rsvg-convert）。
# 用法：assets/generate-icon.sh [--skip-tauri]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
WEB_PUBLIC="${ROOT_DIR}/apps/web/public"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

for command_name in magick rsvg-convert; do
  if ! command -v "${command_name}" >/dev/null 2>&1; then
    printf '缺少依赖：%s\n' "${command_name}" >&2
    exit 1
  fi
done

render() {
  local input="$1"
  local output="$2"
  local size="$3"
  rsvg-convert -w "${size}" -h "${size}" "${input}" -o "${output}"
}

mkdir -p "${WEB_PUBLIC}"

# 可复用的品牌源文件与文档图标。
render "${SCRIPT_DIR}/logo.svg" "${SCRIPT_DIR}/logo.png" 1024
render "${SCRIPT_DIR}/logo-dark.svg" "${SCRIPT_DIR}/logo-dark.png" 1024

# 分层图标共用留有安全边距的前景，圆形裁剪时也能保留耳尖和尾巴。
render "${SCRIPT_DIR}/adaptive-icon.svg" "${SCRIPT_DIR}/adaptive-icon.png" 1024
rsvg-convert --export-id=background -w 1024 -h 1024 "${SCRIPT_DIR}/logo.svg" \
  -o "${SCRIPT_DIR}/app-icon-background.png"
magick "${SCRIPT_DIR}/app-icon-background.png" "${SCRIPT_DIR}/adaptive-icon.png" \
  -compose over -composite -resize 512x512 -strip "${WEB_PUBLIC}/icon-maskable-512.png"

# Web 应用图标和浏览器标签。
render "${SCRIPT_DIR}/logo.svg" "${ROOT_DIR}/apps/web/src/assets/logo.png" 512
render "${SCRIPT_DIR}/logo-dark.svg" "${ROOT_DIR}/apps/web/src/assets/logo-dark.png" 512
render "${SCRIPT_DIR}/logo.svg" "${ROOT_DIR}/apps/web/src/assets/icon.png" 512
cp "${SCRIPT_DIR}/logo.svg" "${WEB_PUBLIC}/favicon.svg"
render "${SCRIPT_DIR}/logo.svg" "${WEB_PUBLIC}/favicon-32.png" 32
render "${SCRIPT_DIR}/logo.svg" "${TMP_DIR}/favicon-16.png" 16
render "${SCRIPT_DIR}/logo.svg" "${TMP_DIR}/favicon-48.png" 48
magick \
  "${TMP_DIR}/favicon-16.png" \
  "${WEB_PUBLIC}/favicon-32.png" \
  "${TMP_DIR}/favicon-48.png" \
  "${WEB_PUBLIC}/favicon.ico"
render "${SCRIPT_DIR}/app-icon.svg" "${WEB_PUBLIC}/apple-touch-icon.png" 180
render "${SCRIPT_DIR}/app-icon.svg" "${WEB_PUBLIC}/icon-192.png" 192
render "${SCRIPT_DIR}/app-icon.svg" "${WEB_PUBLIC}/icon-512.png" 512

# Expo：系统图标、前景和启动图共用松鼠标志。
render "${SCRIPT_DIR}/app-icon.svg" "${ROOT_DIR}/apps/mobile/assets/icon.png" 1024
cp "${SCRIPT_DIR}/adaptive-icon.png" "${ROOT_DIR}/apps/mobile/assets/adaptive-icon.png"
cp "${SCRIPT_DIR}/app-icon-background.png" "${ROOT_DIR}/apps/mobile/assets/adaptive-icon-background.png"
render "${SCRIPT_DIR}/splash.svg" "${ROOT_DIR}/apps/mobile/assets/splash.png" 1024

# Tauri：桌面、iOS 与 Android 图标由同一份 manifest 派生。
render "${SCRIPT_DIR}/logo.svg" "${ROOT_DIR}/apps/tauri/app-icon.png" 1024
# macOS Dock 使用独立留白，避免图标视觉尺寸大于其他应用。
render "${SCRIPT_DIR}/macos-icon.svg" "${TMP_DIR}/macos-icon.png" 1024

# HarmonyOS 在应用列表和启动页分别读取两组分层图标。
HARMONY="${ROOT_DIR}/apps/harmony"
ENTRY_MEDIA="${HARMONY}/entry/src/main/resources/base/media"
for dir in "${HARMONY}/AppScope/resources/base/media" "${ENTRY_MEDIA}"; do
  cp "${SCRIPT_DIR}/app-icon-background.png" "${dir}/app_icon_background.png"
  cp "${SCRIPT_DIR}/adaptive-icon.png" "${dir}/app_icon_foreground.png"
done
render "${SCRIPT_DIR}/logo.svg" "${ENTRY_MEDIA}/acornhop.png" 192

# 插画按端导出，端内仅打包用到的资源。
for pose in hop notes; do
  magick "${SCRIPT_DIR}/mascot-${pose}.png" -resize '512x512>' -strip -quality 93 \
    "${WEB_PUBLIC}/mascot-${pose}.webp"
  cp "${WEB_PUBLIC}/mascot-${pose}.webp" "${ENTRY_MEDIA}/mascot_${pose}.webp"
done

magick "${SCRIPT_DIR}/mascot-hop.png" -resize '384x384>' -strip \
  "${ROOT_DIR}/apps/mobile/assets/mascot-hop.png"

if [[ "${1:-}" != "--skip-tauri" ]]; then
  TAURI_CLI="${ROOT_DIR}/apps/tauri/node_modules/.bin/tauri"
  if [[ -x "${TAURI_CLI}" ]]; then
    MACOS_ICON_DIR="${TMP_DIR}/macos-icons"
    (cd "${ROOT_DIR}/apps/tauri" && "${TAURI_CLI}" icon ../../assets/tauri-icons.json)
    (cd "${ROOT_DIR}/apps/tauri" && "${TAURI_CLI}" icon "${TMP_DIR}/macos-icon.png" --output "${MACOS_ICON_DIR}")
    cp "${MACOS_ICON_DIR}/icon.icns" "${ROOT_DIR}/apps/tauri/src-tauri/icons/icon.icns"
    # iOS 由系统裁切圆角，使用满版底图，避免四角露出纯色。
    (cd "${ROOT_DIR}/apps/tauri" && "${TAURI_CLI}" icon ../mobile/assets/icon.png --output "${TMP_DIR}/ios-icons")
    cp "${TMP_DIR}/ios-icons/ios/"*.png "${ROOT_DIR}/apps/tauri/src-tauri/icons/ios/"
  else
    printf '未安装 Tauri CLI，已跳过桌面端图标生成。\n' >&2
  fi
fi

printf '搬栗鼠 AcornHop 图标和插画已生成。\n'
