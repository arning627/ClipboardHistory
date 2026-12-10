#!/bin/bash
# 修复损坏的 CommandLineTools：
#   旧版本遗留的 module.modulemap 与新版 bridging.modulemap 重复定义 SwiftBridging，
#   导致 import Foundation / SwiftUI 报 "redefinition of module 'SwiftBridging'"。
# 使用方法：sudo ./fix_toolchain.sh
set -e

TARGET="/Library/Developer/CommandLineTools/usr/include/swift/module.modulemap"

if [ ! -f "$TARGET" ]; then
    echo "未发现 $TARGET ，可能已经修复，无需处理。"
    exit 0
fi

if [ -f "$TARGET.bak" ]; then
    echo "已存在备份 $TARGET.bak ，跳过。"
    exit 0
fi

mv "$TARGET" "$TARGET.bak"
echo "✅ 已将旧文件重命名为：$TARGET.bak"
echo "   现在可以正常编译 Swift / SwiftUI 代码了。"
echo "   如需彻底恢复，可用以下命令回滚："
echo "   sudo mv \"$TARGET.bak\" \"$TARGET\""
