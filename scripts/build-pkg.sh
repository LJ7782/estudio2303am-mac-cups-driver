#!/bin/bash
#
# build-pkg.sh — 把驱动打包成 macOS 安装包 (.pkg)
#
#   ./scripts/build-pkg.sh
#
# 产物：TOSHIBA-eSTUDIO2303AM-mac-driver.pkg
# 双击安装即可：安装 filter + PPD，并自动建立 socket://192.0.2.10:9100 队列。
# 安装后脚本使用 scripts/pkg-postinstall.sh。
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FILTER="$ROOT/rastertoestudio"
PPD="$ROOT/ppd/eSTUDIO2303AM.ppd"
POSTINSTALL="$ROOT/scripts/pkg-postinstall.sh"
OUT="$ROOT/TOSHIBA-eSTUDIO2303AM-mac-driver.pkg"

for f in "$FILTER" "$PPD" "$POSTINSTALL"; do
    [ -f "$f" ] || { echo "缺少文件：$f" >&2; exit 1; }
done

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/payload/usr/libexec/cups/filter" \
         "$TMP/payload/Library/Printers/PPDs/Contents/Resources" \
         "$TMP/scripts"

# ditto --norsrc：不携带 com.apple.provenance 等扩展属性，
# 避免 pkgbuild 把它写成 payload 里的 ._ 文件。
ditto --norsrc --noextattr --noacl "$FILTER" "$TMP/payload/usr/libexec/cups/filter/rastertoestudio"
ditto --norsrc --noextattr --noacl "$PPD" "$TMP/payload/Library/Printers/PPDs/Contents/Resources/eSTUDIO2303AM.ppd"
cp "$POSTINSTALL" "$TMP/scripts/postinstall"
chmod 755 "$TMP/scripts/postinstall"

pkgbuild \
    --root "$TMP/payload" \
    --scripts "$TMP/scripts" \
    --identifier io.github.lj7782.estudio2303am.driver \
    --version 1.0.0 \
    --ownership recommended \
    --install-location / \
    "$OUT"

echo "已生成：$OUT"
