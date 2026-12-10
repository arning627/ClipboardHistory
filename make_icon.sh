#!/bin/bash
# 将 icon.png（1024x1024）转换为 AppIcon.icns
# 若项目根目录没有 icon.png，会自动用 generate_icon.swift 生成默认图标
set -e
cd "$(dirname "$0")"

if [ ! -f icon.png ]; then
    echo "▶ 未找到 icon.png，生成默认图标…"
    swift generate_icon.swift
fi

ICONSET="AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"

sips -z 16   16   icon.png --out "$ICONSET/icon_16x16.png"       >/dev/null
sips -z 32   32   icon.png --out "$ICONSET/icon_16x16@2x.png"    >/dev/null
sips -z 32   32   icon.png --out "$ICONSET/icon_32x32.png"       >/dev/null
sips -z 64   64   icon.png --out "$ICONSET/icon_32x32@2x.png"    >/dev/null
sips -z 128  128  icon.png --out "$ICONSET/icon_128x128.png"     >/dev/null
sips -z 256  256  icon.png --out "$ICONSET/icon_128x128@2x.png"  >/dev/null
sips -z 256  256  icon.png --out "$ICONSET/icon_256x256.png"     >/dev/null
sips -z 512  512  icon.png --out "$ICONSET/icon_256x256@2x.png"  >/dev/null
sips -z 512  512  icon.png --out "$ICONSET/icon_512x512.png"     >/dev/null
sips -z 1024 1024 icon.png --out "$ICONSET/icon_512x512@2x.png"  >/dev/null

iconutil -c icns "$ICONSET" -o AppIcon.icns
rm -rf "$ICONSET"
echo "✅ 已生成 AppIcon.icns"
