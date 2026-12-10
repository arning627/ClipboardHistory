import AppKit
import Combine
import QuartzCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {

    static var instance: AppDelegate?

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var historyWindow: FloatingPanel?
    private var historyWindowController: NSWindowController?
    private var preferencesWindow: NSWindow?
    private var preferencesWindowController: NSWindowController?

    private var localEventMonitor: Any?
    private var globalEventMonitor: Any?
    private var isDismissingHistory = false
    private var previousFrontmostApp: NSRunningApplication?
    private var menuBarIconObserver: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.instance = self
        _ = ClipboardStore.shared

        // 菜单栏常驻（不在 Dock 显示图标）
        NSApp.setActivationPolicy(.accessory)

        setupMainMenu()
        setupHotKey()
        installEventMonitors()
        updateMenuBarIcon(show: ClipboardStore.shared.showMenuBarIcon)
        observeMenuBarIcon()

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handleOpenHistory),
                       name: .openHistoryWindow, object: nil)
        nc.addObserver(self, selector: #selector(dismissPopover),
                       name: .dismissMenuBarPopover, object: nil)
        nc.addObserver(self, selector: #selector(handleOpenPreferences),
                       name: .openPreferencesWindow, object: nil)
        nc.addObserver(self, selector: #selector(handlePasteToFrontmost(_:)),
                       name: .pasteToFrontmostApp, object: nil)
        nc.addObserver(self, selector: #selector(handleHistoryResignKey(_:)),
                       name: NSWindow.didResignKeyNotification, object: nil)
    }

    // MARK: - 事件监听（ESC / 点击面板外部 收起）

    private func installEventMonitors() {
        // 键盘监听：ESC 收起面板；可打印字符自动开启搜索
        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let w = self.historyWindow, w.isVisible else {
                return event
            }
            let store = ClipboardStore.shared

            // ⌘W：有弹窗时先关闭弹窗，否则交给主菜单处理（收起面板）
            if event.keyCode == 13, event.modifierFlags.contains(.command) {
                if store.showNewCategoryAlert {
                    store.showNewCategoryAlert = false
                    return nil
                }
                return event
            }

            // ESC 分层：关弹窗 → 清空/退出搜索 → 收起面板
            if event.keyCode == 53 {
                if store.showNewCategoryAlert {
                    store.showNewCategoryAlert = false
                    return nil
                }
                if store.isSearching {
                    if !store.searchText.isEmpty {
                        store.searchText = ""       // 有内容：清空
                    } else {
                        store.isSearching = false   // 无内容：退出搜索
                    }
                    return nil
                }
                self.dismissHistoryWindow()
                return nil
            }

            // 搜索激活时：其余按键交给搜索框处理
            if store.isSearching {
                return event
            }

            // 浏览模式：左右方向键切换选中
            if event.keyCode == 123 {   // ←
                store.moveSelection(-1)
                return nil
            }
            if event.keyCode == 124 {   // →
                store.moveSelection(1)
                return nil
            }
            // 回车：粘贴选中卡片到前台应用
            if event.keyCode == 36 {
                if let card = store.selectedCard {
                    NotificationCenter.default.post(name: .pasteToFrontmostApp, object: card)
                }
                return nil
            }
            // 退格：删除选中卡片
            if event.keyCode == 51 {
                store.deleteSelected()
                return nil
            }

            // 无弹窗时，无修饰键的可打印字符 → 自动开启搜索
            // 排除方向键/F1~F12 等功能键（其字符位于 Unicode 0xF700~0xF8FF 功能键区）
            if !store.showNewCategoryAlert,
               event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
               let chars = event.charactersIgnoringModifiers,
               let first = chars.unicodeScalars.first,
               !(0xF700...0xF8FF).contains(first.value),
               !CharacterSet.controlCharacters.contains(first),
               !CharacterSet.whitespacesAndNewlines.contains(first) {
                store.isSearching = true
                store.searchText = chars
                NotificationCenter.default.post(name: .searchFieldActivate, object: nil)
                return nil
            }
            return event
        }

        // 鼠标点击面板外部时收起（global 监听不依赖窗口 key 状态）
        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, let w = self.historyWindow, w.isVisible else { return }
            if !w.frame.contains(NSEvent.mouseLocation) {
                self.dismissHistoryWindow()
            }
        }
    }

    // MARK: - 主菜单（支持 ⌘W / ⌘Q / ⌘C / ⌘V / ⌘A / ⌘M）

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 剪贴板历史",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 剪贴板历史",
                        action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: "窗口")
        windowItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: - 菜单栏图标

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = statusBarImage()
            button.action = #selector(togglePopover)
            button.target = self
        }
        statusItem = item
    }

    private func observeMenuBarIcon() {
        menuBarIconObserver = ClipboardStore.shared.$showMenuBarIcon
            .receive(on: DispatchQueue.main)
            .sink { [weak self] show in
                self?.updateMenuBarIcon(show: show)
            }
    }

    private func updateMenuBarIcon(show: Bool) {
        if show {
            if statusItem == nil {
                setupStatusItem()
            }
        } else {
            dismissPopover()
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
        }
    }

    private func statusBarImage() -> NSImage {
        let size: CGFloat = 18
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .bold),
            .foregroundColor: NSColor.labelColor
        ]
        let str = NSAttributedString(string: "P", attributes: attrs)
        let s = str.size()
        str.draw(at: NSPoint(x: (size - s.width) / 2, y: (size - s.height) / 2))
        image.unlockFocus()
        image.isTemplate = true
        return image
    }

    @objc private func togglePopover() {
        if let popover, popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        if popover == nil {
            let p = NSPopover()
            p.behavior = .transient
            p.contentSize = NSSize(width: 320, height: 440)
            p.contentViewController = NSHostingController(rootView: MenuBarView())
            popover = p
        }
        previousFrontmostApp = NSWorkspace.shared.frontmostApplication
        guard let button = statusItem?.button else { return }
        popover?.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover?.contentViewController?.view.window?.makeKey()
    }

    @objc private func dismissPopover() {
        popover?.performClose(nil)
    }

    // MARK: - 快捷键

    private func setupHotKey() {
        HotKeyManager.shared.onTrigger = { [weak self] in
            DispatchQueue.main.async {
                self?.toggleHistoryWindow()
            }
        }
        HotKeyManager.shared.register()
    }

    // MARK: - 底部悬浮面板

    @objc private func handleOpenHistory() {
        dismissPopover()
        showHistoryWindow()
    }

    func showHistoryWindow() {
        if historyWindow == nil {
            let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 980, height: 268),
                                      styleMask: [.borderless],
                                      backing: .buffered, defer: false)
            panel.contentView = NSHostingView(rootView: ContentView())
            panel.isReleasedWhenClosed = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = .floating
            panel.onPerformClose = { [weak self] in self?.dismissHistoryWindow() }
            historyWindow = panel
            historyWindowController = NSWindowController(window: panel)
        }

        guard let w = historyWindow else { return }
        previousFrontmostApp = NSWorkspace.shared.frontmostApplication
        let target = historyWindowTargetFrame()
        w.setFrame(target.offsetBy(dx: 0, dy: -target.height - 80), display: false)
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: .historyPanelWillShow, object: nil)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            // ease-out 带轻微 overshoot（回弹）
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.175, 0.885, 0.32, 1.275)
            w.animator().setFrame(target, display: true)
        }
    }

    func dismissHistoryWindow() {
        guard let w = historyWindow, w.isVisible, !isDismissingHistory else { return }
        isDismissingHistory = true
        NotificationCenter.default.post(name: .historyPanelWillHide, object: nil)
        let target = w.frame.offsetBy(dx: 0, dy: -w.frame.height - 80)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            w.animator().setFrame(target, display: true)
        } completionHandler: {
            w.orderOut(nil)
            self.isDismissingHistory = false
        }
    }

    func toggleHistoryWindow() {
        if let w = historyWindow, w.isVisible {
            dismissHistoryWindow()
        } else {
            showHistoryWindow()
        }
    }

    @objc private func handleHistoryResignKey(_ note: Notification) {
        guard let w = historyWindow, let obj = note.object as? NSWindow, obj === w else { return }
        // 应用仍激活（焦点只是在本应用窗口间转移，如弹出分类输入框 / 设置窗口）时不收起
        if NSApp.isActive { return }
        dismissHistoryWindow()
    }

    // MARK: - 多屏定位

    private func screenForPanel() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        if let s = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) {
            return s
        }
        return NSScreen.main ?? NSScreen.screens.first!
    }

    private func historyWindowTargetFrame() -> NSRect {
        let visible = screenForPanel().visibleFrame
        let width = visible.width // 100% 宽度
        let height: CGFloat = 268
        let x = visible.minX
        let y = visible.minY // 紧贴屏幕底边
        return NSRect(x: x, y: y, width: width, height: height)
    }

    // MARK: - 偏好设置

    @objc private func handleOpenPreferences() {
        dismissPopover()
        showPreferencesWindow()
    }

    func showPreferencesWindow() {
        if preferencesWindow == nil {
            let hosting = NSHostingView(rootView: PreferencesView())
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 420),
                                  styleMask: [.titled, .closable],
                                  backing: .buffered, defer: false)
            window.title = "偏好设置"
            window.contentView = hosting
            window.center()
            window.isReleasedWhenClosed = false
            let controller = NSWindowController(window: window)
            preferencesWindowController = controller
            preferencesWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        preferencesWindow?.makeKeyAndOrderFront(nil)
        preferencesWindow?.orderFrontRegardless()
    }

    // MARK: - 粘贴到最前台应用

    @objc private func handlePasteToFrontmost(_ notification: Notification) {
        guard let item = notification.object as? ClipboardItem else { return }
        dismissPopover()
        historyWindow?.orderOut(nil) // 立即隐藏自身界面
        let targetApp = previousFrontmostApp
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            // 激活之前的前台应用，确保 ⌘V 发到正确目标
            if #available(macOS 14.0, *) {
                targetApp?.activate()
            } else {
                targetApp?.activate(options: [.activateIgnoringOtherApps])
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                ClipboardStore.shared.paste(item)
            }
        }
    }
}
