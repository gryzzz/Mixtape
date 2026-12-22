import Foundation
import Carbon

/// Raccourci clavier global (marche dans toutes les apps, sans autorisation spéciale).
final class HotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let action: () -> Void
    /// Numéro du raccourci : chaque gestionnaire ne réagit qu'au sien
    private let number: UInt32
    private static var count: UInt32 = 0

    /// ⌥ + Espace
    static func optionSpace(_ action: @escaping () -> Void) -> HotKey {
        HotKey(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey), action: action)
    }

    /// ⌃⌥⌘ + flèche gauche / droite (réglage fin des paroles)
    static func lyricsNudge(forward: Bool, _ action: @escaping () -> Void) -> HotKey {
        HotKey(keyCode: UInt32(forward ? kVK_RightArrow : kVK_LeftArrow),
               modifiers: UInt32(controlKey | optionKey | cmdKey), action: action)
    }

    /// ⌃⌥⌘ + F (plein écran)
    static func fullScreen(_ action: @escaping () -> Void) -> HotKey {
        HotKey(keyCode: UInt32(kVK_ANSI_F), modifiers: UInt32(controlKey | optionKey | cmdKey), action: action)
    }

    /// ⌃⌥⌘ + L (fenêtre « Toutes les paroles »)
    static func lyricsPanel(_ action: @escaping () -> Void) -> HotKey {
        HotKey(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(controlKey | optionKey | cmdKey), action: action)
    }

    init(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        self.action = action
        Self.count += 1
        number = Self.count

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let userData, let event else { return OSStatus(eventNotHandledErr) }
            var pressed = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            guard pressed.id == hotKey.number else { return OSStatus(eventNotHandledErr) }
            DispatchQueue.main.async { hotKey.action() }
            return noErr
        }, 1, &eventType, userData, &handlerRef)

        let id = EventHotKeyID(signature: OSType(0x4D58_5450), id: number) // « MXTP »
        RegisterEventHotKey(keyCode, modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }
}
