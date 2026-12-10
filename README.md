# 剪贴板历史（Clipboard History）

一款 macOS 平台的轻量剪贴板历史记录工具，可作为 Paste 的替代。采用 Swift + SwiftUI 原生开发，界面简洁、运行高效，常驻菜单栏，不占 Dock。

> 本项目代码由 AI Deepseek-V4-Pro编程生成。

## 功能特性

- **自动记录**：实时监听系统剪贴板，自动采集并持久化保存文本、链接、图片、文件等多种类型内容
- **历史浏览**：按时间倒序浏览全部历史记录
- **搜索与筛选**：支持关键字搜索，以及按类型（文本 / 链接 / 图片 / 文件 / 已固定）筛选
- **快速粘贴**：点击条目即可复制，并可一键自动粘贴到最前台应用（模拟 ⌘V）
- **固定条目**：将常用内容固定置顶，固定项不受自动清理影响
- **分类管理**：自定义分类，将条目归类，侧栏按分类浏览
- **菜单栏入口**：常驻菜单栏图标，弹出面板展示最近记录、搜索、快速粘贴
- **全局快捷键**：默认 `⌘⇧V` 快速打开 / 关闭历史窗口
- **数量上限与自动清理**：可设置最大记录数与保留天数，自动清理过期记录
- **偏好设置**：完整的设置界面（`⌘,` 打开）
- **开机自启**：基于 `SMAppService` 实现

## 系统要求

- macOS 13.0 及以上
- Xcode 命令行工具（`swift`）

## 快速开始

### 第一步：检查 / 修复工具链（重要）

如果本机从未编译过 Swift，请先确认工具链可用：

```bash
swift -e 'import Foundation; print("ok")'
```

- 若正常输出 `ok`，跳过本步，直接进入「编译打包」。
- 若报错 `redefinition of module 'SwiftBridging'`，说明 CommandLineTools 处于损坏状态（旧 `module.modulemap` 与新版 `bridging.modulemap` 重复定义），运行以下命令修复：

```bash
sudo ./fix_toolchain.sh
```

> 也可选择彻底重装：`sudo rm -rf /Library/Developer/CommandLineTools && sudo xcode-select --install`。

### 第二步：编译打包为 .app

```bash
cd ClipboardHistory
./build_swiftc.sh
```

生成的 `.app` 位于 `build/ClipboardHistory.app`。建议将其拷贝到「应用程序」目录后运行，以便「开机自动启动」功能正常生效。

## 使用说明

| 操作 | 方式 |
| --- | --- |
| 打开历史窗口 | 点击菜单栏图标 →「打开历史」，或按 `⌘⇧V` |
| 快速粘贴 | 点击任意条目（需「辅助功能」权限），或右键「粘贴到当前应用」 |
| 仅复制 | 右键 →「复制」，或在偏好设置中关闭「点击自动粘贴」 |
| 固定 / 取消固定 | 悬停条目点图钉图标，或右键菜单 |
| 分类 | 悬停条目点文件夹图标，或右键「移动到分类」 |
| 偏好设置 | 菜单栏面板齿轮图标，或 `⌘,` |

## 权限说明

- **自动粘贴**：需要授予「辅助功能」权限（系统设置 → 隐私与安全性 → 辅助功能）。未授权时仍可复制，需手动 `⌘V` 粘贴。
- **开机自启**：需要以 `.app` 形式安装到「应用程序」目录运行。

## 数据存储

历史数据保存在 `~/Library/Application Support/ClipboardHistory/`：
- `history.json`：条目元数据
- `Images/`：图片内容（PNG）

## 项目结构

```
ClipboardHistory/
├── Info.plist
├── build_swiftc.sh      # swiftc 直接编译打包
├── install.sh           # 一键构建 + 安装到 /Applications
├── uninstall.sh         # 卸载
├── fix_toolchain.sh     # 修复损坏的 CommandLineTools
├── make_icon.sh         # 图标生成 / 转 icns
├── generate_icon.swift  # 默认「P」图标生成器
└── Sources/ClipboardHistory/
    ├── main.swift                     # 应用入口
    ├── AppDelegate.swift              # 菜单栏 / 底部面板 / 快捷键
    ├── FloatingPanel.swift            # 底部悬浮窗口
    ├── Models/ClipboardItem.swift     # 数据模型
    ├── Services/
    │   ├── ClipboardStore.swift       # 采集、去重、持久化、检索、OCR
    │   ├── PasteManager.swift         # 写入剪贴板与模拟粘贴
    │   ├── HotKeyManager.swift        # 全局快捷键
    │   └── LaunchAtLoginManager.swift # 开机自启
    └── Views/
        ├── ContentView.swift          # 底部面板
        ├── HistoryCardView.swift      # 历史卡片
        ├── MenuBarView.swift          # 菜单栏面板
        ├── PreferencesView.swift      # 偏好设置
        └── RelativeTime.swift         # 相对时间
```
