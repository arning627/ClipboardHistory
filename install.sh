#!/bin/bash
# 构建 + 安装到 /Applications
# 用法：
#   ./install.sh              # 编译（universal）+ 安装
#   ./install.sh native       # 编译（当前架构）+ 安装
#   ./install.sh --no-build   # 跳过编译，直接用已有的 build/ClipboardHistory.app 安装
set -e
cd "$(dirname "$0")"

APP_NAME="ClipboardHistory.app"
DEST="/Applications/$APP_NAME"
NO_BUILD=false
MODE="universal"

for arg in "$@"; do
    case "$arg" in
        --no-build) NO_BUILD=true ;;
        native) MODE="native" ;;
        universal) MODE="universal" ;;
    esac
done

echo "▶ 结束运行中的旧进程…"
pkill -f ClipboardHistory 2>/dev/null || true
sleep 0.5

if [ "$NO_BUILD" = true ]; then
    echo "▶ 跳过编译，使用已有的 build/$APP_NAME …"
    if [ ! -d "build/$APP_NAME" ]; then
        echo "❌ 未找到 build/$APP_NAME，请先编译（去掉 --no-build），或把已编译的 .app 放到 build/ 下。"
        exit 1
    fi
else
    echo "▶ 编译打包（$MODE）…"
    ./build_swiftc.sh "$MODE"
fi

echo "▶ 安装到 /Applications …"
if [ -d "$DEST" ]; then
    sudo rm -rf "$DEST"
fi
sudo ditto "build/$APP_NAME" "$DEST"

echo "▶ 清除隔离属性（防止 Gatekeeper 拦截）…"
sudo xattr -cr "$DEST" 2>/dev/null || true

echo "▶ 启动应用…"
open "$DEST"

echo ""
echo "✅ 安装完成。应用已常驻菜单栏（右上角「P」图标）。"
echo "   · 按 ⌘⇧V 唤起底部面板"
echo "   · 点菜单栏图标弹出快捷列表"
echo "   · 自动粘贴需授权：系统设置 → 隐私与安全性 → 辅助功能 → 添加「剪贴板历史」并勾选"
