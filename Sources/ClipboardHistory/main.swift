import AppKit

extension Notification.Name {
    static let openHistoryWindow = Notification.Name("openHistoryWindow")
    static let dismissMenuBarPopover = Notification.Name("dismissMenuBarPopover")
    static let openPreferencesWindow = Notification.Name("openPreferencesWindow")
    static let pasteToFrontmostApp = Notification.Name("pasteToFrontmostApp")
    static let historyPanelWillShow = Notification.Name("historyPanelWillShow")
    static let historyPanelWillHide = Notification.Name("historyPanelWillHide")
    static let searchFieldActivate = Notification.Name("searchFieldActivate")
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
