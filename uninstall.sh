#!/bin/bash
# 卸载：删除程序 + 历史数据 + 偏好设置
set -e

APP_NAME="ClipboardHistory.app"
DEST="/Applications/$APP_NAME"

echo "▶ 结束运行中的进程…"
pkill -f ClipboardHistory 2>/dev/null || true
sleep 0.5

echo "▶ 删除应用程序…"
if [ -d "$DEST" ]; then
    sudo rm -rf "$DEST"
    echo "   已删除 $DEST"
else
    echo "   未发现 $DEST"
fi

echo "▶ 删除历史数据（剪贴板记录 + 图片 + 来源图标）…"
DATA_DIR="$HOME/Library/Application Support/ClipboardHistory"
if [ -d "$DATA_DIR" ]; then
    rm -rf "$DATA_DIR"
    echo "   已删除 ~/Library/Application Support/ClipboardHistory"
else
    echo "   无历史数据"
fi

echo "▶ 删除偏好设置…"
rm -f "$HOME/Library/Preferences/com.example.clipboardhistory.plist"
rm -f "$HOME/Library/Preferences/ClipboardHistory.plist"
echo "   已删除偏好设置"

echo ""
echo "✅ 卸载完成。"
echo "   若之前开启过「开机自动启动」，登录项会随 app 删除自动失效；"
echo "   如系统设置里仍残留灰色登录项，可在「登录项」中手动移除。"
