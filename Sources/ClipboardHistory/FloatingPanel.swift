import AppKit

/// 底部悬浮面板窗口：无边框、可聚焦、⌘W 触发自定义收起
final class FloatingPanel: NSWindow {

    /// ⌘W 或系统关闭请求时回调（由 AppDelegate 执行收起动画）
    var onPerformClose: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func performClose(_ sender: Any?) {
        onPerformClose?()
    }
}
