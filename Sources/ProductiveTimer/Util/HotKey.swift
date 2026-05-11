import Foundation
import AppKit
import Carbon.HIToolbox

/// Thin wrapper around Carbon's RegisterEventHotKey for a single global shortcut.
/// Carbon is the only stable Swift-accessible API for global hotkeys; AppKit doesn't expose one.
@Observable
@MainActor
final class GlobalHotkey {
    private var handlerRef: EventHandlerRef?
    private var hotKeyRef: EventHotKeyRef?
    private var onTrigger: (() -> Void)?
    private static var sharedHandler: GlobalHotkey?

    /// Default: ⌥⌘T (kVK_ANSI_T + cmd + option)
    func register(keyCode: UInt32 = UInt32(kVK_ANSI_T),
                  modifiers: UInt32 = UInt32(cmdKey | optionKey),
                  onTrigger: @escaping () -> Void) {
        unregister()
        self.onTrigger = onTrigger
        GlobalHotkey.sharedHandler = self

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),
                            { (_, _, _) -> OSStatus in
                                GlobalHotkey.sharedHandler?.onTrigger?()
                                return noErr
                            },
                            1, &eventType, nil, &handlerRef)

        let id = EventHotKeyID(signature: OSType(0x50544D52), id: 1) // 'PTMR'
        RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
        hotKeyRef = nil
        handlerRef = nil
        onTrigger = nil
    }
}
