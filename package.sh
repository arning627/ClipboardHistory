#!/bin/bash
# 把编译好的 .app 打包为分发格式（.dmg / .zip）
# 用法：
#   ./package.sh           # 打包 .dmg + .zip（默认）
#   ./package.sh dmg       # 仅 .dmg
#   ./package.sh zip       # 仅 .zip
set -e
cd "$(dirname "$0")"

APP_NAME="ClipboardHistory.app"
SRC="build/$APP_NAME"
OUT_DIR="dist"

# 版本号取自 Info.plist
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist 2>/dev/null || echo "1.0.0")
DMG_NAME="ClipboardHistory-${VERSION}.dmg"
ZIP_NAME="ClipboardHistory-${VERSION}.zip"

if [ ! -d "$SRC" ]; then
    echo "❌ 未找到 $SRC ，请先编译：./build_swiftc.sh universal"
    exit 1
fi

rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

make_zip() {
    echo "▶ 打包 .zip …"
    ditto -c -k --keepParent "$SRC" "$OUT_DIR/$ZIP_NAME"
    echo "   已生成 $OUT_DIR/$ZIP_NAME"
}

make_dmg() {
    echo "▶ 打包 .dmg …"
    local STAGE="$OUT_DIR/.dmg_stage"
    rm -rf "$STAGE"
    mkdir -p "$STAGE"
    cp -R "$SRC" "$STAGE/"
    # 放一个指向 /Applications 的快捷方式，方便拖拽安装
    ln -s /Applications "$STAGE/Applications"

    rm -f "$OUT_DIR/$DMG_NAME"
    hdiutil create -volname "Clipboard History" \
        -srcfolder "$STAGE" \
        -ov -format UDZO \
        "$OUT_DIR/$DMG_NAME" >/dev/null

    rm -rf "$STAGE"
    echo "   已生成 $OUT_DIR/$DMG_NAME"
}

FORMAT="${1:-all}"
case "$FORMAT" in
    zip) make_zip ;;
    dmg) make_dmg ;;
    all) make_zip; make_dmg ;;
    *) echo "用法：./package.sh [dmg|zip|all]"; exit 1 ;;
esac

echo ""
echo "✅ 打包完成，产物在 $OUT_DIR/ ："
ls -lh "$OUT_DIR"
echo ""
echo "分发：把 $DMG_NAME 或 $ZIP_NAME 发给对方。"
echo "对方安装：.dmg 双击挂载后拖到 Applications；.zip 解压后拖到 Applications。"
