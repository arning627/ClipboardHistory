#!/bin/bash
# 使用 swiftc 直接编译并打包为 .app（不依赖 SwiftPM）
# 用法：
#   ./build_swiftc.sh             # 编译当前机器架构
#   ./build_swiftc.sh universal   # 编译 Universal（arm64 + x86_64）
# 前置条件：已运行 sudo ./fix_toolchain.sh 修复 CommandLineTools
set -e
cd "$(dirname "$0")"

OUT="build/ClipboardHistory.app"
MODE="${1:-native}"

# 签名身份：如需「改代码重编译后仍保留辅助功能权限」，可填自签名证书名称（如 "ClipboardHistory Dev"）。
# 留空则使用 ad-hoc 签名。
SIGN_IDENTITY=""

SOURCES=()
while IFS= read -r -d '' f; do
    SOURCES+=("$f")
done < <(find Sources/ClipboardHistory -name '*.swift' -print0 | sort -z)

rm -rf "$OUT" build/.universal
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"

# 生成并打包应用图标（若已有 icon.png 则用它，否则生成默认「P」图标）
./make_icon.sh
cp -f AppIcon.icns "$OUT/Contents/Resources/"

if [ "$MODE" = "universal" ]; then
    echo "▶ 编译 Universal 二进制（arm64 + x86_64）…"
    mkdir -p build/.universal
    swiftc -O -target arm64-apple-macos13.0   -o build/.universal/arm64   "${SOURCES[@]}"
    swiftc -O -target x86_64-apple-macos13.0  -o build/.universal/x86_64  "${SOURCES[@]}"
    lipo -create build/.universal/arm64 build/.universal/x86_64 \
         -output "$OUT/Contents/MacOS/ClipboardHistory"
else
    ARCH=$(uname -m)
    echo "▶ 使用 swiftc 编译（$ARCH，目标 macOS 13.0）…"
    swiftc -O -target "$ARCH-apple-macos13.0" \
        -o "$OUT/Contents/MacOS/ClipboardHistory" \
        "${SOURCES[@]}"
fi

cp Info.plist "$OUT/Contents/Info.plist"

if [ -n "$SIGN_IDENTITY" ] && security find-identity -v -p codesigning 2>/dev/null | grep -q "$SIGN_IDENTITY"; then
    echo "▶ 使用签名证书：$SIGN_IDENTITY"
    codesign --force --deep --sign "$SIGN_IDENTITY" "$OUT"
else
    codesign --force --deep --sign - "$OUT" 2>/dev/null || true
fi

echo "✅ 已生成：$OUT"
echo "   可将应用拖入「应用程序」目录后运行，以便开机自启生效。"
