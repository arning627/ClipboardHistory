import Carbon
import Foundation

/// 全局快捷键管理（默认 ⌘⇧V）
final class HotKeyManager {

    static let shared = HotKeyManager()

    var onTrigger: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    private init() {}

    func register() {
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x434C4250) // 'CLBP'
        hotKeyID.id = 1

        let keyCode = UInt32(kVK_ANSI_V)         // V
        let modifiers = UInt32(cmdKey | shiftKey) // ⌘ + ⇧

        guard RegisterEventHotKey(keyCode, modifiers, hotKeyID,
                                  GetApplicationEventTarget(), 0,
                                  &hotKeyRef) == noErr else {
            return
        }

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), hotKeyEventHandler,
                            1, &eventType, nil, &eventHandlerRef)
    }
}

private func hotKeyEventHandler(_ nextHandler: EventHandlerCallRef?,
                                _ event: EventRef?,
                                _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    HotKeyManager.shared.onTrigger?()
    return noErr
}
