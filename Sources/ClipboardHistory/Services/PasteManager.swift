import AppKit
import ApplicationServices
import CoreGraphics

/// 负责将条目写入剪贴板，并可选地模拟 ⌘V 实现“快速粘贴”
enum PasteManager {

    static func write(_ item: ClipboardItem, store: ClipboardStore) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item.type {
        case .text, .url:
            if let s = item.stringValue {
                pb.setString(s, forType: .string)
            }
        case .image:
            if let img = store.image(for: item) {
                pb.writeObjects([img])
            }
        case .file:
            if let paths = item.fileURLs, !paths.isEmpty {
                let urls = paths.map { URL(fileURLWithPath: $0) as NSURL }
                pb.writeObjects(urls)
            }
        }
        store.markInternalWrite()
    }

    static func paste(_ item: ClipboardItem, store: ClipboardStore) {
        write(item, store: store)
        if hasAccessibilityPermission() {
            simulateCommandV()
        } else {
            // 未授权时仅完成复制，用户可手动 ⌘V
            NSLog("[ClipboardHistory] 未授予辅助功能权限：已复制到剪贴板但未自动粘贴。请到「系统设置→隐私与安全性→辅助功能」授权后完全退出并重启应用。")
        }
    }

    /// 是否已授予「辅助功能」权限（用于模拟 ⌘V 自动粘贴）
    static func hasAccessibilityPermission() -> Bool {
        AXIsProcessTrusted()
    }

    /// 模拟 ⌘V 按键，将剪贴板内容粘贴到最前台应用。
    /// 需要「辅助功能」权限。
    static func simulateCommandV() {
        let source = CGEventSource(stateID: .hidSystemState)
        let keyCode: CGKeyCode = 9 // V
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        down?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        up?.flags = .maskCommand
        up?.post(tap: .cghidEventTap)
    }
}
